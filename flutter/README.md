> Current version: **1.8.6+16**. Production Firebase sign-in and records. Test fixtures are excluded from the app bundle.

# Dietograms

Dietograms uses Dart and Flutter widgets for its website and application UI.
The Dart entry point is `lib/main.dart`. The interface includes the white Lato workspace, charcoal dark theme, responsive navigation, client search,
client records, questionnaires, generation status, report editing, progress,
practice analysis, subscriptions, billing, notifications, and settings.

## Install the latest iPhone app

Connect the iPhone by USB, unlock it, accept Trust if asked, and keep Developer
Mode enabled. Run this from Mac Terminal in the project directory:

```sh
bash scripts/run_ios.sh
```

This finds the connected physical iPhone, builds version 1.8.5+15 in release mode
with `firebase.ios.local.json`, signs with the existing development team, installs
it and launches Dietograms. Release mode supports opening from the home screen
after disconnecting. Development signing remains subject to the Apple profile's
expiry. No demo records are seeded. Xcode may request your Mac login keychain
password during signing; enter it in the macOS prompt.

## Run the Dart website

Install Flutter 3.47.9 or a compatible newer stable release. From this folder run

```sh
flutter pub get
flutter run -d chrome
```

Sign in with an existing Dietograms Firebase account. There is no anonymous demo entry point, fake account creation or client-side
credit purchase. An explicitly labelled, optional workflow test is available from
Create diet plan → Run generation test and Diet plan editor → Open editor test.
Choose a client and template, then start four simulated stages and open illustrative content in an isolated editor.
No model is called, no credits are charged, and no test plan is saved to Firestore.
Test exports retain their test-output notice. Keep session edits retains changes
only until that editor session closes; export a file to keep a copy.
Existing Firestore collections, payloads, revision checks and recoverable deletion
are preserved. Web, iOS, Android and macOS retain the `dia-frontend` Firebase registrations.

Live model output requires `DIA_GENERATION_ENDPOINT`. Secure subscription checkout
requires `DIA_BILLING_ENDPOINT`; it must return an HTTPS `checkoutUrl` and grant
credits only through a verified server-side payment webhook. No payment service is
configured in the checked local settings, so purchase buttons remain unavailable.
Owner-created generator accounts use the existing authenticated callable function;
that function must be deployed to the same Firebase project.

All default Dietograms logos use one shared asset and the same warm background.
Phone reports use one continuous vertical flow; wide tables have a visible sideways
scroll control. Table row heights follow the selected font size and system text
scale, and existing tables longer than 30 rows are preserved. Preview document
hides editing controls without changing the report. A page picker jumps directly
to any page. PDF export keeps its own print pagination.

The document editor normalizes missing table titles and black bold headers.
PDF export includes selectable text, tables and editable form values, excluding images.

```sh
flutter analyze
flutter test
flutter build web --release
```

Deploy the complete `build/web` folder. For a subdirectory deployment supply
`--base-href /your-subdirectory/` when building. Browser navigation uses Flutter
fragment routes. The previous JavaScript website is no longer bundled into the
Flutter app. Minimal HTML in `web/index.html` loads the compiled Dart build.

## Windows desktop

Build and run inside Windows with Flutter and Visual Studio's Desktop
development with C++ workload installed. VS Code can be used as the editor.
The application uses Flutter's Windows renderer.

```powershell
powershell -ExecutionPolicy Bypass -File scripts/build_windows.ps1 -Launch
```

The script restores dependencies, detects the Windows computer's architecture,
runs analysis and tests, and builds the Release app. It checks the executable,
Flutter assets, fonts, logo, and bundled C++ runtime files before creating
`dist/Dietograms-Windows.zip`, then checks the ZIP contents. Distribute the
complete ZIP including its DLLs and data folder. Extract it before starting
`dietograms.exe`. The existing Dietograms icon is configured in the Windows
runner. The initial window fits the current display's work area and supports
resizing into the compact navigation layout.

