#!/bin/bash

# GCP Load Balancing Challenge Lab - gcloud Commands
# This script contains all the gcloud commands needed to complete the lab

set -e

# Variables
PROJECT_ID=$(gcloud config get-value project)
REGION="us-west3"
ZONE="us-west3-c"
NETWORK_TAG="network-lb-tag"
HEALTH_CHECK_TAG="allow-health-check"

echo "Starting GCP Load Balancing Lab Setup..."
echo "Project ID: $PROJECT_ID"
echo "Region: $REGION"
echo "Zone: $ZONE"

# ============================================================================
# TASK 1: Create multiple web server instances
# ============================================================================
echo ""
echo "=== TASK 1: Creating web server instances ==="

# Create startup script for web1
cat > /tmp/apache-startup-web1.sh << 'EOF'
#!/bin/bash
apt-get update
apt-get install apache2 -y
service apache2 restart
echo "<h3>Web Server: web1</h3>" | tee /var/www/html/index.html
EOF

# Create startup script for web2
cat > /tmp/apache-startup-web2.sh << 'EOF'
#!/bin/bash
apt-get update
apt-get install apache2 -y
service apache2 restart
echo "<h3>Web Server: web2</h3>" | tee /var/www/html/index.html
EOF

# Create startup script for web3
cat > /tmp/apache-startup-web3.sh << 'EOF'
#!/bin/bash
apt-get update
apt-get install apache2 -y
service apache2 restart
echo "<h3>Web Server: web3</h3>" | tee /var/www/html/index.html
EOF

# Create web1 instance
echo "Creating web1 instance..."
gcloud compute instances create web1 \
    --zone=$ZONE \
    --machine-type=e2-small \
    --tags=$NETWORK_TAG \
    --image-family=debian-12 \
    --image-project=debian-cloud \
    --metadata-from-file startup-script=/tmp/apache-startup-web1.sh

# Create web2 instance
echo "Creating web2 instance..."
gcloud compute instances create web2 \
    --zone=$ZONE \
    --machine-type=e2-small \
    --tags=$NETWORK_TAG \
    --image-family=debian-12 \
    --image-project=debian-cloud \
    --metadata-from-file startup-script=/tmp/apache-startup-web2.sh

# Create web3 instance
echo "Creating web3 instance..."
gcloud compute instances create web3 \
    --zone=$ZONE \
    --machine-type=e2-small \
    --tags=$NETWORK_TAG \
    --image-family=debian-12 \
    --image-project=debian-cloud \
    --metadata-from-file startup-script=/tmp/apache-startup-web3.sh

# Create firewall rule for network load balancer
echo "Creating firewall rule: www-firewall-network-lb..."
gcloud compute firewall-rules create www-firewall-network-lb \
    --target-tags=$NETWORK_TAG \
    --allow tcp:80 \
    --source-ranges 0.0.0.0/0 \
    --description "Allow HTTP traffic to network load balancer instances"

echo "Waiting for instances to be ready..."
sleep 30

# Verify instances (optional - get IPs for testing)
echo ""
echo "Instance IPs:"
gcloud compute instances list --filter="name:web*" --format="table(name,zone,status,EXTERNAL_IP,INTERNAL_IP)"

echo ""
echo "You can test with: curl http://[EXTERNAL_IP]"
echo ""

# ============================================================================
# TASK 2: Configure the load balancing service (Network Load Balancer)
# ============================================================================
echo ""
echo "=== TASK 2: Configuring Network Load Balancer ==="

# Reserve static external IP
echo "Reserving static external IP: network-lb-ip-1..."
gcloud compute addresses create network-lb-ip-1 \
    --region=$REGION

# Get the reserved IP
LB_IP=$(gcloud compute addresses describe network-lb-ip-1 --region=$REGION --format="get(address)")
echo "Reserved IP: $LB_IP"

# Create HTTP health check for network load balancer
echo "Creating HTTP health check: network-lb-health-check..."
gcloud compute http-health-checks create network-lb-health-check \
    --port=80

# Create target pool
echo "Creating target pool: www-pool..."
gcloud compute target-pools create www-pool \
    --region=$REGION \
    --http-health-check=network-lb-health-check

