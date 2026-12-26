#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
# shellcheck source=lib/common.sh
source "${SCRIPT_DIR}/lib/common.sh"

usage() {
  cat <<'USAGE'
Usage: context.sh [--json] [--max-depth N] [--help]

Show repository context: root, structure, stack, package manager, relevant
config/docs, AGENTS.md files, and detected validation commands.

Options:
  --json            Emit a single JSON object to stdout.
  --max-depth N     Max depth for structure summary (default: 3).
  --help            Show this help.

Exit codes:
  0  success
  2  usage error
USAGE
}

max_depth=3
while [[ $# -gt 0 ]]; do
  case "$1" in
    --json)
      json_mode=1
      shift
      ;;
    --max-depth)
      [[ $# -ge 2 ]] || usage_error "missing value for --max-depth" "$(usage)"
      max_depth="$2"
      shift 2
      ;;
    --help|-h)
      usage
      exit 0
      ;;
    *)
      usage_error "unknown argument: $1" "$(usage)"
      ;;
  esac
done

if ! [[ "${max_depth}" =~ ^[0-9]+$ ]] || [[ "${max_depth}" -lt 1 || "${max_depth}" -gt 8 ]]; then
  usage_error "--max-depth must be an integer between 1 and 8" "$(usage)"
fi

cd_repo_root

# Structure summary (directories only, pruned). Uses find.
collect_structure() {
  local prune_names=(
    node_modules .git .next dist build out coverage .turbo .cache .bun
    .idea .vscode .DS_Store
  )
  local -a find_args=( . )
  # build prune expression
  local expr="("
  local first=1
  local name
  for name in "${prune_names[@]}"; do
    if [[ ${first} -eq 0 ]]; then expr+=" -o "; fi
    expr+=" -name $(printf '%q' "${name}")"
    first=0
  done
  expr+=" ) -prune -o -type d -print"

  # Use eval-free manual construction via arrays is tricky for grouped expr;
  # fall back to a simple find with explicit prune args.
  local -a cmd=(find . "(")
  first=1
  for name in "${prune_names[@]}"; do
    if [[ ${first} -eq 0 ]]; then cmd+=( -o ); fi
    cmd+=( -name "${name}" )
    first=0
  done
  cmd+=( ")" -prune -o -type d -maxdepth "${max_depth}" -print )

  "${cmd[@]}" 2>/dev/null | sed 's|^\./||' | grep -v '^\.$' | LC_ALL=C sort
}

# Detect package manager / runtime signals.
detect_package_manager() {
  if [[ -f "bun.lock" || -f "bun.lockb" || -f ".bun-version" ]]; then
    printf 'bun'
    return
  fi
  if [[ -f "pnpm-lock.yaml" ]]; then printf 'pnpm'; return; fi
  if [[ -f "yarn.lock" ]]; then printf 'yarn'; return; fi
  if [[ -f "package-lock.json" ]]; then printf 'npm'; return; fi
  if [[ -f "package.json" ]]; then printf 'npm (lockfile not found)'; return; fi
  printf 'unknown'
}

