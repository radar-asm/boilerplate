import { ESLint } from "eslint";
import assert from "node:assert/strict";
import { describe, test } from "node:test";

void describe("frontend architecture policies", () => {
  void test("rejects features importing App Router pages", async () => {
    const eslint = new ESLint();
    const [result] = await eslint.lintText(
      `import Page from "../../app/page";
export { Page };`,
      {
        filePath:
          "apps/frontend/src/features/fixture/architecture-policy.fixture.tsx",
      },
    );

    assert.ok(
      result?.messages.some(
        (message) => message.ruleId === "boundaries/dependencies",
      ),
      JSON.stringify(result?.messages),
    );
  });

  void test("rejects cross-feature imports that bypass the feature entrypoint", async () => {
    const eslint = new ESLint();
    const [result] = await eslint.lintText(
      `import { BillingCard } from "../../billing/components/billing-card";
export { BillingCard };`,
      {
        filePath:
          "apps/frontend/src/features/orders/components/order-card.tsx",
      },
    );

    assert.ok(
      result?.messages.some(
        (message) => message.ruleId === "boundaries/dependencies",
      ),
      JSON.stringify(result?.messages),
    );
  });

  void test("allows cross-feature imports through the feature entrypoint", async () => {
    const eslint = new ESLint();
    const [result] = await eslint.lintText(
      `import { BillingCard } from "../../billing";
export { BillingCard };`,
      {
        filePath:
          "apps/frontend/src/features/orders/components/order-card.tsx",
      },
    );

    assert.equal(
      result?.messages.some(
        (message) => message.ruleId === "boundaries/dependencies",
      ),
      false,
      JSON.stringify(result?.messages),
    );
  });
});
