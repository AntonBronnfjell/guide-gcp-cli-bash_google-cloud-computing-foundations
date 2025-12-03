#!/bin/bash

# Script to upload a test image to trigger the Cloud Function
# Usage: ./upload-test-image.sh [BUCKET_NAME]

set -e

# Get bucket name from argument or use default
if [ -z "$1" ]; then
    echo "Usage: $0 <BUCKET_NAME>"
    echo "Example: $0 qwiklabs-gcp-01-b6686dc6568b-bucket"
    exit 1
fi

BUCKET_NAME=$1
TEST_IMAGE="map.jpg"
TEST_IMAGE_URL="https://storage.googleapis.com/cloud-training/gsp315/map.jpg"

echo "Testing Cloud Function by uploading image to bucket"
echo "Bucket: gs://$BUCKET_NAME"
echo ""

# Download test image
echo "Downloading test image from: $TEST_IMAGE_URL"
if curl -o $TEST_IMAGE $TEST_IMAGE_URL; then
    echo "✓ Image downloaded successfully"
else
    echo "✗ Failed to download test image"
    exit 1
fi

# Upload image to bucket
echo ""
echo "Uploading $TEST_IMAGE to gs://$BUCKET_NAME..."
if gcloud storage cp $TEST_IMAGE gs://$BUCKET_NAME/; then
    echo "✓ Image uploaded successfully!"
    echo ""
    echo "The Cloud Function should now process the image and create a thumbnail."
    echo "This may take 30-60 seconds..."
    echo ""
    
    # Wait and check for thumbnail
    echo "Waiting 30 seconds for function to process..."
    sleep 30
    
    THUMBNAIL_NAME="map_64x64_thumbnail.jpg"
    echo "Checking for thumbnail: $THUMBNAIL_NAME"
    
    if gcloud storage ls gs://$BUCKET_NAME/$THUMBNAIL_NAME &>/dev/null; then
        echo "✓ Thumbnail created successfully: $THUMBNAIL_NAME"
        echo ""
        echo "You can view the files in the bucket:"
        echo "  gcloud storage ls gs://$BUCKET_NAME/"
    else
        echo "⚠ Thumbnail not found yet. It may take a few more minutes."
        echo ""
        echo "To check the bucket:"
        echo "  gcloud storage ls gs://$BUCKET_NAME/"
        echo ""
        echo "To check function logs:"
        echo "  gcloud functions logs read <FUNCTION_NAME> --region=<REGION> --limit=50"
    fi
    
    # Clean up local test image
    rm -f $TEST_IMAGE
    echo ""
    echo "✓ Local test image cleaned up"
else
    echo "✗ Failed to upload image to bucket"
    rm -f $TEST_IMAGE
    exit 1
fi

echo ""
echo "Test complete!"

