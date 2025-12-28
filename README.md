# Jenkins Server Terraform Configuration - Complete Setup

This Terraform configuration creates a fully configured Jenkins server with:
- Pre-installed plugins
- Jenkins Configuration as Code (JCasC)
- Kubernetes Cloud plugin integration
- Kind cluster for dynamic agents
- Custom Jenkins agent image with configurable tools
- Automated setup (skip setup wizard)

## Prerequisites

- **Docker Desktop** installed and running
- **Terraform** installed (v1.0 or newer)
- **Kind** (Kubernetes in Docker) installed
  - Installation: `brew install kind` (macOS) or see [Kind installation guide](https://kind.sigs.k8s.io/docs/user/quick-start/#installation)
- **kubectl** installed (for interacting with the Kind cluster)
  - Installation: `brew install kubectl` (macOS) or see [kubectl installation guide](https://kubernetes.io/docs/tasks/tools/)
- `tfswitch` (optional, for Terraform version management)
  - Installation: `brew install warrensbox/tap/tfswitch` (macOS)

## Project Structure

```
/
├── main.tf                          # Main Terraform configuration
├── variables.tf                     # Input variables (ports, versions, IPs)
├── outputs.tf                       # Output variables (URLs, IDs, names)
├── jenkins_up.sh                    # Deploy infrastructure script
├── jenkins_down.sh                  # Destroy infrastructure script
├── Dockerfile.jenkins               # Custom Jenkins server image
├── Dockerfile.jenkins-agent         # Custom agent image (Terraform, kubectl, Docker)
├── jenkins-config/
│   ├── plugins.txt                  # List of plugins to install
│   ├── casc.yaml                    # Jenkins Configuration as Code
│   └── install-plugins.sh           # Manual plugin installer (optional)
└── .gitignore                       # Git ignore rules
```

**Note**: Auto-generated files (`.terraform/`, `*.tfstate*`, `jenkins-cluster-config`) are excluded via `.gitignore`.

## Installation

### Quick Start (Recommended)

Use the provided convenience scripts:

```bash
# Make scripts executable (first time only)
chmod +x jenkins_up.sh jenkins_down.sh

# Deploy infrastructure
./jenkins_up.sh

# Tear down infrastructure
./jenkins_down.sh
```

The `jenkins_up.sh` script will:
- Run `terraform apply -auto-approve`
- Display Jenkins URL, credentials, and cluster information

The `jenkins_down.sh` script will:
- Safely delete Kind cluster to avoid provider crashes
- Remove Kubernetes resources from Terraform state
- Run `terraform destroy -auto-approve`

### Manual Installation

### 1. Initialize Terraform

```bash
terraform init
```

### 2. Create Infrastructure

```bash
terraform apply
```

Or with custom variables:
```bash
terraform apply \
  -var="jenkins_image_tag=2.543" \
  -var="terraform_version=1.14.3" \
  -var="api_server_address=192.168.0.176" \
  -var="api_server_port=58350"
```

This will:
1. Build custom Jenkins Docker image with plugins
2. Build custom Jenkins agent image with tools (git, kubectl, docker, terraform)
3. Create Kind Kubernetes cluster
4. Set up Kubernetes namespace, ServiceAccount, and RBAC
5. Start Jenkins container with JCasC configuration
6. Load agent image into Kind cluster
7. Configure Kubernetes Cloud plugin

### 3. Access Jenkins

- **URL**: http://192.168.0.176:8080
- **Username**: admin
- **Password**: admin123 (default)

## Features

### Pre-installed Plugins

The `jenkins-config/plugins.txt` includes:
- **Configuration as Code**: Automated configuration
- **Kubernetes Plugin**: Dynamic agents in Kubernetes
- **Pipeline**: Workflow and pipeline support
- **Git/GitHub**: Version control integration
- **Docker Workflow**: Docker support in pipelines
- And many other essential plugins

### Kubernetes Configuration

The `jenkins-config/casc.yaml` contains:
- Kubernetes Cloud settings
- Jenkins agent pod template
- Default resource limits (CPU: 500m-1000m, Memory: 512Mi-1Gi)
- Network configuration
- ServiceAccount credentials

### Custom Jenkins Agent

The agent image (`jenkins-agent-custom:latest`) includes:
- Git, curl, wget, zip/unzip
- Docker CLI
- kubectl
- Terraform (configurable version via `terraform_version` variable)
- Python 3 with pip

## Configuration Variables

All configurable in `variables.tf`:

| Variable | Description | Default |
|----------|-------------|---------|
| `jenkins_image_tag` | Jenkins server version | `2.543` |
| `jenkins_http_port` | Jenkins HTTP port | `8080` |
| `jenkins_agent_port` | Jenkins agent port | `50000` |
| `terraform_version` | Terraform version in agent | `1.14.3` |
| `api_server_address` | Kind API server address | `192.168.0.176` |
| `api_server_port` | Kind API server port | `58350` |
| `kind_nodeport` | Kind NodePort for services | `30000` |
| `docker_host` | Docker socket path | `unix:///var/run/docker.sock` |

### Customization

#### Change Admin Password

In `casc.yaml`:
```yaml
jenkins:
  securityRealm:
    local:
      users:
       - id: "admin"
         password: "your_password"
```

#### Add/Remove Plugins

Edit `jenkins-config/plugins.txt`:
```
plugin-name:latest
another-plugin:2.1.0
```

Then rebuild:
```bash
docker rmi jenkins-configured:latest
terraform apply
```

#### Modify Kubernetes Settings

Edit the clouds section in `jenkins-config/casc.yaml`.

#### Apply casc.yaml Changes Only

If you only modified `jenkins-config/casc.yaml` (without plugin or Dockerfile changes):

```bash
docker restart jenkins-server
```

The casc.yaml file is bind-mounted, so changes are immediately visible after restart. No rebuild needed.

For immediate reload without restart (if Configuration as Code plugin supports it):
```bash
# Reload configuration via Jenkins CLI or UI
# Navigate to: Manage Jenkins → Configuration as Code → Reload existing configuration
```

#### Customize Agent Tools

Edit `Dockerfile.jenkins-agent` to add more tools:
```dockerfile
RUN apt-get update && apt-get install -y your-tool
```

Then apply:
```bash
terraform apply -auto-approve
docker restart jenkins-server
```

## Important Files

### casc.yaml
Jenkins Configuration as Code file that defines:
- Security realm and admin user credentials
- Kubernetes cloud configuration with dynamic agent provisioning
- Pod templates for jenkins-agent with resource limits
- Demo job: `terraform-version-check` (automatically created)
- System settings (URL, admin email)

**Location**: `jenkins-config/casc.yaml` (bind-mounted to container)

**Dynamic Configuration**: Uses environment variables for flexibility:
- `${K8S_SERVER_URL}` - Kubernetes API endpoint
- `${JENKINS_URL}` - Jenkins server URL
- `${K8S_SERVICE_ACCOUNT_TOKEN}` - ServiceAccount token
- `${JENKINS_ADMIN_PASSWORD}` - Admin password (default: admin123)

### Dockerfile.jenkins-agent
Builds custom Jenkins agent image with pre-installed tools:
- **Base**: `jenkins/inbound-agent:latest`
- **Tools**: git, curl, wget, zip, unzip, apt-transport-https, ca-certificates
- **Docker CLI**: Full Docker client for container operations
- **kubectl**: Kubernetes CLI for cluster management
- **Terraform**: Configurable version via `TERRAFORM_VERSION` build arg (installed with tfswitch)
- **Python 3**: With pip package manager

**Build Arguments**:
- `TERRAFORM_VERSION`: Specifies which Terraform version to install (default: 1.14.3)

### plugins.txt
List of Jenkins plugins installed during image build:
- Core plugins: workflow-aggregator, git, credentials-binding
- Kubernetes plugin for dynamic agent provisioning
- Configuration as Code plugin
- Job DSL plugin for programmatic job creation
- Docker workflow for Docker pipeline support
- And more (see file for complete list)

## Kubernetes Integration

### Agent Pod Template

Default agent template configuration:
- **Name**: `jenkins-agent`
- **Label**: `jenkins-agent`
- **Image**: `jenkins-agent-custom:latest`
- **Namespace**: `jenkins`
- **Pull Policy**: `Never` (uses locally loaded image)

### Example Pipeline

```groovy
pipeline {
    agent {
        label 'jenkins-agent'
    }
    stages {
        stage('Build') {
            steps {
                sh 'echo "Building in Kubernetes pod"'
                sh 'terraform version'
                sh 'kubectl version --client'
                sh 'docker --version'
            }
        }
    }
}
```

### Inline Pod Template

```groovy
pipeline {
    agent {
        kubernetes {
            yaml '''
apiVersion: v1
kind: Pod
spec:
  containers:
  - name: jnlp
    image: jenkins-agent-custom:latest
    imagePullPolicy: Never
'''
        }
    }
    stages {
        stage('Test') {
            steps {
                sh 'echo "Running in custom pod"'
            }
        }
    }
}
```

## Troubleshooting

### Plugin Installation Error

Check Jenkins logs:
```bash
docker logs jenkins-server
```

### JCasC Configuration Verification

```bash
docker exec jenkins-server ls -la /var/jenkins_home/casc_configs/
docker exec jenkins-server cat /var/jenkins_home/casc_configs/casc.yaml
```

### Rebuild Images

```bash
docker rmi jenkins-configured:latest jenkins-agent-custom:latest
terraform apply -auto-approve
```

### Kind Cluster Not Running

Start the cluster:
```bash
docker start jenkins-cluster-control-plane jenkins-cluster-worker
```

Auto-restart on Docker restart:
```bash
docker update --restart=unless-stopped jenkins-cluster-control-plane jenkins-cluster-worker
```

### Check Agent Image in Kind

```bash
docker exec jenkins-cluster-control-plane crictl images | grep jenkins-agent
```

### Reload Agent Image

```bash
kind load docker-image jenkins-agent-custom:latest --name jenkins-cluster
```

## Infrastructure Cleanup

### Quick Cleanup (Recommended)

Use the provided script that handles Kind provider crashes:

```bash
./jenkins_down.sh
```

This script will:
1. Delete Kind cluster manually
2. Remove Kubernetes resources from Terraform state
3. Destroy remaining resources with `terraform destroy -auto-approve`
4. Show instructions for removing persistent volumes and networks

### Manual Cleanup

#### Standard Cleanup

```bash
terraform destroy
```

#### If `terraform destroy` Crashes

The Kind provider may crash during cluster deletion with a "nil pointer dereference" error. Use this workaround:

**Option 1 - Manual Kind Deletion First:**
```bash
kind delete cluster --name jenkins-cluster
terraform state rm kind_cluster.jenkins_cluster kubernetes_namespace.jenkins kubernetes_service_account.jenkins kubernetes_cluster_role_binding.jenkins kubernetes_secret.jenkins_sa_token null_resource.load_agent_image_to_kind
terraform destroy -auto-approve
```

**Option 2 - Force Cleanup:**
```bash
# Delete Kind cluster manually
kind delete cluster --name jenkins-cluster

# Remove stuck resources from state
terraform state list | grep -E "(kind_cluster|kubernetes_)" | xargs -I {} terraform state rm {}

# Destroy remaining resources
terraform destroy -auto-approve
```

**Note**: Data in `jenkins_data` volume persists. For complete cleanup:
```bash
docker volume rm jenkins_data
docker network rm jenkins
```

## Network Architecture

The infrastructure uses two Docker networks for connectivity:

**1. jenkins network** - General Docker connectivity
   - Connects Jenkins server container
   - Shared with other potential services
   - Created/reused automatically by Terraform

**2. kind network** - Kubernetes cluster connectivity
   - Automatically created by Kind
   - Connects Jenkins to the Kind cluster
   - Enables API server communication

**Important**: The Jenkins container is connected to **BOTH networks** to enable:
- Access to Kind cluster API (via kind network)
- Kubernetes pod scheduling and management
- Service discovery and networking

```
┌─────────────────────────────────────────────────────┐
│  Docker Host (192.168.0.176)                        │
│                                                      │
│  ┌────────────────────┐    ┌──────────────────────┐ │
│  │ Jenkins Server     │◄──►│ Kind Cluster         │ │
│  │ Port 8080 (HTTP)   │    │ API: :58350          │ │
│  │ Port 50000 (Agent) │    │ NodePort: :30000     │ │
│  │ jenkins-server     │    │ ├─ control-plane     │ │
│  │                    │    │ └─ worker            │ │
│  └────────────────────┘    └──────────────────────┘ │
│      │         │                     │               │
│      │         └─────────────────────┘               │
│      │            (kind network)                     │
│      │                                               │
│      └──────────┬──────────                          │
│                 │                                    │
│         ┌───────▼────────┐                           │
│         │ Docker Network │                           │
│         │ "jenkins"      │                           │
│         │ "kind"         │                           │
│         └────────────────┘                           │
└─────────────────────────────────────────────────────┘
```

### NodePort Usage
- **Port 30000**: Exposed via Kind control-plane for Kubernetes services
- Configurable via `kind_nodeport` variable
- Used for exposing services running in the Kind cluster

## Tips

- **Terraform Version Management**: Use `tfswitch` for easy Terraform version switching
- **Agent Image Caching**: Jenkins agent images are loaded into Kind cluster and cached for faster pod startup
- **Security**: CSRF protection is enabled by default, admin password changeable via environment variable
- **Permissions**: ServiceAccount has cluster-admin permissions for full Kubernetes access
- **Data Persistence**: Jenkins data persists in Docker volume (`jenkins_data`) - survives container restarts
- **Configuration Updates**: 
  - For `casc.yaml` changes only: `docker restart jenkins-server` (no rebuild needed)
  - For plugin changes: Rebuild Jenkins image with `terraform apply`
  - For agent tool changes: Rebuild agent image with `terraform apply`
- **Cleanup**: Always use `./jenkins_down.sh` to avoid Kind provider crashes during destroy
- **Kubernetes Access**: Use the auto-generated kubeconfig to interact with the cluster:
  ```bash
  export KUBECONFIG=$(pwd)/jenkins-cluster-config
  kubectl get nodes
  kubectl get pods -n jenkins
  ```

## Demo Job

The configuration automatically creates a demo job called **terraform-version-check** that:
- Runs on the `jenkins-agent` label (Kubernetes pod)
- Verifies the installed Terraform version
- Checks kubectl and Docker CLI availability
- Confirms successful execution in Kubernetes

Access it at: Jenkins Dashboard → terraform-version-check → Build Now

## License

This configuration is provided as-is for educational and development purposes.
