#!/usr/bin/env bash
set -e

# Compose restarts this container in place; clear the local marker so it can register again.
trap 'rm -f .runner' EXIT

# Fetch a fresh single-use registration token from GitHub
REG_TOKEN=$(curl -sX POST \
  -H "Accept: application/vnd.github+json" \
  -H "Authorization: Bearer ${GITHUB_PAT}" \
  "https://api.github.com/repos/${REPO_OWNER}/${REPO_NAME}/actions/runners/registration-token" \
  | jq -r .token)

if [ -z "$REG_TOKEN" ] || [ "$REG_TOKEN" = "null" ]; then
  echo "Failed to get registration token. Check GITHUB_PAT permissions."
  exit 1
fi

# Register as an ephemeral runner
./config.sh \
  --url "https://github.com/${REPO_OWNER}/${REPO_NAME}" \
  --token "${REG_TOKEN}" \
  --name "ubuntu-$(hostname)" \
  --labels "self-hosted,linux,x64" \
  --ephemeral \
  --unattended \
  --replace

# Execute one job; GitHub deregisters this ephemeral runner when the job finishes.
./run.sh
