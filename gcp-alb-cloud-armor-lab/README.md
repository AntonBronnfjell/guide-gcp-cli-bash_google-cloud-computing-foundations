# GCP Application Load Balancer with Cloud Armor Lab

This directory contains scripts to automate the setup and cleanup of the GCP Application Load Balancer with Cloud Armor lab (GSP215).

## Overview

This lab demonstrates how to:
- Configure an Application Load Balancer with global backends
- Set up managed instance groups with autoscaling
- Configure both IPv4 and IPv6 frontend IPs
- Stress test the load balancer
- Use Cloud Armor to denylist IP addresses

## Prerequisites

1. **Google Cloud Project**: You need a GCP project with billing enabled
2. **gcloud CLI**: Install and configure the [Google Cloud SDK](https://cloud.google.com/sdk/docs/install)
3. **Authentication**: Authenticate with your GCP account:
   ```bash
   gcloud auth login
   gcloud config set project YOUR_PROJECT_ID
   ```
4. **Required APIs**: The following APIs should be enabled:
   - Compute Engine API
   - Cloud Armor API

   Enable them with:
   ```bash
   gcloud services enable compute.googleapis.com
   gcloud services enable compute.googleapis.com/cloudarmor.googleapis.com
   ```

## Scripts

### `setup-alb-cloud-armor.sh`

Main setup script that automates the entire lab setup:

1. **Firewall Rules**: Creates HTTP and health check firewall rules
2. **Instance Templates**: Creates templates for us-east1 and us-central1
3. **Managed Instance Groups**: Creates MIGs with autoscaling (1-2 instances, 80% CPU target)
4. **Application Load Balancer**: Configures global ALB with IPv4 and IPv6
5. **Siege VM**: Creates a VM in europe-west1 for stress testing
6. **Cloud Armor**: Creates security policy to denylist the siege VM IP

**Usage:**
```bash
chmod +x setup-alb-cloud-armor.sh
./setup-alb-cloud-armor.sh
```

**What it creates:**
- Firewall rules: `default-allow-http`, `default-allow-health-check`
- Instance templates: `us-east1-template`, `us-central1-template`
- Managed instance groups: `us-east1-mig`, `us-central1-mig`
- Health check: `http-health-check`
- Backend service: `http-backend`
- URL map: `http-lb-map`
- Target HTTP proxy: `http-lb-proxy`
- Forwarding rules: `http-lb-forwarding-rule` (IPv4), `http-lb-forwarding-rule-ipv6` (IPv6)
- VM instance: `siege-vm`
- Security policy: `denylist-siege`

### `cleanup.sh`

Cleanup script that removes all resources created by the setup script.

**Usage:**
```bash
chmod +x cleanup.sh
./cleanup.sh
```

**Note:** Firewall rules are NOT deleted by default as they may be used by other resources. Delete them manually if needed.

## Manual Testing Steps

After running the setup script, you can manually test the setup:

### 1. Test the Load Balancer

Get the load balancer IP:
```bash
LB_IPV4=$(gcloud compute forwarding-rules describe http-lb-forwarding-rule --global --format="get(IPAddress)")
echo "Load Balancer IP: $LB_IPV4"
```

Test access:
```bash
curl http://$LB_IPV4
```

You should see a page showing:
- Client IP (your IP address)
- Hostname (starts with us-east1-mig or us-central1-mig)
- Server Location (zone in us-east1 or us-central1)

### 2. Run Stress Test

SSH into the siege VM:
```bash
gcloud compute ssh siege-vm --zone=europe-west1-c
```

Inside the VM:
```bash
# Install siege if not already installed
sudo apt-get update && sudo apt-get install -y siege

# Set the load balancer IP
export LB_IP=<LOAD_BALANCER_IP>

# Run stress test (150 concurrent connections for 120 seconds)
siege -c 150 -t120s http://$LB_IP
```

### 3. Monitor Load Balancer

In the Cloud Console:
1. Navigate to **Network Services > Load balancing**
2. Click on **http-lb-map**
3. Go to the **Monitoring** tab
4. Observe traffic distribution between us-east1 and us-central1

### 4. Verify Cloud Armor Blocking

From the siege VM:
```bash
curl http://$LB_IP
```

You should receive: `403 Forbidden`

From your local machine:
```bash
curl http://$LB_IP
```

You should see the normal page (allowed by default rule).

### 5. View Cloud Armor Logs

In the Cloud Console:
1. Navigate to **Network Security > Cloud Armor Policies**
2. Click on **denylist-siege**
3. Click **Logs** > **View policy logs**
4. Filter by Application Load Balancer: `http-lb-forwarding-rule`
5. Review log entries showing denied requests

## Architecture

The setup creates:

```
                    ┌─────────────────────┐
                    │  Application Load   │
                    │     Balancer        │
                    │  (IPv4 + IPv6)      │
                    └──────────┬──────────┘
                               │
                ┌──────────────┴──────────────┐
                │                             │
        ┌───────▼────────┐          ┌────────▼────────┐
        │  us-east1-mig  │          │ us-central1-mig │
        │  (Rate: 50 RPS)│          │ (Util: 80% CPU) │
        └────────────────┘          └─────────────────┘
```

**Backend Configuration:**
- **us-east1-mig**: Rate-based balancing (50 requests per second per instance)
- **us-central1-mig**: Utilization-based balancing (80% CPU utilization)

**Autoscaling:**
- Minimum instances: 1
- Maximum instances: 2
- Target: 80% CPU utilization
- Cool-down period: 45 seconds

## Troubleshooting

### Load Balancer not accessible

- Wait 3-5 minutes after creation for full propagation
- Check that instances are healthy: `gcloud compute instance-groups managed list-instances us-east1-mig --region=us-east1`
- Verify firewall rules are applied: `gcloud compute firewall-rules list`

### Cloud Armor not blocking

- Wait 1-2 minutes for policy propagation
- Verify policy is attached: `gcloud compute backend-services describe http-backend --global`
- Check the siege VM IP is correct in the policy rule

### Instances not starting

- Check startup script URL is accessible: `gsutil ls gs://spls/gsp215/gcpnet/httplb/startup.sh`
- Review instance logs: `gcloud compute instances get-serial-port-output <instance-name> --zone=<zone>`

## Cost Considerations

This lab uses:
- 2-4 VM instances (e2-micro) across 2 regions
- 1 VM instance (e2-micro) for siege testing
- Global Application Load Balancer
- Cloud Armor security policy

Estimated cost: ~$0.10-0.20 per hour (varies by region and usage)

**Important:** Always run `cleanup.sh` when finished to avoid unnecessary charges.

## References

- [Application Load Balancing Documentation](https://cloud.google.com/load-balancing/docs/application)
- [Cloud Armor Documentation](https://cloud.google.com/armor/docs)
- [Lab Instructions (GSP215)](https://www.cloudskillsboost.google/catalog_lab/215)

## License

This script is provided as-is for educational purposes.