A Windows virtual machine or computer is required to verify the executable.
Windows compilation and execution have not been verified on this Mac.

## Mac desktop

Build and open the complete current Mac release with:

```sh
bash scripts/run_macos.sh
```

The helper checks the built version against the current source before updating
`dist/macos/Dietograms.app` and `dist/macos/Dietograms-Mac.zip`.


A Mac Firebase registration is configured locally through
`firebase.macos.local.json`. Build the signed app from Mac Terminal

```sh
bash scripts/build_macos.sh
```

The script builds from a temporary source copy to avoid Finder metadata signing
errors, runs analysis and tests, and allows Xcode to create or download the Mac
development profile for the configured team. It creates the signed Release application and
`dist/macos/Dietograms-Mac.zip`, then opens Dietograms. Allow access to your
Apple development signing key if macOS requests it. This uses the development
team already configured in the Xcode project. Distribution signing and
notarization for other Macs require a distribution setup.

The app opens at a desktop size that fits the current display and can be resized
into its compact navigation layout. The same Dart screens and bundled fonts are
used by the website. App icons use the Dietograms artwork. PDF and document
exports use the desktop file dialogs and printing plugin.

The signed Release build and native Firebase sign-in still require a local Mac
run. The Codex build environment has not been granted access to the required
Xcode folders. Windows compilation and execution require a Windows environment.

## Android and iPhone

The native Firebase registrations are configured in `firebase.android.local.json`
and `firebase.ios.local.json`. Both use the dia-frontend Firebase project and the
existing workspace records. Keep local configuration files out of shared source
packages.

Build the Android test APK

```sh
bash scripts/build_android.sh
```

The APK is saved to `dist/android/Dietograms.apk`. Release mode currently uses
an Android debug certificate for testing. The latest packaged APK uses this
Mac's persistent Android debug certificate. It differs from the 11 November
test APK, so installing over that older version requires a reinstall. Removing
an installation removes its local app data. Production distribution requires
production signing.

Build the signed iPhone Release app from Mac Terminal

```sh
bash scripts/build_ios.sh
```

To also install and open the app on a connected iPhone, pass its device ID

```sh
bash scripts/build_ios.sh <iphone-device-id>
```

The script uses the configured development team for both the app and Swift
package targets, allows Xcode provisioning updates, and builds without copying
Finder metadata. It saves `dist/ios/Runner.app` and
`dist/ios/Dietograms-iPhone-Release.zip`. Release mode supports launching from
the phone's home screen. Development signing depends on the configured Apple
account and device.

The mobile UI tests and Android build pass. Real-account device workflows,
Android installation, and the new signed iPhone build remain pending.

## Model integration

Set the HTTPS model service endpoint at build time

```sh
flutter build web --release --dart-define=DIA_GENERATION_ENDPOINT=https://your-service.example/jobs
```

The Windows script accepts `-GenerationEndpoint` for the same setting. Requests
include a Firebase ID token, the selected workspace ID, a client ID, a request ID for retries, and the
reviewed assessment. `lib/generation_api.dart` contains the HTTP contract.
The backend must verify the token and confirm that its user is the workspace
owner or an active `salesAssociate` member before starting or cancelling a job.
Never treat the supplied workspace ID or a UI role as proof of authorization.
The server controls credits and writes generation status and results to
Firestore. The UI follows those live records and supports cancellation.

Generation remains unavailable until a backend is connected. Checkout,
certificate storage, and scheduled execution also need their backend services.
The UI saves scheduling preferences and displays server-confirmed billing and
entitlements.

## Report editing

The Dart editor provides fixed paper dimensions, page navigation, text blocks,
tables, logo upload, appearance controls, drafts, publication, versions, and
PDF, Word-compatible HTML, and JSON export. Existing stored HTML pages are read
without replacing unedited blocks. The Dart editing controls differ from the
original browser contenteditable toolbar. PDF output can reflow and substitute
fonts, so document layout and exports need a visual review before production.

## Owner and diet-plan-generator access

