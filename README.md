# Google Cloud Platform CLI & Bash Automation Guide

**Educational guide for automating Google Cloud Platform tasks using gcloud CLI and Bash scripting**

## 📚 Educational Disclaimer

**This repository is intended for educational purposes only.** The scripts and configurations provided here are designed to help you learn Google Cloud Platform concepts, CLI commands, and automation techniques. 

- These materials are based on Google Cloud Skills Boost labs and learning paths
- Use these scripts in your own GCP projects at your own risk
- Always review costs and resource usage in Google Cloud Console
- **Important:** Always run cleanup scripts after completing labs to avoid unnecessary charges
- Not affiliated with or endorsed by Google Cloud

## Overview

This repository contains hands-on lab exercises and automation scripts for learning Google Cloud Platform fundamentals. Each lab focuses on specific GCP services and includes automated setup scripts, cleanup procedures, and comprehensive documentation.

The labs cover key topics from the Google Cloud Computing Foundations learning path, including:
- Network load balancing and application load balancing
- Cloud security with Cloud Armor
- Serverless computing with Cloud Run Functions
- Infrastructure automation with gcloud CLI and Bash

## Prerequisites

Before starting these labs, ensure you have:

1. **Google Cloud Account**
   - Active GCP account with billing enabled
   - Access to create and manage resources
   - Recommended: Use a dedicated project for learning

2. **Google Cloud SDK (gcloud CLI)**
   - Install from: https://cloud.google.com/sdk/docs/install
   - Verify installation: `gcloud --version`

3. **Authentication**
   ```bash
   # Login to your GCP account
   gcloud auth login
   
   # Set your project ID
   gcloud config set project YOUR_PROJECT_ID
   
   # Verify current configuration
   gcloud config list
   ```

4. **Basic Knowledge**
   - Command line/terminal basics
   - Basic understanding of cloud computing concepts
   - Familiarity with Bash scripting (helpful but not required)

## Labs

### 1. [Application Load Balancer with Cloud Armor](gcp-alb-cloud-armor-lab/)

**Focus:** Global load balancing, managed instance groups, and Cloud Armor security policies

Learn how to:
- Configure an Application Load Balancer with global backends
- Set up managed instance groups with autoscaling
- Implement IPv4 and IPv6 frontend configurations
- Stress test load balancer performance
- Use Cloud Armor to create IP denylist security policies

**Resources:**
- Automated setup script
- Cleanup script
- Comprehensive troubleshooting guide
- Cost estimation

**Lab Reference:** GSP215

### 2. [App Dev Environment Challenge Lab](gcp-app-dev-lab/)

**Focus:** Cloud Storage, Pub/Sub, and Cloud Run Functions (2nd Gen)

Learn how to:
- Create and manage Cloud Storage buckets
- Set up Pub/Sub topics for event-driven architectures
- Deploy Cloud Run Functions with storage triggers
- Process images with serverless functions (thumbnail generation)
- Manage IAM permissions and service accounts

**Resources:**
- Step-by-step gcloud commands
- Automated deployment script
- Cleanup procedures
- Troubleshooting for common permission errors

### 3. [Load Balancer Lab](gcp-load-balancer-lab/)

**Focus:** Network and application load balancing fundamentals

Learn load balancing concepts and configurations using gcloud CLI.

**Resources:**
- Essential gcloud commands for load balancer setup

## Getting Started

1. **Clone this repository**
   ```bash
   git clone https://github.com/YOUR_USERNAME/guide-gcp-cli-bash_google-cloud-computing-foundations.git
   cd guide-gcp-cli-bash_google-cloud-computing-foundations
   ```

2. **Set up your GCP project**
   ```bash
   # Create a new project (recommended for learning)
   gcloud projects create YOUR_PROJECT_ID --name="GCP Learning Labs"
   
   # Set the project
   gcloud config set project YOUR_PROJECT_ID
   
   # Enable billing (required)
   # Visit: https://console.cloud.google.com/billing
   ```

3. **Choose a lab**
   - Navigate to the lab directory
   - Read the lab-specific README
   - Make scripts executable: `chmod +x *.sh`
   - Run the setup script

4. **Complete the lab**
   - Follow the instructions in the lab README
   - Test the resources created
   - Review the gcloud commands used

5. **Clean up resources**
   - **Always** run the cleanup script after completing a lab
   - Verify resources are deleted in Cloud Console
   - Check for any remaining resources that may incur charges

## General Setup Instructions

### Enable Required APIs

Most labs require specific APIs to be enabled. You can enable them individually or all at once:

```bash
# Common APIs across labs
gcloud services enable compute.googleapis.com
gcloud services enable storage.googleapis.com
gcloud services enable cloudfunctions.googleapis.com
gcloud services enable cloudbuild.googleapis.com
gcloud services enable run.googleapis.com
gcloud services enable eventarc.googleapis.com
gcloud services enable pubsub.googleapis.com
```

