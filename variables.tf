variable "jenkins_http_port" {
  description = "Jenkins HTTP port"
  type        = number
  default     = 8080
}

variable "jenkins_agent_port" {
  description = "Jenkins agent kommunikációs port"
  type        = number
  default     = 50000
}

variable "jenkins_image_tag" {
  description = "Jenkins image tag"
  type        = string
  default     = "2.543"
}

variable "docker_host" {
  description = "Docker host path"
  type        = string
  default     = "unix:///var/run/docker.sock"
}

variable "api_server_address" {
  description = "Kind cluster API server address"
  type        = string
  default     = "192.168.0.176"
}

variable "api_server_port" {
  description = "Kind cluster API server port"
  type        = number
  default     = 58350
}

variable "terraform_version" {
  description = "Terraform version to install in Jenkins agent"
  type        = string
  default     = "1.14.3"
}

variable "kind_nodeport" {
  description = "Kind cluster NodePort for service access"
  type        = number
  default     = 30000
}
