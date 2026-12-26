function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

export function inspectEmptySource(
  content: string,
  relPath: string,
): readonly string[] {
  return content.trim().length === 0
    ? [`[no-empty-source] Empty source file: ${relPath}`]
    : [];
}

function inspectPackageName(
  manifest: Record<string, unknown>,
  relPath: string,
): readonly string[] {
  if (typeof manifest.name === "string" && manifest.name.trim().length > 0) {
    return [];
  }
  return [`[package-name] Missing package name: ${relPath}`];
}

function inspectPackagePrivacy(
  manifest: Record<string, unknown>,
  relPath: string,
): readonly string[] {
  if (manifest.private === true) {
    return [];
  }
  return [`[package-private] Workspace package must be private: ${relPath}`];
}

function inspectPackageScripts(
  manifest: Record<string, unknown>,
  relPath: string,
): readonly string[] {
  const scripts = manifest.scripts;
  if (scripts === undefined) {
    return relPath.startsWith("apps/")
      ? [`[package-scripts] Application manifest requires scripts: ${relPath}`]
      : [];
  }
  if (!isRecord(scripts)) {
    return [`[package-scripts] Invalid scripts map: ${relPath}`];
  }
  const validScripts = Object.values(scripts).every(
    (script) => typeof script === "string" && script.trim().length > 0,
  );
  const hasApplicationScripts =
    !relPath.startsWith("apps/") || Object.keys(scripts).length > 0;
  if (validScripts && hasApplicationScripts) {
    return [];
  }
  return [`[package-scripts] Invalid scripts map: ${relPath}`];
}

export function inspectPackageManifest(
  content: string,
  relPath: string,
): readonly string[] {
  let parsed: unknown;
  try {
    parsed = JSON.parse(content);
  } catch {
    return [`[invalid-package-json] Invalid or empty manifest: ${relPath}`];
  }
  if (!isRecord(parsed)) {
    return [`[invalid-package-json] Manifest must be an object: ${relPath}`];
  }
  return [
    ...inspectPackageName(parsed, relPath),
    ...inspectPackagePrivacy(parsed, relPath),
    ...inspectPackageScripts(parsed, relPath),
  ];
}

const TEST_FILE_PATTERN = /\\.(test|spec)\\.(?:ts|tsx|mts|cts|js|jsx|mjs|cjs)$/;
const TEST_ROOTS = [
  "apps/api/test/",
  "apps/frontend/test/",
  "packages/",
  "scripts/test/",
] as const;

function isAllowedTestPath(relPath: string): boolean {
  if (relPath.startsWith("packages/")) {
    return /(^|\\/)test\\//.test(relPath);
  }
  return TEST_ROOTS.some((root) => relPath.startsWith(root));
}

function isProductionSourcePath(relPath: string): boolean {
  return (
    relPath.startsWith("apps/api/") ||
    relPath.startsWith("apps/frontend/src/") ||
    relPath.startsWith("packages/") ||
    relPath.startsWith("scripts/")
  ) && !/(^|\\/)test\\//.test(relPath);
}

export function inspectTestPlacement(relPath: string): readonly string[] {
  if (!TEST_FILE_PATTERN.test(relPath) || isAllowedTestPath(relPath)) {
    return [];
  }
  return [
    `[test-location] Test files must live under the owning app's test/ directory: ${relPath}`,
  ];
}

export function inspectProductionFixtures(relPath: string): readonly string[] {
  if (!isProductionSourcePath(relPath)) {
    return [];
  }
  const hasFixtureDirectory = /(^|\\/)(?:__fixtures__|fixtures?|__mocks__)(\\/|$)/i.test(
    relPath,
  );
  const hasFixtureFileName = /(?:^|[._-])fixtures?(?:[._-]|$)/i.test(
    relPath.split("/").at(-1) ?? "",
  );
  return hasFixtureDirectory || hasFixtureFileName
    ? [`[production-fixture] Test fixtures and mocks belong under test/fixtures: ${relPath}`]
    : [];
}
