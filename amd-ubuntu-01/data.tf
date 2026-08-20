# -----------------------------------------------------------------------------
# Availability Domains
# -----------------------------------------------------------------------------
data "oci_identity_availability_domains" "ads" {
  compartment_id = var.tenancy_ocid
}

# -----------------------------------------------------------------------------
# Image Lookup: Ubuntu 24.04 Minimal
# -----------------------------------------------------------------------------
data "oci_core_images" "ubuntu" {
  compartment_id   = var.compartment_id
  operating_system = "Canonical Ubuntu"
  sort_by          = "TIMECREATED"
  sort_order       = "DESC"

  filter {
    name   = "display_name"
    values = ["^Canonical-Ubuntu-24\\.04-Minimal-.*"]
    regex  = true
  }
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
