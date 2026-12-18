#!/usr/bin/env bash
set -euo pipefail

SKILL_ID="074"
SKILL_SLUG="sql-jsonb-hybrid-modeling"
REPO_URL="https://github.com/vbc-official/sql-jsonb-hybrid-modeling.git"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

show_help() {
  cat <<EOF
Usage: bash scripts/quickstart.sh [--info | --inputs | --checklist | --template FILE | --validate FILE | --install DIR]
Skill: [${SKILL_ID}] ${SKILL_SLUG}
EOF
}

show_info() {
  printf 'Skill ID: %s\n' "${SKILL_ID}"
  printf 'Slug:     %s\n' "${SKILL_SLUG}"
  printf 'Repo:     %s\n' "${REPO_URL}"
}

show_inputs() {
  printf 'Required inputs for %s:\n' "${SKILL_SLUG}"
  printf '  - %s: %s\n' "Attribute Stability" "Which fields are universal/queried vs sparse/tenant-specific."
  printf '  - %s: %s\n' "Query & Update Patterns" "Containment (@>), key extraction (->>), or frequent partial key updates."
  printf '  - %s: %s\n' "Payload Size" "Average and max JSONB document size (TOAST threshold is ~2 KB)."
  printf '  - %s: %s\n' "PostgreSQL Version" "PG 12+ (SQL/JSON path), PG 14+ (subscripting), or PG 17+ (JSON_TABLE)."
}

show_checklist() {
  printf 'Verification checklist for %s:\n' "${SKILL_SLUG}"
  printf '%s\n' "1. [ ] Hybrid relational + JSONB table DDL with promoted core columns."
  printf '%s\n' "2. [ ] CHECK constraint (or pg_jsonschema) validating JSONB shape."
  printf '%s\n' "3. [ ] Matched index strategy (GIN jsonb_path_ops for @> or expression B-tree for ->>)."
  printf '%s\n' "4. [ ] EXPLAIN (ANALYZE) proof confirming index usage on JSONB predicates."
}

MODE="${1:---info}"
case "${MODE}" in
  --help|-h) show_help ;;
  --info) show_info ;;
  --inputs) show_inputs ;;
  --checklist) show_checklist ;;
  --playbook)
    printf 'Workflow Playbook for %s:\n' "${SKILL_SLUG}"
  printf '%s\n' "1. Split Relational Columns from JSONB Metadata"
  printf '   - %s\n' "Promote any field used in FOREIGN KEYs, JOINs, GROUP BYs, or ORDER BYs to a native typed column."
  printf '   - %s\n' "Keep truly dynamic or sparse attributes (e.g., integration_config, raw_webhook_payload) in JSONB."
  printf '%s\n' "2. Add Structural CHECK Constraints"
  printf '   - %s\n' "Enforce jsonb_typeof(col) = 'object' and required keys via CHECK (metadata ? 'version' AND jsonb_typeof(metadata->'version') = 'number')."
  printf '   - %s\n' "Use pg_jsonschema if full JSON Schema Draft validation is needed."
  printf '%s\n' "3. Choose the Right Index Strategy for JSONB"
  printf '   - %s\n' "Use CREATE INDEX ... USING GIN (metadata jsonb_path_ops) for @> containment queries (e.g., metadata @> '{'env': 'prod'}')."
  printf '   - %s\n' "Use expression B-tree indexes ((metadata->>'external_id')) or generated columns for high-selectivity equality/range lookups on specific keys."
  printf '%s\n' "4. Optimize Updates and TOAST Behavior"
  printf '   - %s\n' "Avoid updating a single key inside a large (> 2 KB) JSONB column on every request, as PostgreSQL rewrites the entire TOASTed value and generates full WAL."
  printf '   - %s\n' "Use jsonb_set() cleanly or move high-churn counters out of JSONB into relational columns."
  printf '%s\n' "5. Write Clean SQL/JSON Queries"
  printf '   - %s\n' "Use @> containment instead of ->> when querying with a GIN index, because ->> does not use a GIN index."
  printf '   - %s\n' "Use jsonb_path_query / @? for nested array filtering."
    printf '\nRules & Guardrails:\n'
  printf '  * %s\n' "GIN Operator Rule: GIN (jsonb_path_ops) accelerates @> and @?; it does NOT accelerate ->> = 'val' (use an expression B-tree index for ->>)."
  printf '  * %s\n' "TOAST Threshold: JSONB values > ~2 KB are compressed and stored out-of-line in TOAST; frequent small updates to large JSONB cause severe write amplification."
  printf '  * %s\n' "Type Safety: Always guard casts like (metadata->>'amount')::numeric with regex/typeof checks to avoid runtime query crashes."
    ;;
  --template)
    OUT_FILE="${2:-input-template.json}"
    if command -v python >/dev/null 2>&1; then python "${SCRIPT_DIR}/run_skill.py" --template "${OUT_FILE}"; else node "${SCRIPT_DIR}/validate_skill.js" --template "${OUT_FILE}"; fi
    ;;
  --validate)
    IN_FILE="${2:?Missing input JSON file path}"
    if command -v python >/dev/null 2>&1; then python "${SCRIPT_DIR}/run_skill.py" --validate "${IN_FILE}"; else node "${SCRIPT_DIR}/validate_skill.js" --validate "${IN_FILE}"; fi
    ;;
  --install)
    TARGET_DIR="${2:-.agents/skills/${SKILL_SLUG}}"
    git clone "${REPO_URL}" "${TARGET_DIR}"
    ;;
  *)
    show_help
    exit 1
    ;;
esac
