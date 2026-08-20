output "vcn_id" {
  description = "OCID of the created VCN"
  value       = oci_core_vcn.main.id
}

output "vcn_cidr" {
  description = "CIDR block of the VCN"
  value       = oci_core_vcn.main.cidr_block
}

output "vcn_dns_label" {
  description = "DNS label of the VCN"
  value       = oci_core_vcn.main.dns_label
}

output "subnet_id" {
  description = "OCID of the public subnet"
  value       = oci_core_subnet.public.id
}

output "subnet_cidr" {
  description = "CIDR block of the public subnet"
  value       = oci_core_subnet.public.cidr_block
}

output "subnet_dns_label" {
  description = "DNS label of the public subnet"
  value       = oci_core_subnet.public.dns_label
}

output "internet_gateway_id" {
  description = "OCID of the Internet Gateway"
  value       = oci_core_internet_gateway.main.id
}

output "security_list_id" {
  description = "OCID of the Security List"
  value       = oci_core_security_list.public.id
}

output "infra_bucket_name" {
  description = "Name of the application bucket"
  value       = oci_objectstorage_bucket.infra_data.name
}

output "infra_bucket_namespace" {
  description = "Namespace of the application bucket"
  value       = oci_objectstorage_bucket.infra_data.namespace
}

output "infra_bucket_endpoint" {
  description = "S3-compatible endpoint for the application bucket"
  value       = "https://${oci_objectstorage_bucket.infra_data.namespace}.compat.objectstorage.${var.region}.oraclecloud.com"
}
