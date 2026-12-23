#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'USAGE'
Usage: scripts/up.sh [-y] [--no-wait]

  -y, --yes    apply without confirmation
  --no-wait    do not wait for the backend health check

Environment: PG_CONN_STR, TF_VAR_state_passphrase, VERCEL_API_TOKEN
USAGE
}

APPLY_ARGS=()
WAIT=true
for arg in "$@"; do
  case "$arg" in
    -y | --yes) APPLY_ARGS+=(-auto-approve) ;;
    --no-wait) WAIT=false ;;
    -h | --help)
      usage
      exit 0
      ;;
    *)
      usage >&2
      exit 2
      ;;
  esac
done

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENV_DIR="$REPO_ROOT/envs/lab"
LAMBDAS_REPO="$(dirname "$REPO_ROOT")/golden-oddjobs-lambdas"

step() { printf '\n\033[1m==> %s\033[0m\n' "$*"; }
fail() {
  printf '\033[31mError:\033[0m %s\n' "$*" >&2
  exit 1
}

step "Checking prerequisites"
for cmd in tofu aws git curl; do
  command -v "$cmd" >/dev/null || fail "'$cmd' not found in PATH"
done
[ -n "${PG_CONN_STR:-}" ] || fail "PG_CONN_STR is not set"
[ -n "${TF_VAR_state_passphrase:-}" ] || fail "TF_VAR_state_passphrase is not set"
[ -f "$ENV_DIR/terraform.tfvars" ] || fail "envs/lab/terraform.tfvars not found"
# The pg backend relies on advisory locks, which the transaction pooler does not support.
case "$PG_CONN_STR" in
  *":6543/"*) fail "PG_CONN_STR must use the session pooler (port 5432)" ;;
esac
if grep -Eq '^[[:space:]]*manage_vercel[[:space:]]*=[[:space:]]*false' "$ENV_DIR/terraform.tfvars"; then
  # The provider validates the token format even when it manages no resources.
  export VERCEL_API_TOKEN="${VERCEL_API_TOKEN:-000000000000000000000000}"
elif [ -z "${VERCEL_API_TOKEN:-}" ]; then
  fail "VERCEL_API_TOKEN is not set"
fi

account=$(aws sts get-caller-identity --query Account --output text 2>/dev/null) ||
  fail "no valid AWS credentials"
echo "AWS account: $account"

step "Updating Lambda sources"
if [ -d "$LAMBDAS_REPO/.git" ]; then
  git -C "$LAMBDAS_REPO" pull --ff-only
else
  git clone https://github.com/golden-oddjobs/golden-oddjobs-lambdas.git "$LAMBDAS_REPO"
fi

step "Applying infrastructure"
tofu -chdir="$ENV_DIR" init -input=false
tofu -chdir="$ENV_DIR" apply -input=false ${APPLY_ARGS[@]+"${APPLY_ARGS[@]}"}

if [ "$WAIT" = true ]; then
  health_url="$(tofu -chdir="$ENV_DIR" output -raw api_endpoint)/api/health"
  step "Waiting for $health_url"
  ready=false
  for _ in $(seq 1 100); do
    if [ "$(curl -s -o /dev/null -w '%{http_code}' "$health_url" || true)" = "200" ]; then
      ready=true
      break
    fi
    sleep 15
  done
  [ "$ready" = true ] || fail "the backend did not become healthy in 25 minutes"
fi

step "Done"
tofu -chdir="$ENV_DIR" output
