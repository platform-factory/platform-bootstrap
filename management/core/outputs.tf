output "project_id" {
  value = var.project_id
}

output "region" {
  value = var.region
}

output "cluster_location" {
  value = google_container_cluster.management.location
}

output "cluster_name" {
  value = google_container_cluster.management.name
}

output "cluster_dns_endpoint" {
  value      = google_container_cluster.management.control_plane_endpoints_config[0].dns_endpoint_config[0].endpoint
  depends_on = [google_container_node_pool.management, google_service_account_iam_member.workload, google_artifact_registry_repository.image_cache]
}

output "kcc_email" {
  value = google_service_account.controller["kcc"].email
}

output "installer_email" {
  value = google_service_account.controller["installer"].email
}
