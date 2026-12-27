import { describe, expect, test } from "bun:test";
import { mkdtemp, mkdir, readFile, rm, stat, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { spawnSync } from "node:child_process";

const commands = [
  "project-context", "project-knowledge", "architecture-map", "api-inventory",
  "event-inventory", "data-model-report", "test-inventory", "frontend-inventory"
];

async function fixture() {
  const root = await mkdtemp(join(tmpdir(), "feature-planner-"));
  await mkdir(join(root, "apps/api/http/orders"), { recursive: true });
  await mkdir(join(root, "apps/frontend/src/app/orders"), { recursive: true });
  await mkdir(join(root, "node_modules/ignored"), { recursive: true });
  await mkdir(join(root, "dist/ignored"), { recursive: true });
  await writeFile(join(root, "package.json"), JSON.stringify({
    name: "fixture", private: true, workspaces: ["apps/*"],
    scripts: { test: "bun test" }
  }));
  await writeFile(join(root, "apps/api/http/orders/routes.ts"),
    'router.post("/orders", authMiddleware, createOrder);\n');
  await writeFile(join(root, "apps/api/http/orders/create-order.ts"),
    'import { saveOrder } from "./service";\nemit("order.created", payload);\n');
  await writeFile(join(root, "apps/api/http/orders/service.ts"),
    'import "./create-order";\nexport async function saveOrder() { return db.transaction(async () => {}); }\non("order.created", handleOrder);\n');
  await writeFile(join(root, "apps/frontend/src/app/orders/page.tsx"),
    'export default function Page() { return <form />; }\n');
  await writeFile(join(root, "apps/api/http/orders/create-order.test.ts"),
    'test("creates order", () => expect(true).toBe(true));\n');
  await writeFile(join(root, "README.md"), "# Fixture\n");
  await writeFile(join(root, "node_modules/ignored/ignored.ts"), "ignored");
  await writeFile(join(root, "dist/ignored/ignored.ts"), "ignored");
  return root;
}

describe("feature planner inspection scripts", () => {
  test("all tools emit valid JSON with the common result contract", async () => {
    const root = await fixture();
    try {
      for (const command of commands) {
        const result = spawnSync("bun", [
          `scripts/feature-planner/${command}.mjs`, "--json", "--root", root
        ], { encoding: "utf8" });
        expect(result.status).toBe(0);
        const parsed = JSON.parse(result.stdout);
        expect(parsed.tool).toBe(command);
        expect(["success", "partial"]).toContain(parsed.status);
        expect(Array.isArray(parsed.findings)).toBe(true);
        expect(Array.isArray(parsed.limitations)).toBe(true);
      }
    } finally { await rm(root, { recursive: true, force: true }); }
  });

  test("scoped inspection does not include findings outside the selected scope", async () => {
    const root = await fixture();
    try {
      const result = spawnSync("bun", [
        "scripts/feature-planner/project-context.mjs", "--json", "--root", root,
        "--scope", "apps/api"
      ], { encoding: "utf8" });
      const parsed = JSON.parse(result.stdout);
      expect(parsed.scope).toBe("apps/api");
      expect(parsed.findings.every(item => item.evidence.every(ref => !ref.path || ref.path.startsWith("apps/api")))).toBe(true);
    } finally { await rm(root, { recursive: true, force: true }); }
  });

  test("generated directories are excluded", async () => {
    const root = await fixture();
    try {
      const result = spawnSync("bun", [
        "scripts/feature-planner/test-inventory.mjs", "--json", "--root", root
      ], { encoding: "utf8" });
      const parsed = JSON.parse(result.stdout);
      expect(JSON.stringify(parsed)).not.toContain("node_modules/ignored");
      expect(JSON.stringify(parsed)).not.toContain("dist/ignored");
    } finally { await rm(root, { recursive: true, force: true }); }
  });

  test("invalid arguments fail with a non-zero exit code and JSON when requested", () => {
    const result = spawnSync("bun", [
      "scripts/feature-planner/project-context.mjs", "--json", "--format", "yaml"
    ], { encoding: "utf8" });
    expect(result.status).not.toBe(0);
    expect(JSON.parse(result.stdout).status).toBe("failed");
  });

  test("scope traversal outside the repository is rejected", async () => {
    const root = await fixture();
    try {
      const result = spawnSync("bun", [
        "scripts/feature-planner/project-context.mjs", "--json", "--root", root,
        "--scope", "../"
      ], { encoding: "utf8" });
      expect(result.status).not.toBe(0);
      expect(JSON.parse(result.stdout).status).toBe("failed");
    } finally { await rm(root, { recursive: true, force: true }); }
  });

  test("missing optional scope is reported as partial rather than complete", async () => {
    const root = await fixture();
    try {
      const result = spawnSync("bun", [
        "scripts/feature-planner/project-context.mjs", "--json", "--root", root,
        "--scope", "apps/missing"
      ], { encoding: "utf8" });
      expect(result.status).toBe(0);
      expect(JSON.parse(result.stdout).status).toBe("partial");
    } finally { await rm(root, { recursive: true, force: true }); }
  });

  test("empty repositories produce a partial inventory", async () => {
    const root = await mkdtemp(join(tmpdir(), "feature-planner-empty-"));
    try {
      const result = spawnSync("bun", [
        "scripts/feature-planner/project-context.mjs", "--json", "--root", root
      ], { encoding: "utf8" });
      expect(result.status).toBe(0);
      expect(JSON.parse(result.stdout).status).toBe("partial");
    } finally { await rm(root, { recursive: true, force: true }); }
  });

  test("architecture map detects circular dependencies using Madge", async () => {
    const root = await fixture();
    try {
      const result = spawnSync("bun", [
        "scripts/feature-planner/architecture-map.mjs", "--json", "--root", root,
        "--scope", "apps/api"
      ], { encoding: "utf8" });
      const parsed = JSON.parse(result.stdout);
      expect(parsed.findings.some(item => item.category === "circular-dependency")).toBe(true);
    } finally { await rm(root, { recursive: true, force: true }); }
  });

  test("event inventory links literal producer and consumer event names", async () => {
    const root = await fixture();
    try {
      const result = spawnSync("bun", [
        "scripts/feature-planner/event-inventory.mjs", "--json", "--root", root
      ], { encoding: "utf8" });
      const parsed = JSON.parse(result.stdout);
      expect(parsed.findings.some(item => item.category === "producer-event-consumer-candidate")).toBe(true);
    } finally { await rm(root, { recursive: true, force: true }); }
  });

  test("inspection does not modify fixture files", async () => {
    const root = await fixture();
    try {
      const before = await readFile(join(root, "package.json"), "utf8");
      spawnSync("bun", [
        "scripts/feature-planner/project-context.mjs", "--json", "--root", root
      ], { encoding: "utf8" });
      const after = await readFile(join(root, "package.json"), "utf8");
      expect(after).toBe(before);
      expect((await stat(join(root, "package.json"))).size).toBe(Buffer.byteLength(before));
    } finally { await rm(root, { recursive: true, force: true }); }
  });
});
