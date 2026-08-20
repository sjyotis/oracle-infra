#!/bin/bash
# =============================================================================
# Terraform Provider Downloader, Mirror Installer & .terraformrc Generator
# =============================================================================

set -euo pipefail

# --- User & Directory Resolution ---
REAL_USER="${SUDO_USER:-$USER}"
REAL_HOME=$(eval echo "~$REAL_USER")

MIRROR_DIR="$REAL_HOME/.terraform.d/plugins-local"
OS_ARCH="linux_amd64"
TERRAFORMRC_PATH="$REAL_HOME/.terraformrc"

# --- Colors ---
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

# --- Provider Definitions ---
declare -A PROVIDER_REPO
declare -A PROVIDER_NAMESPACE
declare -A PROVIDER_DESCRIPTION

# Cloud Providers
PROVIDER_REPO["oci"]="oracle/terraform-provider-oci"
PROVIDER_NAMESPACE["oci"]="oracle"
PROVIDER_DESCRIPTION["oci"]="Oracle Cloud Infrastructure"

PROVIDER_REPO["aws"]="hashicorp/terraform-provider-aws"
PROVIDER_NAMESPACE["aws"]="hashicorp"
PROVIDER_DESCRIPTION["aws"]="Amazon Web Services"

PROVIDER_REPO["azure"]="hashicorp/terraform-provider-azurerm"
PROVIDER_NAMESPACE["azure"]="hashicorp"
PROVIDER_DESCRIPTION["azure"]="Microsoft Azure"

PROVIDER_REPO["azurerm"]="hashicorp/terraform-provider-azurerm"
PROVIDER_NAMESPACE["azurerm"]="hashicorp"
PROVIDER_DESCRIPTION["azurerm"]="Microsoft Azure"

PROVIDER_REPO["gcp"]="hashicorp/terraform-provider-google"
PROVIDER_NAMESPACE["gcp"]="hashicorp"
PROVIDER_DESCRIPTION["gcp"]="Google Cloud Platform"

PROVIDER_REPO["google"]="hashicorp/terraform-provider-google"
PROVIDER_NAMESPACE["google"]="hashicorp"
PROVIDER_DESCRIPTION["google"]="Google Cloud Platform"

# Additional Providers
PROVIDER_REPO["kubernetes"]="hashicorp/terraform-provider-kubernetes"
PROVIDER_NAMESPACE["kubernetes"]="hashicorp"
PROVIDER_DESCRIPTION["kubernetes"]="Kubernetes"

PROVIDER_REPO["helm"]="hashicorp/terraform-provider-helm"
PROVIDER_NAMESPACE["helm"]="hashicorp"
PROVIDER_DESCRIPTION["helm"]="Helm Charts"

PROVIDER_REPO["random"]="hashicorp/terraform-provider-random"
PROVIDER_NAMESPACE["random"]="hashicorp"
PROVIDER_DESCRIPTION["random"]="Random Resources"

PROVIDER_REPO["null"]="hashicorp/terraform-provider-null"
PROVIDER_NAMESPACE["null"]="hashicorp"
PROVIDER_DESCRIPTION["null"]="Null Resources"

PROVIDER_REPO["github"]="integrations/terraform-provider-github"
PROVIDER_NAMESPACE["github"]="integrations"
PROVIDER_DESCRIPTION["github"]="GitHub"

PROVIDER_REPO["datadog"]="DataDog/terraform-provider-datadog"
PROVIDER_NAMESPACE["datadog"]="DataDog"
PROVIDER_DESCRIPTION["datadog"]="Datadog Monitoring"

# =============================================================================
# Display Functions
# =============================================================================

show_header() {
    clear
    echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${CYAN}  ${BOLD}Terraform Provider Installer & Mirror Setup${NC}"
    echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo ""
}

show_config() {
    echo -e "${BOLD}Configuration:${NC}"
    echo -e "  User   : $REAL_USER"
    echo -e "  Home   : $REAL_HOME"
    echo -e "  Mirror : $MIRROR_DIR"
    echo -e "  Config : $TERRAFORMRC_PATH"
    echo -e "  Arch   : $OS_ARCH"
    echo ""
}

show_usage() {
    echo -e "${BOLD}Usage:${NC}"
    echo -e "  $0 <provider> <version>"
    echo ""
    echo -e "${BOLD}Examples:${NC}"
    echo -e "  $0 oci 6.20.0        Install Oracle OCI provider"
    echo -e "  $0 aws 5.0.0         Install AWS provider"
    echo -e "  $0 azure 3.0.0       Install AzureRM provider"
    echo -e "  $0 gcp 5.0.0         Install Google Cloud provider"
    echo -e "  $0 oci latest        Install latest OCI version (requires jq)"
    echo ""
    echo -e "${BOLD}Supported Providers:${NC}"
    for provider in $(echo "${!PROVIDER_DESCRIPTION[@]}" | tr ' ' '\n' | sort); do
        printf "  %-12s - %s\n" "$provider" "${PROVIDER_DESCRIPTION[$provider]}"
    done
    echo ""
}

