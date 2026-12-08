# Dietograms: original website and shared Dart application audit

> Historical audit before the 1.3.0 restoration. See [RESTORATION_STATUS.md](RESTORATION_STATUS.md) for implemented repairs and current verification. The missing-feature findings below describe the earlier build.

Audit date: 23 November 2026.

## Outcome

**The shared Dart application is not yet a complete replica of the uploaded website.** All ten original module destinations have Dart screens, but several workflows inside them were simplified. Passing the existing tests does not establish feature parity.

This is an inspection and verification report, not a statement that the missing features have been restored. No application code, production data, deployments, or GitHub commits were changed for this audit.

## Reference and method

- Uploaded repository: https://github.com/Swetha210702/Dia-Front-Ml
- Baseline: `a20af859ed567685bbf970feac6bbae7fe7654fb` on `main`, previously confirmed against the remote and the original local Git repository.
- Reference source was read from that commit, not from the original Desktop repository's uncommitted working files.
- Main references: `src/modules/views.js`, `practice-view.js`, `intake-view.js`, `generation-view.js`, `workspace-history.js`, `src/core/intake.js`, and the original action handlers.
- Current implementation: this project's `lib/` and `database/` directories.
- Compared visible controls and reachable flows as well as field definitions and handlers. A handler that exists in the original source but is not reachable in the uploaded UI is not counted as a missing visible feature.
- Reran static analysis, the full Flutter test suite, and Firestore rules tests against the local emulator. No real client records were created, edited, or deleted during this audit.

Status meanings: **Retained** means implementation found, not necessarily live-device verified. **Partial** means original behaviour or presentation is missing. **Pending service** means a backend is needed, including where the uploaded version already said so. **Needs live verification** means this audit cannot certify the installed build or production configuration.

## Module inventory

| Module | Current status | Principal finding |
| --- | --- | --- |
| Account and workspace access | Retained; needs live verification | Sign-in, reset, preview, workspace choice, membership checks, error/retry paths and bounded initial loading exist. User confirmed the dashboard opens at the fresh local address. |
| Profile completion | Partial | Four-step gated setup exists; original presentation and professional-credential controls are reduced. File storage remains pending. |
| Overview | Partial | Original-style hero, metrics, client section and fruit artwork exist, but original recent-plan/generation sections and progress-based Practice pulse are not fully retained. |
| Clients | Partial | CRUD, search, status filters and records exist; only three of seven original tabs remain. |
| Create diet plan | Partial, substantial mismatch | All original questionnaire fields remain, but six-stage layout, completion sidebar, saving/navigation and generation workspace differ. |
| Diet plans | Partial | Search, draft/published filtering, report opening and owner trash exist; revision and assessment-history shortcuts are missing. |
| Report editor | Partial, substantial mismatch | Fixed pages, branding, tables, saving/publishing and exports exist; the original direct rich-document editing experience is not replicated. |
| Track progress | Partial | Check-in CRUD and plan linkage exist; original charts, summary metrics and history navigation are reduced. |
| Client & business analysis | Partial | Four totals and goal bars remain; original engagement, grouping and generation analysis are missing. |
| Subscription & credits | Pending service; partial presentation | Tier cards and confirmed credit history exist. Real checkout was already unavailable in the uploaded baseline. |
| Billing | Pending service | Invoice listing exists. The uploaded baseline also showed an empty confirmed-payment history; no working checkout/invoice service should be assumed. |
| Notifications & automation | Partial; pending service | Individual read toggles and saved schedule preferences exist. Mark-all-read, history shortcuts and trigger-run controls are missing. Scheduling requires a server. |
| Settings & recovery | Partial | Profile editing, activity history and trash restore exist; original connection/credential/guidance sections are reduced. |
| Team access — added, owner only | Retained; needs live verification | Grant/revoke/restore uses account UID, canonical membership and a private discovery index. |
| Sales & follow-ups — added, owner only | Retained; needs live verification | Lead pipeline, assignments, closing, follow-up tasks and manual payment tracking exist. |
| Employee portal — added, owner only | Retained; needs live verification | Employee profiles, client assignments, monthly targets and performance tracking exist. |

## Detailed restoration checklist

### Account, setup, loading and navigation

Retained:

- Email/password validation, Firebase sign-in, password reset and sign-out.
- Read-only preview separated from connected saves.
- Own-practice choice available while shared-practice discovery is loading.
- Initial session/workspace timeouts and actionable errors rather than an indefinite spinner.
- Compact three-fruit loading component and reduced-motion handling.
- Gated general profile, company details, professional details and review.

Gaps and verification needs:

- Restore original setup/credential presentation and original guided tour rather than a single explanatory card with Finish tour.
- Restore original route compatibility: `diet-plans`, `subscriptions`, and `generation-history` currently do not map to their renamed Dart destinations. Unknown routes fall back to Overview.
- `report-editor` is not restored as the original direct page route; reports currently open through Navigator from a record.
- Help is simplified; original multi-step tour next/back/skip and restart controls are not equivalent.
- Theme switching exists, but the choice is only in application state and is not restored as a saved preference on restart.
- Confirm live deployed rules match the tested owner/member implementation. Old owner-only rules cannot support the newer shared-workspace queries.
- Fresh local origin fixed the reported dashboard access, but old installed/cached builds and all production browsers have not been verified in this audit.

