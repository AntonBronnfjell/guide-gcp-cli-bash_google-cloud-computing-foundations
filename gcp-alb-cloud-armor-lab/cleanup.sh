#!/bin/bash

# Cleanup script for GCP Application Load Balancer with Cloud Armor Lab
# This script removes all resources created by setup-alb-cloud-armor.sh

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Variables
REGION_EAST="us-east1"
REGION_CENTRAL="us-central1"
ZONE_SIEGE="europe-west1-c"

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

print_info "Starting cleanup of Application Load Balancer resources..."

# ============================================================================
# Delete Cloud Armor Security Policy
# ============================================================================
echo ""
print_info "=== Removing Cloud Armor Security Policy ==="

# Detach security policy from backend service
print_info "Detaching security policy from http-backend..."
gcloud compute backend-services update http-backend \
    --security-policy="" \
    --global \
    2>/dev/null || print_warning "Security policy may not be attached or backend service doesn't exist"

# Delete security policy rules
print_info "Deleting security policy rules..."
gcloud compute security-policies rules delete 1000 \
    --security-policy=denylist-siege \
    2>/dev/null || print_warning "Security policy rule may not exist"

# Delete security policy
print_info "Deleting security policy: denylist-siege..."
gcloud compute security-policies delete denylist-siege \
    --quiet \
    2>/dev/null || print_warning "Security policy may not exist"

# ============================================================================
# Delete Application Load Balancer
# ============================================================================
echo ""
print_info "=== Removing Application Load Balancer ==="

# Delete forwarding rules
print_info "Deleting IPv6 forwarding rule..."
gcloud compute forwarding-rules delete http-lb-forwarding-rule-ipv6 \
    --global \
    --quiet \
    2>/dev/null || print_warning "IPv6 forwarding rule may not exist"

print_info "Deleting IPv4 forwarding rule..."
gcloud compute forwarding-rules delete http-lb-forwarding-rule \
    --global \
    2>/dev/null || print_warning "IPv4 forwarding rule may not exist"

# Delete target HTTP proxy
print_info "Deleting target HTTP proxy..."
gcloud compute target-http-proxies delete http-lb-proxy \
    --quiet \
    2>/dev/null || print_warning "Target HTTP proxy may not exist"

# Delete URL map
print_info "Deleting URL map..."
gcloud compute url-maps delete http-lb-map \
    --quiet \
    2>/dev/null || print_warning "URL map may not exist"

# Delete backend service
print_info "Deleting backend service..."
gcloud compute backend-services delete http-backend \
    --global \
    --quiet \
    2>/dev/null || print_warning "Backend service may not exist"

# Delete health check
print_info "Deleting health check..."
gcloud compute health-checks delete http-health-check \
    --quiet \
    2>/dev/null || print_warning "Health check may not exist"

# ============================================================================
# Delete Managed Instance Groups
# ============================================================================
echo ""
print_info "=== Removing Managed Instance Groups ==="

# Delete us-east1-mig
print_info "Deleting managed instance group: us-east1-mig..."
gcloud compute instance-groups managed delete us-east1-mig \
    --region=$REGION_EAST \
    --quiet \
    2>/dev/null || print_warning "Instance group us-east1-mig may not exist"

# Delete us-central1-mig
print_info "Deleting managed instance group: us-central1-mig..."
gcloud compute instance-groups managed delete us-central1-mig \
    --region=$REGION_CENTRAL \
    --quiet \
    2>/dev/null || print_warning "Instance group us-central1-mig may not exist"

# ============================================================================
# Delete Instance Templates
# ============================================================================
echo ""
print_info "=== Removing Instance Templates ==="

print_info "Deleting instance template: us-east1-template..."
gcloud compute instance-templates delete us-east1-template \
    --quiet \
    2>/dev/null || print_warning "Instance template us-east1-template may not exist"

print_info "Deleting instance template: us-central1-template..."
gcloud compute instance-templates delete us-central1-template \
    --quiet \
    2>/dev/null || print_warning "Instance template us-central1-template may not exist"

# ============================================================================
# Delete Siege VM
# ============================================================================
echo ""
print_info "=== Removing Siege VM ==="

print_info "Deleting siege-vm..."
gcloud compute instances delete siege-vm \
    --zone=$ZONE_SIEGE \
    --quiet \
    2>/dev/null || print_warning "Instance siege-vm may not exist"

# ============================================================================
# Delete Firewall Rules (optional - comment out if you want to keep them)
# ============================================================================
echo ""
print_warning "=== Firewall Rules ==="
print_warning "The following firewall rules were created:"
echo "  - default-allow-http"
echo "  - default-allow-health-check"
print_warning "These are NOT deleted by default as they may be used by other resources."
print_warning "To delete them manually, run:"
echo "  gcloud compute firewall-rules delete default-allow-http"
echo "  gcloud compute firewall-rules delete default-allow-health-check"

# ============================================================================
# Summary
# ============================================================================
echo ""
print_info "=== CLEANUP COMPLETE ==="
print_info "All Application Load Balancer resources have been removed."
echo ""

