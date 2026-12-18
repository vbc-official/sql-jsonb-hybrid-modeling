#!/usr/bin/env python3
"""Python runner and input validator for sql-jsonb-hybrid-modeling."""

import argparse
import json
import sys
from pathlib import Path
from typing import Any, Dict, List

SKILL_SPEC: Dict[str, Any] = json.loads(r"""{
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
}""")


def build_template() -> Dict[str, str]:
    """Create starter JSON keyed by every required field."""
    return {item["field"]: "" for item in SKILL_SPEC["inputsRequired"]}


def validate_payload(payload: Dict[str, Any]) -> Dict[str, Any]:
    """Validate input JSON against required fields."""
    missing: List[str] = []
    present: List[str] = []
    for item in SKILL_SPEC["inputsRequired"]:
        field = item["field"]
        val = payload.get(field)
        if val is None or (isinstance(val, str) and not val.strip()):
            missing.append(field)
        else:
            present.append(field)
    total = len(SKILL_SPEC["inputsRequired"])
    score = round((len(present) / total) * 100, 1) if total else 100.0
    return {
        "skill": SKILL_SPEC["slug"],
        "ready": len(missing) == 0,
        "readinessPercent": score,
        "presentFields": present,
        "missingFields": missing,
    }


def render_runbook(payload: Dict[str, Any]) -> str:
    """Render structured Markdown runbook from supplied inputs."""
    lines = [
        f"# Runbook: [{SKILL_SPEC['id']}] {SKILL_SPEC['title']}",
        f"- Category: {SKILL_SPEC['category']}",
        "",
        "## Provided Inputs",
    ]
    for item in SKILL_SPEC["inputsRequired"]:
        field = item["field"]
        lines.append(f"- **{field}**: {payload.get(field, '<missing>')}")
    lines.append("")
    lines.append("## Workflow Steps")
    for idx, step in enumerate(SKILL_SPEC["workflowSteps"], start=1):
        lines.append(f"{idx}. **{step['stepTitle']}**")
        for act in step["actions"]:
            lines.append(f"   - {act}")
    lines.append("")
    lines.append("## Checklist")
    for chk in SKILL_SPEC["checklist"]:
        lines.append(f"- [ ] {chk}")
    return "\n".join(lines)


def main() -> int:
    parser = argparse.ArgumentParser(description=f"Runner for {SKILL_SPEC['slug']}")
    parser.add_argument("--info", action="store_true")
    parser.add_argument("--checklist", action="store_true")
    parser.add_argument("--template", metavar="FILE")
    parser.add_argument("--validate", metavar="FILE")
    parser.add_argument("--runbook", metavar="FILE")
    args = parser.parse_args()

    if args.template:
        out_path = Path(args.template)
        out_path.write_text(json.dumps(build_template(), indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        print(f"Wrote starter input template to {out_path}")
        return 0
    if args.validate:
        data = json.loads(Path(args.validate).read_text(encoding="utf-8"))
        report = validate_payload(data)
        print(json.dumps(report, indent=2, ensure_ascii=False))
        return 0 if report["ready"] else 2
    if args.runbook:
        data = json.loads(Path(args.runbook).read_text(encoding="utf-8"))
        print(render_runbook(data))
        return 0
    if args.checklist:
        for idx, chk in enumerate(SKILL_SPEC["checklist"], start=1):
            print(f"{idx}. [ ] {chk}")
        return 0

    print(json.dumps({
        "id": SKILL_SPEC["id"],
        "slug": SKILL_SPEC["slug"],
        "title": SKILL_SPEC["title"],
        "category": SKILL_SPEC["category"],
        "requiredInputCount": len(SKILL_SPEC["inputsRequired"]),
        "workflowStepCount": len(SKILL_SPEC["workflowSteps"]),
    }, indent=2, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
