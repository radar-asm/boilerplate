import { run, walk, sourceFiles, finding, evidence } from "./lib.mjs";

await run("frontend-inventory", async args => {
  const scan = await walk(args.root, args.scope);
  const sources = await sourceFiles(args.root, scan.files);
  const frontendFiles = sources.filter(file => /(^|\/)(app|pages|src|components|features|hooks|stores|state)(\/|$)/i.test(file.path) && /\.(tsx?|jsx?)$/.test(file.path));
  const findings = [];
  for (const file of frontendFiles) {
    if (/(^|\/)(page|layout|loading|error|not-found|route)\.(tsx?|jsx?)$/.test(file.path)) findings.push(finding("route-or-page-candidate", `Frontend route/page: ${file.path}`, [{ path: file.path, line: 1 }], "medium"));
    if (/(^|\/)(components?)(\/|$)/i.test(file.path)) findings.push(finding("component-candidate", `Component file: ${file.path}`, [{ path: file.path, line: 1 }], "medium"));
    if (/(^|\/)(hooks?)(\/|$)/i.test(file.path) || /\bfunction\s+use[A-Z]\w*/.test(file.content)) findings.push(finding("hook-candidate", `Hook file or declaration: ${file.path}`, [{ path: file.path, line: 1 }], "medium"));
    for (const [category, pattern] of [
      ["api-client-candidate", /\b(fetch|axios|useSWR|useQuery|queryFn)\b/g],
      ["form-candidate", /\b(useForm|handleSubmit|FormData|<form)\b/g],
      ["validation-candidate", /\b(zodResolver|safeParse|z\.object)\b/g],
      ["realtime-subscription-candidate", /\b(EventSource|WebSocket|subscribe|addEventListener)\b/g],
      ["state-store-candidate", /\b(create\(|createStore|useReducer|useState|zustand)\b/g]
    ]) for (const ref of evidence(file.path, file.content, pattern)) findings.push(finding(category, ref.excerpt, [ref], "low"));
  }
  const hasFrontend = frontendFiles.length > 0;
  const limitations = [];
  if (!hasFrontend) limitations.push("No recognizable frontend source files were found in the inspected scope.");
  if (scan.partial) limitations.push("Some directories could not be read; frontend inventory may be incomplete.");
  limitations.push("Routes, components, hooks, API clients, forms, state, and realtime usage are heuristic candidates. Follow imports and runtime composition to confirm actual consumers.");
  return { findings, limitations, partial: scan.partial || !hasFrontend };
});
