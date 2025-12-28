terraform {
  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 3.0"
    }
    kind = {
      source  = "tehcyx/kind"
      version = "~> 0.2"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.24"
    }
    external = {
      source  = "hashicorp/external"
      version = "~> 2.3"
    }
  }
  required_version = ">= 1.0"
}

provider "docker" {
  host = "unix:///var/run/docker.sock"
}

provider "kind" {}

provider "kubernetes" {
  host                   = kind_cluster.jenkins_cluster.endpoint
  cluster_ca_certificate = kind_cluster.jenkins_cluster.cluster_ca_certificate
  client_certificate     = kind_cluster.jenkins_cluster.client_certificate
  client_key             = kind_cluster.jenkins_cluster.client_key
}

# Kind Kubernetes cluster
resource "kind_cluster" "jenkins_cluster" {
  name = "jenkins-cluster"
  
  kind_config {
    kind        = "Cluster"
    api_version = "kind.x-k8s.io/v1alpha4"
    
    networking {
      api_server_address = var.api_server_address
      api_server_port    = var.api_server_port
    }
    
    node {
      role = "control-plane"
      
      extra_port_mappings {
        container_port = var.kind_nodeport
        host_port      = var.kind_nodeport
      }
    }
    
    node {
      role = "worker"
    }
  }
  
  wait_for_ready = true
}

# Kubernetes resources
resource "kubernetes_namespace" "jenkins" {
  metadata {
    name = "jenkins"
  }
  
  depends_on = [kind_cluster.jenkins_cluster]
}

resource "kubernetes_service_account" "jenkins" {
  metadata {
    name      = "jenkins"
    namespace = kubernetes_namespace.jenkins.metadata[0].name
  }
}

resource "kubernetes_cluster_role_binding" "jenkins" {
  metadata {
    name = "jenkins-admin"
  }
  
  role_ref {
    api_group = "rbac.authorization.k8s.io"
    kind      = "ClusterRole"
    name      = "cluster-admin"
  }
  
  subject {
    kind      = "ServiceAccount"
    name      = kubernetes_service_account.jenkins.metadata[0].name
    namespace = kubernetes_namespace.jenkins.metadata[0].name
  }
}

resource "kubernetes_secret" "jenkins_sa_token" {
  metadata {
    name      = "jenkins-token"
    namespace = kubernetes_namespace.jenkins.metadata[0].name
    annotations = {
      "kubernetes.io/service-account.name" = kubernetes_service_account.jenkins.metadata[0].name
    }
  }
  
  type = "kubernetes.io/service-account-token"
}

# Jenkins data volume
resource "docker_volume" "jenkins_data" {
  name = "jenkins_data"
}

# Check if jenkins network already exists
data "external" "check_jenkins_network" {
  program = ["bash", "-c", <<-EOT
    if docker network inspect jenkins >/dev/null 2>&1; then
      echo '{"exists":"true","id":"'$(docker network inspect jenkins -f '{{.Id}}')'"}'
    else
      echo '{"exists":"false","id":""}'
    fi
  EOT
  ]
}

# Jenkins Docker network - only create if it doesn't exist yet
resource "docker_network" "jenkins_network" {
  count = data.external.check_jenkins_network.result.exists == "false" ? 1 : 0
  name  = "jenkins"
}

# Data source for existing network if it already exists
data "docker_network" "jenkins_existing" {
  count = data.external.check_jenkins_network.result.exists == "true" ? 1 : 0
  name  = "jenkins"
}

# Custom Jenkins image with plugins
resource "docker_image" "jenkins_custom" {
  name = "jenkins-configured:latest"
  
  build {
    context    = "${path.module}"
    dockerfile = "Dockerfile.jenkins"
    tag        = ["jenkins-configured:latest"]
    label = {
      author = "terraform"
    }
    build_args = {
      JENKINS_VERSION = var.jenkins_image_tag
    }
  }
}

# Custom Jenkins Agent image
resource "docker_image" "jenkins_agent" {
  name = "jenkins-agent-custom:latest"
  
  build {
    context    = "${path.module}"
    dockerfile = "Dockerfile.jenkins-agent"
    tag        = ["jenkins-agent-custom:latest"]
    label = {
      author = "terraform"
    }
    build_args = {
      TERRAFORM_VERSION = var.terraform_version
    }
  }
}

# Load Jenkins Agent image to Kind cluster
resource "null_resource" "load_agent_image_to_kind" {
  triggers = {
    image_id = docker_image.jenkins_agent.image_id
  }

  provisioner "local-exec" {
    command = "kind load docker-image jenkins-agent-custom:latest --name jenkins-cluster"
  }

  depends_on = [
    kind_cluster.jenkins_cluster,
    docker_image.jenkins_agent
  ]
}

# Jenkins main container
resource "docker_container" "jenkins" {
  name  = "jenkins-server"
  image = docker_image.jenkins_custom.image_id

  networks_advanced {
    name = data.external.check_jenkins_network.result.exists == "true" ? data.docker_network.jenkins_existing[0].name : docker_network.jenkins_network[0].name
  }

  networks_advanced {
    name = "kind"
  }

  env = [
    "CASC_JENKINS_CONFIG=/var/jenkins_home/casc_configs",
    "JAVA_OPTS=-Djenkins.install.runSetupWizard=false",
    "K8S_SERVICE_ACCOUNT_TOKEN=${kubernetes_secret.jenkins_sa_token.data["token"]}",
    "K8S_SERVER_URL=https://${var.api_server_address}:${var.api_server_port}",
    "JENKINS_URL=http://${var.api_server_address}:${var.jenkins_http_port}/"
  ]

  volumes {
    volume_name    = docker_volume.jenkins_data.name
    container_path = "/var/jenkins_home"
  }

  volumes {
    host_path      = abspath("${path.module}/jenkins-config/casc.yaml")
    container_path = "/var/jenkins_home/casc_configs/casc.yaml"
  }

  ports {
    internal = var.jenkins_http_port
    external = var.jenkins_http_port
    ip       = "0.0.0.0"
  }

  ports {
    internal = var.jenkins_agent_port
    external = var.jenkins_agent_port
    ip       = "0.0.0.0"
  }

  restart = "unless-stopped"
}
