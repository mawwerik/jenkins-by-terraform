#!/bin/bash
set -e

echo "Starting Terraform apply..."
terraform apply -auto-approve

echo ""
echo "=== Deployment Complete ==="
echo "Jenkins URL: $(terraform output -raw jenkins_url)"
echo "Username: admin"
echo "Password: admin123"
echo ""
echo "Kind cluster: $(terraform output -raw kind_cluster_name)"
echo "Kubeconfig: $(terraform output -raw kind_kubeconfig)"
echo ""
echo "To check Jenkins logs: docker logs jenkins-server"
echo "To access Jenkins: open $(terraform output -raw jenkins_url)"
