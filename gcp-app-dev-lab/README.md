# GCP App Dev Environment Challenge Lab - gcloud Commands

This document contains all the gcloud commands needed to complete the Set Up an App Dev Environment challenge lab.

## Prerequisites

- Ensure you're logged into the correct GCP project
- Verify your project: `gcloud config get-value project`
- **IMPORTANT:** Update the variables in the script or commands with actual values from the lab:
  - `REGION` - The region specified in the lab
  - `ZONE` - The zone specified in the lab
  - `BUCKET_NAME` - The actual "Bucket Name" from Task 1
  - `TOPIC_NAME` - The actual "Topic Name" from Task 2
  - `FUNCTION_NAME` - The actual "Cloud Run Function Name" from Task 3
  - `PREVIOUS_ENGINEER_EMAIL` - The actual "Username 2" from Task 4

---

## Cleanup Existing Resources

The main script (`gcloud-commands.sh`) automatically deletes existing resources before creating new ones. This helps avoid conflicts and ensures a clean setup.

### Automatic Cleanup (in main script)

The script will automatically:
- Delete existing Cloud Function (if it exists)
- Delete existing Pub/Sub topic (if it exists)
- Delete existing bucket and all its contents (if it exists)

**To skip cleanup**, run the script with the `--skip-cleanup` flag:
```bash
./gcloud-commands.sh --skip-cleanup
```

### Standalone Cleanup Script

You can also use the standalone cleanup script:

```bash
# Make executable
chmod +x cleanup.sh

# Run cleanup (will prompt for confirmation)
./cleanup.sh

# Or specify values directly
./cleanup.sh us-west1 memories-photos memories-topic memories-thumbnail
```

The cleanup script will:
1. Ask for confirmation before deleting
2. Delete the Cloud Function
3. Delete the Pub/Sub topic
4. Delete the bucket and all its contents

---

## Task 1: Create a Bucket

Create a bucket for storing photographs. The bucket name and location will be specified in the lab.

```bash
# Replace BUCKET_NAME and REGION with actual values from the lab
gcloud storage buckets create gs://BUCKET_NAME \
    --location=REGION
```

**Example:**
```bash
gcloud storage buckets create gs://memories-photos \
    --location=us-west1
```

**Verify:**
```bash
gcloud storage buckets list
```

---

## Task 2: Create a Pub/Sub Topic

Create a Pub/Sub topic that will be used by the Cloud Run Function.

```bash
# Replace TOPIC_NAME with actual value from the lab
gcloud pubsub topics create TOPIC_NAME
```

**Example:**
```bash
gcloud pubsub topics create memories-topic
```

**Verify:**
```bash
gcloud pubsub topics list
```

---

## Task 3: Create Cloud Run Function (2nd Generation)

### Step 1: Create function directory and files

```bash
# Replace FUNCTION_NAME with actual value from the lab
FUNCTION_NAME="memories-thumbnail"
FUNCTION_DIR="/tmp/$FUNCTION_NAME"
mkdir -p $FUNCTION_DIR
```

### Step 2: Create index.js

Create `index.js` with the provided code, but you need to fill in two placeholders:
1. The function name in `functions.cloudEvent('', ...)` - replace the empty string with `FUNCTION_NAME`
2. The topic name in `const topicName = "";` - replace the empty string with `TOPIC_NAME`

