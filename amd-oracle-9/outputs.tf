output "instance_id" {
  description = "OCID of the AMD instance"
  value       = oci_core_instance.amd.id
}

output "instance_name" {
  description = "Display name of the AMD instance"
  value       = oci_core_instance.amd.display_name
}

output "shape" {
  description = "Shape of the AMD instance"
  value       = oci_core_instance.amd.shape
}

output "availability_domain" {
  description = "Availability domain of the AMD instance"
  value       = oci_core_instance.amd.availability_domain
}

output "private_ip" {
  description = "Private IP address of the AMD instance"
  value       = oci_core_instance.amd.private_ip
}

output "public_ip" {
  description = "Public IP address of the AMD instance"
  value       = oci_core_instance.amd.public_ip
}

output "subnet_id" {
  description = "OCID of the attached subnet"
  value       = oci_core_instance.amd.create_vnic_details[0].subnet_id
}

output "image_id" {
  description = "OCID of the boot image used"
  value       = oci_core_instance.amd.source_details[0].source_id
}

output "ssh_username" {
  description = "Default SSH username"
  value       = "opc"
}

output "ssh_command" {
  description = "SSH command to connect to the instance"
  value       = "ssh -i ${local.ssh_private_key_path} opc@${oci_core_instance.amd.public_ip}"
}
