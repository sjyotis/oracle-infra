# OCI Offline Infrastructure with Terraform

Complete reference for deploying Oracle Cloud Infrastructure (OCI) Always Free resources in an offline or air-gapped environment using Terraform provider version **6.20.0** and S3-compatible remote state storage.

---

## 1. Prerequisites & Shell Environment

### SSH Key & API Credentials
```bash
# SSH key pair
ssh-keygen -t ed25519 -N "" -C "oci_vm_key" -f ~/.ssh/oci_vm_key

# OCI API Key directory and key pair
mkdir -p ~/.oci && chmod 700 ~/.oci
openssl genrsa -out ~/.oci/oci.pem 4096
openssl rsa -pubout -in ~/.oci/oci.pem -out ~/.oci/oci_public.pem
chmod 600 ~/.oci/oci.pem

# Key fingerprint calculation
openssl rsa -pubout -in ~/.oci/oci.pem -outform DER | openssl md5 -c
```

### Environment Variables (`~/.bashrc`)
```bash
# OCI Authentication
export TF_VAR_tenancy_ocid="ocid1.tenancy.oc1..example"
export TF_VAR_user_ocid="ocid1.user.oc1..example"
export TF_VAR_fingerprint="57:0d:ea:8c:07:25:b6:ce:39:f6:c6:bd:16:64:b6:b3"
export TF_VAR_private_key_path="$HOME/.oci/oci.pem"
export TF_VAR_region="ap-hyderabad-1"
export TF_VAR_compartment_id="ocid1.tenancy.oc1..example"

# S3 Backend Credentials & Configuration
export AWS_ACCESS_KEY_ID="your_oci_customer_access_key"
export AWS_SECRET_ACCESS_KEY="your_oci_customer_secret_key"
export AWS_REQUEST_CHECKSUM_CALCULATION="when_required"

# Backend Meta & SSH
export TF_VAR_backend_bucket="terraform-states"
export TF_VAR_backend_namespace="axjetxazylvl"
export TF_VAR_backend_region="ap-hyderabad-1"
export TF_VAR_ssh_public_key_path="$HOME/.ssh/oci_vm_key.pub"
```

---

## 2. Local Provider Mirror Setup

Terraform loads binary executables directly from local storage without external network calls.

### Directory Layout
```text
~/.terraform.d/
└── plugins-local/
    └── registry.terraform.io/
        └── oracle/
            └── oci/
                └── 6.20.0/
                    └── linux_amd64/
                        └── terraform-provider-oci_v6.20.0_x5
```

### Unpack & Rename Binary
```bash
mkdir -p ~/.terraform.d/plugins-local/registry.terraform.io/oracle/oci/6.20.0/linux_amd64
cd ~/.terraform.d/plugins-local/registry.terraform.io/oracle/oci/6.20.0/linux_amd64

# Unpack and apply protocol v5 suffix (_x5)
unzip terraform-provider-oci_6.20.0_linux_amd64.zip
mv terraform-provider-oci_v6.20.0 terraform-provider-oci_v6.20.0_x5
rm terraform-provider-oci_6.20.0_linux_amd64.zip
```

### CLI Configuration File (`~/.terraformrc`)
```hcl
provider_installation {
  filesystem_mirror {
    path    = "/home/unknown/.terraform.d/plugins-local"
    include = ["oracle/oci"]
  }

  direct {
    exclude = ["oracle/oci"]
  }
}
```

---

## 3. Directory Architecture

```text
~/oci-infra/
├── shared/          # VCN, Subnet, IGW, Route Table, Security List, Storage Bucket
│   ├── backend.tf
│   ├── provider.tf
│   ├── variables.tf
│   ├── main.tf
│   └── outputs.tf
├── vm-amd/          # VM.Standard.E2.1.Micro Instance
│   ├── backend.tf
│   ├── provider.tf
│   ├── variables.tf
│   ├── data.tf
│   ├── main.tf
│   └── outputs.tf
└── vm-arm/          # VM.Standard.A1.Flex Instance (4 OCPU / 24 GB)
    ├── backend.tf
    ├── provider.tf
    ├── variables.tf
    ├── data.tf
    ├── main.tf
    └── outputs.tf
```