The same Dart permission policy is used by web, iPhone, Android, macOS and
Windows. Signing in opens a workspace chooser. Existing accounts keep their
private owner workspace and existing records. Team access adds a shared practice
without moving or duplicating records.

| Capability | Owner | Diet plan generator |
| --- | --- | --- |
| View, add and edit clients | Yes | Yes |
| Complete questionnaires and request generation | Yes | Yes |
| Review, edit drafts, export and publish diet plans | Yes | Yes |
| Record and edit progress check-ins | Yes | Yes |
| Delete or restore records | Yes | No |
| Client analysis, notifications and personal settings | Yes | Yes |
| Billing and subscriptions | Yes | No |
| Practice settings, automation and team management | Yes | No |

The associate can read the practice's clinical records and generation status,
and the entitlement needed for generation. Private settings, banking/profile
setup, invoices, credit ledger, files, team directory and other employees’ audit history are not
loaded into the associate workspace. Credits, invoices and original generated
plans remain server-controlled for both roles.

To grant access, the associate first signs in with their own Firebase account
and copies their account ID from the workspace chooser. The owner opens **Team
access**, selects **Add sales associate**, and enters that ID and a display name.
The associate can then select the shared practice. Account creation remains in
Firebase Authentication; granting a role does not create an authentication
account or share the owner's password. **Revoke** removes shared access across
devices. Revoked sessions clear loaded records and close report dialogs.

Canonical membership is stored at `workspaces/{ownerUid}/members/{memberUid}`.
Only the owner can write membership. `userWorkspaceAccess/{memberUid}/workspaces/{ownerUid}`
is a private discovery index, never an authorization source. Record envelopes
preserve the original creator and add `updatedBy`; audit events include the
actor's account ID. Existing envelopes remain compatible.

Publish `database/firestore.rules` to the `dia-frontend` Firestore database before
using these new builds. These rules have been tested locally, not deployed by
this change. Existing installations must be rebuilt and updated to show role
selection and team controls. No Firestore data migration is required. Storage
uploads and model, checkout and automation services still need their separate
backend integration and authorization checks.

Run the database security tests with Node.js, npm and Java available:

```sh
cd database
npm ci
npm test
```

The tests start an isolated Firebase emulator with the `demo-dia-roles` project.
They do not access production records. Flutter tests cover owner and associate
navigation, blocked routes, responsive layouts and the model request contract.

## Employee portal and sales tracking

The shared interface now includes **Sales & follow-ups** and **Employee portal**.
Owners see the whole team on the overview dashboard. Sales associates use the
original client and diet-plan workspace. Sales, employee, target and team-management
features are owner-only, including their database access.
Clinical client access remains as defined in the role table above.

Owners first grant access in **Team access**, then create an employee profile in
**Employee portal** using that account. Profiles include job title, work contact,
reporting manager, start date, employment status and assigned clients. Assign clients
from the employee profile card after creating the profile. Client assignment is
workload tracking and does not narrow the previously approved clinical access. A job title or leave status
does not change authentication privileges. Use **Team access → Revoke** to disable
an employee's access. Only owners can view or change profiles or monthly targets. Targets
are stored by employee and month, preserving earlier periods.

Sales leads move through New, Contacted, Qualified, Proposal, Won and Lost.
The pipeline supports search, board/list views, contact details, optional client
links, assignment, INR deal value, notes and next follow-up date. Follow-up tasks
have a due date, priority, assigned employee and completion actor. A linked task
must be assigned to the opportunity's employee. Owners can reassign open work.
Associates cannot access the sales or employee-management modules or their records.
Reassignment removes the old query result from the in-memory workspace.

The owner records who closed a sale and the closing date, independently
of the opportunity assignment. The audit actor remains the authenticated owner;
closer attribution is owner-entered rather than a sales-associate action. Won sales retain their original
value and assignment. Lost opportunities require a reason. Owner archiving removes
open opportunities and their linked tasks from active views, retaining change
history. Financially closed sales cannot be archived. Completed follow-ups must
be reopened before reassignment.

