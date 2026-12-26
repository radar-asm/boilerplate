#!/usr/bin/env bash

# Shared helpers for scripts/*.sh. Sourced, not executed.

set -euo pipefail

COMMON_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
SCRIPTS_DIR="$(cd -- "${COMMON_DIR}/.." && pwd -P)"

# Exit codes
readonly EXIT_OK=0
readonly EXIT_USAGE=2
readonly EXIT_PRECONDITION=3
readonly EXIT_NOT_FOUND=4
readonly EXIT_FAILED=1

json_mode=0
script_name="$(basename -- "${0}")"

log() {
  printf '%s: %s\n' "${script_name}" "$*" >&2
}

warn() {
  printf '%s: warning: %s\n' "${script_name}" "$*" >&2
}

die() {
  local code="$1"
  shift
  log "$*"
  exit "${code}"
}

usage_error() {
  local message="$1"
  local usage_text="$2"
  log "${message}"
  printf '%s\n' "${usage_text}" >&2
  exit "${EXIT_USAGE}"
}

require_cmd() {
  local cmd="$1"
  if ! command -v "${cmd}" >/dev/null 2>&1; then
    return 1
  fi
  return 0
}

resolve_repo_root() {
  # Always resolve repo root relative to the script location (SCRIPTS_DIR/..),
  # without walking up into parent directories when invoked from a temp dir.
  local root
  root="$(cd -- "${SCRIPTS_DIR}/.." && pwd -P)"
  printf '%s\n' "${root}"
}

repo_root="$(resolve_repo_root)"

cd_repo_root() {
  cd -- "${repo_root}"
}

json_escape() {
  local value="$1"
  if require_cmd python3; then
    python3 -c 'import json,sys; print(json.dumps(sys.argv[1]))' "${value}"
    return 0
  fi
  # Minimal fallback: escape backslashes, quotes and control chars.
  value=${value//\\/\\\\}
  value=${value//\"/\\\"}
  value=${value//$'\n'/\\n}
  value=${value//$'\r'/\\r}
  value=${value//$'\t'/\\t}
  printf '"%s"' "${value}"
}

json_escape_or_null() {
  local v="${1:-}"
  if [[ -z "${v}" ]]; then
    printf 'null'
  else
    json_escape "${v}"
  fi
}

json_array_from_lines() {
  local first=1
  local line
  printf '['
  while IFS= read -r line || [[ -n "${line}" ]]; do
    if [[ ${first} -eq 0 ]]; then
      printf ','
    fi
    json_escape "${line}"
    first=0
  done
  printf ']'
}

json_array_from_args() {
  local first=1
  local item
  printf '['
  for item in "$@"; do
    if [[ ${first} -eq 0 ]]; then
      printf ','
    fi
    json_escape "${item}"
    first=0
  done
  printf ']'
}

run_with_timeout() {
  local timeout_seconds="$1"
  shift
  if require_cmd timeout; then
    timeout --kill-after=5s "${timeout_seconds}" "$@"
    return $?
  fi
  "$@"
}

is_git_repo() {
  require_cmd git && [[ -d "${repo_root}/.git" ]] && git -C "${repo_root}" rev-parse --is-inside-work-tree >/dev/null 2>&1
}

path_exists() {
  local p="$1"
  [[ -e "${repo_root}/${p}" ]]
}

print_kv() {
  local key="$1"
  local value="$2"
  printf '%-24s %s\n' "${key}:" "${value}"
}

trim() {
  local s="$1"
  s="${s#${s%%[![:space:]]*}}"
  s="${s%${s##*[![:space:]]}}"
  printf '%s' "${s}"
}

# Read a top-level package.json script name -> command. Prints empty if missing.
pkg_script_command() {
  local pkg="$1"
  local name="$2"
  if [[ ! -f "${pkg}" ]]; then
    return 0
  fi
  if require_cmd python3; then
    python3 - "${pkg}" "${name}" <<'PY'
import json, sys
path, name = sys.argv[1], sys.argv[2]
try:
    data = json.load(open(path))
except Exception:
    sys.exit(0)
scripts = data.get('scripts') or {}
cmd = scripts.get(name)
if isinstance(cmd, str) and cmd.strip():
    print(cmd)
PY
    return 0
  fi
  return 0
}

has_pkg_script() {
  local pkg="$1"
  local name="$2"
  local cmd
  cmd="$(pkg_script_command "${pkg}" "${name}")"
  [[ -n "${cmd}" ]]
}

json_bool() {
  if [[ "$1" == "1" || "$1" == "true" ]]; then
    printf 'true'
  else
    printf 'false'
  fi
}
