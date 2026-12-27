import { run, walk, packageManifests, finding, evidence, readText } from "./lib.mjs";

await run("project-context", async args => {
  const scan = await walk(args.root, args.scope);
  const manifests = await packageManifests(args.root, scan.files);
  const findings = [];
  const top = [...new Set(scan.files.map(path => path.split("/")[0]))].sort();
  findings.push(finding("repository-structure", `Detected top-level entries: ${top.join(", ") || "(empty)"}`, [], "high"));
  const workspace = manifests.find(item => item.path === "package.json");
  for (const item of manifests) {
    const name = item.data.name || item.path;
    const commands = Object.entries(item.data.scripts || {}).map(([key, value]) => `${key}: ${value}`);
    findings.push(finding("package", `${name}; dependencies declared: ${Object.keys(item.data.dependencies || {}).length}; devDependencies declared: ${Object.keys(item.data.devDependencies || {}).length}; commands: ${commands.join(" | ") || "none"}`, [{ path: item.path, line: 1 }], "high"));
  }
  if (workspace?.data.workspaces) findings.push(finding("workspace", `Workspace patterns: ${JSON.stringify(workspace.data.workspaces)}`, [{ path: workspace.path, line: 1 }], "high"));
  const versions = [];
  for (const path of [".bun-version", ".node-version", ".nvmrc", "package.json", "pnpm-workspace.yaml", "bun.lock", "bun.lockb", "pnpm-lock.yaml", "yarn.lock", "package-lock.json"]) {
    if (scan.files.includes(path)) versions.push(path);
  }
  if (versions.length) findings.push(finding("tooling", `Detected runtime/package-manager indicators: ${versions.join(", ")}`, versions.map(path => ({ path, line: 1 })), "high"));
  const instructions = scan.files.filter(path => /(^|\/)(AGENTS\.md|CLAUDE\.md|GEMINI\.md|CONTRIBUTING\.md)$/.test(path) || path === ".github/copilot-instructions.md");
  for (const path of instructions) findings.push(finding("agent-instructions", `Instruction/contribution file: ${path}`, [{ path, line: 1 }], "high"));
  const docs = scan.files.filter(path => /(^|\/)(architecture|system-design|tech-stack)(\.|\/)/i.test(path));
  for (const path of docs) findings.push(finding("architecture-document", `Potential architecture documentation: ${path}`, [{ path, line: 1 }], "medium"));
  const limitations = [];
  if (!manifests.length) limitations.push("No package.json manifests were found in the inspected scope.");
  if (scan.partial) limitations.push("One or more directories could not be read; the repository inventory is incomplete.");
  limitations.push("Manifest dependencies are reported as declarations only; this tool does not determine whether a dependency is actively imported or used.");
  return { findings, limitations, partial: scan.partial || !manifests.length };
});