Dashboard and employee summaries include monthly wins and won value, open
pipeline, conversion (wins divided by won/lost outcomes in the reporting month),
overdue tasks and lead follow-up dates, completed follow-ups and monthly target
progress. Sales closure credit belongs to the employee selected by the owner.
Clinical-work tracking shows the actual account that saved each original workflow. Reporting uses the recorded business dates. INR is the current reporting
currency; monetary values are stored in integer paise to avoid floating-point totals.

Received payments are a separate, owner-managed manual ledger. The owner can
record partial payments against won sales and void mistakes without deleting the
receipt. Updates to a payment and its sale balance must be atomic. Rules reject
standalone balance changes, replayed receipts, overpayments and staff attempts to
record payments. **Recorded collections are not payment-provider verification.**
This ledger does not grant subscriptions or model credits and does not replace
the existing server-controlled invoices or credit ledger.

New collections under the workspace are `employees`, `salesLeads`, `salesTasks`,
`salesTargets` and `salesPayments`. Sales, employee and payment collections are subscribed to only by owners.
Associates can query their own original-workflow activity for Practice pulse. Canonical memberships
continue to control access; profile fields cannot grant privileges. Changes include
actor IDs and record IDs in the existing immutable activity history. Saves use
revision checks, with form-opening snapshots and stale-record guards.

Publish the updated `database/firestore.rules` before using this version, then
rebuild/install the shared application on each platform. No historical sales or
employee records are fabricated. Existing client and diet-plan records are retained.
Live Firebase deployment and device installation are separate from local checks.

## Workspace connection recovery

The private workspace choice remains available while shared workspaces load.
Shared discovery uses server-confirmed snapshots and shows a retry action after
15 seconds without a response. Permission and session errors have separate messages.
Selecting a workspace still runs the existing ownership or membership checks.
For a web network that buffers live updates, build with
`--dart-define=DIA_FIRESTORE_FORCE_LONG_POLLING=true`. The local review build uses
this option. Other builds retain Firebase's default automatic transport detection.

## Original template and loading fixes (1.2.1+4)

Both roles retain the original green/cream dashboard, hero, client cards, Practice
pulse, fruit artwork, clinical intake and report workflows. Owner tracking is
appended below the original dashboard. Associates have no Sales & follow-ups or
Employee portal navigation, forms or database privileges. Owner work tracking
counts client changes, questionnaire saves, published plans and progress updates
by the account that saved them.

Initialization, the first authentication response, shared-workspace discovery,
token requests and save confirmations now have bounded waits. A timed-out save
warns that confirmation may arrive later, without automatically retrying a write.
Firebase ownership/membership checks remain required before private records open.

The web bootstrap no longer registers Flutter's legacy offline worker. Start a
fresh local preview with `python3 scripts/serve_web.py --port 5183`; it serves the
current build with no-store headers. Existing origin caches can be avoided by
opening that fresh address. Signing in again on the new address is expected.

Version 1.2.1 requires the latest rules: earlier team rules allowed associates to
access their own CRM and employee records. The new owner-only restriction must
be published to Firebase as well as installed in the application. UI and emulator
checks do not substitute for a signed-in live-account check.


## Workflow restoration (1.3.0+5)

The shared Dart screens restore the six-stage client assessment, completion
sidebar/compact phone summary, radio choice cards, Save & continue, review
editing, explicit client-record update, revision input and separate generation
view. All seven client tabs are available again. Overview, recent plans/jobs,
progress charts, client engagement and reporting periods are restored. Legacy
routes `diet-plans`, `subscriptions`, `generation-history` and the report-editor
entry route are supported.

The report editor supports direct selected-text formatting, undo/redo, tables
with insert/delete/merge/split, body images, logo replacement, fixed-size pages,
cursor page breaks, page removal with confirmation, pageless working layout,
and PDF/Word-compatible/JSON exports. Font availability still varies by target;
Word-compatible export is HTML packaged as `.doc`, not a native DOCX document.

