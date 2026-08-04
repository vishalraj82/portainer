#!/usr/bin/env bash
#
# Bring up all (or a subset of) the docker-compose stacks in this repo, in
# dependency order. See ./start-all.sh --help for usage.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

# Fixed dependency order:
# - docker-socket-proxy must be first: it owns the docker-socket-access
#   network that beszel, homepage, portracker and portainer all attach to.
# - mysql must come before nginx-proxy-manager, which stores its config there.
STACKS=(
  docker-socket-proxy
  portainer
  mysql
  nginx-proxy-manager
  postgresql
  adguard
  bentopdf
  beszel
  homepage
  ollama-open-webui
  omnitool
  portracker
  speedtest
  stirling-pdf
)

NEEDS_SOCKET_PROXY=(beszel homepage portracker portainer)

usage() {
  cat <<EOF
Usage: $(basename "$0") [options]

Starts every stack's docker-compose.yml in dependency order:
  ${STACKS[*]}

Options:
  --no-portainer          Skip the portainer stack (shorthand for --skip portainer)
  --skip <name>[,<name>]  Comma-separated stack(s) to exclude (repeatable)
  --only <name>[,<name>]  Comma-separated stack(s) to run exclusively (repeatable)
  -h, --help              Show this help text

--skip and --only are mutually exclusive.

Examples:
  $(basename "$0")
  $(basename "$0") --no-portainer
  $(basename "$0") --skip mysql,nginx-proxy-manager --no-portainer
  $(basename "$0") --only beszel,homepage
EOF
}

contains() {
  local needle="$1"; shift
  local item
  for item in "$@"; do
    [[ "$item" == "$needle" ]] && return 0
  done
  return 1
}

skip_list=()
only_list=()
no_portainer=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --no-portainer)
      no_portainer=1
      shift
      ;;
    --skip)
      [[ $# -ge 2 ]] || { echo "error: --skip requires an argument" >&2; exit 1; }
      IFS=',' read -r -a parts <<< "$2"
      skip_list+=("${parts[@]}")
      shift 2
      ;;
    --only)
      [[ $# -ge 2 ]] || { echo "error: --only requires an argument" >&2; exit 1; }
      IFS=',' read -r -a parts <<< "$2"
      only_list+=("${parts[@]}")
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "error: unknown option '$1'" >&2
      usage >&2
      exit 1
      ;;
  esac
done

if [[ ${#skip_list[@]} -gt 0 && ${#only_list[@]} -gt 0 ]]; then
  echo "error: --skip and --only are mutually exclusive" >&2
  exit 1
fi

if [[ $no_portainer -eq 1 ]]; then
  skip_list+=(portainer)
fi

# Validate every name passed in actually corresponds to a known stack.
for name in "${skip_list[@]}" "${only_list[@]}"; do
  if ! contains "$name" "${STACKS[@]}"; then
    echo "error: unknown stack '$name' (valid stacks: ${STACKS[*]})" >&2
    exit 1
  fi
done

selected=()
for stack in "${STACKS[@]}"; do
  if [[ ${#only_list[@]} -gt 0 ]] && ! contains "$stack" "${only_list[@]}"; then
    continue
  fi
  if contains "$stack" "${skip_list[@]}"; then
    continue
  fi
  selected+=("$stack")
done

if [[ ${#selected[@]} -eq 0 ]]; then
  echo "error: no stacks left to start after applying --skip/--only" >&2
  exit 1
fi

if ! contains docker-socket-proxy "${selected[@]}"; then
  for dep in "${NEEDS_SOCKET_PROXY[@]}"; do
    if contains "$dep" "${selected[@]}"; then
      echo "warning: docker-socket-proxy is excluded but '$dep' depends on it and the docker-socket-access network. Make sure it's already running, or this stack may fail to start." >&2
    fi
  done
fi

for stack in "${selected[@]}"; do
  echo "==> Starting $stack"
  (cd "$SCRIPT_DIR/$stack" && docker compose up -d)
done

echo "==> Done. Started: ${selected[*]}"