```bash
cat > $FUNCTION_DIR/index.js << 'EOF'
const functions = require('@google-cloud/functions-framework');
const { Storage } = require('@google-cloud/storage');
const { PubSub } = require('@google-cloud/pubsub');
const sharp = require('sharp');

functions.cloudEvent('FUNCTION_NAME', async cloudEvent => {
  const event = cloudEvent.data;

  console.log(`Event: ${JSON.stringify(event)}`);
  console.log(`Hello ${event.bucket}`);

  const fileName = event.name;
  const bucketName = event.bucket;
  const size = "64x64";
  const bucket = new Storage().bucket(bucketName);
  const topicName = "TOPIC_NAME";
  const pubsub = new PubSub();

  if (fileName.search("64x64_thumbnail") === -1) {
    // doesn't have a thumbnail, get the filename extension
    const filename_split = fileName.split('.');
    const filename_ext = filename_split[filename_split.length - 1].toLowerCase();
    const filename_without_ext = fileName.substring(0, fileName.length - filename_ext.length - 1);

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

# Replace placeholders (update FUNCTION_NAME and TOPIC_NAME)
sed -i.bak "s/FUNCTION_NAME/your-actual-function-name/g" $FUNCTION_DIR/index.js
sed -i.bak "s/TOPIC_NAME/your-actual-topic-name/g" $FUNCTION_DIR/index.js
rm -f $FUNCTION_DIR/index.js.bak
```

### Step 3: Create package.json

```bash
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
```

### Step 4: Enable required APIs

**IMPORTANT:** Enable these APIs before deploying to avoid service account errors:

```bash
gcloud services enable cloudfunctions.googleapis.com \
    cloudbuild.googleapis.com \
    run.googleapis.com \
    eventarc.googleapis.com \
    artifactregistry.googleapis.com
```

Wait a few seconds for the APIs to be fully enabled and service accounts to be created.

### Step 5: Grant required service account permissions

**Important:** Two service accounts need permissions:
1. **GCS service account** - Needs Pub/Sub Publisher role to publish events
2. **Eventarc service account** - Needs bucket access permissions (created during first deployment)

#### Grant GCS service account Pub/Sub Publisher role

```bash
# Get project number
PROJECT_NUMBER=$(gcloud projects describe $(gcloud config get-value project) --format="value(projectNumber)")

# Grant Pub/Sub Publisher role to GCS service account
GCS_SA="service-${PROJECT_NUMBER}@gs-project-accounts.iam.gserviceaccount.com"

gcloud projects add-iam-policy-binding $(gcloud config get-value project) \
    --member="serviceAccount:${GCS_SA}" \
    --role="roles/pubsub.publisher"
```

#### Grant Eventarc service account bucket permissions

The Eventarc service account is created automatically when you first deploy a function with an Eventarc trigger. If you get a permission error during deployment, grant permissions and retry.

```bash
# Grant permissions to Eventarc service account
EVENTARC_SA="service-${PROJECT_NUMBER}@gcp-sa-eventarc.iam.gserviceaccount.com"

gcloud storage buckets add-iam-policy-binding gs://BUCKET_NAME \
    --member="serviceAccount:${EVENTARC_SA}" \
    --role="roles/storage.legacyBucketReader"

gcloud storage buckets add-iam-policy-binding gs://BUCKET_NAME \
    --member="serviceAccount:${EVENTARC_SA}" \
    --role="roles/storage.objectViewer"
```

**Note:** If you get an error that the Eventarc service account doesn't exist, try deploying the function first (it will create the service account), then grant permissions and redeploy.

### Step 6: Deploy the function

```bash
# Replace all placeholders with actual values
gcloud functions deploy FUNCTION_NAME \
    --gen2 \
    --runtime=nodejs22 \
    --region=REGION \
    --source=$FUNCTION_DIR \
    --entry-point=FUNCTION_NAME \
    --trigger-bucket=BUCKET_NAME \
    --trigger-location=REGION
```

**Example:**
```bash
gcloud functions deploy memories-thumbnail \
    --gen2 \
    --runtime=nodejs22 \
    --region=us-west1 \
    --source=/tmp/memories-thumbnail \
    --entry-point=memories-thumbnail \
    --trigger-bucket=memories-photos \
    --trigger-location=us-west1
```

**Note:** During deployment, you may be prompted to:
- Enable required APIs (approve if prompted)
- Grant roles to service accounts (approve if prompted)
- The function needs these roles:
  - Eventarc Service Agent
  - Eventarc Event Receiver
  - Service Account Token Creator
  - Pub/Sub Publisher