---

## 4. Shared Layer Configuration (`shared/`)

### Provider Specification (`shared/provider.tf`)
Pins OCI provider version explicitly to **6.20.0**:

```hcl
terraform {
  required_version = ">= 1.5.0"
  required_providers {
    oci = {
      source  = "oracle/oci"
      version = "6.20.0"
    }
  }
}

provider "oci" {
  tenancy_ocid     = var.tenancy_ocid
  user_ocid        = var.user_ocid
  fingerprint      = var.fingerprint
  private_key_path = var.private_key_path
  region           = var.region
}
```

### Remote Backend (`shared/backend.tf`)
```hcl
terraform {
  backend "s3" {
    bucket = "terraform-states"
    key    = "shared.tfstate"
    region = "ap-hyderabad-1"
    endpoints = {
      s3 = "https://axjetxazylvl.compat.objectstorage.ap-hyderabad-1.oraclecloud.com"
    }

    skip_region_validation      = true
    skip_credentials_validation = true
    skip_metadata_api_check     = true
    skip_requesting_account_id  = true
    skip_s3_checksum            = true
    use_path_style              = true
  }
}
```

### Variable Declarations (`shared/variables.tf`)
```hcl
variable "tenancy_ocid" { type = string }
variable "user_ocid" { type = string }
variable "fingerprint" { type = string }
variable "private_key_path" { type = string }
variable "region" { type = string }
variable "compartment_id" { type = string }
```

### Resources (`shared/main.tf`)
```hcl
resource "oci_core_vcn" "main" {
  compartment_id = var.compartment_id
  cidr_block     = "10.0.0.0/16"
  display_name   = "main-vcn"
  dns_label      = "mainvcn"
}

resource "oci_core_internet_gateway" "main" {
  compartment_id = var.compartment_id
  vcn_id         = oci_core_vcn.main.id
  display_name   = "main-igw"
}

resource "oci_core_route_table" "public" {
  compartment_id = var.compartment_id
  vcn_id         = oci_core_vcn.main.id
  display_name   = "public-route-table"

  route_rules {
    destination       = "0.0.0.0/0"
    destination_type  = "CIDR_BLOCK"
    network_entity_id = oci_core_internet_gateway.main.id
  }
}

resource "oci_core_security_list" "public" {
  compartment_id = var.compartment_id
  vcn_id         = oci_core_vcn.main.id
  display_name   = "public-security-list"

  ingress_security_rules {
    protocol    = "6" # TCP
    source      = "0.0.0.0/0"
    source_type = "CIDR_BLOCK"
    tcp_options {
      min = 22
      max = 22
    }
  }

  ingress_security_rules {
    protocol    = "1" # ICMP
    source      = "0.0.0.0/0"
    source_type = "CIDR_BLOCK"
    icmp_options {
      type = 3
      code = 4
    }
  }

  ingress_security_rules {
    protocol    = "1" # ICMP
    source      = "0.0.0.0/0"
    source_type = "CIDR_BLOCK"
    icmp_options {
      type = 8
      code = -1
    }
  }

  egress_security_rules {
    protocol    = "all"
    destination = "0.0.0.0/0"
  }
}

resource "oci_core_subnet" "public" {
  compartment_id             = var.compartment_id
  vcn_id                     = oci_core_vcn.main.id
  cidr_block                 = "10.0.0.0/24"
  display_name               = "shared-public-subnet"
  dns_label                  = "public"
  route_table_id             = oci_core_route_table.public.id
  security_list_ids          = [oci_core_security_list.public.id]
  prohibit_public_ip_on_vnic = false
}

resource "oci_objectstorage_bucket" "infra_data" {
  compartment_id = var.compartment_id
  namespace      = "axjetxazylvl"
  name           = "infra-data"
  storage_tier   = "Standard"
  access_type    = "NoPublicAccess"
}
```

