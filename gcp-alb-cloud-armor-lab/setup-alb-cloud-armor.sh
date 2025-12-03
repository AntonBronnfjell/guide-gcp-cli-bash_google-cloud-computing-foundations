#!/bin/bash

# GCP Application Load Balancer with Cloud Armor Lab
# This script automates the setup of an Application Load Balancer with Cloud Armor
# Based on GSP215 lab instructions

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Variables
PROJECT_ID=$(gcloud config get-value project 2>/dev/null || echo "")
REGION_EAST="us-east1"
REGION_CENTRAL="us-central1"
REGION_SIEGE="europe-west1"
ZONE_SIEGE="europe-west1-c"
NETWORK_TAG="http-server"
STARTUP_SCRIPT_URL="gs://spls/gsp215/gcpnet/httplb/startup.sh"

# Function to print colored output
print_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Check if project is set
if [ -z "$PROJECT_ID" ]; then
    print_error "No GCP project set. Please run: gcloud config set project PROJECT_ID"
    exit 1
fi

print_info "Starting Application Load Balancer with Cloud Armor setup..."
print_info "Project ID: $PROJECT_ID"

# ============================================================================
# TASK 1: Configure HTTP and health check firewall rules
# ============================================================================
echo ""
print_info "=== TASK 1: Configuring Firewall Rules ==="

# Create HTTP firewall rule
print_info "Creating HTTP firewall rule: default-allow-http..."
gcloud compute firewall-rules create default-allow-http \
    --network=default \
    --target-tags=$NETWORK_TAG \
    --allow tcp:80 \
    --source-ranges=0.0.0.0/0 \
    --description="Allow HTTP traffic to http-server tagged instances" \
    2>/dev/null || print_warning "Firewall rule default-allow-http may already exist"

# Create health check firewall rule
print_info "Creating health check firewall rule: default-allow-health-check..."
gcloud compute firewall-rules create default-allow-health-check \
    --network=default \
    --target-tags=$NETWORK_TAG \
    --allow tcp \
    --source-ranges=130.211.0.0/22,35.191.0.0/16 \
    --description="Allow health check traffic from Google Cloud health checkers" \
    2>/dev/null || print_warning "Firewall rule default-allow-health-check may already exist"

# ============================================================================
# TASK 2: Configure instance templates and create instance groups
# ============================================================================
echo ""
print_info "=== TASK 2: Creating Instance Templates and Managed Instance Groups ==="

# Create instance template for us-east1
print_info "Creating instance template: us-east1-template..."
gcloud compute instance-templates create us-east1-template \
    --machine-type=e2-micro \
    --network=default \
    --subnet=default \
    --subnet-region=$REGION_EAST \
    --tags=$NETWORK_TAG \
    --image-family=debian-12 \
    --image-project=debian-cloud \
    --metadata=startup-script-url=$STARTUP_SCRIPT_URL \
    2>/dev/null || print_warning "Instance template us-east1-template may already exist"

# Create instance template for us-central1
print_info "Creating instance template: us-central1-template..."
gcloud compute instance-templates create us-central1-template \
    --machine-type=e2-micro \
    --network=default \
    --subnet=default \
    --subnet-region=$REGION_CENTRAL \
    --tags=$NETWORK_TAG \
    --image-family=debian-12 \
    --image-project=debian-cloud \
    --metadata=startup-script-url=$STARTUP_SCRIPT_URL \
    2>/dev/null || print_warning "Instance template us-central1-template may already exist"

# Create managed instance group for us-east1
print_info "Creating managed instance group: us-east1-mig..."
gcloud compute instance-groups managed create us-east1-mig \
    --template=us-east1-template \
    --base-instance-name=us-east1-mig \
    --size=1 \
    --region=$REGION_EAST \
    2>/dev/null || print_warning "Instance group us-east1-mig may already exist"

# Configure autoscaling for us-east1-mig
print_info "Configuring autoscaling for us-east1-mig..."
gcloud compute instance-groups managed set-autoscaling us-east1-mig \
    --region=$REGION_EAST \
    --max-num-replicas=2 \
    --min-num-replicas=1 \
    --target-cpu-utilization=0.8 \
    --cool-down-period=45 \
    2>/dev/null || print_warning "Autoscaling for us-east1-mig may already be configured"

# Create managed instance group for us-central1
print_info "Creating managed instance group: us-central1-mig..."
gcloud compute instance-groups managed create us-central1-mig \
    --template=us-central1-template \
    --base-instance-name=us-central1-mig \
    --size=1 \
    --region=$REGION_CENTRAL \
    2>/dev/null || print_warning "Instance group us-central1-mig may already exist"

