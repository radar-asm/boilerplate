import madge from "madge";
import { resolve } from "node:path";
import { run, walk, sourceFiles, finding } from "./lib.mjs";

await run("architecture-map", async args => {
  const scan = await walk(args.root, args.scope);
  const sources = await sourceFiles(args.root, scan.files);
  const findings = [];
  const roots = [...new Set(sources.map(file => file.path.split("/").slice(0, 2).join("/")))].sort();
  for (const root of roots) {
    findings.push(finding("module-boundary-candidate", `Source files exist under ${root}`, [{ path: root }], "medium"));
  }
  const entrypoints = sources.filter(file =>
    /(^|\/)(index|main|server|router|route|page|layout)\.(ts|tsx|js|jsx|mjs)$/.test(file.path)
  );
  for (const file of entrypoints) {
    findings.push(finding("entrypoint-candidate", `Potential entrypoint: ${file.path}`, [{ path: file.path, line: 1 }], "medium"));
  }

  let partial = scan.partial;
  const limitations = [];
  try {
    const target = resolve(args.root, args.scope || ".");
    const graph = await madge(target, {
      baseDir: args.root,
      fileExtensions: ["ts", "tsx", "js", "jsx", "mjs", "cjs"],
      excludeRegExp: [/node_modules/, /\.next/, /dist/, /build/]
    });
    const dependencies = graph.obj();
    for (const [from, targets] of Object.entries(dependencies)) {
      for (const to of targets) {
        findings.push(finding("module-dependency", `${from} depends on ${to}`, [{ path: from }, { path: to }], "high"));
      }
    }
    for (const cycle of graph.circular()) {
      findings.push(finding("circular-dependency", cycle.join(" → "), cycle.map(path => ({ path })), "high"));
    }
    const warnings = graph.warnings();
    if (warnings.length) {
      partial = true;
      for (const warning of warnings) limitations.push(`Madge warning: ${warning}`);
    }
  } catch (error) {
    partial = true;
    limitations.push(`Dependency graph could not be completed: ${error instanceof Error ? error.message : String(error)}`);
  }

  limitations.push("Module boundaries and entrypoints are candidates based on source paths and names; confirm ownership from imports and composition roots.");
  limitations.push("Dependency relationships and cycles are derived with the repository's existing Madge installation. Dynamic imports, runtime dependency injection, generated modules, and unresolved aliases may remain invisible.");
  return { findings, limitations, partial };
});
