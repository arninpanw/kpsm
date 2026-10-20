#!/usr/bin/env bash
set -e

# Configurable Variables
CORTEX_FQDN="${CORTEX_FQDN}"          # e.g. https://api-yourtenant.xdr.paloaltonetworks.com
API_KEY_ID="${CORTEX_API_KEY_ID}"
API_KEY="${CORTEX_API_KEY}"
IMAGE_NAME="my-app:latest"
BASE_DOCKERFILE="Dockerfile"
OUTPUT_DOCKERFILE="Dockerfile.cortex"

echo "=== Fetching Cortex XDR Container-Embedded Agent Snippet ==="

# Generate authorization headers according to Cortex API requirements
AUTH_HEADERS=(
  -H "x-xdr-auth-id: ${API_KEY_ID}"
  -H "Authorization: ${API_KEY}"
  -H "Content-Type: application/json"
)

# Request the installation package snippet/URL for CaaS / Container Embedded
RESPONSE=$(curl -s -X POST "${CORTEX_FQDN}/public_v1/installers/get_installer_download_url/" \
  "${AUTH_HEADERS[@]}" \
  -d '{
    "request_data": {
      "package_type": "caas",
      "deployment_type": "container_embedded"
    }
  }')

# Extract download URL or instructions (adjust field based on API payload response)
DOWNLOAD_URL=$(echo "$RESPONSE" | jq -r '.reply.download_url')

if [ -z "$DOWNLOAD_URL" ] || [ "$DOWNLOAD_URL" == "null" ]; then
  echo "Error: Failed to retrieve Cortex XDR installer URL."
  echo "Response: $RESPONSE"
  exit 1
fi

echo "=== Injecting Cortex XDR Agent into Dockerfile ==="

# Download the Cortex-provided Dockerfile snippet / instructions
curl -sSL "$DOWNLOAD_URL" -o cortex_snippet.Dockerfile

# Combine base Dockerfile with the Cortex embedded instructions
cat "$BASE_DOCKERFILE" cortex_snippet.Dockerfile > "$OUTPUT_DOCKERFILE"

echo "=== Building Container Image with Embedded XDR Agent ==="
docker build -f "$OUTPUT_DOCKERFILE" -t "$IMAGE_NAME" .

echo "=== Cleaning Up Temporary Files ==="
rm -f cortex_snippet.Dockerfile "$OUTPUT_DOCKERFILE"

echo "Build complete: $IMAGE_NAME"