Device theme preference is saved locally. Settings includes the guided tour,
professional experience, service status, history and recovery. Notifications
supports batched Mark all as read and client-history navigation. Confirmed
invoices can be inspected and exported as PDF or CSV.

Publish `database/firestore.rules` with the restoration when preparing a live
release. It permits owners to change automation preferences while preserving
server-written run history; neither role can fabricate completed trigger runs.
The included emulator test verifies this invariant. This local restoration does
not itself publish rules or push GitHub changes.

Model generation, billing checkout, certificate storage and scheduled execution
still require their external services. Do not represent their configuration or
UI as proof of a running service. Installed apps need rebuilding to receive the
shared-source updates. Windows needs compilation and acceptance on Windows.

See `RESTORATION_STATUS.md` for verification scope. Source packages exclude
local Firebase configuration files, signing keys, build tools and dependencies.

## Generator editor and personal tools — 24 November 2026

Generators can access all practice clients, questionnaires, plan creation, the
Word-style diet plan editor, progress, client analysis, practice notifications,
personal appearance/account settings and their own token consumption. The
editor tab opens existing plans with formatting, tables, page layout, branding,
revision, publication and export controls. Owner billing, subscriptions, team
access, generator oversight, practice profile and automation remain owner-only.

Generator notification read receipts use `personalNotificationReads` scoped to
the signed-in UID, separately from existing owner receipts. Publish the matching
Firestore rules before enabling these notifications on a live release. Neither
source edits nor local previews publish rules/functions or update installed apps.
The new screens are tested at 320, 390, 768 and 1440 pixels. Latest checks: 85
website tests, 32 database emulator tests, 109 Flutter tests, clean Dart analysis
and successful web builds. The 42 original protected website files are intact.

## Native release 1.6.0+8

The current website reference is commit c10fd772a5b700f569a150bac772f8a84a004e56.
See LATEST_WEBSITE_PARITY.md for the current module map and RELEASE_STATUS.md
for build results. Historical audits describe earlier releases.

Build using scripts/build_android.sh, scripts/build_ios.sh and scripts/build_macos.sh
on a Mac with the matching native configuration, or scripts/build_windows.ps1 on
Windows. These scripts validate before building; DIA_SKIP_CHECKS=1 skips duplicate
validation after a shared successful run. The Mac script launches the result only
when DIA_LAUNCH_APP=1. No build command publishes backend rules or functions.


Latest changes (26 November 2026): Standard/Plus/Pro pricing, 100/400/1000 credits,
10/50-credit packs, one output per credit, Credits navigation and the supplied
booklet format with editable image boxes. See BOOKLET_CREDITS_UPDATE.md for current verification and remaining service activation.

### Generator access continuity (1.8.5+15)

Owner grants now remain open until Firebase confirms the membership and workspace-directory transaction. Pending submissions cannot be duplicated, errors retain the form values, and repeated identical grants do not create another activity event. Team access belongs in Firestore (`workspaces/<owner UID>/members` and `userWorkspaceAccess/<generator UID>/workspaces`); the email/password account remains in Firebase Authentication.

After sign-in, an account with one shared practice automatically opens that practice with its membership checked by Firebase. Multiple shared practices remain a choice. Generator access does not require owner profile onboarding. Switch workspace keeps manual selection available. Collection listeners publish confirmed updates directly.

### Generator login creation (1.8.6+16)

The Dart app creates email/password users through a short-lived secondary Firebase Authentication app. The owner's default session stays signed in. Firestore verifies ownership before signup; the owner then atomically writes membership and workspace discovery through the existing access service. The undeployed `createDietPlanGenerator` HTTP endpoint is no longer required by the Dart app. Passwords never enter Firestore. If signup succeeds but access cannot be confirmed, the error retains the new UID for Grant existing account access rather than attempting another signup. Existing accounts are never overwritten or password-reset by this flow. The original JavaScript website's Admin callable remains separate.
