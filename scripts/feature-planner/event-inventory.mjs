import { run, walk, sourceFiles, finding, evidence } from "./lib.mjs";

await run("event-inventory", async args => {
  const scan = await walk(args.root, args.scope);
  const sources = await sourceFiles(args.root, scan.files);
  const findings = [];
  const patterns = [
    ["producer-candidate", /\b(emit|publish|dispatch|send|broadcast|trigger)\w*\s*\(/gi],
    ["consumer-candidate", /\b(on|once|subscribe|consume|listen|addEventListener)\w*\s*\(/gi],
    ["event-name-candidate", /["'`]([a-z][a-z0-9_.:-]*(?:created|updated|deleted|changed|completed|failed|received|requested))["'`]/gi],
    ["channel-candidate", /\b(channel|topic|stream|eventName|eventType)\s*[:=]\s*["'`]([^"'`]+)["'`]/gi]
  ];
  for (const file of sources) for (const [category, pattern] of patterns) {
    for (const ref of evidence(file.path, file.content, pattern)) findings.push(finding(category, ref.excerpt, [ref], "low"));
  }
  const limitations = [];
  if (scan.partial) limitations.push("Some directories could not be read; event inventory may be incomplete.");
  limitations.push("The tool reports producer/consumer candidates independently. It does not claim a producer → event → consumer relationship unless source code explicitly connects them; verify payload schemas and subscriptions manually.");
  return { findings, limitations, partial: scan.partial };
});
