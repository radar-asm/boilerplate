import { readdir, readFile, stat } from "node:fs/promises";
import { resolve, relative, extname, join, sep } from "node:path";

export const IGNORED = new Set([
  ".git", "node_modules", "dist", "build", ".next", "coverage",
  ".turbo", ".cache", "out", "vendor", "tmp", ".vercel"
]);
const SOURCE_EXTENSIONS = new Set([".ts", ".tsx", ".js", ".jsx", ".mjs", ".cjs", ".mts", ".cts", ".sql", ".prisma"]);

export function parseArgs(argv) {
  const args = { format: "text", scope: ".", root: process.cwd() };
  for (let i = 0; i < argv.length; i += 1) {
    const value = argv[i];
    if (value === "--json") args.format = "json";
    else if (value === "--format" && argv[i + 1]) args.format = argv[++i];
    else if (value === "--scope" && argv[i + 1]) args.scope = argv[++i];
    else if (value === "--root" && argv[i + 1]) args.root = argv[++i];
    else if (value === "--help" || value === "-h") args.help = true;
    else throw new Error(`Unknown or incomplete argument: ${value}`);
  }
  if (!["json", "text"].includes(args.format)) throw new Error("--format must be json or text");
  args.root = resolve(args.root);
  args.scope = args.scope === "." ? "" : args.scope.replace(/^\.\//, "").replace(/\\/g, "/");
  return args;
}

export async function walk(root, scope = "") {
  const base = resolve(root, scope || ".");
  const relativeBase = relative(root, base);
  if (relativeBase === ".." || relativeBase.startsWith(`..${sep}`) || relativeBase.startsWith(sep)) {
    throw new Error("--scope must remain inside the repository root");
  }
  const files = [];
  let partial = false;
  async function visit(dir) {
    let entries;
    try { entries = await readdir(dir, { withFileTypes: true }); }
    catch { partial = true; return; }
    entries.sort((a, b) => a.name.localeCompare(b.name));
    for (const entry of entries) {
      if (IGNORED.has(entry.name)) continue;
      const path = join(dir, entry.name);
      if (entry.isSymbolicLink()) continue;
      if (entry.isDirectory()) await visit(path);
      else if (entry.isFile()) files.push(relative(root, path).replace(/\\/g, "/"));
    }
  }
  try {
    const info = await stat(base);
    if (info.isDirectory()) await visit(base);
    else if (info.isFile()) files.push(relative(root, base).replace(/\\/g, "/"));
  } catch { partial = true; }
  return { files, partial };
}

export async function readText(root, path) {
  try { return await readFile(resolve(root, path), "utf8"); }
  catch { return null; }
}

export function evidence(path, content, pattern, group = 0) {
  const result = [];
  const flags = pattern.flags.includes("g") ? pattern.flags : pattern.flags + "g";
  const re = new RegExp(pattern.source, flags);
  for (const match of content.matchAll(re)) {
    const before = content.slice(0, match.index);
    const line = before.split("\n").length;
    result.push({ path, line, excerpt: (match[group] ?? match[0]).trim().slice(0, 240) });
  }
  return result;
}

export function finding(category, description, refs = [], confidence = "medium") {
  return { category, description, evidence: refs, confidence };
}

export async function packageManifests(root, files) {
  const paths = files.filter(path => path === "package.json" || path.endsWith("/package.json"));
  const output = [];
  for (const path of paths) {
    const content = await readText(root, path);
    if (!content) continue;
    try { output.push({ path, data: JSON.parse(content) }); } catch {}
  }
  return output;
}

export async function sourceFiles(root, files) {
  const result = [];
  for (const path of files) {
    if (!SOURCE_EXTENSIONS.has(extname(path))) continue;
    const content = await readText(root, path);
    if (content !== null) result.push({ path, content });
  }
  return result;
}

export function emit(tool, args, findings, limitations = [], partial = false) {
  const status = partial ? "partial" : "success";
  const result = { tool, status, scope: args.scope || ".", findings, limitations };
  if (args.format === "json") process.stdout.write(JSON.stringify(result, null, 2) + "\n");
  else {
    process.stdout.write(`# ${tool}\nStatus: ${status}\nScope: ${result.scope}\n\n`);
    if (!findings.length) process.stdout.write("No findings.\n");
    for (const item of findings) {
      process.stdout.write(`- [${item.category}] ${item.description} (confidence: ${item.confidence})\n`);
      for (const ref of item.evidence || []) process.stdout.write(`  - ${ref.path}${ref.line ? ":" + ref.line : ""}${ref.excerpt ? " — " + ref.excerpt : ""}\n`);
    }
    if (limitations.length) {
      process.stdout.write("\n## Limitations\n");
      for (const item of limitations) process.stdout.write(`- ${item}\n`);
    }
  }
  return result;
}

export function fail(tool, message, format = "text") {
  const result = { tool, status: "failed", scope: ".", findings: [], limitations: [message] };
  if (format === "json") process.stdout.write(JSON.stringify(result, null, 2) + "\n");
  else process.stderr.write(`${tool}: ${message}\n`);
  process.exitCode = 1;
  return result;
}

export async function run(tool, inspect, argv = process.argv.slice(2)) {
  let args;
  try { args = parseArgs(argv); }
  catch (error) {
    const jsonRequested = argv.includes("--json") ||
      (argv.includes("--format") && argv[argv.indexOf("--format") + 1] === "json");
    return fail(tool, error instanceof Error ? error.message : String(error), jsonRequested ? "json" : "text");
  }
  if (args.help) {
    process.stdout.write(`Usage: bun scripts/feature-planner/${tool}.mjs [--json|--format text|json] [--scope path] [--root path]\n`);
    return;
  }
  try {
    const result = await inspect(args);
    emit(tool, args, result.findings, result.limitations, result.partial);
    if (result.failed) process.exitCode = 1;
  } catch (error) {
    fail(tool, error instanceof Error ? error.message : String(error), args.format);
  }
}
