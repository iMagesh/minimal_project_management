# Draft Validation Spec: New Project (`POST /projects`)

> **Status:** Draft for Spec-vs-Implementation Contract Review  
> **Scope:** `/projects/new` form and `POST /projects` endpoint (`name`, `members`, `project_type`, `estimated_time`)

---

## 1. Field Requirements (Draft)

| Field | Required | Current Implementation | Draft PO Expectation |
| --- | --- | --- | --- |
| `name` | Yes | Presence + case-sensitive `uniqueness: true` in Rails model; non-unique DB index | Non-blank project name; unambiguous for downstream `/projects/lookup` |
| `members` | TBD | Optional `project_memberships` join rows; creator checkbox pre-checked in UI only | Project has clear ownership and valid team assignments |
| `project_type` | Yes | Must be one of `client_billable`, `internal_sandbox`, `open_source` | Must match allowed enum values |
| `estimated_time` | Yes | Numeric `>= 0` (decimal hours) | Non-negative estimate; billing rules TBD |

---

## 2. Open Contract Questions (Unreconciled)

### Q1. Case-Variant & Duplicate Project Names (`"Apollo"` vs. `"apollo"`)
- **Observed behavior:** `Project` enforces Rails `uniqueness: true` (case-sensitive in SQLite), so `"Apollo"` followed by `"Apollo"` fails (`409 Conflict`), whereas `"Apollo"` followed by `"apollo"` succeeds (`302` / `201`).
- **Downstream impact:** `GET /projects/lookup?name=apollo` performs a case-insensitive lookup and surfaces an ambiguous match error when both `"Apollo"` and `"apollo"` exist.
- **Decision needed:**
  - Should project names be case-insensitively unique (`LOWER(name)`)?
  - Should leading/trailing whitespace be normalized before uniqueness checks?
  - Should duplicate/case-variant conflicts return `409 Conflict` or `422 Unprocessable Entity`?

### Q2. Concurrent `POST /projects` Submissions
- **Observed behavior:** There is no database-level unique index on `projects.name` (or `LOWER(name)`). Two parallel `POST /projects` requests with the same name can both pass the ActiveRecord `SELECT` check and both persist successfully.
- **Decision needed:**
  - Add a DB unique index (`unique: true` on `LOWER(name)`) and rescue `ActiveRecord::RecordNotUnique`?
  - What exact HTTP status (`409` vs `422`) and inline DOM error message must the second concurrent request receive?

### Q3. Creator Membership When Unchecked in the Form
- **Observed behavior:** On `/projects/new`, the default creator (`Maya Lin`) is pre-checked in `members`, and `creator_id` is stored separately. If a user unchecks `Maya Lin` before submitting, the project is created with `creator = Maya Lin` and `creator_in_members = false` ("Creator in members: No").
- **Decision needed:**
  - Option A: Allow creating a project where the creator is not a member (e.g., admin creating on behalf of another team).
  - Option B: Always force-add `creator_id` to `members` server-side regardless of checkbox state.
  - Option C: Reject submission (`422`) or require at least one member (`members` cannot be empty) when creator is unchecked.

### Q4. Zero-Hour Estimates on `client_billable` Projects
- **Observed behavior:** `estimated_time: 0` is accepted for all `project_type` values, including `client_billable`.
- **Decision needed:** Should `client_billable` require `estimated_time > 0`, while `internal_sandbox` / `open_source` allow `0`?
