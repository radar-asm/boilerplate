import { run, walk, sourceFiles, finding, evidence } from "./lib.mjs";

await run("data-model-report", async args => {
  const scan = await walk(args.root, args.scope);
  const sources = await sourceFiles(args.root, scan.files);
  const findings = [];
  const migrations = scan.files.filter(path => /(^|\/)(migrations?|drizzle|prisma|schema)(\/|\.)/i.test(path) && /\.(sql|ts|js|prisma)$/.test(path));
  for (const path of migrations) findings.push(finding("migration-or-schema-file", `Schema/migration candidate: ${path}`, [{ path, line: 1 }], "medium"));
  const rules = [
    ["table-definition", /\b(pgTable|mysqlTable|sqliteTable|CREATE\s+TABLE|model\s+\w+)\b/gi],
    ["column-or-field-definition", /\b(serial|bigserial|varchar|text|integer|boolean|timestamp|numeric|decimal|uuid|REFERENCES|FOREIGN\s+KEY)\b/gi],
    ["constraint-or-index", /\b(UNIQUE|CHECK|PRIMARY\s+KEY|FOREIGN\s+KEY|CREATE\s+INDEX|uniqueIndex|index\s*\()/gi],
    ["transaction-boundary", /\b(transaction|beginTransaction|withTransaction|\.transaction\s*\()/gi],
    ["data-read-write-candidate", /\b(insert|update|delete|select|query|findMany|findFirst|execute)\s*\(/gi],
    ["validation-schema", /\b(z\.object|z\.enum|z\.number|z\.string|safeParse|parseAsync)\s*\(/gi]
  ];
  for (const file of sources) for (const [category, pattern] of rules) {
    for (const ref of evidence(file.path, file.content, pattern)) findings.push(finding(category, ref.excerpt, [ref], category === "table-definition" ? "high" : "low"));
  }
  const limitations = [];
  if (!migrations.length) limitations.push("No conventional migration/schema paths were detected.");
  if (scan.partial) limitations.push("Some directories could not be read; data-model inventory may be incomplete.");
  limitations.push("This is static source inspection only. It does not connect to a database, introspect live schemas, prove foreign-key relationships, or reliably reconstruct transaction boundaries. Distinguish migration definitions from application validation and assumptions.");
  return { findings, limitations, partial: scan.partial };
});
