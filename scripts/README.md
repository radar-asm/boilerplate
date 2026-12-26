# Agent Bash Toolbox (`scripts/`)

A small, predictable, and reusable set of Bash utilities designed to assist local LLMs and agent harnesses in repository inspection, context recovery, validation, and diff review.

## Scripts Overview

| Script | Purpose | Read-only? |
| :--- | :--- | :--- |
| [`context.sh`](#contextsh) | Summarizes project root, structure, stack, config files, AGENTS.md, and detected validation commands. | Yes |
| [`git-status.sh`](#git-statussh) | Reports current branch, working tree state, staged/unstaged changes, and recent commits. | Yes |
| [`inspect.sh`](#inspectsh) | Provides directory tree views, text search (`rg`/`grep`), heuristic symbol search, and file previews. | Yes |
| [`verify.sh`](#verifysh) | Executes project-declared validation commands (`lint`, `typecheck`, `test`, `build`, `format:check`). | Read/Validate (no config mutation) |
| [`diff-review.sh`](#diff-reviewsh) | Inspects working tree diffs, whitespace errors, sensitive files, and secret scanner findings (`gitleaks`). | Yes |
| [`environment.sh`](#environmentsh) | Inspects local OS, tools, runtime environment, optional listening ports, and relevant processes. | Yes |
| [`lib/common.sh`](#libcommonsh) | Internal shared utilities (repo root resolution, JSON escaping, timeouts). | Sourced |

---

## 1. `context.sh`

Summarizes the operational context of the repository.

### Arguments
- `--json`: Emit structured JSON output to stdout.
- `--max-depth N`: Maximum depth for the directory structure summary (default: `3`, range: `1` to `8`).
- `--help`: Show help text.

### Examples
```bash
bash scripts/context.sh
bash scripts/context.sh --json --max-depth 2
```

---

## 2. `git-status.sh`

Reports Git repository status and branch divergence.

### Arguments
- `--json`: Emit structured JSON output to stdout.
- `--base REF`: Base reference for comparison (default: upstream, else `origin/main`, else `main`).
- `--max-commits N`: Number of recent commits to show (default: `10`, range: `1` to `100`).
- `--help`: Show help text.

### Examples
```bash
bash scripts/git-status.sh
bash scripts/git-status.sh --json --base main --max-commits 5
```

---

## 3. `inspect.sh`

Read-only inspection utilities supporting tree views, text search, symbols, and file viewing.

### Subcommands & Arguments
- `tree [--path DIR] [--max-depth N] [--files]`
- `search --pattern PATTERN [--path DIR] [--glob GLOB] [--max-count N] [--ignore-case]`
- `symbols --name NAME [--path DIR] [--glob GLOB] [--max-count N]`
- `file --path FILE [--lines N] [--from LINE]`
- `--json`, `--help`

### Examples
```bash
bash scripts/inspect.sh tree --max-depth 3 --files
bash scripts/inspect.sh search --pattern "createRoutes" --glob "*.ts" --json
bash scripts/inspect.sh symbols --name "createLogger" --path apps/api
bash scripts/inspect.sh file --path apps/api/index.ts --lines 50
```

---

## 4. `verify.sh`

Runs project-declared validation commands (`lint`, `typecheck`, `test`, `build`, `format:check`).

### Arguments
- `--check NAME`: Run a specific check (can be repeated). Aliases: `format` -> `format:check`, `types` -> `typecheck`.
- `--list`: List detected checks and exit.
- `--timeout SECONDS`: Per-check timeout in seconds (default: `600`).
- `--json`: Emit structured JSON output to stdout (diagnostics sent to stderr).
- `--help`: Show help text.

### Examples
```bash
bash scripts/verify.sh --list
bash scripts/verify.sh --check lint --check typecheck
bash scripts/verify.sh --json
```

---

## 5. `diff-review.sh`

Inspects working tree changes, whitespace errors, sensitive files, and runs optional secret scanning (`gitleaks`).

### Arguments
- `--json`: Emit structured JSON output to stdout.
- `--base REF`: Base reference for comparison.
- `--scope PATH`: Declared scope path (repeatable). Changes outside declared scopes are reported as out-of-scope.
- `--max-diff-lines N`: Maximum diff lines per section (default: `400`).
- `--help`: Show help text.

### Examples
```bash
bash scripts/diff-review.sh
bash scripts/diff-review.sh --scope apps/api --json
```

---

## 6. `environment.sh`

Inspects the local execution environment, tool versions, and runtime project signals without leaking sensitive environment variable values.

### Arguments
- `--json`: Emit structured JSON output to stdout.
- `--ports`: Include listening port information (best effort using `ss`, `lsof`, or `netstat`).
- `--processes`: Include a summary of relevant running processes.
- `--help`: Show help text.

### Examples
```bash
bash scripts/environment.sh
bash scripts/environment.sh --json --ports --processes
```

---

## Exit Codes

- `0`: Success (or status reported successfully).
- `1`: Validation check failure / execution error.
- `2`: Usage error (invalid arguments or missing required arguments).
- `3`: Precondition failure (e.g., missing `package.json`, missing `git` repository where required, path outside repository).
- `4`: Required tool missing (e.g., neither `rg` nor `grep` available).

---

## Optional Dependencies

- `ripgrep` (`rg`): Used by `inspect.sh` for fast searching. Falls back to `grep -RIn`.
- `gitleaks`: Used by `diff-review.sh` for secret scanning. Skipped safely if absent.
- `jq`: Optional for pretty-printing JSON in shell pipelines.
- `ss` / `lsof` / `netstat`: Used by `environment.sh --ports`.
