> Historical 1.3.0 restoration record. The current 1.6.0 Dart implementation follows the subsequently approved white/Lato website and new business workflows. See [LATEST_WEBSITE_PARITY.md](LATEST_WEBSITE_PARITY.md).

# Dietograms 1.3.0+5 — restoration status

The historical audit is in `FEATURE_PARITY_AUDIT.md`. This document describes the repairs made after that audit. The original GitHub source remains the reference for the clinical workflows; owner tracking is additional and remains owner-only.

## Restored in the shared Dart code

| Area | Repairs |
| --- | --- |
| Assessment | Six stages; original headings and assessment hero; completion sidebar; compact mobile summary; choice cards and goal explanations; client search/autofill; all 25 original fields plus gym; saved progression; save/exit; per-section review editing; consistent required calorie target; policy links; fresh review/consent; explicit opt-in to update client records; revision inputs. |
| Generation | Dedicated generation stage; saved job history from dashboard, analysis and client; service-supplied phases/events/progress; indeterminate progress when the server supplies no percentage; errors, cancellation, background guidance, retry assessment and report links; client/requirements context and saved meal preview. No simulated model output. |
| Clients | All seven tabs: Overview, Client details, Questionnaire, Diet plans, Plan history, Progress, Notes. Client-specific navigation and create/revise actions; version metadata and saved-questionnaire inspection. |
| Overview | Recent plans and generation history; check-in adherence context and record-check-in actions; client rows open the actual selected record; original hero, metrics and clinical content retained alongside owner-only tracking. |
| Progress | Weight/change/adherence metrics, weight chart, timeline, linked plan access and revision-history links; existing edit, trash, restore and weight recalculation retained. |
| Analysis | Period selector; client goal/diet/status groups opening filtered records; activity, revisions, credit usage, confirmed invoices by currency, engagement and generation history. |
| Editor | Direct editable text with selection formatting; font/size (all 38 original font names plus six additional choices), bold/italic/underline/strike, colour/highlight, alignment, styles, lists, indent, links and clear formatting; text/document undo/redo; body images; custom logo; paper, margins, colours and spacing; fixed pages and footer; cursor page breaks; page removal confirmation; pageless working layout. |
| Tables | Editable cells with visible borders; row/column insertion and deletion; merge-right/split; preservation of spans and content through table changes; border colour, background, width, padding and header options; merged-table PDF output and safe Word HTML formatting. |
| Plan list | Search/filter retained; history, questionnaire and revision shortcuts restored; published documents remain protected and draft-copy metadata is preserved. |
| Notifications | Mark all as read in small batches respecting database access limits; individual read state and client-history navigation. |
| Automation | Saved preferences and recent server-run context; active-client selection; reviewing assessments that need attention. Rules allow preference changes while preserving server-written run history. |
| Billing | Confirmed invoice details; invoice PDF and history CSV exports; no fabricated invoices or payments. |
| Settings/setup | Connection status, professional experience/credentials context, theme/tour/account controls, activity and recovery. Guided tour starts for an eligible owner and can be reopened. |
| Appearance/navigation | Saved device theme preference; legacy `diet-plans`, `subscriptions`, `generation-history` aliases and report-editor entry route; compact navigation and native professional icons retained. |
| Access | Existing role separation, canonical memberships, private business collections, actor attribution, revocation and owner-only team/sales/employee tracking retained. |

## Verification

- Static analysis: no issues.
- Full Flutter suite: 63 passing tests, including four reviewed visual fixtures.
- Firestore emulator: 27 passing tests, including the new automation-history invariant.
- Responsive checks include 320, 390, 768 and 1440 pixel viewports; direct report editing, client tabs, saved assessment progression and explicit client update are exercised.
- Added tests cover inline formatting, table merge/split and row spans, nested document page breaks, actual PDF byte generation with a merged table, legacy routes and client-record sections.
- Reviewed visual fixtures: `test/goldens/assessment-desktop.png`, `assessment-phone.png`, `client-history.png`, `document-editor.png`.
- Android test APK builds successfully as `com.dietograms.dietograms`, version `1.3.0` / build `5`, signed with the same persistent debug certificate used for the preceding test app. It has not been installed on a phone during this restoration.
- Web release builds successfully. The local server at `http://localhost:5183/` serves this build with cache disabled. HTTP checks cover the entry page, bootstrap and version metadata.

These checks do not certify every live-account journey, installed app or browser. The Dart reconstruction restores workflows and controls; this is not a claim of pixel-identical DOM rendering or Microsoft Word feature completeness.

## External dependencies and release limits

1. There is no connected diet model backend. Generation needs an authenticated service that authoritatively checks membership, current tier/credits, idempotency and settlement, then writes job events and the generated plan. The adapter and status presentation are present.
2. Checkout/credit purchases, certificate storage/verification and actual scheduled execution still require their respective services. The uploaded baseline also marked these connections pending. Saved preferences are not proof a schedule is executing.
3. The tested database rules are local. Publish `database/firestore.rules` as part of the reviewed release; this work did not deploy rules or push GitHub changes.
4. Shared code changes apply to all Flutter targets after rebuilding. Existing iPhone/Mac/Android installations do not update automatically. Windows executable acceptance must happen on Windows; browser/device acceptance remains separate from widget tests.
5. Fonts depend on the target and export format. Word export is a Word-compatible HTML `.doc`, not native `.docx`. PDF font families have fallbacks; arbitrary languages and installed fonts need representative export checks before production acceptance.
6. Large reports, unusual imported HTML and unusually large merged cells need representative document review. The native editor is not a general-purpose HTML browser or a full Word replacement.

No real practice records were created or deleted for the verification fixtures. Existing production data and the original Desktop repository's uncommitted work were left intact.
