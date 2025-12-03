#!/bin/bash

# GCP App Dev Environment Challenge Lab - gcloud Commands
# This script contains all the gcloud commands needed to complete the lab

set -e

# Variables - UPDATE THESE WITH ACTUAL VALUES FROM THE LAB
PROJECT_ID=$(gcloud config get-value project)
REGION="us-central1"  # UPDATE: Replace with actual REGION from lab
ZONE="us-central1-a"  # UPDATE: Replace with actual ZONE from lab
BUCKET_NAME="qwiklabs-gcp-01-b6686dc6568b-bucket"  # UPDATE: Replace with actual "Bucket Name" from lab
TOPIC_NAME="topic-memories-474"  # UPDATE: Replace with actual "Topic Name" from lab
FUNCTION_NAME="memories-thumbnail-creator"  # UPDATE: Replace with actual "Cloud Run Function Name" from lab
PREVIOUS_ENGINEER_EMAIL="student-00-3b2998e03bcc@qwiklabs.net"  # UPDATE: Replace with actual "Username 2" from lab

echo "Starting GCP App Dev Environment Lab Setup..."
echo "Project ID: $PROJECT_ID"
echo "Region: $REGION"
echo "Zone: $ZONE"
echo "Bucket: $BUCKET_NAME"
echo "Topic: $TOPIC_NAME"
echo "Function: $FUNCTION_NAME"
echo ""

# ============================================================================
# CLEANUP: Delete existing resources (if they exist)
# ============================================================================
echo "=== CLEANUP: Removing existing resources (if they exist) ==="

# Delete Cloud Function (2nd gen)
echo "Checking for existing Cloud Function: $FUNCTION_NAME..."
if gcloud functions describe $FUNCTION_NAME --region=$REGION --gen2 &>/dev/null; then
    echo "Deleting existing Cloud Function: $FUNCTION_NAME..."
    gcloud functions delete $FUNCTION_NAME --region=$REGION --gen2 --quiet || echo "Note: Function deletion may have failed or already deleted"
    echo "Waiting for function deletion to complete..."
    sleep 10
else
    echo "No existing function found."
fi

# Delete Pub/Sub topic
echo "Checking for existing Pub/Sub topic: $TOPIC_NAME..."
if gcloud pubsub topics describe $TOPIC_NAME &>/dev/null; then
    echo "Deleting existing Pub/Sub topic: $TOPIC_NAME..."
    gcloud pubsub topics delete $TOPIC_NAME --quiet || echo "Note: Topic deletion may have failed or already deleted"
else
    echo "No existing topic found."
fi

# Delete bucket (must be empty first)
echo "Checking for existing bucket: gs://$BUCKET_NAME..."
if gcloud storage buckets describe gs://$BUCKET_NAME &>/dev/null; then
    echo "Deleting all objects in bucket: gs://$BUCKET_NAME..."
    gcloud storage rm -r gs://$BUCKET_NAME/** --quiet 2>/dev/null || echo "Note: Bucket may already be empty"
    echo "Deleting bucket: gs://$BUCKET_NAME..."
    gcloud storage buckets delete gs://$BUCKET_NAME --quiet || echo "Note: Bucket deletion may have failed or already deleted"
    echo "Waiting for bucket deletion to complete..."
    sleep 5
else
    echo "No existing bucket found."
fi

echo "Cleanup complete!"
echo ""

# ============================================================================
# TASK 1: Create a bucket
# ============================================================================
echo "=== TASK 1: Creating bucket ==="
echo "Creating bucket: $BUCKET_NAME in region $REGION..."

gcloud storage buckets create gs://$BUCKET_NAME \
    --location=$REGION

echo "Bucket created successfully!"
echo ""

# ============================================================================
# TASK 2: Create a Pub/Sub topic
# ============================================================================
echo "=== TASK 2: Creating Pub/Sub topic ==="
echo "Creating topic: $TOPIC_NAME..."

gcloud pubsub topics create $TOPIC_NAME

echo "Topic created successfully!"
echo ""

# ============================================================================
# TASK 3: Create Cloud Run Function (2nd generation)
# ============================================================================
echo "=== TASK 3: Creating Cloud Run Function ==="

# Create function directory
FUNCTION_DIR="/tmp/$FUNCTION_NAME"
mkdir -p $FUNCTION_DIR

# Create index.js
cat > $FUNCTION_DIR/index.js << 'EOF'
const functions = require('@google-cloud/functions-framework');
const { Storage } = require('@google-cloud/storage');
const { PubSub } = require('@google-cloud/pubsub');
const sharp = require('sharp');

