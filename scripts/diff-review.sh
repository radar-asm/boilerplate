#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
# shellcheck source=lib/common.sh
source "${SCRIPT_DIR}/lib/common.sh"

usage() {
  cat <<'USAGE'
Usage: diff-review.sh [--json] [--base REF] [--scope PATH] [--max-diff-lines N] [--help]

Inspect working-tree changes and report review findings (read-only).

Options:
  --json              Emit a single JSON object to stdout.
  --base REF          Base ref for unexpected-change context (optional).
  --scope PATH        Declared scope path (repeatable). Changes outside scope
                      are reported as out-of-scope findings.
  --max-diff-lines N  Max diff lines to include per section (default: 400).
  --help              Show this help.

Exit codes:
  0  success (findings reported in output)
  2  usage error
  3  precondition failure (not a git repo)
USAGE
}

base_ref=""
max_diff_lines=400
declare -a scopes=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    --json) json_mode=1; shift ;;
    --base)
      [[ $# -ge 2 ]] || usage_error "missing value for --base" "$(usage)"
      base_ref="$2"; shift 2 ;;
    --scope)
      [[ $# -ge 2 ]] || usage_error "missing value for --scope" "$(usage)"
      scopes+=("$2"); shift 2 ;;
    --max-diff-lines)
      [[ $# -ge 2 ]] || usage_error "missing value for --max-diff-lines" "$(usage)"
      max_diff_lines="$2"; shift 2 ;;
    --help|-h) usage; exit 0 ;;
    *) usage_error "unknown argument: $1" "$(usage)" ;;
  esac
done

if ! [[ "${max_diff_lines}" =~ ^[0-9]+$ ]] || [[ "${max_diff_lines}" -lt 20 || "${max_diff_lines}" -gt 5000 ]]; then
  usage_error "--max-diff-lines must be an integer between 20 and 5000" "$(usage)"
fi

cd_repo_root

if ! is_git_repo; then
  if [[ ${json_mode} -eq 1 ]]; then
    printf '{"status":"not_a_git_repo","root":%s,"isGitRepo":false}\n' "$(json_escape "${repo_root}")"
  else
    die "${EXIT_PRECONDITION}" "not a git repository: ${repo_root}"
  fi
  exit "${EXIT_PRECONDITION}"
fi

# Collect changed files
staged_files=()
unstaged_files=()
untracked_files=()
while IFS= read -r line || [[ -n "${line}" ]]; do
  [[ -z "${line}" ]] && continue
  x="${line:0:1}"
  y="${line:1:1}"
  path_part="${line:3}"
  if [[ "${path_part}" == *" -> "* ]]; then
    path_part="${path_part##* -> }"
  fi
  if [[ "${x}" == "?" && "${y}" == "?" ]]; then
    untracked_files+=("${path_part}")
  else
    if [[ "${x}" != " " ]]; then staged_files+=("${path_part}"); fi
    if [[ "${y}" != " " ]]; then unstaged_files+=("${path_part}"); fi
  fi
done < <(git -C "${repo_root}" status --porcelain --untracked-files=all 2>/dev/null || true)

# New files (added in staged)
new_files=()
while IFS= read -r line || [[ -n "${line}" ]]; do
  [[ -z "${line}" ]] && continue
  x="${line:0:1}"
  path_part="${line:3}"
  if [[ "${path_part}" == *" -> "* ]]; then path_part="${path_part##* -> }"; fi
  if [[ "${x}" == "A" || "${x}" == "?" ]]; then new_files+=("${path_part}"); fi
done < <(git -C "${repo_root}" status --porcelain --untracked-files=all 2>/dev/null || true)

# Diffs (bounded)
unstaged_diff="$(git -C "${repo_root}" diff --no-color 2>/dev/null | head -n "${max_diff_lines}" || true)"
staged_diff="$(git -C "${repo_root}" diff --cached --no-color 2>/dev/null | head -n "${max_diff_lines}" || true)"

# Whitespace errors (git built-in, read-only)
whitespace_report="$(git -C "${repo_root}" diff --check 2>&1 || true)"
staged_whitespace_report="$(git -C "${repo_root}" diff --cached --check 2>&1 || true)"

# Potentially sensitive files (name-based heuristic)
sensitive_patterns=('.env' '.env.*' '*.pem' '*.key' '*.p12' '*.pfx' '*.jks' 'id_rsa' 'id_ed25519' '*.secret' '*.secrets' 'credentials*.json' '*service-account*.json')
sensitive_files=()
all_changed=("${staged_files[@]+"${staged_files[@]}"}" "${unstaged_files[@]+"${unstaged_files[@]}"}" "${untracked_files[@]+"${untracked_files[@]}"}")
for f in "${all_changed[@]+"${all_changed[@]}"}"; do
  base="$(basename -- "${f}")"
  matched=0
  for pat in "${sensitive_patterns[@]}"; do
    # shellcheck disable=SC2254
    case "${base}" in
      ${pat}) matched=1; break ;;
    esac
  done
  # also flag .env anywhere except .env.example
  case "${f}" in
    *.env.example|*.env.sample|*.env.template) matched=0 ;;
  esac
  if [[ ${matched} -eq 1 ]]; then
    # dedupe
    seen=0
    for s in "${sensitive_files[@]+"${sensitive_files[@]}"}"; do [[ "${s}" == "${f}" ]] && seen=1; done
    [[ ${seen} -eq 0 ]] && sensitive_files+=("${f}")
  fi
