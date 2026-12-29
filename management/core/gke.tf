resource "google_container_cluster" "management" {
  name                     = var.cluster_name
  location                 = var.zone
  network                  = google_compute_network.management.id
  subnetwork               = google_compute_subnetwork.management.id
  networking_mode          = "VPC_NATIVE"
  datapath_provider        = "ADVANCED_DATAPATH"
  deletion_protection      = true
  enable_shielded_nodes    = true
  remove_default_node_pool = true
  initial_node_count       = 1

  # The default pool starts before the management pool exists.
  node_config {
    machine_type    = "e2-standard-2"
    service_account = google_service_account.nodes.email
    oauth_scopes    = ["https://www.googleapis.com/auth/cloud-platform"]
    disk_type       = "pd-balanced"
    disk_size_gb    = 30
    shielded_instance_config {
      enable_secure_boot          = true
      enable_integrity_monitoring = true
    }
  }

  release_channel { channel = "REGULAR" }

  ip_allocation_policy {
    cluster_secondary_range_name  = "pods"
    services_secondary_range_name = "services"
  }

  private_cluster_config {
    enable_private_nodes    = true
    enable_private_endpoint = true
    master_ipv4_cidr_block  = "172.30.255.240/28"
  }

  control_plane_endpoints_config {
    dns_endpoint_config { allow_external_traffic = true }
    ip_endpoints_config { enabled = false }
  }

  workload_identity_config {
    workload_pool = "${var.project_id}.svc.id.goog"
  }

  lifecycle {
    prevent_destroy = true
    # GKE deletes this temporary pool. The managed pool owns its settings.
    ignore_changes = [node_config]
  }

  depends_on = [google_project_iam_member.nodes, google_compute_router_nat.management]
}

resource "google_container_node_pool" "management" {
  name               = "management"
  cluster            = google_container_cluster.management.name
  location           = var.zone
  initial_node_count = 1

  autoscaling {
    min_node_count = 1
    max_node_count = 2
  }

  management {
    auto_upgrade = true
    auto_repair  = true
  }

  node_config {
    # Google can take a Spot machine back at any time. Changes to the environments
    # then wait for a new one, and the environments keep running.
    spot            = true
    machine_type    = "e2-standard-2"
    service_account = google_service_account.nodes.email
    disk_type       = "pd-balanced"
    disk_size_gb    = 30
    oauth_scopes    = ["https://www.googleapis.com/auth/cloud-platform"]
    workload_metadata_config { mode = "GKE_METADATA" }
    shielded_instance_config {
      enable_secure_boot          = true
      enable_integrity_monitoring = true
    }
  }
}
