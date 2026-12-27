import { run, walk, packageManifests, finding } from "./lib.mjs";

await run("test-inventory", async args => {
  const scan = await walk(args.root, args.scope);
  const findings = [];
  const tests = scan.files.filter(path => /(^|\/)(__tests__|tests?|e2e|integration|contracts?)(\/|$)/i.test(path) || /\.(test|spec)\.[cm]?[jt]sx?$/.test(path));
  for (const path of tests) {
    const type = /e2e|playwright|cypress/i.test(path) ? "e2e-test" :
      /integration/i.test(path) ? "integration-test" :
      /contract/i.test(path) ? "contract-test" : "test-file";
    findings.push(finding(type, `Test resource: ${path}`, [{ path, line: 1 }], "high"));
  }
  const manifests = await packageManifests(args.root, scan.files);
  for (const item of manifests) for (const [name, command] of Object.entries(item.data.scripts || {})) {
    if (/test|coverage|check/i.test(name)) findings.push(finding("test-command", `${item.path}: ${name} = ${command}`, [{ path: item.path, line: 1 }], "high"));
  }
  const coverage = scan.files.filter(path => /(^|\/)(coverage|\.nyc_output)(\/|$)/.test(path) || /coverage\.(json|xml|info)$/.test(path));
  for (const path of coverage) findings.push(finding("coverage-artifact", `Existing coverage artifact: ${path}`, [{ path, line: 1 }], "low"));
  const limitations = [];
  if (!tests.length) limitations.push("No conventional test files or test directories were detected.");
  if (!coverage.length) limitations.push("No existing coverage report artifact was found; coverage cannot be inferred from test file counts.");
  if (scan.partial) limitations.push("Some directories could not be read; test inventory may be incomplete.");
  limitations.push("No tests were executed. Test file classification is based on path/name conventions and does not prove the test's assertions or coverage quality.");
  return { findings, limitations, partial: scan.partial || !tests.length };
});
