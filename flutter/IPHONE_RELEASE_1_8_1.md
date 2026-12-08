# iPhone release 1.8.1 (11)

The shared Dart application retains the approved white/Lato/green identity,
fruit sign-in/loading artwork, existing Firebase registrations and role checks.
No practice records were changed for these checks. Fixture accounts and clinical
records exist only under test/ and are excluded from the app bundle.

## Repaired native presentation

- Removed the outer workspace chooser safe-area wrapper and permanent switch row.
  Workspace switching remains available in navigation.
- One compact 60-point phone header with the Dietograms logo, menu, theme and bell.
  Client search stays in the client directory, removing the duplicate field.
- Native phone navigation for Overview, Clients, Create, Plans and More. More
  opens the complete role-filtered module list. Desktop keeps its sidebar.
- White/light or dark surfaces cover system inset areas with matching status-bar
  contrast. Content respects the camera cutout and home indicator.
- Client records open on a dedicated screen retaining all seven record tabs.
  Small screens show plan cards with editor/revision/history/trash controls.
- Phone editor puts Templates, Save and PDF export first; Document tools expands
  to the existing formatting, image, logo, table, layout, page and publishing tools.

## Workflow retained/restored

- Questionnaire, service-reported generation stages and completed-output routing.
  Plan settings now select among all six templates and pass that choice to the
  generation service. Raw generated JSON fills a template; saved document layouts
  remain intact.
- Owner team login/access controls and team overview with client assignments,
  completed plans, credit usage and client progress. Generators retain clinical
  access and see their own usage, with billing and administration owner-only.
- Subscription review, credit-pack review and confirmed output history. Reviews
  do not fabricate payments, invoices, credits or accounts.
- Client records, questionnaires, saved plans, versions, progress, analysis,
  notifications, automation preferences, settings and recovery remain available.
- Existing document edit/resize/move/image/table/template and PDF/Word-compatible/
  JSON export controls remain. Text/table PDF export keeps editable fields and
  black bold table headers.

## Verification and installation

135 Flutter tests pass, including iOS-safe-area checks at 320, 393 and 430 points,
phone client/editor screenshots, role permissions, team overview, checkout review,
JSON-to-template mapping and saved-document preservation. Static analysis is clean;
the shared web release builds. These are widget/build checks, not acceptance of the
new installation on a physical iPhone.

Run `bash scripts/run_ios.sh` from Mac Terminal in this project with the iPhone
connected and unlocked. The script displays the version, builds a signed release
using firebase.ios.local.json and the existing Xcode team, then installs and launches.
The older dist/ios build remains older until that command completes successfully.

Firebase authentication and records use dia-frontend. Actual generation remains
ready but unconfigured until the model endpoint is supplied, as requested.
Payment checkout and actual automated execution also require their live services;
none are simulated or reported as successful by the production app.
