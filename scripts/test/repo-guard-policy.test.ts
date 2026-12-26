import assert from "node:assert/strict";
import { describe, test } from "node:test";
import {
  inspectEmptySource,
  inspectPackageManifest,
  inspectProductionFixtures,
  inspectTestPlacement,
} from "../repo-guard-policies";

void describe("repository guard policies", () => {
  void test("rejects empty TypeScript source files", () => {
    assert.equal(inspectEmptySource("  \n", "apps/api/empty.ts").length, 1);
  });

  void test("rejects empty package manifests", () => {
    assert.equal(inspectPackageManifest("", "apps/api/package.json").length, 1);
  });

  void test("rejects application manifests with empty scripts", () => {
    const violations = inspectPackageManifest(
      JSON.stringify({
        name: "@boilerplate/api",
        private: true,
        scripts: {},
      }),
      "apps/api/package.json",
    );
    assert.ok(
      violations.some((violation) => violation.includes("[package-scripts]")),
    );
  });

  void test("rejects manifests without a package name", () => {
    const violations = inspectPackageManifest(
      JSON.stringify({ private: true, scripts: { test: "bun test" } }),
      "apps/api/package.json",
    );
    assert.ok(
      violations.some((violation) => violation.includes("[package-name]")),
    );
  });

  void test("accepts a complete workspace package manifest", () => {
    const violations = inspectPackageManifest(
      JSON.stringify({
        name: "@boilerplate/shared",
        private: true,
        type: "module",
        dependencies: { zod: "^4.6.7" },
      }),
      "packages/shared/package.json",
    );
    assert.deepEqual(violations, []);
  });

  void test("rejects test files outside the owning test directory", () => {
    assert.equal(
      inspectTestPlacement("apps/frontend/src/features/orders/order.test.ts").length,
      1,
    );
    assert.equal(
      inspectTestPlacement("apps/frontend/test/unit/order.test.ts").length,
      0,
    );
    assert.equal(
      inspectTestPlacement("apps/api/test/integration/health.test.ts").length,
      0,
    );
    assert.equal(
      inspectTestPlacement("scripts/test/repo-guard.test.ts").length,
      0,
    );
  });

  void test("rejects fixtures and mocks in production source", () => {
    assert.equal(
      inspectProductionFixtures(
        "apps/frontend/src/features/orders/fixtures/orders.ts",
      ).length,
      1,
    );
    assert.equal(
      inspectProductionFixtures(
        "apps/api/domain/orders/order.fixture.ts",
      ).length,
      1,
    );
    assert.equal(
      inspectProductionFixtures(
        "apps/frontend/test/fixtures/orders.ts",
      ).length,
      0,
    );
  });
});
