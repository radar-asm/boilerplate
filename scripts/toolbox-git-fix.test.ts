import { describe, expect, test } from "bun:test";
import { mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join, resolve } from "node:path";

const REPO_ROOT = resolve(import.meta.dir, "..");

describe("git-status.sh non-git handling", () => {
  test("git-status.sh handles a non-git directory correctly", () => {
    const dir = mkdtempSync(join(tmpdir(), "toolbox-nogit-"));
    try {
      const proc = Bun.spawnSync([
        "bash",
        resolve(REPO_ROOT, "scripts/git-status.sh"),
        "--json",
      ], {
        cwd: dir,
        stdout: "pipe",
        stderr: "pipe",
      });
      expect(proc.exitCode).toBe(0);
      const data = JSON.parse(proc.stdout.toString()) as Record<string, unknown>;
      expect(data.status).toBe("not_a_git_repo");
      expect(data.isGitRepo).toBe(false);
    } finally {
      rmSync(dir, { recursive: true, force: true });
    }
  });
});
