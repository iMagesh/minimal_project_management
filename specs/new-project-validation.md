# New Project Validation Spec (Draft)

## Form Fields & Model Scope

- Form inputs: `name`, `members`, `project_type`, `estimated_time`
- Project attributes/associations: `name`, `project_type` (`client_billable`, `internal_sandbox`, `open_source`), `estimated_time`, `status` (`active`, `archived`), `creator`, `members` (via `project_memberships`), `creator_included_in_members?`

## Open Questions for Investigation

### 1. Case-Variant & Duplicate Project Names

- Should creating `"Apollo"` and then `"apollo"` (or leading/trailing whitespace variants) be rejected as duplicates or saved as separate projects?
- What HTTP status and visible form feedback should occur on duplicate/case-variant submissions?
- How should name-based lookups and project links behave when names differ only by case or whitespace?

### 2. Concurrent `POST /projects` Submissions

- When two browser contexts submit the exact same project name simultaneously, should one succeed and the other fail with `409` or `422`?
- Does the losing tab show a clear error without a `500` server error?
- After `page.reload()`, should only one project record exist?

### 3. Creator `members` Payload vs. Reload Parity

- When the creator is unchecked in `members` on the form, does the outbound `POST /projects` payload omit the creator?
- After `page.reload()`, does the saved project keep the creator excluded (`creator_included_in_members?` false) or add them back?
- Do reloaded member displays match the submitted selection?
