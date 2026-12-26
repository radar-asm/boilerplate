#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
# shellcheck source=lib/common.sh
source "${SCRIPT_DIR}/lib/common.sh"

usage() {
  cat <<'USAGE'
Usage: environment.sh [--json] [--ports] [--processes] [--help]

Inspect local execution environment (read-only). Does NOT print environment
variable values.

Options:
  --json        Emit a single JSON object to stdout.
  --ports       Include listening port information (best effort).
  --processes   Include relevant running process summary (best effort).
  --help        Show this help.

Exit codes:
  0  success
  2  usage error
USAGE
}

show_ports=0
show_processes=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --json) json_mode=1; shift ;;
    --ports) show_ports=1; shift ;;
    --processes) show_processes=1; shift ;;
    --help|-h) usage; exit 0 ;;
    *) usage_error "unknown argument: $1" "$(usage)" ;;
  esac
done

cd_repo_root

os_name="$(uname -s 2>/dev/null || echo unknown)"
os_release="$(uname -r 2>/dev/null || echo unknown)"
arch="$(uname -m 2>/dev/null || echo unknown)"

version_of() {
  local cmd="$1"
  shift || true
  if ! require_cmd "${cmd}"; then
    printf 'not found'
    return 0
  fi
  local out
  out="$("$cmd" "$@" 2>/dev/null | head -n 1 || true)"
  if [[ -z "${out}" ]]; then
    printf 'installed (version unavailable)'
  else
    printf '%s' "${out}"
  fi
}

# Tools to report (name:command:args...)
tool_specs=(
  "bash:bash:--version"
  "git:git:--version"
  "bun:bun:--version"
  "node:node:--version"
  "npm:npm:--version"
  "python3:python3:--version"
  "rg:rg:--version"
  "jq:jq:--version"
  "gitleaks:gitleaks:version"
  "shellcheck:shellcheck:--version"
  "docker:docker:--version"
  "curl:curl:--version"
)

missing_tools=()
tool_json="["
tfirst=1
tool_lines=()

for spec in "${tool_specs[@]}"; do
  IFS=':' read -r label cmd arg1 <<< "${spec}"
  present=0
  ver="not found"
  if require_cmd "${cmd}"; then
    present=1
    ver="$(version_of "${cmd}" "${arg1}")"
  else
    missing_tools+=("${cmd}")
  fi
  tool_lines+=("${label}|${present}|${ver}")
  if [[ ${tfirst} -eq 0 ]]; then tool_json+=","; fi
  tool_json+="{\"name\":$(json_escape "${label}"),\"present\":$(json_bool "${present}"),\"version\":$(json_escape "${ver}")}"
  tfirst=0
done
tool_json+="]"

# Project-relevant signals (no env values)
project_signals=()
[[ -f "${repo_root}/.bun-version" ]] && project_signals+=(".bun-version=$(trim "$(cat "${repo_root}/.bun-version")")")
[[ -f "${repo_root}/package.json" ]] && project_signals+=("package.json=present")
[[ -f "${repo_root}/bun.lock" ]] && project_signals+=("bun.lock=present")
[[ -d "${repo_root}/node_modules" ]] && project_signals+=("node_modules=present") || project_signals+=("node_modules=missing")

ports_json="[]"
ports_lines=()
if [[ ${show_ports} -eq 1 ]]; then
  if require_cmd ss; then
    while IFS= read -r line || [[ -n "${line}" ]]; do
      [[ -n "${line}" ]] && ports_lines+=("${line}")
    done < <(ss -ltnpH 2>/dev/null | head -n 50 || true)
  elif require_cmd lsof; then
    while IFS= read -r line || [[ -n "${line}" ]]; do
      [[ -n "${line}" ]] && ports_lines+=("${line}")
    done < <(lsof -nP -iTCP -sTCP:LISTEN 2>/dev/null | head -n 50 || true)
  elif require_cmd netstat; then
    while IFS= read -r line || [[ -n "${line}" ]]; do
      [[ -n "${line}" ]] && ports_lines+=("${line}")
    done < <(netstat -ltnp 2>/dev/null | head -n 50 || true)
  else
    ports_lines+=("no supported port-inspection tool found (ss/lsof/netstat)")
  fi
  ports_json="$(printf '%s\n' "${ports_lines[@]+"${ports_lines[@]}"}" | sed '/^$/d' | json_array_from_lines)"
fi

processes_json="[]"
process_lines=()
if [[ ${show_processes} -eq 1 ]]; then
  # Show only a small, relevant subset; no env vars.
  if require_cmd ps; then
    while IFS= read -r line || [[ -n "${line}" ]]; do
      [[ -n "${line}" ]] && process_lines+=("${line}")
    done < <(ps -eo pid,comm,args --sort=comm 2>/dev/null | { grep -E '(bun|node|next|postgres|redis|docker|nginx)' || true; } | { grep -v 'grep' || true; } | head -n 50 || true)
  fi
  processes_json="$(printf '%s\n' "${process_lines[@]+"${process_lines[@]}"}" | sed '/^$/d' | json_array_from_lines)"
fi

missing_json="$(printf '%s\n' "${missing_tools[@]+"${missing_tools[@]}"}" | sed '/^$/d' | json_array_from_lines)"
signals_json="$(printf '%s\n' "${project_signals[@]+"${project_signals[@]}"}" | sed '/^$/d' | json_array_from_lines)"

if [[ ${json_mode} -eq 1 ]]; then
  printf '{'
  printf '"status":"ok","root":%s,' "$(json_escape "${repo_root}")"
  printf '"os":{"name":%s,"release":%s,"arch":%s},' "$(json_escape "${os_name}")" "$(json_escape "${os_release}")" "$(json_escape "${arch}")"
  printf '"tools":%s,' "${tool_json}"
  printf '"missingTools":%s,' "${missing_json}"
  printf '"projectSignals":%s,' "${signals_json}"
  printf '"ports":%s,' "${ports_json}"
  printf '"processes":%s' "${processes_json}"
  printf '}\n'
  exit 0
fi

print_kv "Root" "${repo_root}"
print_kv "OS" "${os_name} ${os_release} (${arch})"
printf '\n%s\n' "Tools:"
for line in "${tool_lines[@]}"; do
  IFS='|' read -r label present ver <<< "${line}"
  if [[ "${present}" == "1" ]]; then
    printf '  - %s: %s\n' "${label}" "${ver}"
  else
    printf '  - %s: not found\n' "${label}"
  fi
done

printf '\n%s\n' "Missing tools:"
if [[ ${#missing_tools[@]} -eq 0 ]]; then
  printf '  - (none)\n'
else
  for m in "${missing_tools[@]}"; do printf '  - %s\n' "$m"; done
fi

printf '\n%s\n' "Project signals:"
for s in "${project_signals[@]}"; do printf '  - %s\n' "$s"; done

if [[ ${show_ports} -eq 1 ]]; then
  printf '\n%s\n' "Listening ports (best effort):"
  if [[ ${#ports_lines[@]} -eq 0 ]]; then printf '  - (none found / not available)\n'; else
    for p in "${ports_lines[@]}"; do printf '  %s\n' "$p"; done
  fi
fi

if [[ ${show_processes} -eq 1 ]]; then
  printf '\n%s\n' "Relevant processes (best effort):"
  if [[ ${#process_lines[@]} -eq 0 ]]; then printf '  - (none matched)\n'; else
    for p in "${process_lines[@]}"; do printf '  %s\n' "$p"; done
  fi
fi

printf '\n%s\n' "Note: environment variable values are intentionally not displayed."