functions.cloudEvent('', async cloudEvent => {
  const event = cloudEvent.data;

  console.log(`Event: ${JSON.stringify(event)}`);
  console.log(`Hello ${event.bucket}`);

  const fileName = event.name;
  const bucketName = event.bucket;
  const size = "64x64";
  const bucket = new Storage().bucket(bucketName);
  const topicName = "";
  const pubsub = new PubSub();

  if (fileName.search("64x64_thumbnail") === -1) {
    // doesn't have a thumbnail, get the filename extension
    const filename_split = fileName.split('.');
    const filename_ext = filename_split[filename_split.length - 1].toLowerCase();
    const filename_without_ext = fileName.substring(0, fileName.length - filename_ext.length - 1); // fix sub string to remove the dot

    if (filename_ext === 'png' || filename_ext === 'jpg' || filename_ext === 'jpeg') {
      // only support png and jpg at this point
      console.log(`Processing Original: gs://${bucketName}/${fileName}`);
      const gcsObject = bucket.file(fileName);
      const newFilename = `${filename_without_ext}_64x64_thumbnail.${filename_ext}`;
      const gcsNewObject = bucket.file(newFilename);

      try {
        const [buffer] = await gcsObject.download();
        const resizedBuffer = await sharp(buffer)
          .resize(64, 64, {
            fit: 'inside',
            withoutEnlargement: true,
          })
          .toFormat(filename_ext)
          .toBuffer();

        await gcsNewObject.save(resizedBuffer, {
          metadata: {
            contentType: `image/${filename_ext}`,
          },
        });

        console.log(`Success: ${fileName} → ${newFilename}`);

        await pubsub
          .topic(topicName)
          .publishMessage({ data: Buffer.from(newFilename) });

        console.log(`Message published to ${topicName}`);
      } catch (err) {
        console.error(`Error: ${err}`);
      }
    } else {
      console.log(`gs://${bucketName}/${fileName} is not an image I can handle`);
    }
  } else {
    console.log(`gs://${bucketName}/${fileName} already has a thumbnail`);
  }
});
EOF

# Update index.js with actual values (macOS compatible)
if [[ "$OSTYPE" == "darwin"* ]]; then
    # macOS uses BSD sed
    sed -i '' "s|const topicName = \"\";|const topicName = \"$TOPIC_NAME\";|g" $FUNCTION_DIR/index.js
    sed -i '' "s|functions.cloudEvent('',|functions.cloudEvent('$FUNCTION_NAME',|g" $FUNCTION_DIR/index.js
else
    # Linux uses GNU sed
    sed -i "s|const topicName = \"\";|const topicName = \"$TOPIC_NAME\";|g" $FUNCTION_DIR/index.js
    sed -i "s|functions.cloudEvent('',|functions.cloudEvent('$FUNCTION_NAME',|g" $FUNCTION_DIR/index.js
fi

# Create package.json
cat > $FUNCTION_DIR/package.json << 'EOF'
{
 "name": "thumbnails",
 "version": "1.0.0",
 "description": "Create Thumbnail of uploaded image",
 "scripts": {
   "start": "node index.js"
 },
 "dependencies": {
   "@google-cloud/functions-framework": "^3.0.0",
   "@google-cloud/pubsub": "^2.0.0",
   "@google-cloud/storage": "^6.11.0",
   "sharp": "^0.32.1"
 },
 "devDependencies": {},
 "engines": {
   "node": ">=4.3.2"
 }
}
EOF

echo "Function code prepared in $FUNCTION_DIR"

# Enable required APIs first (this creates necessary service accounts)
echo "Enabling required APIs..."
gcloud services enable cloudfunctions.googleapis.com \
    cloudbuild.googleapis.com \
    run.googleapis.com \
    eventarc.googleapis.com \
    artifactregistry.googleapis.com \
    --quiet

echo "Waiting for APIs to be fully enabled and service accounts to be created..."
sleep 10

# Function to grant GCS service account Pub/Sub Publisher role
grant_gcs_pubsub_permissions() {
    PROJECT_NUMBER=$(gcloud projects describe $PROJECT_ID --format="value(projectNumber)")
    GCS_SA="service-${PROJECT_NUMBER}@gs-project-accounts.iam.gserviceaccount.com"
    
    echo "Granting GCS service account (${GCS_SA}) Pub/Sub Publisher role..."
    
    gcloud projects add-iam-policy-binding $PROJECT_ID \
        --member="serviceAccount:${GCS_SA}" \
        --role="roles/pubsub.publisher" \
        --quiet && echo "✓ Granted Pub/Sub Publisher role to GCS service account" || echo "⚠ Could not grant Pub/Sub Publisher role"
}