# Configure autoscaling for us-central1-mig
print_info "Configuring autoscaling for us-central1-mig..."
gcloud compute instance-groups managed set-autoscaling us-central1-mig \
    --region=$REGION_CENTRAL \
    --max-num-replicas=2 \
    --min-num-replicas=1 \
    --target-cpu-utilization=0.8 \
    --cool-down-period=45 \
    2>/dev/null || print_warning "Autoscaling for us-central1-mig may already be configured"

print_info "Waiting for instances to be created and ready..."
sleep 60

# ============================================================================
# TASK 3: Configure the Application Load Balancer
# ============================================================================
echo ""
print_info "=== TASK 3: Configuring Application Load Balancer ==="

# Create health check
print_info "Creating health check: http-health-check..."
gcloud compute health-checks create tcp http-health-check \
    --port=80 \
    2>/dev/null || print_warning "Health check http-health-check may already exist"

# Create backend service
print_info "Creating backend service: http-backend..."
gcloud compute backend-services create http-backend \
    --protocol=HTTP \
    --health-checks=http-health-check \
    --global \
    --enable-logging \
    --logging-sample-rate=1.0 \
    2>/dev/null || print_warning "Backend service http-backend may already exist"

# Add us-east1-mig backend with Rate balancing mode
print_info "Adding us-east1-mig backend (Rate: 50 RPS)..."
gcloud compute backend-services add-backend http-backend \
    --instance-group=us-east1-mig \
    --instance-group-region=$REGION_EAST \
    --balancing-mode=RATE \
    --max-rate-per-instance=50 \
    --capacity-scaler=1.0 \
    --global \
    2>/dev/null || print_warning "Backend us-east1-mig may already be added"

# Add us-central1-mig backend with Utilization balancing mode
print_info "Adding us-central1-mig backend (Utilization: 80%)..."
gcloud compute backend-services add-backend http-backend \
    --instance-group=us-central1-mig \
    --instance-group-region=$REGION_CENTRAL \
    --balancing-mode=UTILIZATION \
    --max-utilization=0.8 \
    --capacity-scaler=1.0 \
    --global \
    2>/dev/null || print_warning "Backend us-central1-mig may already be added"

# Create URL map
print_info "Creating URL map: http-lb-map..."
gcloud compute url-maps create http-lb-map \
    --default-service=http-backend \
    2>/dev/null || print_warning "URL map http-lb-map may already exist"

# Create target HTTP proxy
print_info "Creating target HTTP proxy: http-lb-proxy..."
gcloud compute target-http-proxies create http-lb-proxy \
    --url-map=http-lb-map \
    2>/dev/null || print_warning "Target HTTP proxy http-lb-proxy may already exist"

# Create IPv4 forwarding rule (ephemeral IP)
print_info "Creating IPv4 forwarding rule: http-lb-forwarding-rule..."
gcloud compute forwarding-rules create http-lb-forwarding-rule \
    --global \
    --target-http-proxy=http-lb-proxy \
    --ports=80 \
    --address="" \
    2>/dev/null || print_warning "Forwarding rule http-lb-forwarding-rule may already exist"

# Create IPv6 forwarding rule
print_info "Creating IPv6 forwarding rule: http-lb-forwarding-rule-ipv6..."
gcloud compute forwarding-rules create http-lb-forwarding-rule-ipv6 \
    --global \
    --target-http-proxy=http-lb-proxy \
    --ports=80 \
    --ip-version=IPV6 \
    2>/dev/null || print_warning "Forwarding rule http-lb-forwarding-rule-ipv6 may already exist"

# Get load balancer IPs
print_info "Retrieving load balancer IP addresses..."
sleep 10

LB_IPV4=$(gcloud compute forwarding-rules describe http-lb-forwarding-rule --global --format="get(IPAddress)" 2>/dev/null || echo "")
LB_IPV6=$(gcloud compute forwarding-rules describe http-lb-forwarding-rule-ipv6 --global --format="get(IPAddress)" 2>/dev/null || echo "")

if [ -n "$LB_IPV4" ]; then
    print_info "Load Balancer IPv4: $LB_IPV4"
else
    print_warning "IPv4 address not yet available. It may take a few minutes to provision."
fi

if [ -n "$LB_IPV6" ]; then
    print_info "Load Balancer IPv6: $LB_IPV6"
else
    print_warning "IPv6 address not yet available. It may take a few minutes to provision."
fi

# ============================================================================
# TASK 4: Create siege VM for stress testing
# ============================================================================
echo ""
print_info "=== TASK 4: Creating Siege VM for Stress Testing ==="

