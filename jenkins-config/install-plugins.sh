#!/bin/bash
set -e

JENKINS_URL=${JENKINS_URL:-http://localhost:8080}
JENKINS_USER="admin"
JENKINS_PASSWORD="${JENKINS_ADMIN_PASSWORD:-admin123}"

# Wait for Jenkins to start
echo "Waiting for Jenkins to start..."
until curl -s -f -o /dev/null "$JENKINS_URL/login"; do
    sleep 5
done

echo "Jenkins is up, installing plugins..."

# Install plugins based on plugins.txt
while IFS= read -r plugin || [ -n "$plugin" ]; do
    # Skip empty lines and comments
    [[ -z "$plugin" || "$plugin" =~ ^[[:space:]]*# ]] && continue
    
    plugin_name=$(echo "$plugin" | cut -d: -f1)
    echo "Installing plugin: $plugin_name"
    
    java -jar /var/jenkins_home/war/WEB-INF/jenkins-cli.jar -s "$JENKINS_URL" \
        -auth "$JENKINS_USER:$JENKINS_PASSWORD" \
        install-plugin "$plugin_name" || true
done < /var/jenkins_home/plugins.txt

echo "Restarting Jenkins to activate plugins..."
java -jar /var/jenkins_home/war/WEB-INF/jenkins-cli.jar -s "$JENKINS_URL" \
    -auth "$JENKINS_USER:$JENKINS_PASSWORD" \
    safe-restart || true

echo "Plugin installation complete!"
