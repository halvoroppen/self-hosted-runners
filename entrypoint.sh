#!/usr/bin/env bash
set -e

# Compose restarts this container in place; clear the local marker so it can register again.
trap 'rm -f .runner' EXIT

RUNNER_NAME_PREFIX="${RUNNER_NAME_PREFIX:-ubuntu}"
RUNNER_LABELS="${RUNNER_LABELS:-}"
RUNNER_NAME="${RUNNER_NAME_PREFIX}-$(hostname)"
LABELS="self-hosted,linux,x64"
if [ -n "${RUNNER_LABELS}" ]; then
  LABELS="${LABELS},${RUNNER_LABELS}"
fi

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
  --name "${RUNNER_NAME}" \
  --labels "${LABELS}" \
  --ephemeral \
  --unattended \
  --replace

# Execute one job; GitHub deregisters this ephemeral runner when the job finishes.
./run.sh
