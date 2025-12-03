#!/bin/bash

# Quick fix script for Eventarc service account permissions
# Run this after the first deployment attempt fails

set -e

# Get variables
PROJECT_ID=$(gcloud config get-value project)
PROJECT_NUMBER=$(gcloud projects describe $PROJECT_ID --format="value(projectNumber)")
EVENTARC_SA="service-${PROJECT_NUMBER}@gcp-sa-eventarc.iam.gserviceaccount.com"

echo "Project ID: $PROJECT_ID"
echo "Project Number: $PROJECT_NUMBER"
echo "Eventarc Service Account: $EVENTARC_SA"
echo ""

# Get bucket name from user or use default
if [ -z "$1" ]; then
    echo "Usage: $0 <BUCKET_NAME> [FUNCTION_NAME] [REGION]"
    echo "Example: $0 memories-photos memories-thumbnail us-central1"
    exit 1
fi

BUCKET_NAME=$1
FUNCTION_NAME=${2:-"memories-thumbnail"}
REGION=${3:-"us-central1"}

echo "Granting permissions..."
echo ""

# Grant GCS service account Pub/Sub Publisher role (required for Cloud Storage triggers)
GCS_SA="service-${PROJECT_NUMBER}@gs-project-accounts.iam.gserviceaccount.com"
echo "Granting Pub/Sub Publisher role to GCS service account (${GCS_SA})..."
gcloud projects add-iam-policy-binding $PROJECT_ID \
    --member="serviceAccount:${GCS_SA}" \
    --role="roles/pubsub.publisher"

# Grant Eventarc service account bucket permissions
echo ""
echo "Granting Eventarc service account (${EVENTARC_SA}) bucket permissions..."
echo "Granting storage.legacyBucketReader role..."
gcloud storage buckets add-iam-policy-binding gs://$BUCKET_NAME \
    --member="serviceAccount:${EVENTARC_SA}" \
    --role="roles/storage.legacyBucketReader"

echo "Granting storage.objectViewer role..."
gcloud storage buckets add-iam-policy-binding gs://$BUCKET_NAME \
    --member="serviceAccount:${EVENTARC_SA}" \
    --role="roles/storage.objectViewer"

echo ""
echo "✓ Permissions granted!"
echo ""
echo "Waiting 15 seconds for permissions to propagate..."
sleep 15

echo ""
echo "You can now retry the function deployment:"
echo ""
echo "gcloud functions deploy $FUNCTION_NAME \\"
echo "    --gen2 \\"
echo "    --runtime=nodejs22 \\"
echo "    --region=$REGION \\"
echo "    --source=/tmp/$FUNCTION_NAME \\"
echo "    --entry-point=$FUNCTION_NAME \\"
echo "    --trigger-bucket=$BUCKET_NAME \\"
echo "    --trigger-location=$REGION"
echo ""