### Outputs (`shared/outputs.tf`)
```hcl
output "vcn_id" { value = oci_core_vcn.main.id }
output "subnet_id" { value = oci_core_subnet.public.id }
output "infra_bucket_name" { value = oci_objectstorage_bucket.infra_data.name }
```

---

## 5. Compute Stack Layering (`vm-amd/` & `vm-arm/`)

### Remote State Data Source (`data.tf`)
Reads networking state from `shared.tfstate`:

```hcl
data "terraform_remote_state" "shared" {
  backend = "s3"

  config = {
    bucket   = "terraform-states"
    key      = "shared.tfstate"
    region   = "ap-hyderabad-1"
    endpoints = {
      s3 = "https://axjetxazylvl.compat.objectstorage.ap-hyderabad-1.oraclecloud.com"
    }

    skip_region_validation      = true
    skip_credentials_validation = true
    skip_metadata_api_check     = true
    skip_requesting_account_id  = true
    skip_s3_checksum            = true
    use_path_style              = true
  }
}

data "oci_identity_availability_domains" "ads" {
  compartment_id = var.compartment_id
}

data "oci_core_images" "oracle_linux_9" {
  compartment_id           = var.compartment_id
  operating_system         = "Oracle Linux"
  operating_system_version = "9"
  sort_by                  = "TIMECREATED"
  sort_order               = "DESC"
}
```

### AMD Instance Resource (`vm-amd/main.tf`)
```hcl
resource "oci_core_instance" "amd_vm" {
  compartment_id      = var.compartment_id
  availability_domain = data.oci_identity_availability_domains.ads.availability_domains[0].name
  display_name        = "free-amd-vm"
  shape               = "VM.Standard.E2.1.Micro"

  create_vnic_details {
    subnet_id        = data.terraform_remote_state.shared.outputs.subnet_id
    assign_public_ip = true
  }

  source_details {
    source_type = "image"
    source_id   = data.oci_core_images.oracle_linux_9.images[0].id
  }

  metadata = {
    ssh_authorized_keys = file(var.ssh_public_key_path)
  }
}
```

### ARM Instance Resource (`vm-arm/main.tf`)
```hcl
resource "oci_core_instance" "arm_vm" {
  compartment_id      = var.compartment_id
  availability_domain = data.oci_identity_availability_domains.ads.availability_domains[0].name
  display_name        = "free-arm-vm"
  shape               = "VM.Standard.A1.Flex"

  shape_config {
    ocpus         = 4
    memory_in_gbs = 24
  }

  create_vnic_details {
    subnet_id        = data.terraform_remote_state.shared.outputs.subnet_id
    assign_public_ip = true
  }

  source_details {
    source_type = "image"
    source_id   = data.oci_core_images.oracle_linux_9.images[0].id
  }

  metadata = {
    ssh_authorized_keys = file(var.ssh_public_key_path)
  }
}
```

---

## 6. Execution & Verification

### Deployment Order
```bash
# 1. Base network architecture
cd ~/oci-infra/shared
terraform init
terraform apply -auto-approve

# 2. AMD compute workload
cd ~/oci-infra/vm-amd
terraform init
terraform apply -auto-approve

# 3. ARM compute workload
cd ~/oci-infra/vm-arm
terraform init
terraform apply -auto-approve
```

### Troubleshooting

| Symptom | Cause | Solution |
| :--- | :--- | :--- |
| `Installed ... (signed by HashiCorp partner)` | Global configuration ignored | Verify configuration exists at `~/.terraformrc` and pattern matches `include = ["oracle/oci"]`. |
| `fork/exec ... permission denied` | Archive binary unextracted | Extract `.zip` package and append `_x5` protocol suffix to binary name. |
| `Provider not found` | Invalid plugin folder path | Ensure path matches `~/.terraform.d/plugins-local/registry.terraform.io/oracle/oci/6.20.0/linux_amd64/`. |
