#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
# shellcheck source=lib/common.sh
source "${SCRIPT_DIR}/lib/common.sh"

usage() {
  cat <<'USAGE'
Usage: verify.sh [--json] [--check NAME] [--list] [--timeout SECONDS] [--help]

Run project-declared validation commands (no install, no config mutation).

Checks (run when available): lint, typecheck, test, build, format:check
  Aliases: format -> format:check, fmt -> format:check, types -> typecheck

Options:
  --check NAME       Run a single check (can be repeated).
  --list             List detected checks and exit.
  --json             Emit a single JSON object to stdout (diagnostics to stderr).
  --timeout SECONDS  Per-check timeout in seconds (default: 600).
  --help             Show this help.

Exit codes:
  0  all requested checks passed
  1  one or more checks failed or errored
  2  usage error
  3  precondition failure (not a supported project / missing runtime)
USAGE
}

requested_checks=()
list_only=0
timeout_seconds=600

while [[ $# -gt 0 ]]; do
  case "$1" in
    --json) json_mode=1; shift ;;
    --list) list_only=1; shift ;;
    --check)
      [[ $# -ge 2 ]] || usage_error "missing value for --check" "$(usage)"
      requested_checks+=("$2"); shift 2 ;;
    --timeout)
      [[ $# -ge 2 ]] || usage_error "missing value for --timeout" "$(usage)"
      timeout_seconds="$2"; shift 2 ;;
    --help|-h) usage; exit 0 ;;
    *) usage_error "unknown argument: $1" "$(usage)" ;;
  esac
done

if ! [[ "${timeout_seconds}" =~ ^[0-9]+$ ]] || [[ "${timeout_seconds}" -lt 1 || "${timeout_seconds}" -gt 3600 ]]; then
  usage_error "--timeout must be an integer between 1 and 3600" "$(usage)"
fi

cd_repo_root

# Detect checks from root package.json. Only real commands.
root_pkg="${repo_root}/package.json"
if [[ ! -f "${root_pkg}" ]]; then
  if [[ ${json_mode} -eq 1 ]]; then
    printf '{"status":"error","message":"no package.json found at repository root"}\n'
  else
    die "${EXIT_PRECONDITION}" "no package.json found at repository root"
  fi
  exit "${EXIT_PRECONDITION}"
fi

normalize_name() {
  case "$1" in
    format|fmt) printf 'format:check' ;;
    types) printf 'typecheck' ;;
    *) printf '%s' "$1" ;;
  esac
}

# Known check order
known_order=(lint typecheck test build format:check)

declare -A check_cmd=()
declare -A check_source=()
for name in "${known_order[@]}"; do
  cmd_str="$(pkg_script_command "${root_pkg}" "${name}")"
  if [[ -n "${cmd_str}" ]]; then
    check_cmd["${name}"]="bun run ${name}"
    check_source["${name}"]="package.json:scripts.${name}"
  fi
done

# De-duplicate: note if verify exists (informational) but don't run it as a check here
# to avoid duplicate executions (verify itself runs build+quality checks).
verify_cmd="$(pkg_script_command "${root_pkg}" "verify")"

available_names=()
for name in "${known_order[@]}"; do
  if [[ -n "${check_cmd[${name}]:-}" ]]; then
    available_names+=("${name}")
  fi
done

