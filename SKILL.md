---
name: sql-jsonb-hybrid-modeling
description: >-
  Use when: Storing variable user preferences, webhook payloads, dynamic form metadata, or external API responses alongside relational data. Applies hybrid relational-plus-JSONB modeling in PostgreSQL, balancing schema flexibility with typed columns, GIN indexing, and JSON Schema validation. Produces: Hybrid relational + JSONB table DDL with promoted core columns. | Kích hoạt khi cần: Khi nào và Cách Mô hình hóa Cột JSONB Bán cấu trúc An toàn - Áp dụng mô hình lai quan hệ kết hợp JSONB trong PostgreSQL, cân bằng giữa sự linh hoạt schema với cột định kiểu rõ ràng, chỉ mục GIN và kiểm tra JSON Schema..
---

# When and How to Model Semi-Structured JSONB Columns Safely (Khi nào và Cách Mô hình hóa Cột JSONB Bán cấu trúc An toàn)

> **Language Rule / Quy tắc ngôn ngữ:** Respond in the user's language (English or Vietnamese) or bilingually when requested.
> **Category / Danh mục:** Database & SQL Engineering | **Repository:** `vbc-official/sql-jsonb-hybrid-modeling`
> **VI Summary:** Áp dụng mô hình lai quan hệ kết hợp JSONB trong PostgreSQL, cân bằng giữa sự linh hoạt schema với cột định kiểu rõ ràng, chỉ mục GIN và kiểm tra JSON Schema.

## 1. When to Use / Khi nào kích hoạt
- Storing variable user preferences, webhook payloads, dynamic form metadata, or external API responses alongside relational data.
- Deciding whether attributes belong in relational columns vs a JSONB column.
- Optimizing slow JSONB queries or preventing silent schema drift inside JSONB blobs.

## 2. Core Principles & Standards / Nguyên tắc & Tiêu chuẩn
- Keep core relational identifiers, foreign keys, amounts, statuses, and frequently joined/sorted fields as typed SQL columns; reserve JSONB for sparse, variable, or external metadata.
- Validate JSONB structure at the database boundary using CHECK constraints (or pg_jsonschema) so corrupt shapes cannot enter.
- Use jsonb_path_ops GIN indexes when queries only use @> containment, saving significant index size over default jsonb_ops.

## 3. Required Inputs / Dữ liệu đầu vào
| Input Field | Requirement & Format |
| :--- | :--- |
| **Attribute Stability** | Which fields are universal/queried vs sparse/tenant-specific. |
| **Query & Update Patterns** | Containment (@>), key extraction (->>), or frequent partial key updates. |
| **Payload Size** | Average and max JSONB document size (TOAST threshold is ~2 KB). |
| **PostgreSQL Version** | PG 12+ (SQL/JSON path), PG 14+ (subscripting), or PG 17+ (JSON_TABLE). |

## 4. Step-by-Step Workflow / Quy trình thực hiện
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

## 5. Rules, Formulas & Guardrails / Quy tắc kiểm soát
- GIN Operator Rule: GIN (jsonb_path_ops) accelerates @> and @?; it does NOT accelerate ->> = 'val' (use an expression B-tree index for ->>).
- TOAST Threshold: JSONB values > ~2 KB are compressed and stored out-of-line in TOAST; frequent small updates to large JSONB cause severe write amplification.
- Type Safety: Always guard casts like (metadata->>'amount')::numeric with regex/typeof checks to avoid runtime query crashes.

## 6. Common Pitfalls & Verification Checklist / Lỗi thường gặp & Checklist nghiệm thu
### Common Pitfalls to Avoid
- [!] Creating a GIN index on JSONB and wondering why WHERE data->>'status' = 'open' still does a Sequential Scan.
- [!] Dumping an entire entity's core fields into a single JSONB column, losing foreign keys, NOT NULL, and compact storage.
- [!] Updating a 50 KB JSONB document 100 times/sec to increment one nested counter, causing massive TOAST bloat.

### Verification Checklist
- [ ] Hybrid relational + JSONB table DDL with promoted core columns.
- [ ] CHECK constraint (or pg_jsonschema) validating JSONB shape.
- [ ] Matched index strategy (GIN jsonb_path_ops for @> or expression B-tree for ->>).
- [ ] EXPLAIN (ANALYZE) proof confirming index usage on JSONB predicates.
