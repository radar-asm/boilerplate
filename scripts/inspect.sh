#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
# shellcheck source=lib/common.sh
source "${SCRIPT_DIR}/lib/common.sh"

usage() {
  cat <<'USAGE'
Usage: inspect.sh <command> [options]

Read-only repository inspection utilities.

Commands:
  tree [--path DIR] [--max-depth N] [--files]
      Show directory structure (prunes node_modules, .git, dist, build, .next, coverage).
  search --pattern PATTERN [--path DIR] [--glob GLOB] [--max-count N] [--ignore-case]
      Search text/references. Uses rg if available, else grep.
  symbols --name NAME [--path DIR] [--glob GLOB] [--max-count N]
      Heuristic symbol/definition search (no language parser).
  file --path FILE [--lines N] [--from LINE]
      Show file metadata and a bounded content preview.

Global options:
  --json    Emit a single JSON object to stdout (where supported).
  --help    Show this help.

Exit codes:
  0  success (including no matches)
  2  usage error
  3  precondition / not found
  4  required tool missing for requested operation
USAGE
}

json_mode=0
cmd="${1:-}"
if [[ -z "${cmd}" ]]; then
  usage
  exit "${EXIT_USAGE}"
fi
case "${cmd}" in
  --help|-h) usage; exit 0 ;;
  tree|search|symbols|file) shift ;;
  *) usage_error "unknown command: ${cmd}" "$(usage)" ;;
esac

# Common arg parsing helpers
max_depth=4
path_arg="."
show_files=0
pattern=""
name=""
glob=""
max_count=200
ignore_case=0
lines=120
from_line=1

