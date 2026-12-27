import { run, walk, finding, evidence, readText } from "./lib.mjs";

await run("project-knowledge", async args => {
  const scan = await walk(args.root, args.scope);
  const findings = [];
  const docs = scan.files.filter(path => {
    const name = path.split("/").at(-1).toLowerCase();
    return name === "readme.md" || name === "agents.md" || name === "claude.md" ||
      name === "contributing.md" || name === "errors.md" || /(^|\/)(docs|documentation|adr|adrs|contracts|openapi)(\/|$)/i.test(path) ||
      /(^|\/)(openapi|swagger|.*\.adr\.md)$/.test(path);
  });
  for (const path of docs) {
    const content = await readText(args.root, path);
    if (content === null) continue;
    const refs = [{ path, line: 1 }];
    const category = /adr|decision/i.test(path) ? "decision-record" :
      /error|issue|known/i.test(path) ? "known-issues" :
      /openapi|swagger|contract/i.test(path) ? "contract" :
      /agents|claude|contributing/i.test(path) ? "working-guidelines" : "documentation";
    findings.push(finding(category, `Documentation resource: ${path}`, refs, "high"));
    const staleSignals = evidence(path, content, /\b(outdated|deprecated|obsolete|TODO: update|FIXME: update|superseded)\b/gi);
    for (const ref of staleSignals) findings.push(finding("potentially-outdated", `Documentation contains a possible staleness marker: ${ref.excerpt}`, [ref], "low"));
  }
  const limitations = [];
  if (!docs.length) limitations.push("No recognized documentation or contract files were found in the inspected scope.");
  if (scan.partial) limitations.push("Some directories could not be read; documentation inventory may be incomplete.");
  limitations.push("Staleness is heuristic: marker matches are candidates for human review, not proof that documentation is outdated.");
  return { findings, limitations, partial: scan.partial || !docs.length };
});
