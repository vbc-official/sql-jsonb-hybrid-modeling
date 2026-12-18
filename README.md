# When and How to Model Semi-Structured JSONB Columns Safely (Khi nào và Cách Mô hình hóa Cột JSONB Bán cấu trúc An toàn)

> **Category / Danh mục:** Database & SQL Engineering | **Repository:** `vbc-official/sql-jsonb-hybrid-modeling` | **License:** MIT

- **EN:** Applies hybrid relational-plus-JSONB modeling in PostgreSQL, balancing schema flexibility with typed columns, GIN indexing, and JSON Schema validation.
- **VI:** **Khi nào và Cách Mô hình hóa Cột JSONB Bán cấu trúc An toàn** - Áp dụng mô hình lai quan hệ kết hợp JSONB trong PostgreSQL, cân bằng giữa sự linh hoạt schema với cột định kiểu rõ ràng, chỉ mục GIN và kiểm tra JSON Schema.

---

## 1. Overview & Core Capabilities / Tổng quan & Chức năng

This bilingual SEO skill equips AI agents and practitioners with a complete, repeatable execution workflow for **When and How to Model Semi-Structured JSONB Columns Safely** (**Khi nào và Cách Mô hình hóa Cột JSONB Bán cấu trúc An toàn**):
1. **Input Schema Enforcement / Kiểm tra đầu vào:** Validates 4 required input fields before execution begins.
2. **Structured 5-Step Workflow / Quy trình 5 bước chuẩn:** Guides execution from discovery and standards checks through final deliverable generation.
3. **Guardrails & Quality Gate / Kiểm soát chất lượng:** Enforces domain rules, highlights common failure modes, and provides a 4-item verification checklist.

## 2. When to Use & Sample Prompts / Khi nào sử dụng & Câu lệnh mẫu

- Storing variable user preferences, webhook payloads, dynamic form metadata, or external API responses alongside relational data.
- Deciding whether attributes belong in relational columns vs a JSONB column.
- Optimizing slow JSONB queries or preventing silent schema drift inside JSONB blobs.

**Sample Prompts (EN / VI):**
- *"Use `sql-jsonb-hybrid-modeling` to execute When and How to Model Semi-Structured JSONB Columns Safely for my current project."*
- *"Áp dụng skill `sql-jsonb-hybrid-modeling` (Khi nào và Cách Mô hình hóa Cột JSONB Bán cấu trúc An toàn) cho dự án hiện tại và xuất checklist nghiệm thu."*
- *"Generate the required input template and verification checklist for When and How to Model Semi-Structured JSONB Columns Safely."*

## 3. Core Principles & Standards / Nguyên tắc & Tiêu chuẩn

- Keep core relational identifiers, foreign keys, amounts, statuses, and frequently joined/sorted fields as typed SQL columns; reserve JSONB for sparse, variable, or external metadata.
- Validate JSONB structure at the database boundary using CHECK constraints (or pg_jsonschema) so corrupt shapes cannot enter.
- Use jsonb_path_ops GIN indexes when queries only use @> containment, saving significant index size over default jsonb_ops.

## 4. Required Inputs / Dữ liệu đầu vào

| Input Field | Requirement & Format |
| :--- | :--- |
| **Attribute Stability** | Which fields are universal/queried vs sparse/tenant-specific. |
| **Query & Update Patterns** | Containment (@>), key extraction (->>), or frequent partial key updates. |
| **Payload Size** | Average and max JSONB document size (TOAST threshold is ~2 KB). |
| **PostgreSQL Version** | PG 12+ (SQL/JSON path), PG 14+ (subscripting), or PG 17+ (JSON_TABLE). |

**Sample JSON Payload (`input.json`):**
```json
{
  "Attribute Stability": "<Which fields are universal/queried vs sparse/ten>",
  "Query & Update Patterns": "<Containment (@>), key extraction (->>), or frequ>",
  "Payload Size": "<Average and max JSONB document size (TOAST thres>",
  "PostgreSQL Version": "<PG 12+ (SQL/JSON path), PG 14+ (subscripting), o>"
}
```

## 5. Step-by-Step Workflow / Quy trình thực hiện từng bước