detect_stack() {
  local -a stack=()
  [[ -f "package.json" ]] && stack+=("node/bun-js-ts")
  [[ -f "apps/frontend/package.json" ]] && stack+=("nextjs-frontend")
  [[ -f "apps/api/package.json" ]] && stack+=("bun-api")
  [[ -f "tsconfig.json" ]] && stack+=("typescript")
  if [[ -f "package.json" ]] && require_cmd python3; then
    local has_workspaces
    has_workspaces="$(python3 -c 'import json; d=json.load(open("package.json")); print("yes" if d.get("workspaces") else "no")' 2>/dev/null || echo no)"
    [[ "${has_workspaces}" == "yes" ]] && stack+=("monorepo-workspaces")
  fi
  [[ -f "go.mod" ]] && stack+=("go")
  [[ -f "Cargo.toml" ]] && stack+=("rust")
  [[ -f "pyproject.toml" || -f "requirements.txt" ]] && stack+=("python")
  if [[ ${#stack[@]} -eq 0 ]]; then
    printf 'unknown'
  else
    local IFS=,
    printf '%s' "${stack[*]}"
  fi
}

collect_agents_files() {
  local -a cmd=(find . "(" -name node_modules -o -name .git -o -name .next -o -name dist -o -name build -o -name out -o -name coverage ")" -prune -o -type f -name "AGENTS.md" -print)
  "${cmd[@]}" 2>/dev/null | sed 's|^\./||' | LC_ALL=C sort
}

collect_config_files() {
  local -a candidates=(
    package.json tsconfig.json tsconfig.base.json .bun-version
    .editorconfig .prettierrc .prettierrc.json .prettierrc.js prettier.config.js
    eslint.config.js eslint.config.mjs eslint.config.cjs .eslintrc .eslintrc.json
    bunfig.toml .env.example docker-compose.yml Dockerfile
    .github/workflows/ci.yml .github/workflows/ci.yaml
  )
  local f
  for f in "${candidates[@]}"; do
    if [[ -f "${repo_root}/${f}" ]]; then
      printf '%s\n' "${f}"
    fi
  done
  # workspace package manifests (shallow)
  local -a pkg_cmd=(find . "(" -name node_modules -o -name .git -o -name .next -o -name dist -o -name build -o -name out -o -name coverage ")" -prune -o -type f -name "package.json" -print)
  "${pkg_cmd[@]}" 2>/dev/null | sed 's|^\./||' | LC_ALL=C sort
}

collect_doc_files() {
  local -a docs=()
  local f
  for f in README.md CONTRIBUTING.md docs/architecture.md docs/ai/ERRORS.md; do
    [[ -f "${repo_root}/${f}" ]] && docs+=("${f}")
  done
  if [[ -d "${repo_root}/docs" ]]; then
    while IFS= read -r f; do
      [[ -n "${f}" ]] && docs+=("${f}")
    done < <(find docs -maxdepth 2 -type f \( -name '*.md' -o -name '*.mdx' \) 2>/dev/null | sed 's|^\./||' | LC_ALL=C sort)
  fi
  # dedupe
  printf '%s\n' "${docs[@]}" | awk '!seen[$0]++'
}

# Validation command detection (real commands only).
json_escape_or_null() {
  local v="$1"
  if [[ -z "${v}" ]]; then
    printf 'null'
  else
    json_escape "${v}"
  fi
}

detect_validation_commands() {
  # prints lines: name<TAB>command<TAB>source
  local root_pkg="${repo_root}/package.json"
  local api_pkg="${repo_root}/apps/api/package.json"
  local fe_pkg="${repo_root}/apps/frontend/package.json"

  local cmd

  # Prefer root scripts for monorepo-wide checks.
  cmd="$(pkg_script_command "${root_pkg}" "lint")"
  if [[ -n "${cmd}" ]]; then printf 'lint\tbun run lint\tpackage.json:scripts.lint\n'; fi

  cmd="$(pkg_script_command "${root_pkg}" "typecheck")"
  if [[ -n "${cmd}" ]]; then printf 'typecheck\tbun run typecheck\tpackage.json:scripts.typecheck\n'; fi

  cmd="$(pkg_script_command "${root_pkg}" "test")"
  if [[ -n "${cmd}" ]]; then printf 'test\tbun run test\tpackage.json:scripts.test\n'; fi

  cmd="$(pkg_script_command "${root_pkg}" "build")"
  if [[ -n "${cmd}" ]]; then printf 'build\tbun run build\tpackage.json:scripts.build\n'; fi

  cmd="$(pkg_script_command "${root_pkg}" "format:check")"
  if [[ -n "${cmd}" ]]; then printf 'format:check\tbun run format:check\tpackage.json:scripts.format:check\n'; fi

  cmd="$(pkg_script_command "${root_pkg}" "verify")"
  if [[ -n "${cmd}" ]]; then printf 'verify\tbun run verify\tpackage.json:scripts.verify\n'; fi

  # Per-package hints when root doesn't cover.
  if [[ -z "$(pkg_script_command "${root_pkg}" "lint")" ]]; then
    cmd="$(pkg_script_command "${api_pkg}" "lint")"
    [[ -n "${cmd}" ]] && printf 'lint:api\tcd apps/api && bun run lint\tapps/api/package.json:scripts.lint\n'
    cmd="$(pkg_script_command "${fe_pkg}" "lint")"
    [[ -n "${cmd}" ]] && printf 'lint:frontend\tcd apps/frontend && bun run lint\tapps/frontend/package.json:scripts.lint\n'
  fi
}

# Collect data
structure="$(collect_structure)"
pkg_manager="$(detect_package_manager)"
stack="$(detect_stack)"
agents_files="$(collect_agents_files)"
config_files="$(collect_config_files)"
doc_files="$(collect_doc_files)"
validation_lines="$(detect_validation_commands)"

# Build json arrays
structure_json="$(printf '%s\n' "${structure}" | sed '/^$/d' | json_array_from_lines)"
agents_json="$(printf '%s\n' "${agents_files}" | sed '/^$/d' | json_array_from_lines)"
config_json="$(printf '%s\n' "${config_files}" | sed '/^$/d' | json_array_from_lines)"
docs_json="$(printf '%s\n' "${doc_files}" | sed '/^$/d' | json_array_from_lines)"

validation_json="["
vfirst=1
while IFS=$'\t' read -r vname vcmd vsource; do
  [[ -z "${vname}" ]] && continue
  if [[ ${vfirst} -eq 0 ]]; then validation_json+=","; fi
  validation_json+="{\"name\":$(json_escape "${vname}"),\"command\":$(json_escape "${vcmd}"),\"source\":$(json_escape "${vsource}")}"
  vfirst=0
done <<< "${validation_lines}"
validation_json+="]"

if [[ ${json_mode} -eq 1 ]]; then
  printf '{"status":"ok","root":%s,"packageManager":%s,"stack":%s,"structure":%s,"configFiles":%s,"agentInstructionFiles":%s,"documentationFiles":%s,"validationCommands":%s}\n' \
    "$(json_escape "${repo_root}")" \
    "$(json_escape "${pkg_manager}")" \
    "$(json_escape "${stack}")" \
    "${structure_json}" \
    "${config_json}" \
    "${agents_json}" \
    "${docs_json}" \
    "${validation_json}"
  exit 0
fi

print_kv "Root" "${repo_root}"
print_kv "Package manager" "${pkg_manager}"
print_kv "Stack" "${stack}"
printf '\n%s\n' "Structure (dirs, depth<=${max_depth}, pruned):"
printf '%s\n' "${structure}" | sed '/^$/d' | sed 's/^/  - /'

printf '\n%s\n' "Config files:"
printf '%s\n' "${config_files}" | sed '/^$/d' | sed 's/^/  - /'

printf '\n%s\n' "AGENTS.md files:"
if [[ -n "${agents_files}" ]]; then
  printf '%s\n' "${agents_files}" | sed '/^$/d' | sed 's/^/  - /'
else
  printf '  - (none)\n'
fi

printf '\n%s\n' "Documentation:"
printf '%s\n' "${doc_files}" | sed '/^$/d' | sed 's/^/  - /'

printf '\n%s\n' "Detected validation commands:"
if [[ -n "${validation_lines}" ]]; then
  while IFS=$'\t' read -r vname vcmd vsource; do
    [[ -z "${vname}" ]] && continue
    printf '  - %s: %s (%s)\n' "${vname}" "${vcmd}" "${vsource}"
  done <<< "${validation_lines}"
else
  printf '  - (none detected)\n'
fi
