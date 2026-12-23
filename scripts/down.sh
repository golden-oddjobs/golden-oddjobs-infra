#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENV_DIR="$REPO_ROOT/envs/lab"

: "${PG_CONN_STR:?PG_CONN_STR is not set}"
: "${TF_VAR_state_passphrase:?TF_VAR_state_passphrase is not set}"
# The provider validates the token format even when it manages no resources.
export VERCEL_API_TOKEN="${VERCEL_API_TOKEN:-000000000000000000000000}"

tofu -chdir="$ENV_DIR" init -input=false
tofu -chdir="$ENV_DIR" destroy -input=false
