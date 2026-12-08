# Dietograms Dart 1.6.0+8

Reference: the approved website in `Swetha210702/Dia-Front-New-`, commit
`c10fd772a5b700f569a150bac772f8a84a004e56` (24 November 2026).

The application interface is implemented in Dart and Flutter widgets, with no
embedded website or WebView. The same source serves web, iOS, Android, macOS and
Windows. Firebase rules and trusted server functions remain shared backend
components; server permissions, provider usage and billing are not moved into
client-side Dart.

## Module mapping

| Approved website module | Dart implementation |
| --- | --- |
| Sign-in, password reset, remember-me, workspace chooser | main.dart, team.dart |
| Overview and owner/generator activity summaries | website_dashboard.dart, generator_monitor.dart |
| All clients and seven record tabs | screens.dart |
| Diet plans, filters, open/revise/history/trash | website_plans.dart |
| Six assessment stages and model generation status | studio.dart, generation_api.dart |
| Diet plan editor navigation, plan selection | generator_tools.dart |
| Word-style document editor, tables, branding, versions, exports | report.dart, rich_document.dart, document_table.dart |
| Track progress and client analysis | screens.dart |
| Subscription and credits, including isolated sample workflow | website_business.dart, business_data.dart |
| Billing, invoices, PDF and CSV exports | website_business.dart, invoice_tools.dart |
| Practice notifications with personal generator read receipts | screens.dart, workspace.dart |
| Owner automation and practice settings/recovery | automation.dart, screens.dart |
| Generator personal settings, appearance, tour and sign-out | generator_tools.dart |
| Own/consolidated token consumption by model and plan | website_business.dart, business_data.dart |
| Owner generator performance, assignments and client progress | generator_monitor.dart, generator_data.dart |
| Owner team access and generator login creation | website_business.dart, business_data.dart, team.dart |

Generators can work with all practice clients, create/edit/publish/export plans,
record progress, view client analysis and notifications, manage personal
appearance, and review their own consumption. The owner alone manages billing,
subscriptions, practice settings, automation, team access and generator oversight.
Assignments identify responsibility without restricting client access or changing
historical usage attribution. Legacy `salesAssociate` memberships still work;
new memberships use `dietPlanGenerator`.

## Appearance and adaptation

White surfaces, locally bundled Lato fonts, green actions, coordinated navigation
accents, soft borders, logo, report illustrations, fruit loading artwork and
professional native icons are retained. The sidebar becomes a drawer below 761
pixels. Forms wrap and tables scroll inside their cards. The native report editor
opens as a dedicated document workspace, with selection formatting, tables, paper
and margins, branding, images, revisions, publication and exports.

Flutter rendering differs from browser HTML controls; complete pixel identity or
Microsoft Word feature completeness is not asserted. Word-compatible export is
HTML packaged as `.doc`, rather than native `.docx`.

## Preview

Open `http://localhost:5185/?preview=plans&v=1.6.0#/dashboard` and use **Test
generator view** to check the role split. A preview build can also use
`--dart-define=DIA_PREVIEW=true`. Preview starts without initializing Firebase,
never changes real records and never authorizes real payments or generation.

Sample records match the website fixture in `assets/website-preview.json`.
Subscription checkout, invoice download, credit top-ups and sample plan generation
are isolated preview workflows. Provider consumption in a live workspace must be
written by the trusted generation worker, not the app.

## Platforms and services

The branded native projects are in `ios/`, `android/`, `macos/` and `windows/`.
Build scripts are in `scripts/`. Version 1.6.0 uses build number 8, allowing an
updated test installation. Local native Firebase settings and signing keys stay
outside the distributable source package. Existing native registrations and
app icons are preserved.

`createDietPlanGenerator` and matching Firestore rules must be deployed before
using the new live member and notification workflows. Real diet-model execution,
payment processing, secure uploads and scheduled execution need their external
services, as on the reference website. A successful native build does not prove
those services are running or that an installed-device journey passed.

See `RELEASE_STATUS.md` for actual build outputs and platform verification. A
Windows executable must be compiled and tested on Windows; the macOS host cannot
certify that executable. iPhone distribution requires Apple signing and the
appropriate device provisioning; a development build is not an App Store release.