### Overview

Retained: branding, light/dark theme, create-plan action, metrics, client summary, activity list, original-style layout and owner-only tracking appended below clinical content.

Restore:

- Recent plans and Recent generations sections, including direct report/job navigation.
- The original Practice pulse derived from check-ins; current Practice pulse is a recent audit-event list instead.
- Client row navigation should open the selected client. Current dashboard rows navigate to the directory without carrying that row's client ID.
- Original progress/check-in calls to action and original overview content order should be compared visually after restoration.

### Clients

Retained: search by ID/name, add/edit, Active/Paused/Archived filters, ID/name identity, questionnaire display, linked diet plans, owner soft deletion and restoration through Settings.

Original seven tabs: **Overview, Client details, Questionnaire, Diet plans, Plan history, Progress, Notes**.

Current three tabs: **Client details, Diet plans, Questionnaire**.

Restore:

- Client Overview summary.
- Plan & revision history with version, dates, duration, calories, model, parent/revision reason, open document, revise plan and saved questionnaire snapshot.
- Progress inside the selected client's record.
- Dedicated Notes section. Notes are still editable through the generic client form, but the original section is absent.
- Start/resume a questionnaire directly for the selected client.
- Preserve selected-client context when moving between directory, plans, generation and progress.

### Create diet plan and generation

Field comparison: **25 of 25 original intake field keys are retained**. Current Dart adds mandatory `gymName`, matching the user's earlier request. Keep it when restoring the older layout.

Retained inputs:

- Personal: client name, gym, age, gender, height, weight and goal.
- Routine: wake/sleep times, occupation, occupational schedule, lifestyle and workout routine.
- Medical: conditions and onset, medications, procedures, supplements and supplement suggestions.
- Food: breakfast/lunch/dinner recall and timings, snacks, allergies, dietary preference, optional liked foods and additional details.
- Review: plan title, start date, duration, calories, cuisine, preparation time, instructions, review confirmation, consent and policy links.

Restore the actual uploaded workflow:

1. Original questionnaire header, CLIENT ASSESSMENT hero and assessment artwork.
2. Six stages: Personal, Routine, Medical, Food habits, Review & generate, Generation. Current UI has four questionnaire sections plus review; generation is appended below the form.
3. Desktop completion sidebar with valid answers/total, percentage, per-section completion, credit balance and tier costs; compact mobile counterpart.
4. Searchable client selector within Personal, saved/first-active client selection, and autofilled client context.
5. Original radio choice cards, goal explanations, section descriptions, hints and inline error summary instead of generic dropdowns alone.
6. Save & continue that persists before advancing, Save & exit/resume, Back, and per-section Edit links from review. Current Continue only advances local state.
7. Make calorie validation consistent: the current field is labelled optional but generation rejects an empty value. The uploaded plan settings require it and default to 1800.
8. Explicit option to also save updated questionnaire details to the client record. Current questionnaire save only writes the assessment, so changed name/measurements do not update the client.
9. Revision reason and a proper revise-plan flow tied to a previous plan and assessment snapshot.
10. Separate generation workspace with reopen/background/history navigation, retry and assessment links, not just a bottom-of-form activity list.

Generation service boundary:

- There is no model backend yet, as confirmed by the user. The Generate action is intentionally unavailable without a configured endpoint.
- The API adapter carries a Firebase token, request ID, workspace/client IDs and inputs, validates returned job IDs, handles HTTP errors, and supports cancellation.
- GenerationProgress can display saved job stages and events, progress, completion and cancellation controls. It does not itself cause a model to run.
- Its phase names/progress use a fixed stage mapping. Arbitrary model phases and accurate percentage updates need an agreed backend event contract and corresponding presentation, rather than implying work is complete from an elapsed timer.
- Review/consent values can be restored from a saved assessment in the current selection path. Define and verify when a new request must obtain fresh confirmation; the original new-client intake reset these flags.
- The server must enforce the current subscription tier, available credits, workspace membership and generation idempotency. Client UI checks alone cannot establish these guarantees.

### Diet plans and document editor

Retained: search by plan/client, draft/published filter, actual saved model label, opening reports, draft save, publish confirmation, published-report protection, duplicate-to-draft, logo input/alignment/dimensions, paper size/orientation/margin, page appearance, multiple fixed pages, table borders/padding/dimensions, PDF, Word-compatible document and JSON exports.

Restore or verify:

- Original plan/revision-history and questionnaire-snapshot links from the plan list/editor.
- Original direct text-selection editing. Current text editing uses a block dialog and one selected block style; this is not the original rich-document toolbar.
- Inline formatting combinations, selected-text colors/highlights, links, lists/indentation, clear formatting and undo/redo.
- Original table row/column insertion at selection, cell merge/split and richer properties. Current table dialog resizes the table and warns before removing cells, but does not replicate those controls.
- Original page-break/pageless controls and document properties panel interaction.
- Body image insertion beyond the branding-logo picker.
- Current appearance dialog offers 19 font labels. This is better than four, but labels alone do not guarantee those fonts are installed/embedded or that preview and export render identically. Verify fonts per platform.
- Verify preservation of mixed inline HTML styles, images, links, merged tables, long content and pagination in preview and every export. Existing tests only establish basic page/table markup preservation.

