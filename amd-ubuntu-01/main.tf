locals {
  ssh_private_key_path = trimsuffix(pathexpand(var.ssh_public_key_path), ".pub")
  first_ad             = data.oci_identity_availability_domains.ads.availability_domains[0].name
}

resource "oci_core_instance" "amd" {
  availability_domain = local.first_ad
  compartment_id      = var.compartment_id
  display_name        = "amd-ubuntu-01"
  shape               = "VM.Standard.E2.1.Micro"

  source_details {
    source_type             = "image"
    source_id               = data.oci_core_images.ubuntu.images[0].id
    boot_volume_size_in_gbs = 50
  }

  create_vnic_details {
    subnet_id        = data.oci_core_subnets.shared.subnets[0].id
    display_name     = "amd-ubuntu-01-vnic"
    assign_public_ip = true
  }

  metadata = {
    ssh_authorized_keys = file(pathexpand(var.ssh_public_key_path))
  }

  preserve_boot_volume = false
}
