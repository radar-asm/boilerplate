import { run, walk, sourceFiles, finding, evidence } from "./lib.mjs";

await run("architecture-map", async args => {
  const scan = await walk(args.root, args.scope);
  const sources = await sourceFiles(args.root, scan.files);
  const findings = [];
  const roots = [...new Set(sources.map(x => x.path.split("/").slice(0, 2).join("/")))].sort();
  for (const root of roots) findings.push(finding("module-boundary", `Source files exist under ${root}`, [{ path: root }], "medium"));
  const graph = new Map();
  for (const file of sources) {
    const refs = evidence(file.path, file.content, /(?:import|export)\s+(?:[\s\S]*?\s+from\s+)?["']([^"']+)["']|import\(["']([^"']+)["']\)/g);
    const imports = refs.map(ref => ref.excerpt.match(/["']([^"']+)["']/)?.[1]).filter(Boolean);
    const internal = imports.filter(value => value.startsWith(".") || value.startsWith("@/") || value.startsWith("@boilerplate/"));
    if (internal.length) graph.set(file.path, internal);
    for (const ref of refs) findings.push(finding("module-dependency", `${file.path} references ${ref.excerpt}`, [{ path: file.path, line: ref.line, excerpt: ref.excerpt }], "medium"));
  }
  const entrypoints = sources.filter(file => /(^|\/)(index|main|server|router|route|page|layout)\.(ts|tsx|js|jsx|mjs)$/.test(file.path));
  for (const file of entrypoints) findings.push(finding("entrypoint-candidate", `Potential entrypoint: ${file.path}`, [{ path: file.path, line: 1 }], "medium"));
  const modules = new Map(sources.map(file => [file.path, file.content]));
  const resolveImport = (from, spec) => {
    if (!spec.startsWith(".")) return null;
    const base = from.split("/").slice(0, -1).join("/");
    const target = (base ? base + "/" : "") + spec;
    const normalized = target.split("/").reduce((parts, part) => part === ".." ? parts.slice(0, -1) : part === "." ? parts : [...parts, part], []).join("/");
    return [normalized, ...[".ts",".tsx",".js",".jsx",".mjs","/index.ts","/index.tsx"].map(ext => normalized + ext)].find(path => modules.has(path)) || null;
  };
  const resolved = new Map();
  for (const [from, specs] of graph) resolved.set(from, specs.map(spec => resolveImport(from, spec)).filter(Boolean));
  const visiting = new Set(), visited = new Set(), cycles = new Set();
  function visit(node, stack) {
    if (visiting.has(node)) { cycles.add([...stack.slice(stack.indexOf(node)), node].join(" -> ")); return; }
    if (visited.has(node)) return;
    visiting.add(node);
    for (const next of resolved.get(node) || []) visit(next, [...stack, node]);
    visiting.delete(node); visited.add(node);
  }
  for (const node of resolved.keys()) visit(node, []);
  for (const cycle of cycles) findings.push(finding("circular-dependency-candidate", cycle, [], "medium"));
  const limitations = [];
  if (scan.partial) limitations.push("Some directories could not be read; the dependency map is incomplete.");
  limitations.push("Dependency extraction is static and heuristic. Aliases, conditional exports, generated modules, package exports, and dynamic resolution may be missed. Only relative imports are resolved for cycle candidates.");
  return { findings, limitations, partial: scan.partial };
});
