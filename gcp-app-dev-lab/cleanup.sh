#!/bin/bash

# Cleanup script for GCP App Dev Environment Lab
# Deletes existing buckets, Pub/Sub topics, and Cloud Functions

set -e

# Variables - UPDATE THESE WITH ACTUAL VALUES FROM THE LAB
PROJECT_ID=$(gcloud config get-value project)
REGION="us-west1"  # UPDATE: Replace with actual REGION from lab
BUCKET_NAME="memories-photos"  # UPDATE: Replace with actual "Bucket Name" from lab
TOPIC_NAME="memories-topic"  # UPDATE: Replace with actual "Topic Name" from lab
FUNCTION_NAME="memories-thumbnail"  # UPDATE: Replace with actual "Cloud Run Function Name" from lab

# Allow passing values as arguments
if [ ! -z "$1" ]; then
    REGION=$1
fi
if [ ! -z "$2" ]; then
    BUCKET_NAME=$2
fi
if [ ! -z "$3" ]; then
    TOPIC_NAME=$3
fi
if [ ! -z "$4" ]; then
    FUNCTION_NAME=$4
fi

echo "GCP App Dev Environment Lab - Cleanup Script"
echo "Project ID: $PROJECT_ID"
echo "Region: $REGION"
echo "Bucket: $BUCKET_NAME"
echo "Topic: $TOPIC_NAME"
echo "Function: $FUNCTION_NAME"
echo ""
read -p "Are you sure you want to delete these resources? (yes/no): " confirm

if [ "$confirm" != "yes" ]; then
    echo "Cleanup cancelled."
    exit 0
fi

echo ""
echo "=== Starting cleanup ==="

# Delete Cloud Function (2nd gen)
echo ""
echo "Checking for existing Cloud Function: $FUNCTION_NAME..."
if gcloud functions describe $FUNCTION_NAME --region=$REGION --gen2 &>/dev/null; then
    echo "Deleting Cloud Function: $FUNCTION_NAME..."
    gcloud functions delete $FUNCTION_NAME --region=$REGION --gen2 --quiet
    echo "✓ Function deleted"
    echo "Waiting for deletion to complete..."
    sleep 10
else
    echo "No existing function found."
fi

# Delete Pub/Sub topic
echo ""
echo "Checking for existing Pub/Sub topic: $TOPIC_NAME..."
if gcloud pubsub topics describe $TOPIC_NAME &>/dev/null; then
    echo "Deleting Pub/Sub topic: $TOPIC_NAME..."
    gcloud pubsub topics delete $TOPIC_NAME --quiet
    echo "✓ Topic deleted"
else
    echo "No existing topic found."
fi

# Delete bucket (must be empty first)
echo ""
echo "Checking for existing bucket: gs://$BUCKET_NAME..."
if gcloud storage buckets describe gs://$BUCKET_NAME &>/dev/null; then
    echo "Deleting all objects in bucket: gs://$BUCKET_NAME..."
    gcloud storage rm -r gs://$BUCKET_NAME/** --quiet 2>/dev/null || echo "Bucket may already be empty"
    echo "Deleting bucket: gs://$BUCKET_NAME..."
    gcloud storage buckets delete gs://$BUCKET_NAME --quiet
    echo "✓ Bucket deleted"
    echo "Waiting for bucket deletion to complete..."
    sleep 5
else
    echo "No existing bucket found."
fi

echo ""
echo "=== Cleanup complete! ==="
echo ""
echo "All resources have been deleted:"
echo "  - Cloud Function: $FUNCTION_NAME"
echo "  - Pub/Sub Topic: $TOPIC_NAME"
echo "  - Bucket: gs://$BUCKET_NAME"
echo ""