# Create siege VM
print_info "Creating siege VM: siege-vm..."
gcloud compute instances create siege-vm \
    --zone=$ZONE_SIEGE \
    --machine-type=e2-micro \
    --image-family=debian-12 \
    --image-project=debian-cloud \
    --metadata=startup-script='#!/bin/bash
apt-get update
apt-get install -y siege' \
    2>/dev/null || print_warning "Instance siege-vm may already exist"

print_info "Waiting for siege-vm to be ready..."
sleep 30

# Get siege VM external IP
SIEGE_IP=$(gcloud compute instances describe siege-vm --zone=$ZONE_SIEGE --format="get(networkInterfaces[0].accessConfigs[0].natIP)" 2>/dev/null || echo "")

if [ -n "$SIEGE_IP" ]; then
    print_info "Siege VM External IP: $SIEGE_IP"
else
    print_warning "Siege VM IP not yet available."
fi

# ============================================================================
# TASK 5: Create Cloud Armor Security Policy
# ============================================================================
echo ""
print_info "=== TASK 5: Creating Cloud Armor Security Policy ==="

if [ -z "$SIEGE_IP" ]; then
    print_warning "Cannot create Cloud Armor policy without siege-vm IP. Please run this script again after siege-vm is created."
    print_info "Or manually create the policy with:"
    echo "  gcloud compute security-policies create denylist-siege --default-action=allow"
    echo "  gcloud compute security-policies rules create 1000 \\"
    echo "    --security-policy=denylist-siege \\"
    echo "    --expression=\"origin.ip == '$SIEGE_IP'\" \\"
    echo "    --action=deny-403"
    echo "  gcloud compute backend-services update http-backend \\"
    echo "    --security-policy=denylist-siege \\"
    echo "    --global"
else
    # Create security policy
    print_info "Creating security policy: denylist-siege..."
    gcloud compute security-policies create denylist-siege \
        --default-action=allow \
        2>/dev/null || print_warning "Security policy denylist-siege may already exist"

    # Add deny rule for siege IP
    print_info "Adding deny rule for siege-vm IP: $SIEGE_IP..."
    gcloud compute security-policies rules create 1000 \
        --security-policy=denylist-siege \
        --expression="origin.ip == '$SIEGE_IP'" \
        --action=deny-403 \
        2>/dev/null || print_warning "Security policy rule 1000 may already exist"

    # Attach security policy to backend service
    print_info "Attaching security policy to http-backend..."
    gcloud compute backend-services update http-backend \
        --security-policy=denylist-siege \
        --global \
        2>/dev/null || print_warning "Security policy may already be attached"
fi

# ============================================================================
# Summary and Instructions
# ============================================================================
echo ""
print_info "=== SETUP COMPLETE ==="
echo ""
print_info "Load Balancer Information:"
if [ -n "$LB_IPV4" ]; then
    echo "  IPv4 Address: $LB_IPV4"
    echo "  Test with: curl http://$LB_IPV4"
fi
if [ -n "$LB_IPV6" ]; then
    echo "  IPv6 Address: $LB_IPV6"
    echo "  Test with: curl http://[$LB_IPV6]"
fi
echo ""

if [ -n "$SIEGE_IP" ]; then
    print_info "Siege VM Information:"
    echo "  External IP: $SIEGE_IP"
    echo "  Zone: $ZONE_SIEGE"
    echo ""
    print_info "To run stress test from siege-vm:"
    echo "  gcloud compute ssh siege-vm --zone=$ZONE_SIEGE"
    if [ -n "$LB_IPV4" ]; then
        echo "  export LB_IP=$LB_IPV4"
        echo "  siege -c 150 -t120s http://\$LB_IP"
    fi
    echo ""
    print_info "To verify Cloud Armor is blocking siege-vm:"
    echo "  gcloud compute ssh siege-vm --zone=$ZONE_SIEGE"
    if [ -n "$LB_IPV4" ]; then
        echo "  curl http://$LB_IPV4"
        echo "  # Should return: 403 Forbidden"
    fi
    echo ""
fi

print_warning "Note: Load Balancer may take 3-5 minutes to become fully operational"
print_warning "Note: Cloud Armor policies may take 1-2 minutes to propagate"
echo ""

print_info "To view Cloud Armor logs:"
echo "  gcloud compute security-policies describe denylist-siege"
echo "  # Or view in Cloud Console: Network Security > Cloud Armor Policies > denylist-siege > Logs"
echo ""

print_info "To view load balancer monitoring:"
echo "  # In Cloud Console: Network Services > Load balancing > http-lb-map > Monitoring"
echo ""

