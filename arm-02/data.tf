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
# Image Lookup: Oracle Linux 9 for A1.Flex (ARM)
# -----------------------------------------------------------------------------
data "oci_core_images" "ol9" {
  compartment_id           = var.compartment_id
  operating_system         = "Oracle Linux"
  operating_system_version = "9"
  shape                    = "VM.Standard.A1.Flex"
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
