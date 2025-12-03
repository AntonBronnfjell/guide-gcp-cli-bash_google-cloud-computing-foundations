# Quick Start Guide - GCP App Dev Environment Lab

## Before You Start

**IMPORTANT:** The lab will provide specific values for these placeholders. Replace them in all commands:

- `[REGION]` - The region specified in the lab (e.g., `us-west1`)
- `[ZONE]` - The zone specified in the lab (e.g., `us-west1-b`)
- `[BUCKET_NAME]` - The bucket name from Task 1 (e.g., `memories-photos`)
- `[TOPIC_NAME]` - The topic name from Task 2 (e.g., `memories-topic`)
- `[FUNCTION_NAME]` - The function name from Task 3 (e.g., `memories-thumbnail`)
- `[PREVIOUS_ENGINEER_EMAIL]` - The email from Task 4 (e.g., `old-engineer@example.com`)

---

## Task 1: Create Bucket

```bash
gcloud storage buckets create gs://[BUCKET_NAME] \
    --location=[REGION]
```

---

## Task 2: Create Pub/Sub Topic

```bash
gcloud pubsub topics create [TOPIC_NAME]
```

---

## Task 3: Create Cloud Run Function

### 1. Create directory and files

```bash
FUNCTION_DIR="/tmp/[FUNCTION_NAME]"
mkdir -p $FUNCTION_DIR
```

### 2. Create index.js (replace [FUNCTION_NAME] and [TOPIC_NAME])

```bash
cat > $FUNCTION_DIR/index.js << 'ENDOFFILE'
const functions = require('@google-cloud/functions-framework');
const { Storage } = require('@google-cloud/storage');
const { PubSub } = require('@google-cloud/pubsub');
const sharp = require('sharp');

functions.cloudEvent('[FUNCTION_NAME]', async cloudEvent => {
  const event = cloudEvent.data;

  console.log(`Event: ${JSON.stringify(event)}`);
  console.log(`Hello ${event.bucket}`);

  const fileName = event.name;
  const bucketName = event.bucket;
  const size = "64x64";
  const bucket = new Storage().bucket(bucketName);
  const topicName = "[TOPIC_NAME]";
  const pubsub = new PubSub();

  if (fileName.search("64x64_thumbnail") === -1) {
    const filename_split = fileName.split('.');
    const filename_ext = filename_split[filename_split.length - 1].toLowerCase();
    const filename_without_ext = fileName.substring(0, fileName.length - filename_ext.length - 1);

    if (filename_ext === 'png' || filename_ext === 'jpg' || filename_ext === 'jpeg') {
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
ENDOFFILE

# Replace placeholders (macOS compatible)
sed -i '' "s/\[FUNCTION_NAME\]/[YOUR_ACTUAL_FUNCTION_NAME]/g" $FUNCTION_DIR/index.js
sed -i '' "s/\[TOPIC_NAME\]/[YOUR_ACTUAL_TOPIC_NAME]/g" $FUNCTION_DIR/index.js
```

### 3. Create package.json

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

### 4. Enable required APIs (IMPORTANT - do this first!)

```bash
gcloud services enable cloudfunctions.googleapis.com \
    cloudbuild.googleapis.com \
    run.googleapis.com \
    eventarc.googleapis.com \
    artifactregistry.googleapis.com

# Wait 10-30 seconds for service accounts to be created
sleep 15
```

### 5. Grant Eventarc service account bucket permissions

```bash
# Get project number and Eventarc service account
PROJECT_NUMBER=$(gcloud projects describe $(gcloud config get-value project) --format="value(projectNumber)")
EVENTARC_SA="service-${PROJECT_NUMBER}@gcp-sa-eventarc.iam.gserviceaccount.com"

# Grant permissions
gcloud storage buckets add-iam-policy-binding gs://[BUCKET_NAME] \
    --member="serviceAccount:${EVENTARC_SA}" \
    --role="roles/storage.legacyBucketReader"

gcloud storage buckets add-iam-policy-binding gs://[BUCKET_NAME] \
    --member="serviceAccount:${EVENTARC_SA}" \
    --role="roles/storage.objectViewer"
```

### 6. Deploy function

```bash
gcloud functions deploy [FUNCTION_NAME] \
    --gen2 \
    --runtime=nodejs22 \
    --region=[REGION] \
    --source=$FUNCTION_DIR \
    --entry-point=[FUNCTION_NAME] \
    --trigger-bucket=[BUCKET_NAME] \
    --trigger-location=[REGION]
```

### 7. Test function

```bash
# Download test image
curl -o map.jpg https://storage.googleapis.com/cloud-training/gsp315/map.jpg

# Upload to bucket
gcloud storage cp map.jpg gs://[BUCKET_NAME]/

# Check bucket for thumbnail (should appear as map_64x64_thumbnail.jpg)
gcloud storage ls gs://[BUCKET_NAME]/
```

---

## Task 4: Remove Previous Cloud Engineer

### 1. List current IAM members

```bash
gcloud projects get-iam-policy $(gcloud config get-value project) \
    --format="table(bindings.members,bindings.role)"
```

### 2. Remove the viewer role user

```bash
gcloud projects remove-iam-policy-binding $(gcloud config get-value project) \
    --member="user:[PREVIOUS_ENGINEER_EMAIL]" \
    --role="roles/viewer"
```

---

## Verification Checklist

- [ ] Bucket created in correct region
- [ ] Pub/Sub topic created
- [ ] Function deployed with 2nd generation
- [ ] Function uses Node.js 22
- [ ] Function entry point matches function name
- [ ] Function trigger is Cloud Storage with correct bucket
- [ ] Function creates thumbnails when image uploaded
- [ ] Previous engineer removed from project

---

## Common Issues

**Error: "Could not authenticate 'service-XXX@gcf-admin-robot.iam.gserviceaccount.com': Not found"**
- This means APIs aren't enabled yet
- Run the API enablement commands from Step 4 above
- Wait 10-30 seconds, then retry deployment

**Error: "Permission 'storage.buckets.get' denied" on bucket validation**
- The Eventarc service account needs bucket permissions
- Run the permission grant commands from Step 5 above
- Then retry the function deployment

**"Permission denied" error:**
- Wait 2-3 minutes for permissions to propagate
- Approve all API enablement and role grant requests during deployment

**Thumbnail not appearing:**
- Wait a few minutes
- Refresh bucket page
- Check function logs: `gcloud functions logs read [FUNCTION_NAME] --region=[REGION]`

**Trigger not working:**
- Check function Triggers tab in Console
- Ensure trigger shows Cloud Storage with correct bucket name
- If missing, redeploy function or add trigger via Console

