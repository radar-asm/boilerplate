import { run, walk, sourceFiles, finding, evidence } from "./lib.mjs";

await run("api-inventory", async args => {
  const scan = await walk(args.root, args.scope);
  const sources = await sourceFiles(args.root, scan.files);
  const findings = [];
  const routeFiles = sources.filter(file => /(^|\/)(routes?|router|controllers?|handlers?)(\/|\.)/i.test(file.path) || /(^|\/)route\.(ts|js)$/.test(file.path));
  for (const file of routeFiles) {
    const methods = evidence(file.path, file.content, /\.(get|post|put|patch|delete|options|all)\s*\(\s*["'`]([^"'`]+)["'`]/gi);
    const nextMethods = evidence(file.path, file.content, /\b(GET|POST|PUT|PATCH|DELETE|OPTIONS|HEAD)\s*\(/g);
    const patterns = [...methods, ...nextMethods];
    for (const ref of patterns) findings.push(finding("http-route-candidate", ref.excerpt, [ref], "medium"));
    for (const [category, pattern] of [
      ["middleware-candidate", /\b(auth|authenticate|authorization|authorize|requireRole|requirePermission|middleware)\w*\s*\(/gi],
      ["validation-candidate", /\b(zod|z\.|safeParse|parseAsync|validate|schema)\b/gi],
      ["service-call-candidate", /\b\w*(Service|UseCase|Controller)\b/g]
    ]) for (const ref of evidence(file.path, file.content, pattern)) findings.push(finding(category, ref.excerpt, [ref], "low"));
  }
  const limitations = [];
  if (!routeFiles.length) limitations.push("No conventional route/router/controller files were detected. Framework-specific routing may use different conventions.");
  if (scan.partial) limitations.push("Some directories could not be read; API inventory may be incomplete.");
  limitations.push("Route, middleware, validation, and service associations are heuristic candidates. Read the referenced handler and composition root to confirm request/response schemas and authorization behavior.");
  return { findings, limitations, partial: scan.partial || !routeFiles.length };
});