### Step 1: Split Relational Columns from JSONB Metadata
  - Promote any field used in FOREIGN KEYs, JOINs, GROUP BYs, or ORDER BYs to a native typed column.
  - Keep truly dynamic or sparse attributes (e.g., integration_config, raw_webhook_payload) in JSONB.

### Step 2: Add Structural CHECK Constraints
  - Enforce jsonb_typeof(col) = 'object' and required keys via CHECK (metadata ? 'version' AND jsonb_typeof(metadata->'version') = 'number').
  - Use pg_jsonschema if full JSON Schema Draft validation is needed.

### Step 3: Choose the Right Index Strategy for JSONB
  - Use CREATE INDEX ... USING GIN (metadata jsonb_path_ops) for @> containment queries (e.g., metadata @> '{"env": "prod"}').
  - Use expression B-tree indexes ((metadata->>'external_id')) or generated columns for high-selectivity equality/range lookups on specific keys.

### Step 4: Optimize Updates and TOAST Behavior
  - Avoid updating a single key inside a large (> 2 KB) JSONB column on every request, as PostgreSQL rewrites the entire TOASTed value and generates full WAL.
  - Use jsonb_set() cleanly or move high-churn counters out of JSONB into relational columns.

### Step 5: Write Clean SQL/JSON Queries
  - Use @> containment instead of ->> when querying with a GIN index, because ->> does not use a GIN index.
  - Use jsonb_path_query / @? for nested array filtering.

## 6. Rules, Formulas & Guardrails / Quy tắc & Định mức kiểm soát

- GIN Operator Rule: GIN (jsonb_path_ops) accelerates @> and @?; it does NOT accelerate ->> = 'val' (use an expression B-tree index for ->>).
- TOAST Threshold: JSONB values > ~2 KB are compressed and stored out-of-line in TOAST; frequent small updates to large JSONB cause severe write amplification.
- Type Safety: Always guard casts like (metadata->>'amount')::numeric with regex/typeof checks to avoid runtime query crashes.

## 7. Common Pitfalls & Verification Checklist / Lỗi thường gặp & Checklist nghiệm thu

### Common Pitfalls to Avoid
- [!] Creating a GIN index on JSONB and wondering why WHERE data->>'status' = 'open' still does a Sequential Scan.
- [!] Dumping an entire entity's core fields into a single JSONB column, losing foreign keys, NOT NULL, and compact storage.
- [!] Updating a 50 KB JSONB document 100 times/sec to increment one nested counter, causing massive TOAST bloat.

### Verification Checklist
- [ ] Hybrid relational + JSONB table DDL with promoted core columns.
- [ ] CHECK constraint (or pg_jsonschema) validating JSONB shape.
- [ ] Matched index strategy (GIN jsonb_path_ops for @> or expression B-tree for ->>).
- [ ] EXPLAIN (ANALYZE) proof confirming index usage on JSONB predicates.

## 8. Installation & Repository Layout / Hướng dẫn Cài đặt & Cấu trúc Kho

### Quick Install / Cài đặt nhanh
```bash
git clone https://github.com/vbc-official/sql-jsonb-hybrid-modeling.git
```

- **Antigravity Plugin:** Copy this repository into `%USERPROFILE%\.gemini\config\plugins\sql-jsonb-hybrid-modeling` (Windows) or `~/.gemini/config/plugins/sql-jsonb-hybrid-modeling` (macOS/Linux).
- **Standalone Skill (Antigravity / Claude Code / Codex / Cursor / Gemini CLI):** Copy `skills/sql-jsonb-hybrid-modeling/` into `.agents/skills/sql-jsonb-hybrid-modeling` or `.claude/skills/sql-jsonb-hybrid-modeling`.

### Repository Layout / Cấu trúc tệp
```text
sql-jsonb-hybrid-modeling/
├── SKILL.md                              # Bilingual EN/VI agent instruction specification
├── skills/sql-jsonb-hybrid-modeling/SKILL.md         # Plugin-compatible skill path
├── plugin.json                           # Antigravity plugin manifest
├── README.md                             # Bilingual EN/VI user & SEO guide
└── assets/icon.svg
```

## License / Giấy phép

MIT License - Copyright (c) 2026 Vietnam Enterprise Community Development Co., Ltd. (VBC).
