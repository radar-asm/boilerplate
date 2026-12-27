import { run, walk, sourceFiles, finding, evidence } from "./lib.mjs";

await run("event-inventory", async args => {
  const scan = await walk(args.root, args.scope);
  const sources = await sourceFiles(args.root, scan.files);
  const findings = [];
  const producers = new Map();
  const consumers = new Map();
  const producerPattern = /\b(emit|publish|dispatch|send|broadcast|trigger)\w*\s*\(\s*["'`]([^"'`]+)["'`]/gi;
  const consumerPattern = /\b(on|once|subscribe|consume|listen)\w*\s*\(\s*["'`]([^"'`]+)["'`]/gi;
  for (const file of sources) {
    for (const ref of evidence(file.path, file.content, producerPattern)) {
      const match = ref.excerpt.match(/\b(emit|publish|dispatch|send|broadcast|trigger)\w*\s*\(\s*["'`]([^"'`]+)["'`]/i);
      if (match) {
        const name = match[2];
        producers.set(name, [...(producers.get(name) || []), ref]);
        findings.push(finding("event-producer-candidate", `Producer candidate for event ${name}`, [ref], "medium"));
      }
    }
    for (const ref of evidence(file.path, file.content, consumerPattern)) {
      const match = ref.excerpt.match(/\b(on|once|subscribe|consume|listen)\w*\s*\(\s*["'`]([^"'`]+)["'`]/i);
      if (match) {
        const name = match[2];
        consumers.set(name, [...(consumers.get(name) || []), ref]);
        findings.push(finding("event-consumer-candidate", `Consumer candidate for event ${name}`, [ref], "medium"));
      }
    }
    for (const ref of evidence(file.path, file.content, /\b(channel|topic|stream|eventName|eventType)\s*[:=]\s*["'`]([^"'`]+)["'`]/gi)) {
      findings.push(finding("channel-candidate", ref.excerpt, [ref], "low"));
    }
  }
  for (const [name, producerRefs] of producers) {
    const consumerRefs = consumers.get(name) || [];
    if (consumerRefs.length) {
      findings.push(finding("producer-event-consumer-candidate",
        `Potential relationship: producer → ${name} → consumer (${producerRefs.length} producer candidate(s), ${consumerRefs.length} consumer candidate(s))`,
        [...producerRefs, ...consumerRefs], "medium"));
    }
  }
  const limitations = [];
  if (scan.partial) limitations.push("Some directories could not be read; event inventory may be incomplete.");
  limitations.push("Producer/consumer links are matched by literal event name only. Indirect constants, typed event maps, wrappers, dynamic names, topic routing, and payload compatibility require source-level verification.");
  return { findings, limitations, partial: scan.partial };
});
