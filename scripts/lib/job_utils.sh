#!/usr/bin/env bash
# Common helpers shared by job launcher scripts.
# Assumes PROJECT_ROOT and DRY_RUN variables are defined by caller.

set -euo pipefail

COLOR_GREEN="${COLOR_GREEN:-\033[0;32m}"
COLOR_CYAN="${COLOR_CYAN:-\033[0;36m}"
COLOR_YELLOW="${COLOR_YELLOW:-\033[1;33m}"
COLOR_RED="${COLOR_RED:-\033[0;31m}"
COLOR_RESET="${COLOR_RESET:-\033[0m}"

print_header() {
  local title="$1"
  echo -e "${COLOR_GREEN}================================================================${COLOR_RESET}"
  echo -e "${COLOR_GREEN}${title}${COLOR_RESET}"
  echo -e "${COLOR_GREEN}================================================================${COLOR_RESET}"
}

print_field() {
  local label="$1"
  local value="$2"
  printf "%b%-14s%b %s\n" "${COLOR_CYAN}" "${label}:" "${COLOR_RESET}" "${value}"
}

require_virtualenv() {
  if [[ -n "${VIRTUAL_ENV:-}" ]]; then
    return 0
  fi

  if [[ -f "${PROJECT_ROOT}/.venv/bin/activate" ]]; then
    # shellcheck disable=SC1091
    source "${PROJECT_ROOT}/.venv/bin/activate"
  fi

  if [[ -z "${VIRTUAL_ENV:-}" ]]; then
    echo -e "${COLOR_RED}ERROR:${COLOR_RESET} Virtual environment not activated."
    echo "Please run: source .venv/bin/activate"
    exit 1
  fi
}

require_dx_cli() {
  if ! command -v dx >/dev/null 2>&1; then
    echo -e "${COLOR_RED}ERROR:${COLOR_RESET} dx command not found. Install DNAnexus dx-toolkit in the venv."
    exit 1
  fi
}

require_dx_login() {
  if ! dx whoami >/dev/null 2>&1; then
    echo -e "${COLOR_RED}ERROR:${COLOR_RESET} Not logged in to DNAnexus."
    echo "Please run: dx login"
    exit 1
  fi
}

run_command() {
  echo -e "${COLOR_YELLOW}+ $*${COLOR_RESET}"
  if [[ "${DRY_RUN:-false}" == "true" ]]; then
    echo -e "${COLOR_YELLOW}[dry-run] command skipped${COLOR_RESET}"
    return 0
  fi
  "$@"
}

ensure_logs_dir() {
  mkdir -p "${PROJECT_ROOT}/scripts/logs"
}

print_applet_version() {
  local applet_path="$1"
  if ! command -v dx >/dev/null 2>&1; then
    return 0
  fi
  local describe_json
  if ! describe_json=$(dx describe "$applet_path" --json 2>/dev/null); then
    return 0
  fi
  local version
  version=$(python3 - <<'PY' 2>/dev/null <<<"$describe_json"
import json,sys
try:
    data=json.load(sys.stdin)
    print(data.get("version","unknown"))
except Exception:
    pass
PY
)
  if [[ -n "$version" ]]; then
    echo -e "${COLOR_CYAN}Applet${COLOR_RESET} ${applet_path} version: ${version}"
  fi
}
