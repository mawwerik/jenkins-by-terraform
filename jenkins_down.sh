#!/bin/bash
set -e

echo "Starting infrastructure cleanup..."
echo ""

# Check if Kind cluster exists
if kind get clusters 2>/dev/null | grep -q "jenkins-cluster"; then
    echo "Deleting Kind cluster manually to avoid provider crash..."
    kind delete cluster --name jenkins-cluster
    
    echo "Removing Kubernetes and Kind resources from Terraform state..."
    terraform state rm kind_cluster.jenkins_cluster \
        kubernetes_namespace.jenkins \
        kubernetes_service_account.jenkins \
        kubernetes_cluster_role_binding.jenkins \
        kubernetes_secret.jenkins_sa_token \
        null_resource.load_agent_image_to_kind 2>/dev/null || true
    
    echo ""
else
    echo "Kind cluster not found, skipping manual deletion."
    echo ""
fi

echo "Destroying remaining Terraform resources..."
terraform destroy -auto-approve

echo ""
echo "=== Cleanup Complete ==="
echo ""
echo "Note: Jenkins data volume still exists. To remove it:"
echo "  docker volume rm jenkins_data"
echo ""
echo "Note: Jenkins network may still exist. To remove it:"
echo "  docker network rm jenkins"