### Step 7: Test the function

**Option 1: Download and upload test image**
```bash
# Download test image
curl -o map.jpg https://storage.googleapis.com/cloud-training/gsp315/map.jpg

# Upload to bucket (replace BUCKET_NAME)
gcloud storage cp map.jpg gs://BUCKET_NAME/
```

**Option 2: Upload your own image**
```bash
gcloud storage cp your-image.jpg gs://BUCKET_NAME/
```

**Verify:**
- Check the bucket in the Console - you should see a thumbnail file appear (e.g., `map_64x64_thumbnail.jpg`)
- Check function logs: `gcloud functions logs read FUNCTION_NAME --region=REGION`

---

## Task 4: Remove Previous Cloud Engineer

Remove the previous cloud engineer's access from the project.

### Step 1: List current IAM policy

```bash
gcloud projects get-iam-policy $(gcloud config get-value project)
```

Look for the user with the `roles/viewer` role (this is the previous cloud engineer).

### Step 2: Remove the user

```bash
# Replace PREVIOUS_ENGINEER_EMAIL with actual email from Step 1
gcloud projects remove-iam-policy-binding $(gcloud config get-value project) \
    --member="user:PREVIOUS_ENGINEER_EMAIL" \
    --role="roles/viewer"
```

**Example:**
```bash
gcloud projects remove-iam-policy-binding $(gcloud config get-value project) \
    --member="user:old-engineer@example.com" \
    --role="roles/viewer"
```

**Verify:**
```bash
gcloud projects get-iam-policy $(gcloud config get-value project)
```

The previous engineer should no longer appear in the list.

---

## Quick Reference: All Commands in Order

You can run the provided `gcloud-commands.sh` script after updating the variables at the top:

```bash
# Edit the script to update variables
nano gcloud-commands.sh

# Make executable and run
chmod +x gcloud-commands.sh
./gcloud-commands.sh
```

---

## Troubleshooting

### Error: "Could not authenticate 'service-XXX@gcf-admin-robot.iam.gserviceaccount.com': Not found"

This error occurs when the Cloud Functions service account doesn't exist yet. Fix it by:

1. **Enable required APIs first:**
   ```bash
   gcloud services enable cloudfunctions.googleapis.com \
       cloudbuild.googleapis.com \
       run.googleapis.com \
       eventarc.googleapis.com \
       artifactregistry.googleapis.com
   ```

2. **Wait 10-30 seconds** for service accounts to be created

3. **Retry the deployment:**
   ```bash
   gcloud functions deploy FUNCTION_NAME \
       --gen2 \
       --runtime=nodejs22 \
       --region=REGION \
       --source=$FUNCTION_DIR \
       --entry-point=FUNCTION_NAME \
       --trigger-bucket=BUCKET_NAME \
       --trigger-location=REGION
   ```

### Error: "GCS service account is unable to publish to Cloud Pub/Sub topics"

This error occurs when the GCS service account doesn't have Pub/Sub Publisher permissions. Fix it by:

```bash
# Get project number
PROJECT_NUMBER=$(gcloud projects describe $(gcloud config get-value project) --format="value(projectNumber)")

# Grant Pub/Sub Publisher role to GCS service account
GCS_SA="service-${PROJECT_NUMBER}@gs-project-accounts.iam.gserviceaccount.com"

gcloud projects add-iam-policy-binding $(gcloud config get-value project) \
    --member="serviceAccount:${GCS_SA}" \
    --role="roles/pubsub.publisher"

# Wait for permissions to propagate
sleep 15

# Retry deployment
gcloud functions deploy FUNCTION_NAME \
    --gen2 \
    --runtime=nodejs22 \
    --region=REGION \
    --source=$FUNCTION_DIR \
    --entry-point=FUNCTION_NAME \
    --trigger-bucket=BUCKET_NAME \
    --trigger-location=REGION
```

### Error: "Permission 'storage.buckets.get' denied" on bucket validation