while [[ $# -gt 0 ]]; do
  case "$1" in
    --json) json_mode=1; shift ;;
    --help|-h) usage; exit 0 ;;
    --path)
      [[ $# -ge 2 ]] || usage_error "missing value for --path" "$(usage)"
      path_arg="$2"; shift 2 ;;
    --max-depth)
      [[ $# -ge 2 ]] || usage_error "missing value for --max-depth" "$(usage)"
      max_depth="$2"; shift 2 ;;
    --files) show_files=1; shift ;;
    --pattern)
      [[ $# -ge 2 ]] || usage_error "missing value for --pattern" "$(usage)"
      pattern="$2"; shift 2 ;;
    --name)
      [[ $# -ge 2 ]] || usage_error "missing value for --name" "$(usage)"
      name="$2"; shift 2 ;;
    --glob)
      [[ $# -ge 2 ]] || usage_error "missing value for --glob" "$(usage)"
      glob="$2"; shift 2 ;;
    --max-count)
      [[ $# -ge 2 ]] || usage_error "missing value for --max-count" "$(usage)"
      max_count="$2"; shift 2 ;;
    --ignore-case|-i) ignore_case=1; shift ;;
    --lines)
      [[ $# -ge 2 ]] || usage_error "missing value for --lines" "$(usage)"
      lines="$2"; shift 2 ;;
    --from)
      [[ $# -ge 2 ]] || usage_error "missing value for --from" "$(usage)"
      from_line="$2"; shift 2 ;;
    *)
      usage_error "unknown argument: $1" "$(usage)"
      ;;
  esac
done

cd_repo_root

# Validate path is inside repo (realpath-based).
resolve_inside_repo() {
  local p="$1"
  local abs
  if [[ "${p}" = /* ]]; then abs="${p}"; else abs="${repo_root}/${p}"; fi
  local real
  real="$(cd -- "$(dirname -- "${abs}")" 2>/dev/null && pwd -P)/$(basename -- "${abs}")" || return 1
  # normalize when target is a directory
  if [[ -d "${abs}" ]]; then
    real="$(cd -- "${abs}" && pwd -P)"
  fi
  case "${real}" in
    "${repo_root}"|"${repo_root}"/*) printf '%s\n' "${real}" ;;
    *) return 1 ;;
  esac
}

ensure_safe_path() {
  local p="$1"
  local resolved
  if ! resolved="$(resolve_inside_repo "${p}")"; then
    die "${EXIT_PRECONDITION}" "path is outside repository or invalid: ${p}"
  fi
  printf '%s\n' "${resolved}"
}

prune_find() {
  # emits a find command's starting args for pruning common dirs
  printf '%s\n' . "(" -name node_modules -o -name .git -o -name .next -o -name dist -o -name build -o -name out -o -name coverage -o -name .turbo -o -name .cache ")" -prune -o
}

run_tree() {
  local target
  target="$(ensure_safe_path "${path_arg}")"
  [[ -d "${target}" ]] || die "${EXIT_PRECONDITION}" "not a directory: ${path_arg}"
  if ! [[ "${max_depth}" =~ ^[0-9]+$ ]] || [[ "${max_depth}" -lt 1 || "${max_depth}" -gt 10 ]]; then
    usage_error "--max-depth must be an integer between 1 and 10" "$(usage)"
  fi

  local -a cmd=(find "${target}" "(" -name node_modules -o -name .git -o -name .next -o -name dist -o -name build -o -name out -o -name coverage -o -name .turbo -o -name .cache ")" -prune -o)
  if [[ ${show_files} -eq 1 ]]; then
    cmd+=( "(" -type d -o -type f ")" )
  else
    cmd+=( -type d )
  fi
  cmd+=( -maxdepth "${max_depth}" -print )

  local results
  results="$("${cmd[@]}" 2>/dev/null | sed "s|^${repo_root}/\{0,1\}||" | sed 's|^\.$||' | LC_ALL=C sort)"

  if [[ ${json_mode} -eq 1 ]]; then
    local json_arr
    json_arr="$(printf '%s\n' "${results}" | sed '/^$/d' | json_array_from_lines)"
    printf '{"status":"ok","command":"tree","root":%s,"path":%s,"maxDepth":%s,"filesIncluded":%s,"entries":%s}\n' \
      "$(json_escape "${repo_root}")" "$(json_escape "${path_arg}")" "${max_depth}" "$(json_bool "${show_files}")" "${json_arr}"
  else
    printf '%s\n' "${results}" | sed '/^$/d'
  fi
}

run_search() {
  [[ -n "${pattern}" ]] || usage_error "--pattern is required for search" "$(usage)"
  local target
  target="$(ensure_safe_path "${path_arg}")"
  [[ -e "${target}" ]] || die "${EXIT_PRECONDITION}" "path not found: ${path_arg}"
  if ! [[ "${max_count}" =~ ^[0-9]+$ ]] || [[ "${max_count}" -lt 1 || "${max_count}" -gt 5000 ]]; then
    usage_error "--max-count must be an integer between 1 and 5000" "$(usage)"
  fi

  local -a matches=()
  local tool_used=""
  local truncated=0

  if require_cmd rg; then
    tool_used="rg"
    local -a rg_cmd=(rg --no-heading --line-number --color never --max-count "${max_count}")
    if [[ ${ignore_case} -eq 1 ]]; then rg_cmd+=( -i ); fi
    # respect gitignore by default; prune heavy dirs explicitly too
    rg_cmd+=( --glob '!.git' --glob '!node_modules' --glob '!.next' --glob '!dist' --glob '!build' --glob '!out' --glob '!coverage' --glob '!.turbo' )
    if [[ -n "${glob}" ]]; then rg_cmd+=( --glob "${glob}" ); fi
    rg_cmd+=( -- "${pattern}" "${target}" )
    local out
    out="$("${rg_cmd[@]}" 2>/dev/null || true)"
    if [[ -n "${out}" ]]; then
      while IFS= read -r line || [[ -n "${line}" ]]; do
        [[ -z "${line}" ]] && continue
        matches+=("${line}")
        if [[ ${#matches[@]} -ge ${max_count} ]]; then truncated=1; break; fi
      done <<< "${out}"
    fi
  elif require_cmd grep; then
    tool_used="grep"
    local -a grep_cmd=(grep -RIn --binary-files=without-match --exclude-dir=.git --exclude-dir=node_modules --exclude-dir=.next --exclude-dir=dist --exclude-dir=build --exclude-dir=out --exclude-dir=coverage --exclude-dir=.turbo)
    if [[ ${ignore_case} -eq 1 ]]; then grep_cmd+=( -i ); fi
    if [[ -n "${glob}" ]]; then grep_cmd+=( --include "${glob}" ); fi
    grep_cmd+=( -e "${pattern}" "${target}" )
    local out
    out="$("${grep_cmd[@]}" 2>/dev/null || true)"
    if [[ -n "${out}" ]]; then
      while IFS= read -r line || [[ -n "${line}" ]]; do
        [[ -z "${line}" ]] && continue
        matches+=("${line}")
        if [[ ${#matches[@]} -ge ${max_count} ]]; then truncated=1; break; fi
      done <<< "${out}"
    fi
  else
    die "${EXIT_NOT_FOUND}" "neither rg nor grep is available"
  fi

  # normalize paths in matches to repo-relative when possible
  local -a norm=()
  local m
  for m in "${matches[@]+"${matches[@]}"}"; do
    if [[ "${m}" == "${repo_root}/"* ]]; then
      norm+=("${m#${repo_root}/}")
    else
      norm+=("${m}")
    fi
  done

  if [[ ${json_mode} -eq 1 ]]; then
    local json_arr
    json_arr="$(printf '%s\n' "${norm[@]+"${norm[@]}"}" | sed '/^$/d' | json_array_from_lines)"
    printf '{"status":"ok","command":"search","tool":%s,"pattern":%s,"path":%s,"glob":%s,"ignoreCase":%s,"matchCount":%s,"truncated":%s,"matches":%s}\n' \
      "$(json_escape "${tool_used}")" "$(json_escape "${pattern}")" "$(json_escape "${path_arg}")" "$(json_escape_or_null "${glob}")" "$(json_bool "${ignore_case}")" "${#norm[@]}" "$(json_bool "${truncated}")" "${json_arr}"
  else
    printf 'Tool: %s\n' "${tool_used}"
    printf 'Matches: %s%s\n' "${#norm[@]}" "$([[ ${truncated} -eq 1 ]] && echo ' (truncated)' || echo '')"
    for m in "${norm[@]+"${norm[@]}"}"; do printf '%s\n' "$m"; done
  fi
}

run_symbols() {
  [[ -n "${name}" ]] || usage_error "--name is required for symbols" "$(usage)"
  local target
  target="$(ensure_safe_path "${path_arg}")"
  [[ -e "${target}" ]] || die "${EXIT_PRECONDITION}" "path not found: ${path_arg}"
  if ! [[ "${max_count}" =~ ^[0-9]+$ ]] || [[ "${max_count}" -lt 1 || "${max_count}" -gt 5000 ]]; then
    usage_error "--max-count must be an integer between 1 and 5000" "$(usage)"
  fi

  # Heuristic patterns for common definition forms. No language parser.
  local pattern_group
  pattern_group="(export[[:space:]]+)?(async[[:space:]]+)?(function|class|interface|type|enum|const|let|var)[[:space:]]+${name}\\b|${name}[[:space:]]*\\(|def[[:space:]]+${name}\\b|${name}[[:space:]]*="

  local -a matches=()
  local tool_used=""
  local truncated=0

  if require_cmd rg; then
    tool_used="rg"
    local -a rg_cmd=(rg --no-heading --line-number --color never --max-count "${max_count}" --glob '!.git' --glob '!node_modules' --glob '!.next' --glob '!dist' --glob '!build' --glob '!out' --glob '!coverage' --glob '!.turbo')
    if [[ -n "${glob}" ]]; then rg_cmd+=( --glob "${glob}" ); fi
    rg_cmd+=( -e "${pattern_group}" "${target}" )
    local out
    out="$("${rg_cmd[@]}" 2>/dev/null || true)"
    if [[ -n "${out}" ]]; then
      while IFS= read -r line || [[ -n "${line}" ]]; do
        [[ -z "${line}" ]] && continue
        matches+=("${line}")
        if [[ ${#matches[@]} -ge ${max_count} ]]; then truncated=1; break; fi
      done <<< "${out}"
    fi
  elif require_cmd grep; then
    tool_used="grep"
    local -a grep_cmd=(grep -RInE --binary-files=without-match --exclude-dir=.git --exclude-dir=node_modules --exclude-dir=.next --exclude-dir=dist --exclude-dir=build --exclude-dir=out --exclude-dir=coverage --exclude-dir=.turbo)
    if [[ -n "${glob}" ]]; then grep_cmd+=( --include "${glob}" ); fi
    grep_cmd+=( -e "${pattern_group}" "${target}" )
    local out
    out="$("${grep_cmd[@]}" 2>/dev/null || true)"
    if [[ -n "${out}" ]]; then
      while IFS= read -r line || [[ -n "${line}" ]]; do
        [[ -z "${line}" ]] && continue
        matches+=("${line}")
        if [[ ${#matches[@]} -ge ${max_count} ]]; then truncated=1; break; fi
      done <<< "${out}"
    fi
  else
    die "${EXIT_NOT_FOUND}" "neither rg nor grep is available"
  fi

  local -a norm=()
  local m
  for m in "${matches[@]+"${matches[@]}"}"; do
    if [[ "${m}" == "${repo_root}/"* ]]; then
      norm+=("${m#${repo_root}/}")
    else
      norm+=("${m}")
    fi
  done

  if [[ ${json_mode} -eq 1 ]]; then
    local json_arr
    json_arr="$(printf '%s\n' "${norm[@]+"${norm[@]}"}" | sed '/^$/d' | json_array_from_lines)"
    printf '{"status":"ok","command":"symbols","tool":%s,"name":%s,"path":%s,"glob":%s,"matchCount":%s,"truncated":%s,"matches":%s,"note":"heuristic search (no language parser)"}\n' \
      "$(json_escape "${tool_used}")" "$(json_escape "${name}")" "$(json_escape "${path_arg}")" "$(json_escape_or_null "${glob}")" "${#norm[@]}" "$(json_bool "${truncated}")" "${json_arr}"
  else
    printf 'Tool: %s (heuristic, no parser)\n' "${tool_used}"
    printf 'Matches: %s%s\n' "${#norm[@]}" "$([[ ${truncated} -eq 1 ]] && echo ' (truncated)' || echo '')"
    for m in "${norm[@]+"${norm[@]}"}"; do printf '%s\n' "$m"; done
  fi
}

run_file() {
  local target
  target="$(ensure_safe_path "${path_arg}")"
  [[ -f "${target}" ]] || die "${EXIT_PRECONDITION}" "not a regular file: ${path_arg}"
  if ! [[ "${lines}" =~ ^[0-9]+$ ]] || [[ "${lines}" -lt 1 || "${lines}" -gt 1000 ]]; then
    usage_error "--lines must be an integer between 1 and 1000" "$(usage)"
  fi
  if ! [[ "${from_line}" =~ ^[0-9]+$ ]] || [[ "${from_line}" -lt 1 ]]; then
    usage_error "--from must be an integer >= 1" "$(usage)"
  fi

  local size_bytes line_count
  size_bytes="$(wc -c < "${target}" | tr -d ' ')"
  line_count="$(wc -l < "${target}" | tr -d ' ')"
  local end_line=$((from_line + lines - 1))
  local preview
  preview="$(sed -n "${from_line},${end_line}p" -- "${target}")"

  if [[ ${json_mode} -eq 1 ]]; then
    printf '{"status":"ok","command":"file","path":%s,"sizeBytes":%s,"lineCount":%s,"fromLine":%s,"toLine":%s,"preview":%s}\n' \
      "$(json_escape "${path_arg}")" "${size_bytes}" "${line_count}" "${from_line}" "${end_line}" "$(json_escape "${preview}")"
  else
    print_kv "Path" "${path_arg}"
    print_kv "Size (bytes)" "${size_bytes}"
    print_kv "Lines" "${line_count}"
    print_kv "Preview" "lines ${from_line}-${end_line}"
    printf '%s\n' "-----"
    printf '%s\n' "${preview}"
  fi
}

case "${cmd}" in
  tree) run_tree ;;
  search) run_search ;;
  symbols) run_symbols ;;
  file) run_file ;;
esac