# Function to grant Eventarc permissions
grant_eventarc_permissions() {
    PROJECT_NUMBER=$(gcloud projects describe $PROJECT_ID --format="value(projectNumber)")
    EVENTARC_SA="service-${PROJECT_NUMBER}@gcp-sa-eventarc.iam.gserviceaccount.com"
    
    echo "Granting Eventarc service account (${EVENTARC_SA}) permission to access bucket..."
    
    gcloud storage buckets add-iam-policy-binding gs://$BUCKET_NAME \
        --member="serviceAccount:${EVENTARC_SA}" \
        --role="roles/storage.legacyBucketReader" \
        --quiet && echo "✓ Granted storage.legacyBucketReader" || echo "⚠ Could not grant storage.legacyBucketReader (service account may not exist yet)"
    
    gcloud storage buckets add-iam-policy-binding gs://$BUCKET_NAME \
        --member="serviceAccount:${EVENTARC_SA}" \
        --role="roles/storage.objectViewer" \
        --quiet && echo "✓ Granted storage.objectViewer" || echo "⚠ Could not grant storage.objectViewer (service account may not exist yet)"
}

# Grant GCS service account Pub/Sub Publisher permissions (required for Cloud Storage triggers)
echo "Granting GCS service account Pub/Sub Publisher permissions..."
grant_gcs_pubsub_permissions
echo ""

echo "Deploying Cloud Run Function (2nd generation)..."
echo "Note: The Eventarc service account will be created during the first deployment attempt."
echo "If deployment fails with permission errors, permissions will be granted automatically."
echo ""
echo "This may take 2-5 minutes. Please wait..."
echo ""

# Attempt deployment (this will create the Eventarc service account if it doesn't exist)
# Use tee to show output in real-time while also capturing it
TEMP_OUTPUT=$(mktemp)
if gcloud functions deploy $FUNCTION_NAME \
    --gen2 \
    --runtime=nodejs22 \
    --region=$REGION \
    --source=$FUNCTION_DIR \
    --entry-point=$FUNCTION_NAME \
    --trigger-bucket=$BUCKET_NAME \
    --trigger-location=$REGION 2>&1 | tee "$TEMP_OUTPUT"; then
    # Deployment succeeded
    echo ""
    echo "✓ Function deployed successfully!"
    rm -f "$TEMP_OUTPUT"
else
    # Deployment failed - check the error
    DEPLOY_EXIT_CODE=${PIPESTATUS[0]}
    DEPLOY_OUTPUT=$(cat "$TEMP_OUTPUT")
    rm -f "$TEMP_OUTPUT"
    
    # Check if error is about permissions
    if echo "$DEPLOY_OUTPUT" | grep -q "storage.buckets.get.*denied\|Eventarc service account has permission"; then
        echo ""
        echo "Deployment failed due to bucket permissions."
        echo "The Eventarc service account should now exist. Granting permissions..."
        sleep 5
        
        # Grant permissions (service account should exist now)
        grant_eventarc_permissions
        
        # Wait for permissions to propagate
        echo "Waiting for permissions to propagate..."
        sleep 15
        
        # Retry deployment
        echo ""
        echo "Retrying function deployment..."
        gcloud functions deploy $FUNCTION_NAME \
            --gen2 \
            --runtime=nodejs22 \
            --region=$REGION \
            --source=$FUNCTION_DIR \
            --entry-point=$FUNCTION_NAME \
            --trigger-bucket=$BUCKET_NAME \
            --trigger-location=$REGION
    elif echo "$DEPLOY_OUTPUT" | grep -q "GCS service account.*unable to publish\|Pub/Sub Publisher.*IAM role"; then
        echo ""
        echo "Deployment failed due to GCS service account Pub/Sub permissions."
        echo "Granting Pub/Sub Publisher role to GCS service account..."
        sleep 5
        
        # Grant GCS Pub/Sub permissions
        grant_gcs_pubsub_permissions
        
        # Wait for permissions to propagate
        echo "Waiting for permissions to propagate..."
        sleep 15
        
        # Retry deployment
        echo ""
        echo "Retrying function deployment..."
        gcloud functions deploy $FUNCTION_NAME \
            --gen2 \
            --runtime=nodejs22 \
            --region=$REGION \
            --source=$FUNCTION_DIR \
            --entry-point=$FUNCTION_NAME \
            --trigger-bucket=$BUCKET_NAME \
            --trigger-location=$REGION
    else
        # Different error
        echo ""
        echo "Deployment failed with a different error. Please check the error message above."
        exit 1
    fi
