# -----------------------------------------------------------------------------
# Availability Domains
# -----------------------------------------------------------------------------
data "oci_identity_availability_domains" "ads" {
  compartment_id = var.tenancy_ocid
}

locals {
  first_ad = data.oci_identity_availability_domains.ads.availability_domains[0].name
}

# -----------------------------------------------------------------------------
# Image Lookup: Ubuntu 22.04 Minimal for E2.1.Micro
# -----------------------------------------------------------------------------
data "oci_core_images" "ol9" {
  compartment_id           = var.compartment_id
  operating_system         = "Oracle Linux"
  operating_system_version = "9"
  shape                    = "VM.Standard.E2.1.Micro"
  sort_by                  = "TIMECREATED"
  sort_order               = "DESC"
}

# -----------------------------------------------------------------------------
# Network Discovery: Find the shared subnet by name
# -----------------------------------------------------------------------------
data "oci_core_subnets" "shared" {
  compartment_id = var.compartment_id

  filter {
    name   = "display_name"
    values = ["shared-public-subnet"]
  }
}