Do not mark the editor as Word-equivalent or a full replica on the strength of its appearance dialog.

### Progress and analysis

Retained: dated check-ins, weight/adherence/energy/notes, optional linked plan, editing, owner trash/restore, and recalculation of client weight from check-ins.

Restore:

- Original latest-weight/change/adherence summary and weight-over-time chart.
- Visible linked-plan/version information and client revision-history navigation in the timeline.
- Original focused client selection and links between progress and the client record.
- Analysis status/goal groups that open filtered clients.
- Generation history/performance and confirmed usage/spend information.
- Client engagement table with latest check-in, plan versions and history links.

### Subscription, credits and billing

Retained: Standard/Pro/Plus cards, current confirmed entitlement/credits, credit ledger, invoice list. Server-owned balances, invoices and generation outputs cannot be created by either client role.

Important baseline distinction:

- The uploaded commit itself disables checkout and says billing is pending. Working purchases, payment processing or paid upgrades were not lost from that visible baseline.
- Invoice/CSV handlers found in older source do not prove those buttons were reachable in the uploaded billing screen. They must not be reported as previously working features without that evidence.
- Tier descriptions, per-generation costs and independent top-up presentation should match the original screen once checkout is connected.
- Live tier switching, top-ups, credit deduction/refund and subscription-to-generation consistency still require the billing/model services and live tests.

### Notifications, automation, settings and recovery

Retained: individual notification read toggles; month-end mode/time/client selection; inactivity threshold; timezone context; saving schedule preferences; profile editing; activity history and trash restoration.

Restore:

- Mark all as read and notification-to-client/history navigation.
- Trigger run history/status/retry presentation where applicable.
- Original Workspace connection status panel, professional credibility section and certificate status/download flow.
- Theme and guided-tour controls in Settings, not only elsewhere in the shell.
- Original recovery/history grouping, descriptions and contextual navigation.

Pending services: actual scheduled execution and certificate upload/download storage. Saving a schedule preference does not prove a schedule is running. Do not fabricate notifications, credentials, invoices or completed generation jobs to fill these screens.

## Access and owner tracking

- Original clinical shell remains the intended base for both roles.
- Associate routes currently allowed: Overview, Clients, Diet plans, Create diet plan, Track progress. They can manage clinical inputs/plans within rules; destructive deletion and owner administration remain owner-only.
- Team access, sales pipeline, employee portal, targets, payments, billing, subscriptions, full audit history and scheduling administration are owner-only in current code and tested rules.
- Associate audit events identify the actual actor; owner reporting can summarise their clinical activity.
- CRM sale closers can be entered by the owner. This is owner-recorded attribution, not evidence that the associate personally completed an action in a staff sales portal.
- Rule tests cover escalation attempts, unrelated users, revocation, protected balances/results, cross-role edits, atomic balances and private business queries. Production rule publication and installed client behaviour still need separate confirmation.

## Verification performed in this audit

| Check | Result | Limit |
| --- | --- | --- |
| Flutter analysis | No issues found | Does not detect omitted workflows or visual mismatch. |
| Full Flutter suite | 46 passed | Includes mocked layouts, roles, startup handling, API requests, owner workflows and markup preservation; not full authenticated user journeys. |
| Firestore emulator suite | 26 passed | Tests local rules, not proof that the same rules are published. |
| Responsive widget coverage | Existing tests pass at 320, 390, 768 and 1440 pixels | Common screens are pumped with limited fixtures; not every scrolled/expanded/modal state or real browser. |
| Reference field comparison | 25/25 original fields present; gym added | Field presence does not establish layout, persistence or consent parity. |
| Live browser/device completion | Not established by this audit | Safari/Chrome/Brave/Edge/Firefox, iPhone/Android and Windows need final end-to-end acceptance. |

Logs: `/tmp/dia-full-audit-analyze.log`, `/tmp/dia-full-audit-tests.log`, `/tmp/dia-full-audit-rules.log`.

## Order of work before final acceptance

1. Restore Create diet plan against the exact uploaded reference, preserving gym and the real service boundary.
2. Restore client tabs, plan/revision/assessment navigation and original route aliases.
3. Restore the original report editing controls and verify document/export fidelity with representative reports.
4. Restore Overview, Progress, Analysis, Notifications, Settings and guided-tour content.
5. Confirm deployed rules, then test owner and associate journeys with non-client test records: create, update, history, revoke, recovery, publishing and connection loss.
6. Connect model/billing/storage/scheduler services separately, then test actual results, errors, cancellation and credit settlement.
7. Rebuild all targets and test the actual browser/device installations. Shared Dart source does not automatically certify every target.

The application should not be labelled fully verified until these gaps and acceptance checks are resolved. Keep owner tracking as an addition to the original interface, rather than a replacement for it.
