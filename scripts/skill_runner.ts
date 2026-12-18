import fs from "node:fs";
import path from "node:path";

export interface SkillInputSpec {
  field: string;
  detail: string;
}

export interface WorkflowStepSpec {
  stepTitle: string;
  actions: string[];
}

export interface SkillSpecification {
  id: string;
  slug: string;
  title: string;
  description: string;
  category: string;
  language: string;
  inputsRequired: SkillInputSpec[];
  workflowSteps: WorkflowStepSpec[];
  rules: string[];
  pitfalls: string[];
  checklist: string[];
}

export interface ValidationSummary {
  slug: string;
  ready: boolean;
  readinessPercent: number;
  presentFields: string[];
  missingFields: string[];
}

export const SKILL_SPEC: SkillSpecification = {
  "id": "074",
  "slug": "sql-jsonb-hybrid-modeling",
  "title": "When and How to Model Semi-Structured JSONB Columns Safely",
  "description": "Applies hybrid relational-plus-JSONB modeling in PostgreSQL, balancing schema flexibility with typed columns, GIN indexing, and JSON Schema validation.",
  "category": "Database & SQL Engineering",
  "language": "en",
  "nd30Compliant": false,
  "inputsRequired": [
    {
      "field": "Attribute Stability",
      "detail": "Which fields are universal/queried vs sparse/tenant-specific."
    },
    {
      "field": "Query & Update Patterns",
      "detail": "Containment (@>), key extraction (->>), or frequent partial key updates."
    },
    {
      "field": "Payload Size",
      "detail": "Average and max JSONB document size (TOAST threshold is ~2 KB)."
    },
    {
      "field": "PostgreSQL Version",
      "detail": "PG 12+ (SQL/JSON path), PG 14+ (subscripting), or PG 17+ (JSON_TABLE)."
    }
  ],
  "workflowSteps": [
    {
      "stepTitle": "Split Relational Columns from JSONB Metadata",
      "actions": [
        "Promote any field used in FOREIGN KEYs, JOINs, GROUP BYs, or ORDER BYs to a native typed column.",
        "Keep truly dynamic or sparse attributes (e.g., integration_config, raw_webhook_payload) in JSONB."
      ]
    },
    {
      "stepTitle": "Add Structural CHECK Constraints",
      "actions": [
        "Enforce jsonb_typeof(col) = 'object' and required keys via CHECK (metadata ? 'version' AND jsonb_typeof(metadata->'version') = 'number').",
        "Use pg_jsonschema if full JSON Schema Draft validation is needed."
      ]
    },
    {
      "stepTitle": "Choose the Right Index Strategy for JSONB",
      "actions": [
        "Use CREATE INDEX ... USING GIN (metadata jsonb_path_ops) for @> containment queries (e.g., metadata @> '{\"env\": \"prod\"}').",
        "Use expression B-tree indexes ((metadata->>'external_id')) or generated columns for high-selectivity equality/range lookups on specific keys."
      ]
    },
    {
      "stepTitle": "Optimize Updates and TOAST Behavior",
      "actions": [
        "Avoid updating a single key inside a large (> 2 KB) JSONB column on every request, as PostgreSQL rewrites the entire TOASTed value and generates full WAL.",
        "Use jsonb_set() cleanly or move high-churn counters out of JSONB into relational columns."
      ]
    },
    {
      "stepTitle": "Write Clean SQL/JSON Queries",
      "actions": [
        "Use @> containment instead of ->> when querying with a GIN index, because ->> does not use a GIN index.",
        "Use jsonb_path_query / @? for nested array filtering."
      ]
    }
  ],
  "rules": [
    "GIN Operator Rule: GIN (jsonb_path_ops) accelerates @> and @?; it does NOT accelerate ->> = 'val' (use an expression B-tree index for ->>).",
    "TOAST Threshold: JSONB values > ~2 KB are compressed and stored out-of-line in TOAST; frequent small updates to large JSONB cause severe write amplification.",
    "Type Safety: Always guard casts like (metadata->>'amount')::numeric with regex/typeof checks to avoid runtime query crashes."
  ],
  "pitfalls": [
    "Creating a GIN index on JSONB and wondering why WHERE data->>'status' = 'open' still does a Sequential Scan.",
    "Dumping an entire entity's core fields into a single JSONB column, losing foreign keys, NOT NULL, and compact storage.",
    "Updating a 50 KB JSONB document 100 times/sec to increment one nested counter, causing massive TOAST bloat."
  ],
  "checklist": [
    "Hybrid relational + JSONB table DDL with promoted core columns.",
    "CHECK constraint (or pg_jsonschema) validating JSONB shape.",
    "Matched index strategy (GIN jsonb_path_ops for @> or expression B-tree for ->>).",
    "EXPLAIN (ANALYZE) proof confirming index usage on JSONB predicates."
  ]
};

export function createInputTemplate(): Record<string, string> {
  const template: Record<string, string> = {};
  for (const item of SKILL_SPEC.inputsRequired) {
    template[item.field] = "";
  }
  return template;
}

export function validateSkillInput(payload: Record<string, unknown>): ValidationSummary {
  const presentFields: string[] = [];
  const missingFields: string[] = [];
  for (const item of SKILL_SPEC.inputsRequired) {
    const raw = payload[item.field];
    const hasValue = raw !== undefined && raw !== null && String(raw).trim().length > 0;
    if (hasValue) presentFields.push(item.field);
    else missingFields.push(item.field);
  }
  const total = SKILL_SPEC.inputsRequired.length;
  const readinessPercent = total > 0 ? Math.round((presentFields.length / total) * 1000) / 10 : 100;
  return { slug: SKILL_SPEC.slug, ready: missingFields.length === 0, readinessPercent, presentFields, missingFields };
}

function runCli(): void {
  const args = process.argv.slice(2);
  if (args.includes("--checklist")) {
    console.log(SKILL_SPEC.checklist.map((item, idx) => `${idx + 1}. [ ] ${item}`).join("\n"));
    return;
  }
  const tplIdx = args.indexOf("--template");
  if (tplIdx !== -1 && args[tplIdx + 1]) {
    const outPath = path.resolve(args[tplIdx + 1]);
    fs.writeFileSync(outPath, JSON.stringify(createInputTemplate(), null, 2) + "\n", "utf8");
    console.log("Wrote template:", outPath);
    return;
  }
  const valIdx = args.indexOf("--validate");
  if (valIdx !== -1 && args[valIdx + 1]) {
    const parsed = JSON.parse(fs.readFileSync(path.resolve(args[valIdx + 1]), "utf8")) as Record<string, unknown>;
    const result = validateSkillInput(parsed);
    console.log(JSON.stringify(result, null, 2));
    if (!result.ready) process.exitCode = 2;
    return;
  }
  console.log(JSON.stringify({
    id: SKILL_SPEC.id,
    slug: SKILL_SPEC.slug,
    title: SKILL_SPEC.title,
    category: SKILL_SPEC.category,
    inputs: SKILL_SPEC.inputsRequired.map((x) => x.field),
  }, null, 2));
}

if (process.argv[1] && process.argv[1].endsWith("skill_runner.ts")) {
  runCli();
}
