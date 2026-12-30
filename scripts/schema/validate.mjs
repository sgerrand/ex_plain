// Checks captured requests against Plain's GraphQL schema.
//
// Usage: node validate.mjs requests.json [schema.graphql]
//
// Downloads the published schema unless a schema file is given.

import { readFile } from "node:fs/promises";
import {
  buildSchema,
  getOperationAST,
  getVariableValues,
  NoDeprecatedCustomRule,
  parse,
  validate,
} from "graphql";

const SCHEMA_URL = "https://core-api.uk.plain.com/graphql/v1/schema.graphql";

async function loadSchema(file) {
  if (file) return readFile(file, "utf8");

  const response = await fetch(SCHEMA_URL, { signal: AbortSignal.timeout(30_000) });
  if (!response.ok) throw new Error(`GET ${SCHEMA_URL} returned HTTP ${response.status}`);
  return response.text();
}

const [requestsFile, schemaFile] = process.argv.slice(2);
const requests = JSON.parse(await readFile(requestsFile, "utf8"));
const schema = buildSchema(await loadSchema(schemaFile), { assumeValidSDL: true });

const annotate = (level, message) =>
  console.log(process.env.GITHUB_ACTIONS ? `::${level}::${message}` : `${level}: ${message}`);

const deprecations = new Map();
let failed = 0;

for (const { query, variables } of requests) {
  const document = parse(query);
  const operation = getOperationAST(document);
  const name = operation.name.value;

  const errors = [...validate(schema, document)];
  if (errors.length === 0) {
    const result = getVariableValues(schema, operation.variableDefinitions ?? [], variables);
    errors.push(...(result.errors ?? []));
  }

  if (errors.length > 0) failed += 1;
  for (const message of new Set(errors.map((error) => error.message))) {
    annotate("error", `${name}: ${message}`);
  }

  for (const { message } of validate(schema, document, [NoDeprecatedCustomRule])) {
    deprecations.set(message, (deprecations.get(message) ?? new Set()).add(name));
  }
}

if (deprecations.size > 0) {
  annotate("warning", `${deprecations.size} deprecated fields are in use. See the log.`);
  for (const [message, names] of deprecations) {
    console.log(`  ${message} (${[...names].join(", ")})`);
  }
}

console.log(`${requests.length - failed} of ${requests.length} requests are valid`);
process.exitCode = failed > 0 ? 1 : 0;