done

# Secret scan (gitleaks if available). Read-only.
secret_scan_tool=""
secret_scan_status="skipped"
secret_scan_summary=""
secret_scan_findings_json="[]"
if require_cmd gitleaks; then
  secret_scan_tool="gitleaks"
  # Scan working tree (including unstaged) without writing reports.
  # --no-git scans files; --exit-code 1 means leaks found.
  set +e
  gitleaks_out="$(gitleaks detect --no-git --source "${repo_root}" --no-banner --redact --exit-code 1 2>&1)"
  gitleaks_code=$?
  set -e
  if [[ ${gitleaks_code} -eq 0 ]]; then
    secret_scan_status="clean"
    secret_scan_summary="no leaks reported"
  elif [[ ${gitleaks_code} -eq 1 ]]; then
    secret_scan_status="findings"
    secret_scan_summary="potential secrets reported (review manually; output redacted)"
  else
    secret_scan_status="error"
    secret_scan_summary="gitleaks exited with code ${gitleaks_code}"
  fi
  # Keep only a small redacted summary (no raw secrets). Extract "Finding:" lines if present.
  if [[ ${gitleaks_code} -eq 1 ]]; then
    secret_scan_findings_json="$(printf '%s\n' "${gitleaks_out}" | grep -E 'Finding:|RuleID:|File:' | head -n 40 | json_array_from_lines || true)"
    if [[ -z "${secret_scan_findings_json}" ]]; then secret_scan_findings_json="[]"; fi
  else
    secret_scan_findings_json="[]"
  fi
else
  secret_scan_summary="gitleaks not installed; skipped (name-based sensitive-file check still applied)"
fi