This error occurs when the Eventarc service account doesn't have permission to access the bucket. The Eventarc service account is created automatically when you first use Eventarc (during function deployment).

**Fix:**

1. **If the service account doesn't exist yet** (error: "Service account does not exist"):
   - The first deployment attempt will create the service account
   - After the deployment fails, grant permissions and retry:
   
```bash
# Get project number
PROJECT_NUMBER=$(gcloud projects describe $(gcloud config get-value project) --format="value(projectNumber)")

# Grant permissions to Eventarc service account
EVENTARC_SA="service-${PROJECT_NUMBER}@gcp-sa-eventarc.iam.gserviceaccount.com"

gcloud storage buckets add-iam-policy-binding gs://BUCKET_NAME \
    --member="serviceAccount:${EVENTARC_SA}" \
    --role="roles/storage.legacyBucketReader"

gcloud storage buckets add-iam-policy-binding gs://BUCKET_NAME \
    --member="serviceAccount:${EVENTARC_SA}" \
    --role="roles/storage.objectViewer"

# Wait a few seconds for permissions to propagate
sleep 10

# Retry deployment
gcloud functions deploy FUNCTION_NAME \
    --gen2 \
    --runtime=nodejs22 \
    --region=REGION \
    --source=$FUNCTION_DIR \
    --entry-point=FUNCTION_NAME \
    --trigger-bucket=BUCKET_NAME \
    --trigger-location=REGION
```

2. **If the service account exists but lacks permissions:**
   - Just grant the permissions (commands above) and retry deployment

### Function deployment fails with permission errors

1. **Enable required APIs:**
   ```bash
   gcloud services enable cloudfunctions.googleapis.com
   gcloud services enable eventarc.googleapis.com
   gcloud services enable run.googleapis.com
   gcloud services enable cloudbuild.googleapis.com
   ```

2. **Grant required roles to service accounts:**
   - The deployment process will prompt you to grant roles
   - Approve all permission requests
   - If you see "may take a few minutes", wait 2-3 minutes and try again

### Function doesn't create thumbnails

1. **Check function logs:**
   ```bash
   gcloud functions logs read FUNCTION_NAME --region=REGION --limit=50
   ```

2. **Verify trigger is configured:**
   - Go to Cloud Functions in Console
   - Click on your function
   - Check the "Triggers" tab
   - Ensure Cloud Storage trigger is listed

3. **Recreate trigger if missing:**
   ```bash
   # Delete and redeploy the function, or use Console to add trigger
   ```

### Thumbnail not appearing in bucket

- Wait a few minutes after uploading
- Refresh the bucket page in Console
- Check function logs for errors
- Ensure the uploaded file is PNG, JPG, or JPEG format

---

## Cleanup (After Lab Completion)

### Option 1: Use the cleanup script (recommended)

```bash
# Run the standalone cleanup script
chmod +x cleanup.sh
./cleanup.sh [REGION] [BUCKET_NAME] [TOPIC_NAME] [FUNCTION_NAME]

# Example:
./cleanup.sh us-west1 memories-photos memories-topic memories-thumbnail
```

### Option 2: Manual cleanup commands

```bash
# Delete function
gcloud functions delete FUNCTION_NAME --region=REGION --gen2

# Delete topic
gcloud pubsub topics delete TOPIC_NAME

# Delete bucket (must be empty first)
gcloud storage rm -r gs://BUCKET_NAME
gcloud storage buckets delete gs://BUCKET_NAME

# Note: IAM policy changes are automatically cleaned up when lab ends
```

---

## Important Notes

- **Naming Convention:** Use `memories-` prefix for resources (e.g., `memories-photos`, `memories-topic`)
- **Region/Zone:** Use the exact REGION and ZONE specified in the lab
- **Function Entry Point:** Must match the function name exactly
- **Trigger:** Must be set to Cloud Storage with the bucket name
- **Runtime:** Must be Node.js 22
- **Generation:** Must be 2nd generation (--gen2)

