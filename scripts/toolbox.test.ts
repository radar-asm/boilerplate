import { describe, expect, test } from "bun:test";
import { mkdtempSync, mkdirSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join, resolve } from "node:path";

const REPO_ROOT = resolve(import.meta.dir, "..");
const BASH = "bash";

type RunResult = {
  exitCode: number;
  stdout: string;
  stderr: string;
};

function run(
  args: string[],
  options: { cwd?: string; env?: Record<string, string> } = {},
): RunResult {
  const proc = Bun.spawnSync([BASH, ...args], {
    cwd: options.cwd ?? REPO_ROOT,
    env: { ...process.env, ...(options.env ?? {}) },
    stdout: "pipe",
    stderr: "pipe",
  });
  return {
    exitCode: proc.exitCode,
    stdout: proc.stdout.toString(),
    stderr: proc.stderr.toString(),
  };
}

function parseJson(stdout: string): unknown {
  return JSON.parse(stdout);
}

describe("agent toolbox scripts", () => {
  test("context.sh --json works from repo root", () => {
    const r = run(["scripts/context.sh", "--json"]);
    expect(r.exitCode).toBe(0);
    const data = parseJson(r.stdout) as Record<string, unknown>;
    expect(data.status).toBe("ok");
    expect(data.root).toBe(REPO_ROOT);
    expect(data.packageManager).toBe("bun");
    expect(Array.isArray(data.validationCommands)).toBe(true);
    const cmds = data.validationCommands as Array<Record<string, unknown>>;
    const names = cmds.map((c) => c.name);
    expect(names).toContain("lint");
    expect(names).toContain("test");
    expect(names).toContain("build");
  });

  test("context.sh works from a subdirectory", () => {
    const r = run([resolve(REPO_ROOT, "scripts/context.sh"), "--json"], {
      cwd: join(REPO_ROOT, "apps/api"),
    });
    expect(r.exitCode).toBe(0);
    const data = parseJson(r.stdout) as Record<string, unknown>;
    expect(data.root).toBe(REPO_ROOT);
  });

  test("git-status.sh --json reports repository state", () => {
    const r = run(["scripts/git-status.sh", "--json"]);
    expect(r.exitCode).toBe(0);
    const data = parseJson(r.stdout) as Record<string, unknown>;
    expect(data.status).toBe("ok");
    expect(data.isGitRepo).toBe(true);
    expect(typeof data.branch).toBe("string");
    expect(Array.isArray(data.stagedFiles)).toBe(true);
    expect(Array.isArray(data.unstagedFiles)).toBe(true);
    expect(Array.isArray(data.untrackedFiles)).toBe(true);
  });

  test("git-status.sh handles a non-git directory", () => {
    const dir = mkdtempSync(join(tmpdir(), "toolbox-nogit-"));
    try {
      const r = run([resolve(REPO_ROOT, "scripts/git-status.sh"), "--json"], {
        cwd: dir,
      });
      expect(r.exitCode).toBe(0);
      const data = parseJson(r.stdout) as Record<string, unknown>;
      expect(data.status).toBe("not_a_git_repo");
      expect(data.isGitRepo).toBe(false);
    } finally {
      rmSync(dir, { recursive: true, force: true });
    }
  });

  test("inspect.sh search finds known symbol", () => {
    const r = run([
      "scripts/inspect.sh",
      "search",
      "--pattern",
      "createHealthRoute",
      "--glob",
      "*.ts",
      "--json",
    ]);
    expect(r.exitCode).toBe(0);
    const data = parseJson(r.stdout) as Record<string, unknown>;
    expect(data.status).toBe("ok");
    expect(data.command).toBe("search");
    expect((data.matchCount as number) > 0).toBe(true);
  });

  test("inspect.sh file shows a bounded preview", () => {
    const r = run([
      "scripts/inspect.sh",
      "file",
      "--path",
      "apps/api/index.ts",
      "--lines",
      "5",
      "--json",
    ]);
    expect(r.exitCode).toBe(0);
    const data = parseJson(r.stdout) as Record<string, unknown>;
    expect(data.status).toBe("ok");
    expect(data.path).toBe("apps/api/index.ts");
    expect((data.lineCount as number) > 0).toBe(true);
    expect(typeof data.preview).toBe("string");
  });

  test("inspect.sh rejects path outside repository", () => {
    const r = run(["scripts/inspect.sh", "file", "--path", "/etc/passwd", "--json"]);
    expect(r.exitCode).not.toBe(0);
    expect(r.stderr).toContain("outside repository");
  });

  test("verify.sh --list reports detected checks as JSON", () => {
    const r = run(["scripts/verify.sh", "--list", "--json"]);
    expect(r.exitCode).toBe(0);
    const data = parseJson(r.stdout) as Record<string, unknown>;
    expect(data.status).toBe("ok");
    const checks = data.availableChecks as string[];
    expect(checks).toContain("lint");
    expect(checks).toContain("typecheck");
    expect(checks).toContain("test");
    expect(checks).toContain("build");
  });

  test("verify.sh rejects unknown check name", () => {
    const r = run(["scripts/verify.sh", "--check", "nope"]);
    expect(r.exitCode).toBe(2);
    expect(r.stderr).toContain("unknown check");
  });

  test("diff-review.sh --json reports current diff state", () => {
    const r = run(["scripts/diff-review.sh", "--json"]);
    expect(r.exitCode).toBe(0);
    const data = parseJson(r.stdout) as Record<string, unknown>;
    expect(data.status).toBe("ok");
    expect(Array.isArray(data.stagedFiles)).toBe(true);
    expect(Array.isArray(data.unstagedFiles)).toBe(true);
    expect(Array.isArray(data.untrackedFiles)).toBe(true);
    expect(typeof data.secretScan).toBe("object");
  });

  test("diff-review.sh reports out-of-scope files when scope is declared", () => {
    // Create a temp git repo to exercise scope logic without touching real repo.
    const dir = mkdtempSync(join(tmpdir(), "toolbox-git-"));
    try {
      const init = (cmd: string[]) =>
        Bun.spawnSync(cmd, { cwd: dir, stdout: "pipe", stderr: "pipe" });
      init(["git", "init", "-q"]);
      init(["git", "config", "user.email", "test@example.com"]);
      init(["git", "config", "user.name", "Test"]);
      writeFileSync(join(dir, "a.txt"), "hello\n");
      mkdirSync(join(dir, "sub"));
      writeFileSync(join(dir, "sub", "b.txt"), "hi\n");
      init(["git", "add", "."]);
      init(["git", "commit", "-qm", "init"]);
      writeFileSync(join(dir, "a.txt"), "changed\n");
      writeFileSync(join(dir, "sub", "b.txt"), "changed\n");

      const r = run(
        [resolve(REPO_ROOT, "scripts/diff-review.sh"), "--json", "--scope", "sub"],
        { cwd: dir },
      );
      expect(r.exitCode).toBe(0);
      const data = parseJson(r.stdout) as Record<string, unknown>;
      const out = data.outOfScopeFiles as string[];
      expect(out).toContain("a.txt");
      const unstaged = data.unstagedFiles as string[];
      expect(unstaged).toContain("sub/b.txt");
    } finally {
      rmSync(dir, { recursive: true, force: true });
    }
  });

  test("environment.sh --json does not leak env values and reports tools", () => {
    const secret = "SUPER_SECRET_VALUE_SHOULD_NOT_APPEAR";
    const r = run(["scripts/environment.sh", "--json"], {
      env: { TOOLBOX_TEST_SECRET: secret },
    });
    expect(r.exitCode).toBe(0);
    expect(r.stdout).not.toContain(secret);
    expect(r.stdout).not.toContain("TOOLBOX_TEST_SECRET");
    const data = parseJson(r.stdout) as Record<string, unknown>;
    expect(data.status).toBe("ok");
    expect(Array.isArray(data.tools)).toBe(true);
  });

  test("scripts show help with --help", () => {
    const scripts = [
      "scripts/context.sh",
      "scripts/git-status.sh",
      "scripts/inspect.sh",
      "scripts/verify.sh",
      "scripts/diff-review.sh",
      "scripts/environment.sh",
    ];
    for (const s of scripts) {
      const r = run([s, "--help"]);
      expect(r.exitCode).toBe(0);
      expect(r.stdout.toLowerCase()).toContain("usage");
    }
  });

  test("inspect.sh handles missing pattern arg as usage error", () => {
    const r = run(["scripts/inspect.sh", "search"]);
    expect(r.exitCode).toBe(2);
    expect(r.stderr).toContain("--pattern");
  });
});