# Out-of-scope findings
out_of_scope=()
if [[ ${#scopes[@]} -gt 0 ]]; then
  for f in "${all_changed[@]+"${all_changed[@]}"}"; do
    in_scope=0
    for s in "${scopes[@]}"; do
      s_norm="${s#./}"
      case "${f}" in
        "${s_norm}"|"${s_norm}"/*) in_scope=1; break ;;
      esac
    done
    if [[ ${in_scope} -eq 0 ]]; then
      seen=0
      for x in "${out_of_scope[@]+"${out_of_scope[@]}"}"; do [[ "${x}" == "${f}" ]] && seen=1; done
      [[ ${seen} -eq 0 ]] && out_of_scope+=("${f}")
    fi
  done
fi

# Dedupe helper via awk
dedupe_lines() { awk '!seen[$0]++'; }

staged_json="$(printf '%s\n' "${staged_files[@]+"${staged_files[@]}"}" | dedupe_lines | sed '/^$/d' | json_array_from_lines)"
unstaged_json="$(printf '%s\n' "${unstaged_files[@]+"${unstaged_files[@]}"}" | dedupe_lines | sed '/^$/d' | json_array_from_lines)"
untracked_json="$(printf '%s\n' "${untracked_files[@]+"${untracked_files[@]}"}" | sed '/^$/d' | json_array_from_lines)"
new_json="$(printf '%s\n' "${new_files[@]+"${new_files[@]}"}" | dedupe_lines | sed '/^$/d' | json_array_from_lines)"
sensitive_json="$(printf '%s\n' "${sensitive_files[@]+"${sensitive_files[@]}"}" | sed '/^$/d' | json_array_from_lines)"
out_of_scope_json="$(printf '%s\n' "${out_of_scope[@]+"${out_of_scope[@]}"}" | sed '/^$/d' | json_array_from_lines)"
scopes_json="$(printf '%s\n' "${scopes[@]+"${scopes[@]}"}" | sed '/^$/d' | json_array_from_lines)"

ws_combined=""
if [[ -n "$(trim "${whitespace_report}")" ]]; then ws_combined+="${whitespace_report}"; fi
if [[ -n "$(trim "${staged_whitespace_report}")" ]]; then
  [[ -n "${ws_combined}" ]] && ws_combined+=$'\n'
  ws_combined+="${staged_whitespace_report}"
fi
ws_json="$(printf '%s\n' "${ws_combined}" | sed '/^$/d' | head -n 100 | json_array_from_lines)"

if [[ ${json_mode} -eq 1 ]]; then
  printf '{'
  printf '"status":"ok","root":%s,"baseRef":%s,' "$(json_escape "${repo_root}")" "$(json_escape_or_null "${base_ref}")"
  printf '"scopes":%s,' "${scopes_json}"
  printf '"stagedFiles":%s,"unstagedFiles":%s,"untrackedFiles":%s,"newFiles":%s,' "${staged_json}" "${unstaged_json}" "${untracked_json}" "${new_json}"
  printf '"outOfScopeFiles":%s,' "${out_of_scope_json}"
  printf '"sensitiveFiles":%s,' "${sensitive_json}"
  printf '"whitespaceIssues":%s,' "${ws_json}"
  printf '"secretScan":{"tool":%s,"status":%s,"summary":%s,"findings":%s},' \
    "$(json_escape_or_null "${secret_scan_tool}")" "$(json_escape "${secret_scan_status}")" "$(json_escape "${secret_scan_summary}")" "${secret_scan_findings_json}"
  printf '"diffs":{"unstaged":%s,"staged":%s,"maxLinesPerSection":%s}' \
    "$(json_escape "${unstaged_diff}")" "$(json_escape "${staged_diff}")" "${max_diff_lines}"
  printf '}\n'
  exit 0
fi

print_kv "Root" "${repo_root}"
print_kv "Base ref" "${base_ref:-"(not specified)"}"
if [[ ${#scopes[@]} -gt 0 ]]; then
  print_kv "Declared scopes" "$(printf '%s ' "${scopes[@]}")"
fi

printf '\n%s (%s)\n' "Staged files" "$(printf '%s\n' "${staged_files[@]+"${staged_files[@]}"}" | dedupe_lines | sed '/^$/d' | wc -l | tr -d ' ')"
printf '%s\n' "${staged_files[@]+"${staged_files[@]}"}" | dedupe_lines | sed '/^$/d' | sed 's/^/  - /'

printf '\n%s (%s)\n' "Unstaged files" "$(printf '%s\n' "${unstaged_files[@]+"${unstaged_files[@]}"}" | dedupe_lines | sed '/^$/d' | wc -l | tr -d ' ')"
printf '%s\n' "${unstaged_files[@]+"${unstaged_files[@]}"}" | dedupe_lines | sed '/^$/d' | sed 's/^/  - /'

printf '\n%s (%s)\n' "Untracked/new files" "$(printf '%s\n' "${untracked_files[@]+"${untracked_files[@]}"}" | sed '/^$/d' | wc -l | tr -d ' ')"
printf '%s\n' "${untracked_files[@]+"${untracked_files[@]}"}" | sed '/^$/d' | sed 's/^/  - /'

printf '\n%s\n' "Potentially sensitive files (name-based):"
if [[ ${#sensitive_files[@]} -eq 0 ]]; then printf '  - (none detected)\n'; else
  for f in "${sensitive_files[@]}"; do printf '  - %s\n' "$f"; done
fi

printf '\n%s\n' "Whitespace issues (git diff --check):"
if [[ -z "$(trim "${ws_combined}")" ]]; then printf '  - (none)\n'; else
  printf '%s\n' "${ws_combined}" | sed '/^$/d' | head -n 100 | sed 's/^/  - /'
fi

printf '\n%s\n' "Secret scan:"
printf '  - tool: %s\n' "${secret_scan_tool:-none}"
printf '  - status: %s\n' "${secret_scan_status}"
printf '  - summary: %s\n' "${secret_scan_summary}"
if [[ ${secret_scan_status} == "findings" ]]; then
  printf '%s\n' "${gitleaks_out}" | grep -E 'Finding:|RuleID:|File:' | head -n 40 | sed 's/^/  - /'
fi

printf '\n%s\n' "Out-of-scope changes:"
if [[ ${#scopes[@]} -eq 0 ]]; then
  printf '  - (no scope declared)\n'
elif [[ ${#out_of_scope[@]} -eq 0 ]]; then
  printf '  - (none)\n'
else
  for f in "${out_of_scope[@]}"; do printf '  - %s\n' "$f"; done
fi

printf '\n%s\n' "Unstaged diff (truncated to ${max_diff_lines} lines):"
if [[ -z "$(trim "${unstaged_diff}")" ]]; then printf '  (none)\n'; else printf '%s\n' "${unstaged_diff}"; fi

printf '\n%s\n' "Staged diff (truncated to ${max_diff_lines} lines):"
if [[ -z "$(trim "${staged_diff}")" ]]; then printf '  (none)\n'; else printf '%s\n' "${staged_diff}"; fi