if [[ ${list_only} -eq 1 ]]; then
  if [[ ${json_mode} -eq 1 ]]; then
    printf '{"status":"ok","availableChecks":'
    json_array_from_args "${available_names[@]+"${available_names[@]}"}"
    printf ',"verifyScript":%s}\n' "$(json_escape_or_null "${verify_cmd}")"
  else
    printf 'Available checks:\n'
    for name in "${available_names[@]+"${available_names[@]}"}"; do
      printf '  - %s (%s)\n' "${name}" "${check_source[${name}]}"
    done
    if [[ ${#available_names[@]} -eq 0 ]]; then
      printf '  - (none detected)\n'
    fi
    if [[ -n "${verify_cmd}" ]]; then
      printf 'Note: package.json also defines "verify" (%s). Use specific --check names to avoid duplicate runs.\n' "${verify_cmd}" >&2
    fi
  fi
  exit 0
fi

# Resolve requested checks.
checks_to_run=()
if [[ ${#requested_checks[@]} -eq 0 ]]; then
  checks_to_run=("${available_names[@]+"${available_names[@]}"}")
else
  for req in "${requested_checks[@]}"; do
    norm="$(normalize_name "${req}")"
    # Validate known name
    case "${norm}" in
      lint|typecheck|test|build|format:check) ;;
      *) usage_error "unknown check: ${req} (supported: lint, typecheck, test, build, format:check)" "$(usage)" ;;
    esac
    # Avoid duplicates
    already=0
    for c in "${checks_to_run[@]+"${checks_to_run[@]}"}"; do
      [[ "${c}" == "${norm}" ]] && already=1
    done
    [[ ${already} -eq 0 ]] && checks_to_run+=("${norm}")
  done
fi

if [[ ${#checks_to_run[@]} -eq 0 ]]; then
  if [[ ${json_mode} -eq 1 ]]; then
    printf '{"status":"no_checks","message":"no validation checks detected","checks":[]}\n'
  else
    log "no validation checks detected"
  fi
  exit "${EXIT_PRECONDITION}"
fi

# Ensure bun exists when commands use bun.
needs_bun=0
for name in "${checks_to_run[@]}"; do
  c="${check_cmd[${name}]:-}"
  if [[ "${c}" == bun\ * ]]; then needs_bun=1; fi
done
if [[ ${needs_bun} -eq 1 ]] && ! require_cmd bun; then
  if [[ ${json_mode} -eq 1 ]]; then
    printf '{"status":"error","message":"bun is required but not found on PATH","checks":[]}\n'
  else
    die "${EXIT_PRECONDITION}" "bun is required but not found on PATH"
  fi
  exit "${EXIT_PRECONDITION}"
fi

overall_status="passed"
results_json="["
rfirst=1

run_one_check() {
  local name="$1"
  local cmd_str="${check_cmd[${name}]:-}"
  local source="${check_source[${name}]:-}"
  local status="skipped"
  local exit_code=0
  local duration_ms=0

  if [[ -z "${cmd_str}" ]]; then
    status="unavailable"
    exit_code=127
    if [[ ${json_mode} -eq 0 ]]; then
      printf '\n==> %s: UNAVAILABLE (no detected command)\n' "${name}"
    else
      printf '%s: UNAVAILABLE (no detected command)\n' "${name}" >&2
    fi
  else
    if [[ ${json_mode} -eq 0 ]]; then
      printf '\n==> %s: running (%s)\n' "${name}" "${cmd_str}"
    else
      printf '%s: running (%s)\n' "${name}" "${cmd_str}" >&2
    fi

    local start end
    start="$(python3 -c 'import time; print(int(time.time()*1000))' 2>/dev/null || date +%s%3N)"
    set +e
    if [[ ${json_mode} -eq 1 ]]; then
      # Keep stdout clean for JSON: send command stdout to stderr.
      run_with_timeout "${timeout_seconds}s" bun run "${name}" 1>&2
      exit_code=$?
    else
      run_with_timeout "${timeout_seconds}s" bun run "${name}"
      exit_code=$?
    fi
    set -e
    end="$(python3 -c 'import time; print(int(time.time()*1000))' 2>/dev/null || date +%s%3N)"
    if [[ "${start}" =~ ^[0-9]+$ && "${end}" =~ ^[0-9]+$ ]]; then
      duration_ms=$((end - start))
    fi

    if [[ ${exit_code} -eq 0 ]]; then
      status="passed"
      if [[ ${json_mode} -eq 0 ]]; then printf '==> %s: PASSED\n' "${name}"; else printf '%s: PASSED\n' "${name}" >&2; fi
    elif [[ ${exit_code} -eq 124 ]]; then
      status="timeout"
      overall_status="failed"
      if [[ ${json_mode} -eq 0 ]]; then printf '==> %s: TIMEOUT after %ss\n' "${name}" "${timeout_seconds}"; else printf '%s: TIMEOUT after %ss\n' "${name}" "${timeout_seconds}" >&2; fi
    else
      status="failed"
      overall_status="failed"
      if [[ ${json_mode} -eq 0 ]]; then printf '==> %s: FAILED (exit %s)\n' "${name}" "${exit_code}"; else printf '%s: FAILED (exit %s)\n' "${name}" "${exit_code}" >&2; fi
    fi
  fi

  if [[ ${rfirst} -eq 0 ]]; then results_json+=","; fi
  results_json+="{\"name\":$(json_escape "${name}"),\"status\":$(json_escape "${status}"),\"exitCode\":${exit_code},\"durationMs\":${duration_ms},\"command\":$(json_escape_or_null "${cmd_str}"),\"source\":$(json_escape_or_null "${source}")}"
  rfirst=0
}

for name in "${checks_to_run[@]}"; do
  run_one_check "${name}"
done

results_json+="]"

# Summary
if [[ ${json_mode} -eq 1 ]]; then
  printf '{"status":%s,"timeoutSeconds":%s,"checks":%s}\n' "$(json_escape "${overall_status}")" "${timeout_seconds}" "${results_json}"
else
  printf '\n%s\n' "Summary:"
  for name in "${checks_to_run[@]}"; do
    # Recompute status not stored; print simple line from last run is already above.
    :
  done
  printf 'Overall: %s\n' "${overall_status}"
fi

if [[ "${overall_status}" == "passed" ]]; then
  exit 0
fi
exit 1