# Add instances to target pool
echo "Adding instances to target pool..."
gcloud compute target-pools add-instances www-pool \
    --instances=web1,web2,web3 \
    --instances-zone=$ZONE \
    --region=$REGION

# Create forwarding rule
echo "Creating forwarding rule..."
gcloud compute forwarding-rules create www-rule \
    --region=$REGION \
    --ports=80 \
    --address=network-lb-ip-1 \
    --target-pool=www-pool

echo ""
echo "Network Load Balancer configured!"
echo "You can test with: curl http://$LB_IP"
echo ""

# ============================================================================
# TASK 3: Create HTTP Load Balancer
# ============================================================================
echo ""
echo "=== TASK 3: Creating HTTP Load Balancer ==="

# Create firewall rule for health checks
echo "Creating firewall rule for health checks: fw-allow-health-check..."
gcloud compute firewall-rules create fw-allow-health-check \
    --allow tcp:80 \
    --source-ranges 130.211.0.0/22,35.191.0.0/16 \
    --target-tags=$HEALTH_CHECK_TAG \
    --description "Allow health check traffic"

# Create startup script for managed instance group (uses hostname)
cat > /tmp/apache-startup-mig.sh << 'EOF'
#!/bin/bash
apt-get update
apt-get install apache2 -y
service apache2 restart
HOSTNAME=$(hostname)
echo "<h3>Page served from: $HOSTNAME</h3>" | tee /var/www/html/index.html
EOF

# Create instance template
echo "Creating instance template: lb-backend-template..."
gcloud compute instance-templates create lb-backend-template \
    --region=$REGION \
    --network=default \
    --subnet=default \
    --tags=$HEALTH_CHECK_TAG \
    --image-family=debian-12 \
    --image-project=debian-cloud \
    --machine-type=e2-medium \
    --metadata-from-file startup-script=/tmp/apache-startup-mig.sh

# Create managed instance group
echo "Creating managed instance group: lb-backend-group..."
gcloud compute instance-groups managed create lb-backend-group \
    --template=lb-backend-template \
    --size=2 \
    --zone=$ZONE

# Create health check
echo "Creating health check: http-basic-check..."
gcloud compute health-checks create http http-basic-check \
    --port=80

# Create backend service
echo "Creating backend service..."
gcloud compute backend-services create web-backend-service \
    --protocol=HTTP \
    --health-checks=http-basic-check \
    --global

# Add instance group to backend service
echo "Adding instance group to backend service..."
gcloud compute backend-services add-backend web-backend-service \
    --instance-group=lb-backend-group \
    --instance-group-zone=$ZONE \
    --global

# Reserve static external IP for HTTP load balancer
echo "Reserving static external IP: lb-ipv4-1..."
gcloud compute addresses create lb-ipv4-1 \
    --ip-version=IPV4 \
    --global

# Get the reserved IP
HTTP_LB_IP=$(gcloud compute addresses describe lb-ipv4-1 --global --format="get(address)")
echo "HTTP Load Balancer IP: $HTTP_LB_IP"

# Create URL map
echo "Creating URL map: web-map-http..."
gcloud compute url-maps create web-map-http \
    --default-service=web-backend-service

# Create target HTTP proxy
echo "Creating target HTTP proxy: http-lb-proxy..."
gcloud compute target-http-proxies create http-lb-proxy \
    --url-map=web-map-http

# Create forwarding rule for HTTP load balancer
echo "Creating forwarding rule for HTTP load balancer..."
gcloud compute forwarding-rules create http-content-rule \
    --address=lb-ipv4-1 \
    --global \
    --target-http-proxy=http-lb-proxy \
    --ports=80

echo ""
echo "HTTP Load Balancer created!"
echo "Waiting for instances to be healthy (this may take 3-5 minutes)..."
echo "You can test with: curl http://$HTTP_LB_IP"
echo ""

# ============================================================================
# Summary
# ============================================================================
echo ""
echo "=== SETUP COMPLETE ==="
echo ""
echo "Network Load Balancer IP: $LB_IP"
echo "HTTP Load Balancer IP: $HTTP_LB_IP"
echo ""
echo "To verify:"
echo "  Network LB: curl http://$LB_IP"
echo "  HTTP LB: curl http://$HTTP_LB_IP"
echo ""
echo "Note: HTTP Load Balancer may take 3-5 minutes to become fully operational"
echo ""