### Configure Default Region/Zone

Set default region and zone to avoid specifying them in every command:

```bash
# Set default region (example: us-central1)
gcloud config set compute/region us-central1

# Set default zone (example: us-central1-a)
gcloud config set compute/zone us-central1-a

# Verify configuration
gcloud config list
```

## Cost Considerations

**These labs use billable Google Cloud resources.** Estimated costs vary by lab and usage:

- **Application Load Balancer + Cloud Armor Lab**: ~$0.10-0.20/hour
- **App Dev Environment Lab**: ~$0.05-0.10/hour (minimal compute)
- **Load Balancer Lab**: ~$0.10-0.15/hour

### Cost Management Tips

1. **Always run cleanup scripts** - Most costs come from forgetting to delete resources
2. **Use budget alerts** - Set up billing alerts in Cloud Console
3. **Monitor active resources** - Regularly check Compute Engine, Cloud Functions, etc.
4. **Use free tier** - Some services have free tier quotas
5. **Delete projects** - When done learning, delete the entire project to ensure no lingering resources

### Setting Up Budget Alerts

```bash
# View current billing information
gcloud billing accounts list

# Set up budget alerts via Cloud Console:
# https://console.cloud.google.com/billing/budgets
```

## Troubleshooting

### Common Issues

**Permission Denied Errors**
- Ensure you're authenticated: `gcloud auth login`
- Verify correct project: `gcloud config get-value project`
- Check IAM permissions in Cloud Console

**API Not Enabled**
- Error messages usually indicate which API to enable
- Enable manually or use the gcloud services enable command

**Resource Already Exists**
- Run the cleanup script first
- Use unique names for resources
- Check existing resources: `gcloud compute instances list`

**Service Account Errors**
- Wait 10-30 seconds after enabling APIs for service accounts to be created
- Grant required IAM roles as shown in lab-specific troubleshooting sections

### Getting Help

- Check the lab-specific README troubleshooting section
- Review Google Cloud documentation: https://cloud.google.com/docs
- Check Cloud Console for detailed error messages
- Review Cloud Logging for function and service errors

## Repository Structure

```
.
├── README.md                          # This file
├── gcp-alb-cloud-armor-lab/          # Application Load Balancer + Cloud Armor
│   ├── README.md                      # Lab documentation
│   ├── setup-alb-cloud-armor.sh      # Automated setup script
│   └── cleanup.sh                     # Resource cleanup script
├── gcp-app-dev-lab/                  # App Dev Environment Challenge
│   ├── README.md                      # Lab documentation
│   ├── gcloud-commands.sh            # Automated deployment script
│   ├── cleanup.sh                     # Resource cleanup script
│   ├── fix-permissions.sh            # Service account permission helper
│   ├── upload-test-image.sh          # Test image upload script
│   └── QUICK-START.md                # Quick reference guide
└── gcp-load-balancer-lab/            # Load Balancer fundamentals
    └── gcloud-commands.sh             # Core gcloud commands
```

## Learning Path

**Recommended order for beginners:**

1. Start with **Load Balancer Lab** to understand basic concepts
2. Progress to **Application Load Balancer with Cloud Armor Lab** for advanced load balancing
3. Complete **App Dev Environment Challenge Lab** to learn serverless and event-driven architectures

## Additional Resources

### Official Documentation
- [Google Cloud Documentation](https://cloud.google.com/docs)
- [gcloud CLI Reference](https://cloud.google.com/sdk/gcloud/reference)
- [Cloud Skills Boost](https://www.cloudskillsboost.google/)

### Key Services Covered
- [Compute Engine](https://cloud.google.com/compute/docs)
- [Cloud Load Balancing](https://cloud.google.com/load-balancing/docs)
- [Cloud Armor](https://cloud.google.com/armor/docs)
- [Cloud Storage](https://cloud.google.com/storage/docs)
- [Cloud Run Functions](https://cloud.google.com/functions/docs)
- [Pub/Sub](https://cloud.google.com/pubsub/docs)

### Bash Scripting
- [Bash Scripting Guide](https://www.gnu.org/software/bash/manual/)
- [Advanced Bash-Scripting Guide](https://tldp.org/LDP/abs/html/)

## Contributing

This is an educational repository. If you find errors or have improvements:
1. Fork the repository
2. Create a feature branch
3. Submit a pull request with a clear description

## License

This repository is provided as-is for educational purposes. Scripts and configurations are based on publicly available Google Cloud Skills Boost labs.

## Acknowledgments

- Based on Google Cloud Skills Boost learning materials
- Inspired by the Google Cloud Computing Foundations learning path
- Community contributions and feedback

---

**Remember:** Always clean up your resources after completing labs to avoid unexpected charges!

**Happy Learning! ☁️**