fi

echo ""
echo "Function deployed successfully!"
echo "Note: The function may request permission to enable APIs or grant roles."
echo "Please approve any permission requests if prompted."
echo ""

# ============================================================================
# TASK 4: Remove previous cloud engineer
# ============================================================================
echo "=== TASK 4: Removing previous cloud engineer ==="

if [ -z "$PREVIOUS_ENGINEER_EMAIL" ]; then
    echo "WARNING: PREVIOUS_ENGINEER_EMAIL not set. Please update the variable and run:"
    echo "  gcloud projects remove-iam-policy-binding $PROJECT_ID \\"
    echo "      --member='user:$PREVIOUS_ENGINEER_EMAIL' \\"
    echo "      --role='roles/viewer'"
    echo ""
    echo "Or list current members with:"
    echo "  gcloud projects get-iam-policy $PROJECT_ID"
else
    echo "Removing access for: $PREVIOUS_ENGINEER_EMAIL"
    gcloud projects remove-iam-policy-binding $PROJECT_ID \
        --member="user:$PREVIOUS_ENGINEER_EMAIL" \
        --role="roles/viewer"
    echo "Previous cloud engineer access removed!"
fi

echo ""

# ============================================================================
# TASK 3 (continued): Test the function by uploading an image
# ============================================================================
echo "=== TASK 3: Testing the function ==="
echo "Downloading test image and uploading to bucket to trigger the function..."

# Download test image
TEST_IMAGE="map.jpg"
TEST_IMAGE_URL="https://storage.googleapis.com/cloud-training/gsp315/map.jpg"

echo "Downloading test image from: $TEST_IMAGE_URL"
curl -o $TEST_IMAGE $TEST_IMAGE_URL || {
    echo "Warning: Could not download test image. You can manually upload an image later."
    echo "Test image URL: $TEST_IMAGE_URL"
}

# Upload image to bucket
if [ -f "$TEST_IMAGE" ]; then
    echo "Uploading $TEST_IMAGE to gs://$BUCKET_NAME..."
    gcloud storage cp $TEST_IMAGE gs://$BUCKET_NAME/
    echo "✓ Image uploaded successfully!"
    echo ""
    echo "The function should now process the image and create a thumbnail."
    echo "This may take 30-60 seconds..."
    echo ""
    echo "Waiting 30 seconds for function to process..."
    sleep 30
    
    # Check for thumbnail
    echo "Checking for thumbnail in bucket..."
    THUMBNAIL_NAME="map_64x64_thumbnail.jpg"
    if gcloud storage ls gs://$BUCKET_NAME/$THUMBNAIL_NAME &>/dev/null; then
        echo "✓ Thumbnail created successfully: $THUMBNAIL_NAME"
    else
        echo "⚠ Thumbnail not found yet. It may take a few more minutes."
        echo "   Check the bucket manually: gcloud storage ls gs://$BUCKET_NAME/"
        echo "   Or check function logs: gcloud functions logs read $FUNCTION_NAME --region=$REGION"
    fi
    
    # Clean up local test image
    rm -f $TEST_IMAGE
    echo ""
else
    echo "Test image not available. You can manually upload an image:"
    echo "  gcloud storage cp your-image.jpg gs://$BUCKET_NAME/"
fi

# ============================================================================
# Summary
# ============================================================================
echo "=== SETUP COMPLETE ==="
echo ""
echo "Bucket: gs://$BUCKET_NAME"
echo "Topic: $TOPIC_NAME"
echo "Function: $FUNCTION_NAME"
echo ""
echo "To test the function manually:"
echo "  1. Upload a PNG or JPG image to gs://$BUCKET_NAME"
echo "  2. Check the bucket for the thumbnail (filename_64x64_thumbnail.ext)"
echo "  3. Or download test image:"
echo "     curl -o map.jpg https://storage.googleapis.com/cloud-training/gsp315/map.jpg"
echo "     gcloud storage cp map.jpg gs://$BUCKET_NAME/"
echo ""
echo "To check function logs:"
echo "  gcloud functions logs read $FUNCTION_NAME --region=$REGION --limit=50"
echo ""

