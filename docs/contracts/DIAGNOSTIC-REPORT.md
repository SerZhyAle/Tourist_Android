# DIAGNOSTIC-REPORT - pointer

| Field | Value |
| --- | --- |
| Id | DIAGNOSTIC-REPORT |
| Version read | 0.15, draft, 2026-11-14 (S0047; 0.14 in S0015, 2026-10-27) |
| Home | Shared catalog, `diagnostic-report/` |
| Role here | Producer |

About exports a user-requested `Tourist-logs-yyyyMMdd-HHmmss.zip` through the system destination picker.
`environment.txt` carries `schema_version=1`, build/API/heap values and explicit unavailable volume/log
families. `report.txt` explains those limits. No clipboard carrier exists, so section 8.A requires no JSON
envelope. There are no session log files to rotate or truncate.

0.15 read 2026-11-14 (S0047), nothing owed: items 1 and 2 concern the omission marker of a truncated log and the
placeholder of rule 3, and this bundle holds no session log, so it writes neither; item 3 (an uncountable family is
written `unavailable`) is what `DiagnosticBundle` already does for `volume_metrics` and `session_logs`.

The writer accepts no user-authored strings, locations, paths, settings dumps or account data. Its allowlist
is the privacy boundary; no arbitrary source enters the archive. Export performs no upload. The bounded
archive and its entries are checked by `DiagnosticBundleTest`; the destination-picker flow needs on-target
coverage before a release conformance claim.
