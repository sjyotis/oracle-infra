# Complete OCI Free Tier Infrastructure Guide
**Terraform 6.20.0 | Local Provider Mirror | S3-Compatible Backend**

---

## Phase 1: Local Machine Setup

### 1.1 Generate SSH Key Pair (ED25519)
```bash
ssh-keygen -t ed25519 -N "" -C "oci_vm_key" -f ~/.ssh/oci_vm_key
```
This creates:
- **Private key:** `~/.ssh/oci_vm_key`
- **Public key:** `~/.ssh/oci_vm_key.pub`

### 1.2 Create OCI API Key Directory
```bash
mkdir -p ~/.oci
chmod 700 ~/.oci
```

### 1.3 Generate OCI API Key Pair
```bash
# Private key
openssl genrsa -out ~/.oci/oci.pem 4096

# Public key
openssl rsa -pubout -in ~/.oci/oci.pem -out ~/.oci/oci_public.pem

# Fix permissions (OCI requires 600)
chmod 600 ~/.oci/oci.pem
```

### 1.4 Get the Fingerprint
```bash
openssl rsa -pubout -in ~/.oci/oci.pem -outform DER | openssl md5 -c
```
Save this output. Example:
```text
MD5(stdin)= 57:0d:ea:8c:07:25:b6:ce:39:f6:c6:bd:16:64:b6:b3
```

---

## Phase 2: OCI Console Configuration

### 2.1 Upload API Public Key
1. Log in to OCI Console.
2. Click your **Profile** (top right) → **My Profile**.
3. Go to **API Keys** → **Add API Key**.
4. Select **Paste a public key**.
5. Paste the contents of `~/.oci/oci_public.pem`.
6. Click **Add**.

A *Configuration File Preview* popup appears. Note down:
- `user` → Your User OCID
- `tenancy` → Your Tenancy OCID
- `fingerprint` → The fingerprint (verify it matches Step 1.4)
- `region` → Your home region (e.g., `ap-hyderabad-1`)

### 2.2 Get Your Object Storage Namespace
```bash
oci os ns get
```
Output:
```json
{
  "data": "axjetxazylvl"
}
```

### 2.3 Create the Terraform State Bucket
1. Go to **Object Storage > Buckets**.
2. Click **Create Bucket**.
3. **Name:** `terraform-states`
4. **Storage Tier:** Standard
5. **Visibility:** Private
6. **Region:** `ap-hyderabad-1`
7. Click **Create**.

### 2.4 Generate S3-Compatible Credentials
1. Go to **Profile > My Profile > Customer Secret Keys**.
2. Click **Generate Secret Key**.
3. Name it `terraform-backend`.
4. **Save the Secret Key immediately** — it is shown only once.

You now have:
- **Access Key** (looks like `f4068126c6fd14c08a121d17396c317e6144e6a2`)
- **Secret Key** (only shown once during creation)

---

## Phase 3: Shell Environment (~/.bashrc)

Add this block to the bottom of your `~/.bashrc`:

```bash
# =============================================================================
# OCI Provider Credentials
# =============================================================================
export TF_VAR_tenancy_ocid="ocid1.tenancy.oc1..aaaaaaaathisfb52pyscdqraarzf54344ro7mok66jtshtia2d227afmfu4a"
export TF_VAR_user_ocid="ocid1.user.oc1..aaaaaaaaz4p4rlr4mejfdequziekymekoqa2emxckyystjeonretm2ky5nyq"
export TF_VAR_fingerprint="57:0d:ea:8c:07:25:b6:ce:39:f6:c6:bd:16:64:b6:b3"
export TF_VAR_private_key_path="$HOME/.oci/oci.pem"
export TF_VAR_region="ap-hyderabad-1"
export TF_VAR_compartment_id="ocid1.tenancy.oc1..aaaaaaaathisfb52pyscdqraarzf54344ro7mok66jtshtia2d227afmfu4a"

# =============================================================================
# S3-Compatible Backend Credentials (for Terraform state)
# =============================================================================
export AWS_ACCESS_KEY_ID="f4068126c6fd14c08a121d17396c317e6144e6a2"
export AWS_SECRET_ACCESS_KEY="YOUR_SECRET_KEY_HERE"
export AWS_REQUEST_CHECKSUM_CALCULATION=when_required

# =============================================================================
# Backend Configuration Variables
# =============================================================================
export TF_VAR_backend_bucket="terraform-states"
export TF_VAR_backend_namespace="axjetxazylvl"
export TF_VAR_backend_region="ap-hyderabad-1"

# =============================================================================
# SSH Key for VM Access
# =============================================================================
export TF_VAR_ssh_public_key_path="$HOME/.ssh/oci_vm_key.pub"

# =============================================================================
# OCI CLI Autocomplete (if installed via pip/lib)
# =============================================================================
export PATH=/home/unknown/bin:$PATH
[[ -e "/home/unknown/lib/oracle-cli/lib/python3.13/site-packages/oci_cli/bin/oci_autocomplete.sh" ]] && source "/home/unknown/lib/oracle-cli/lib/python3.13/site-packages/oci_cli/bin/oci_autocomplete.sh"
```

Reload your shell:
```bash
source ~/.bashrc
```

---

## Phase 4: Terraform Local Mirror Setup

### 4.1 Create Directory Structure
```bash
mkdir -p ~/.terraform.d/plugins-local/registry.terraform.io/oracle/oci/6.20.0/linux_amd64
```

### 4.2 Download Provider Binary
Download `terraform-provider-oci_6.20.0_linux_amd64.zip` from the Oracle releases page and place it in the directory above.

### 4.3 Extract the Binary
```bash
cd ~/.terraform.d/plugins-local/registry.terraform.io/oracle/oci/6.20.0/linux_amd64
unzip terraform-provider-oci_6.20.0_linux_amd64.zip
mv terraform-provider-oci_v6.20.0 terraform-provider-oci_v6.20.0_x5
rm terraform-provider-oci_6.20.0_linux_amd64.zip
```

Your tree must look exactly like this:
```text
~/.terraform.d/
├── checkpoint_cache
├── checkpoint_signature
└── plugins-local
    └── registry.terraform.io
        └── oracle
            └── oci
                └── 6.20.0
                    └── linux_amd64
                        └── terraform-provider-oci_v6.20.0_x5
```

### 4.4 Create ~/.terraformrc
Must be at `~/.terraformrc` — not in any project folder.

```hcl
provider_installation {
  filesystem_mirror {
    path    = "/home/unknown/.terraform.d/plugins-local"
    include = ["registry.terraform.io/oracle/oci"]
  }
  direct {
    exclude = ["registry.terraform.io/oracle/oci"]
  }
}
```

---

## Phase 5: Project Folder Structure

Create this tree in your home directory:

```text
~/oci-infra/
├── shared/          # VCN, subnet, IGW, route table, security list, bucket
│   ├── backend.tf
│   ├── provider.tf
│   ├── variables.tf
│   ├── main.tf
│   └── outputs.tf
├── vm-amd/          # E2.1.Micro + Oracle Linux 9
│   ├── backend.tf
│   ├── provider.tf
│   ├── variables.tf
│   ├── data.tf
│   ├── main.tf
│   └── outputs.tf
└── vm-arm/          # A1.Flex + Oracle Linux 9
    ├── backend.tf
    ├── provider.tf
    ├── variables.tf
    ├── data.tf
    ├── main.tf
    └── outputs.tf
```
