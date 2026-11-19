# Bug list

Last updated: 2026-11-11

Confirmed bugs: **3** · Open: **0** · Ready for retest: **0** · Cleared: **3** · Reopened: **0**

| ID | Bug | Severity | Status | Cleared? | Last tested | Report |
| --- | --- | --- | --- | --- | --- | --- |
| BUG-001 | CSV delimiter detection counts commas inside quoted headers | Medium | Cleared | Yes | 2026-11-11 | [Details](reports/BUG-001.md) |
| BUG-002 | Unquoted header punctuation overrides the actual CSV delimiter | Medium | Cleared | Yes | 2026-11-11 | [Details](reports/BUG-002.md) |
| BUG-003 | Escaped quotes stay doubled in CSV header names | Low | Cleared | Yes | 2026-11-11 (helper only) | [Details](reports/BUG-003.md) |

Latest testing: [2026-11-11 Tangent pass 01](runs/2026-11-11-tangent-01.md).
All 29 isolated test methods, all 288 CSV separator/record-count matrix cases,
and syntax checks for 70 Python files pass at `4da2bac` (clean starting tree).
The new probe checks Master Sales filter validation, default/reversed ranges,
week comparisons, missing-twin fallback and leap dates using synthetic inputs and
an in-memory context stub. No new bugs were confirmed. BUG-003 was checked using
a synthetic frame only; original full Polars verification remains 2026-09-21.
Dependencies are absent for frontend and full Python tests. Database/auth checks
were not authorized. All three Cleared statuses retain earlier full-suite evidence.
Previous helper pass: [2026-10-14 Tangent pass 01](runs/2026-10-14-tangent-01.md).

Previous full-suite testing: [2026-09-21 fix verification](runs/2026-09-21-fix-verification.md).
The BUG-002 separator fix passes the 288-case matrix with 0 separator failures,
and the full Polars reader suite passes in the API container (24 passed), which
clears BUG-001 and BUG-002. The same matrix run through `read_table` found that
Polars keeps doubled quotes in header names (BUG-003); separators and rows were
correct in every case. BUG-003 was then fixed in `read_table` and cleared: the
matrix reports 0 header-name failures and the reader suite passes (29 passed). Previous pass: [2026-09-21 Tangent pass 01](runs/2026-09-21-tangent-01.md).

See [status definitions](README.md#status-meanings) for clearance rules. This is a
limited testing pass, not a claim of complete project coverage.
