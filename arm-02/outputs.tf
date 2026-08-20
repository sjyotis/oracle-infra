output "instance_id" {
  description = "OCID of the ARM instance"
  value       = oci_core_instance.arm.id
}

output "instance_name" {
  description = "Display name of the ARM instance"
  value       = oci_core_instance.arm.display_name
}

output "shape" {
  description = "Shape of the ARM instance"
  value       = oci_core_instance.arm.shape
}

output "ocpus" {
  description = "Configured OCPUs"
  value       = oci_core_instance.arm.shape_config[0].ocpus
}

output "memory_in_gbs" {
  description = "Configured memory in GBs"
  value       = oci_core_instance.arm.shape_config[0].memory_in_gbs
}

output "availability_domain" {
  description = "Availability domain of the ARM instance"
  value       = oci_core_instance.arm.availability_domain
}

output "private_ip" {
  description = "Private IP address of the ARM instance"
  value       = oci_core_instance.arm.private_ip
}

output "public_ip" {
  description = "Public IP address of the ARM instance"
  value       = oci_core_instance.arm.public_ip
}

output "subnet_id" {
  description = "OCID of the attached subnet"
  value       = oci_core_instance.arm.create_vnic_details[0].subnet_id
}

output "image_id" {
  description = "OCID of the boot image used"
  value       = oci_core_instance.arm.source_details[0].source_id
}

output "ssh_username" {
  description = "Default SSH username"
  value       = "opc"
}

output "ssh_commands" {
  description = "SSH commands for available ports"
  value = {
    port_22   = "ssh -i ${local.ssh_private_key_path} opc@${oci_core_instance.arm.public_ip}"
    port_2222 = "ssh -i ${local.ssh_private_key_path} -p 2222 opc@${oci_core_instance.arm.public_ip}"
  }
}
