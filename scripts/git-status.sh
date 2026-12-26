#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
# shellcheck source=lib/common.sh
source "${SCRIPT_DIR}/lib/common.sh"

usage() {
  cat <<'USAGE'
Usage: git-status.sh [--json] [--base REF] [--max-commits N] [--help]

Show repository git state (read-only).

Options:
  --json            Emit a single JSON object to stdout.
  --base REF        Base ref for comparison (default: upstream, else origin/main, else main).
  --max-commits N   Number of recent commits to show (default: 10).
  --help            Show this help.

Exit codes:
  0  success (including non-git directories, reported in output)
  2  usage error
USAGE
}

base_ref=""
max_commits=10
while [[ $# -gt 0 ]]; do
  case "$1" in
    --json) json_mode=1; shift ;;
    --base)
      [[ $# -ge 2 ]] || usage_error "missing value for --base" "$(usage)"
      base_ref="$2"; shift 2 ;;
    --max-commits)
      [[ $# -ge 2 ]] || usage_error "missing value for --max-commits" "$(usage)"
      max_commits="$2"; shift 2 ;;
    --help|-h) usage; exit 0 ;;
    *) usage_error "unknown argument: $1" "$(usage)" ;;
  esac
done

if ! [[ "${max_commits}" =~ ^[0-9]+$ ]] || [[ "${max_commits}" -lt 1 || "${max_commits}" -gt 100 ]]; then
  usage_error "--max-commits must be an integer between 1 and 100" "$(usage)"
fi

cd_repo_root

# When run in a temp dir without .git, git rev-parse might search upwards.
# Verify .git exists locally or is inside a git work tree without walking up.
has_local_git() {
  [[ -d "${repo_root}/.git" ]] || git -C "${repo_root}" rev-parse --is-inside-work-tree >/dev/null 2>&1
}

if ! is_git_repo; then
  if [[ ${json_mode} -eq 1 ]]; then
    printf '{"status":"not_a_git_repo","root":%s,"isGitRepo":false}\n' "$(json_escape "${repo_root}")"
  else
    print_kv "Root" "${repo_root}"
    print_kv "Git repository" "no"
  fi
  exit 0
fi

branch="$(git -C "${repo_root}" rev-parse --abbrev-ref HEAD 2>/dev/null || echo 'HEAD')"
head_sha="$(git -C "${repo_root}" rev-parse --short HEAD 2>/dev/null || echo '')"
upstream_ref="$(git -C "${repo_root}" rev-parse --abbrev-ref --symbolic-full-name '@{upstream}' 2>/dev/null || echo '')"
has_commits=1
if ! git -C "${repo_root}" rev-parse --verify HEAD >/dev/null 2>&1; then
  has_commits=0
fi

# Determine base ref.
base_note=""
resolved_base=""
if [[ -n "${base_ref}" ]]; then
  if git -C "${repo_root}" rev-parse --verify --quiet "${base_ref}^{commit}" >/dev/null; then
    resolved_base="${base_ref}"
  else
    base_note="requested base ref not found: ${base_ref}"
  fi
else
  if [[ -n "${upstream_ref}" ]]; then
    resolved_base="${upstream_ref}"
  elif git -C "${repo_root}" rev-parse --verify --quiet "origin/main^{commit}" >/dev/null; then
    resolved_base="origin/main"
  elif git -C "${repo_root}" rev-parse --verify --quiet "main^{commit}" >/dev/null; then
    resolved_base="main"
  elif git -C "${repo_root}" rev-parse --verify --quiet "origin/master^{commit}" >/dev/null; then
    resolved_base="origin/master"
  elif git -C "${repo_root}" rev-parse --verify --quiet "master^{commit}" >/dev/null; then
    resolved_base="master"
  else
    base_note="no upstream/main/master ref found"
  fi
fi

ahead=0
behind=0
has_ahead_behind=0
if [[ -n "${resolved_base}" && ${has_commits} -eq 1 ]]; then
  counts="$(git -C "${repo_root}" rev-list --left-right --count "${resolved_base}...HEAD" 2>/dev/null || echo '')"
  if [[ -n "${counts}" ]]; then
    behind="$(printf '%s' "${counts}" | awk '{print $1}')"
    ahead="$(printf '%s' "${counts}" | awk '{print $2}')"
    has_ahead_behind=1
  fi
fi

# Status (porcelain v1, stable). NUL-delimited not necessary for summary.
staged_files=()
unstaged_files=()
untracked_files=()
while IFS= read -r line || [[ -n "${line}" ]]; do
  [[ -z "${line}" ]] && continue
  x="${line:0:1}"
  y="${line:1:1}"
  path_part="${line:3}"
  # Handle renames "old -> new"
  if [[ "${path_part}" == *" -> "* ]]; then
    path_part="${path_part##* -> }"
  fi
  if [[ "${x}" == "?" && "${y}" == "?" ]]; then
    untracked_files+=("${path_part}")
    continue
  fi
  if [[ "${x}" != " " ]]; then
    staged_files+=("${path_part}")
  fi
  if [[ "${y}" != " " ]]; then
    unstaged_files+=("${path_part}")
  fi
done < <(git -C "${repo_root}" status --porcelain --untracked-files=all 2>/dev/null || true)

# Recent commits
recent_commits=()
if [[ ${has_commits} -eq 1 ]]; then
  while IFS= read -r line || [[ -n "${line}" ]]; do
    [[ -n "${line}" ]] && recent_commits+=("${line}")
  done < <(git -C "${repo_root}" log --oneline -n "${max_commits}" 2>/dev/null || true)
fi

# Diff stat against base (unstaged+staged relative to base not useful; show working diff summary)
diff_stat=""
if [[ ${has_commits} -eq 1 ]]; then
  diff_stat="$(git -C "${repo_root}" diff --stat --no-color 2>/dev/null | tail -n 1 || true)"
fi
staged_diff_stat=""
if [[ ${has_commits} -eq 1 ]]; then
  staged_diff_stat="$(git -C "${repo_root}" diff --cached --stat --no-color 2>/dev/null | tail -n 1 || true)"
fi

# JSON helpers
json_array() {
  local -a arr=("$@")
  local first=1
  printf '['
  local item
  for item in "${arr[@]+"${arr[@]}"}"; do
    if [[ ${first} -eq 0 ]]; then printf ','; fi
    json_escape "${item}"
    first=0
  done
  printf ']'
}

if [[ ${json_mode} -eq 1 ]]; then
  printf '{'
  printf '"status":"ok",'
  printf '"root":%s,' "$(json_escape "${repo_root}")"
  printf '"isGitRepo":true,'
  printf '"branch":%s,' "$(json_escape "${branch}")"
  printf '"head":%s,' "$(json_escape "${head_sha}")"
  printf '"hasCommits":%s,' "$(json_bool "${has_commits}")"
  printf '"upstream":%s,' "$(json_escape_or_null "${upstream_ref}")"
  printf '"baseRef":%s,' "$(json_escape_or_null "${resolved_base}")"
  printf '"baseNote":%s,' "$(json_escape_or_null "${base_note}")"
  if [[ ${has_ahead_behind} -eq 1 ]]; then
    printf '"ahead":%s,"behind":%s,' "${ahead}" "${behind}"
  else
    printf '"ahead":null,"behind":null,'
  fi
  printf '"stagedFiles":%s,' "$(json_array "${staged_files[@]+"${staged_files[@]}"}")"
  printf '"unstagedFiles":%s,' "$(json_array "${unstaged_files[@]+"${unstaged_files[@]}"}")"
  printf '"untrackedFiles":%s,' "$(json_array "${untracked_files[@]+"${untracked_files[@]}"}")"
  printf '"recentCommits":%s,' "$(json_array "${recent_commits[@]+"${recent_commits[@]}"}")"
  printf '"unstagedDiffStat":%s,' "$(json_escape_or_null "$(trim "${diff_stat}")")"
  printf '"stagedDiffStat":%s' "$(json_escape_or_null "$(trim "${staged_diff_stat}")")"
  printf '}\n'
  exit 0
fi

print_kv "Root" "${repo_root}"
print_kv "Git repository" "yes"
print_kv "Branch" "${branch}"
print_kv "HEAD" "${head_sha:-"(none)"}"
print_kv "Has commits" "$([[ ${has_commits} -eq 1 ]] && echo yes || echo no)"
print_kv "Upstream" "${upstream_ref:-"(none)"}"
print_kv "Base ref" "${resolved_base:-"(not resolved)"}"
if [[ -n "${base_note}" ]]; then
  print_kv "Base note" "${base_note}"
fi
if [[ ${has_ahead_behind} -eq 1 ]]; then
  print_kv "Ahead/behind" "ahead ${ahead}, behind ${behind} (vs ${resolved_base})"
fi

printf '\n%s (%s)\n' "Staged files" "${#staged_files[@]}"
for f in "${staged_files[@]+"${staged_files[@]}"}"; do printf '  - %s\n' "$f"; done

printf '\n%s (%s)\n' "Unstaged files" "${#unstaged_files[@]}"
for f in "${unstaged_files[@]+"${unstaged_files[@]}"}"; do printf '  - %s\n' "$f"; done

printf '\n%s (%s)\n' "Untracked files" "${#untracked_files[@]}"
for f in "${untracked_files[@]+"${untracked_files[@]}"}"; do printf '  - %s\n' "$f"; done

printf '\n%s\n' "Recent commits:"
if [[ ${#recent_commits[@]} -eq 0 ]]; then
  printf '  - (none)\n'
else
  for c in "${recent_commits[@]}"; do printf '  - %s\n' "$c"; done
fi

printf '\n%s\n' "Diff stat:"
print_kv "  Unstaged" "${diff_stat:-"(none)"}"
print_kv "  Staged" "${staged_diff_stat:-"(none)"}"
