mock_provider "google" {}

variables {
  project_id = "pf-managed-example"
}

run "management_only" {
  command = plan

  assert {
    condition = (
      google_container_cluster.management.deletion_protection &&
      google_container_cluster.management.private_cluster_config[0].enable_private_nodes &&
      !google_container_cluster.management.control_plane_endpoints_config[0].ip_endpoints_config[0].enabled &&
      google_container_cluster.management.control_plane_endpoints_config[0].dns_endpoint_config[0].allow_external_traffic
    )
    error_message = "Require DNS-only control-plane access, private nodes and deletion protection."
  }

  assert {
    condition = (
      google_container_cluster.management.enable_shielded_nodes &&
      google_container_cluster.management.remove_default_node_pool &&
      google_container_cluster.management.initial_node_count == 1 &&
      try(google_container_cluster.management.node_config[0].shielded_instance_config[0].enable_secure_boot, false) &&
      try(google_container_cluster.management.node_config[0].shielded_instance_config[0].enable_integrity_monitoring, false)
    )
    error_message = "The temporary default pool must use Secure Boot and integrity monitoring from cluster creation."
  }

  assert {
    condition = (
      try(google_container_node_pool.management.node_config[0].shielded_instance_config[0].enable_secure_boot, false) &&
      try(google_container_node_pool.management.node_config[0].shielded_instance_config[0].enable_integrity_monitoring, false)
    )
    error_message = "The management pool must keep Secure Boot and integrity monitoring enabled."
  }

  assert {
    condition = (
      google_container_node_pool.management.initial_node_count == 1 &&
      google_container_node_pool.management.autoscaling[0].max_node_count == 2 &&
      google_container_node_pool.management.node_config[0].workload_metadata_config[0].mode == "GKE_METADATA" &&
      google_container_node_pool.management.node_config[0].spot &&
      google_container_node_pool.management.location == var.zone
    )
    error_message = "Management uses a small zonal pool of Spot machines and GKE metadata."
  }

  assert {
    condition = (
      length(google_service_account_iam_member.workload) == 2 &&
      google_service_account_iam_member.workload["kcc"].member == "serviceAccount:pf-managed-example.svc.id.goog[cnrm-system/cnrm-controller-manager-environments]" &&
      google_service_account_iam_member.workload["installer"].member == "serviceAccount:pf-managed-example.svc.id.goog[environments/child-installer]"
    )
    error_message = "Each controller must use only the correct workload pool and service account."
  }
}

run "refuse_legacy_target" {
  command = plan
  variables {
    project_id = "platform-factory-ref"
  }
  expect_failures = [var.project_id]
}

run "validate_zone" {
  command = plan
  variables {
    zone = "us-west1-a"
  }
  expect_failures = [var.zone]
}