show_status() {
    echo -e "${BOLD}System Check:${NC}"

    local missing=()
    for cmd in wget unzip curl; do
        if command -v "$cmd" &> /dev/null; then
            echo -e "  [OK] $cmd"
        else
            echo -e "  [MISSING] $cmd"
            missing+=("$cmd")
        fi
    done

    if [ ${#missing[@]} -ne 0 ]; then
        echo -e "\n${YELLOW}Missing tools: ${missing[*]}${NC}"
        echo -e "Install with: sudo apt install ${missing[*]}"
        exit 1
    fi

    if command -v jq &> /dev/null; then
        echo -e "  [OK] jq (supports 'latest' versions)"
    else
        echo -e "  [WARN] jq not found (optional for 'latest' versions)"
    fi
    echo ""
}

# =============================================================================
# Core Functions
# =============================================================================

check_deps() {
    local missing=()
    for cmd in wget unzip curl; do
        if ! command -v "$cmd" &> /dev/null; then
            missing+=("$cmd")
        fi
    done
    if [ ${#missing[@]} -ne 0 ]; then
        echo -e "${RED}Error: Missing required tools: ${missing[*]}${NC}"
        echo "Install with: sudo apt install ${missing[*]}"
        exit 1
    fi
}

get_latest_version() {
    local provider="$1"
    local repo="${PROVIDER_REPO[$provider]}"

    if ! command -v jq &> /dev/null; then
        echo -e "${RED}Error: 'jq' is required for 'latest' option${NC}"
        echo "Install with: sudo apt install jq"
        exit 1
    fi

    echo -e "${YELLOW}Fetching latest version...${NC}"
    local version
    version=$(curl -s "https://api.github.com/repos/${repo}/releases/latest" | jq -r '.tag_name' | sed 's/^v//')

    if [ -z "$version" ] || [ "$version" = "null" ]; then
        echo -e "${RED}Failed to fetch latest version${NC}"
        exit 1
    fi

    echo "$version"
}

download_and_install() {
    local provider="$1"
    local version="$2"
    local namespace="${PROVIDER_NAMESPACE[$provider]}"
    local repo="${PROVIDER_REPO[$provider]}"
    local target_dir="$MIRROR_DIR/registry.terraform.io/${namespace}/${provider}/${version}/${OS_ARCH}"

    local download_urls=(
        "https://github.com/${repo}/releases/download/v${version}/terraform-provider-${provider}_${version}_${OS_ARCH}.zip"
        "https://github.com/${repo}/releases/download/v${version}/terraform-provider-${provider}_${version}_linux_amd64.zip"
        "https://github.com/${repo}/releases/download/v${version}/${provider}-${version}-linux-amd64.zip"
    )

    local temp_dir=$(mktemp -d)
    local zip_file="$temp_dir/provider.zip"

    echo -e "${YELLOW}Creating target directory...${NC}"
    mkdir -p "$target_dir"

    echo -e "${YELLOW}Downloading ${namespace}/${provider} v${version}...${NC}"

    local download_success=false
    for url in "${download_urls[@]}"; do
        if wget -q --show-progress "$url" -O "$zip_file" 2>/dev/null; then
            download_success=true
            break
        fi
    done

    if [ "$download_success" = false ]; then
        echo -e "${RED}Failed to download version ${version} for ${provider}${NC}"
        rm -rf "$temp_dir"
        exit 1
    fi

    echo -e "${YELLOW}Extracting binary...${NC}"
    unzip -q -o "$zip_file" -d "$target_dir"

    # Handle binary naming
    local binary_path="$target_dir/terraform-provider-${provider}_v${version}"
    if [ -f "$binary_path" ] && [[ ! "$binary_path" =~ _x[0-9]+$ ]]; then
        mv "$binary_path" "${binary_path}_x5"
    fi

    chmod +x "$target_dir"/terraform-provider-* 2>/dev/null || true
    rm -rf "$temp_dir"

    echo -e "${GREEN}Successfully installed ${namespace}/${provider} v${version}${NC}"
}

# =============================================================================
# Terraformrc Management - Fixed Version
# =============================================================================

check_provider_in_config() {
    local provider="$1"
    local namespace="${PROVIDER_NAMESPACE[$provider]}"
    local provider_string="${namespace}/${provider}"

    if [ ! -f "$TERRAFORMRC_PATH" ]; then
        return 1
    fi

    if grep -q "\"${provider_string}\"" "$TERRAFORMRC_PATH"; then
        return 0
    else
        return 1
    fi
}

add_provider_to_config() {
    local provider="$1"
    local namespace="${PROVIDER_NAMESPACE[$provider]}"
    local provider_string="${namespace}/${provider}"

    echo -e "${YELLOW}Adding ${provider_string} to .terraformrc...${NC}"

    # If file doesn't exist, create it
    if [ ! -f "$TERRAFORMRC_PATH" ]; then
        cat > "$TERRAFORMRC_PATH" << 'EOF'
provider_installation {
  filesystem_mirror {
    path = "/home/user/.terraform.d/plugins-local"
  }

  direct {
  }
}
EOF
        # Update path with actual user home
        sed -i "s|/home/user/.terraform.d/plugins-local|$MIRROR_DIR|g" "$TERRAFORMRC_PATH"
        echo -e "${GREEN}Created new .terraformrc file${NC}"
    fi

    # Check if provider already exists
    if check_provider_in_config "$provider"; then
        echo -e "${GREEN}Provider ${provider_string} is already configured${NC}"
        return 0
    fi

    # Add provider to include section
    if grep -q "filesystem_mirror {" "$TERRAFORMRC_PATH"; then
        # Find the include section and add the provider
        if grep -q "include =" "$TERRAFORMRC_PATH"; then
            # Add to existing include list
            sed -i "/include = / s/\]/,\n    \"${provider_string}\"\]/" "$TERRAFORMRC_PATH"
        else
            # Add new include line after filesystem_mirror
            sed -i "/filesystem_mirror {/a\    include = [\"${provider_string}\"]" "$TERRAFORMRC_PATH"
        fi
    fi

    # Add provider to exclude section
    if grep -q "direct {" "$TERRAFORMRC_PATH"; then
        # Find the exclude section and add the provider
        if grep -q "exclude =" "$TERRAFORMRC_PATH"; then
            # Add to existing exclude list
            sed -i "/exclude = / s/\]/,\n    \"${provider_string}\"\]/" "$TERRAFORMRC_PATH"
        else
            # Add new exclude line after direct
            sed -i "/direct {/a\    exclude = [\"${provider_string}\"]" "$TERRAFORMRC_PATH"
        fi
    fi

    echo -e "${GREEN}Added ${provider_string} to .terraformrc${NC}"
}

generate_terraformrc_with_provider() {
    local provider="$1"
    local namespace="${PROVIDER_NAMESPACE[$provider]}"
    local provider_string="${namespace}/${provider}"

    echo -e "${YELLOW}Checking .terraformrc for ${provider_string}...${NC}"

    if check_provider_in_config "$provider"; then
        echo -e "${GREEN}Provider ${provider_string} already configured in .terraformrc${NC}"
        return 0
    fi

    add_provider_to_config "$provider"

    # Fix ownership
    if [ -n "$REAL_USER" ] && [ "$REAL_USER" != "root" ]; then
        chown "$REAL_USER:$REAL_USER" "$TERRAFORMRC_PATH" 2>/dev/null || true
        chown -R "$REAL_USER:$REAL_USER" "$REAL_HOME/.terraform.d" 2>/dev/null || true
    fi
}

verify_installation() {
    echo ""
    echo -e "${BOLD}Verification:${NC}"

    if [ -d "$MIRROR_DIR" ]; then
        local file_count=$(find "$MIRROR_DIR" -type f 2>/dev/null | wc -l)
        echo -e "  [OK] Mirror directory exists ($file_count files)"

        # Show what was installed
        echo -e "  ${BLUE}Installed providers:${NC}"
        find "$MIRROR_DIR" -type f -name "terraform-provider-*" 2>/dev/null | while read -r file; do
            echo "    $(basename "$file")"
        done
    else
        echo -e "  [FAIL] Mirror directory not found"
    fi

    if [ -f "$TERRAFORMRC_PATH" ]; then
        echo -e "  [OK] .terraformrc exists"
        echo -e "  ${BLUE}Configured providers:${NC}"
        grep -E 'include = |exclude = ' "$TERRAFORMRC_PATH" | sed 's/^/    /'
    else
        echo -e "  [FAIL] .terraformrc not found"
    fi
    echo ""
}

# =============================================================================
# Main
# =============================================================================

show_header

if [ $# -eq 0 ] || [ "$1" = "-h" ] || [ "$1" = "--help" ]; then
    show_config
    show_usage
    exit 0
fi

PROVIDER="$1"
VERSION="${2:-}"

# Validate provider
if [[ -z "${PROVIDER_REPO[$PROVIDER]:-}" ]]; then
    echo -e "${RED}Error: Unsupported provider '${PROVIDER}'${NC}\n"
    show_usage
    exit 1
fi

if [ -z "$VERSION" ]; then
    echo -e "${RED}Error: Version is required${NC}\n"
    show_usage
    exit 1
fi

# Show configuration
show_config
show_status

# Check dependencies
check_deps

# Handle latest version
if [ "$VERSION" = "latest" ]; then
    echo -e "${YELLOW}Fetching latest version for ${PROVIDER}...${NC}"
    VERSION=$(get_latest_version "$PROVIDER")
    echo -e "${GREEN}Latest version: ${VERSION}${NC}\n"
fi

# Clean version
VERSION="${VERSION#v}"

# Install provider
echo -e "${BOLD}Starting installation...${NC}\n"

download_and_install "$PROVIDER" "$VERSION"
generate_terraformrc_with_provider "$PROVIDER"
verify_installation

# Completion
echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${GREEN}  Installation Complete!${NC}"
echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "  Provider : ${PROVIDER_NAMESPACE[$PROVIDER]}/${PROVIDER}"
echo -e "  Version  : $VERSION"
echo -e "  Mirror   : $MIRROR_DIR"
echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "\n${YELLOW}Next step: terraform init${NC}\n"
