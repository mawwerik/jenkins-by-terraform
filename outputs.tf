output "jenkins_url" {
  description = "Jenkins server URL"
  value       = "http://${var.api_server_address}:${var.jenkins_http_port}"
}

output "kind_cluster_name" {
  description = "Kind cluster name"
  value       = kind_cluster.jenkins_cluster.name
}

output "kind_cluster_endpoint" {
  description = "Kind cluster API endpoint"
  value       = kind_cluster.jenkins_cluster.endpoint
}

output "kind_kubeconfig" {
  description = "Kubeconfig file path"
  value       = kind_cluster.jenkins_cluster.kubeconfig_path
  sensitive   = true
}

output "jenkins_container_id" {
  description = "Jenkins container ID"
  value       = docker_container.jenkins.id
}

output "jenkins_admin_password_command" {
  description = "Admin login information"
  value       = "Username: admin, Password: admin123 (can be changed via JENKINS_ADMIN_PASSWORD environment variable)"
}

output "network_name" {
  description = "Jenkins network name"
  value       = data.external.check_jenkins_network.result.exists == "true" ? data.docker_network.jenkins_existing[0].name : docker_network.jenkins_network[0].name
}

output "volume_data" {
  description = "Jenkins data volume name"
  value       = docker_volume.jenkins_data.name
}
