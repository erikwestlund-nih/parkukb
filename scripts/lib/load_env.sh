#!/usr/bin/env bash
# Load project-wide defaults from .env if present.

set -a
if [[ -f "${PROJECT_ROOT}/.env" ]]; then
  # shellcheck disable=SC1090
  source "${PROJECT_ROOT}/.env"
fi
set +a
