> **Latest portable package:** open [START-HERE.md](START-HERE.md) for the current demo, double-click launchers and exact source/build instructions. Older feature notes below describe earlier milestones.

> Current role model: **Owner / Diet plan generator**. Generators can access all practice clients. Assignments are owner-controlled reporting labels, not access restrictions. See [generator workflows](docs/generator-workflows.md).

# Dietograms website

The latest approved website, restored from the original JavaScript UI and extended with owner/generator workspace access, team sales reporting, usage tracking and sample subscription workflows.

## Run locally

```sh
npm ci
npm run dev
```

Open http://localhost:5184/ for the sign-in flow or http://localhost:5184/?preview=plans#sales for fictional preview data. Preview changes reset when you reload; no real account, payment or model request is created.

## Latest features

- White backgrounds, Lato fonts, coordinated navigation colours, lighter borders and a notification bell.
- Original clinical workspace screens and report editor.
- Owner generator dashboard: client assignments, generated plans, token consumption and client check-ins.
- Team access and a server-verified generator login creation function.
- Per-generator, per-model and per-plan token/credit ledger; generators see only their own consumption.
- Sample subscriptions, invoices, credit top-ups and a simulated plan-generation workflow.

## Checks

```sh
npm test
npm run build
npm run test:rules
```

The original 42 protected UI/assets/core files retain their original hashes. The requested visual updates use separate stylesheets. The latest checks passed 85 JavaScript tests and 32 Firestore emulator tests. Rules tests need Java 21+ and use an isolated local demo project.

## Deployment status

This repository push does **not** deploy Firebase rules, server functions or the live website. Pushes run the website build/check workflow; the GitHub Pages deployment job runs only on a manual workflow dispatch and requires Pages setup.

Real generator login creation needs the prepared callable function deployed. Actual model consumption needs the trusted generation worker to report provider usage. Live payment processing is not connected. Sample subscriptions do not grant live entitlements.

See [owner sales and usage setup](docs/owner-sales-usage.md) for the preview walkthrough and server integration/deployment details. See [restoration notes](ACCESS_RESTORE.md) for the original baseline provenance.

Public Firebase web identifiers are in src/services/firebase-config.js. Privileged credentials must stay on the server. Dependencies, build output, caches and local environment files are excluded from Git. Flutter/iOS/Android/desktop projects are not included in this website repository.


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


Latest changes (26 November 2026): Standard/Plus/Pro pricing, 100/400/1000 credits,
10/50-credit packs, one output per credit, Credits navigation and the supplied
booklet format with editable image boxes. See docs/booklet-credits-update.md for current verification and remaining service activation.

## Saved application release — 1.8.6+16

The shared Dart app is now included in [flutter/](flutter/README.md), with iOS, Android, macOS, Windows and web projects. The existing JavaScript website remains at the repository root. See [Flutter release status](flutter/RELEASE_STATUS.md) for verified checks and remaining real-device tests. Native Firebase configuration and signing credentials are kept local; `flutter/firebase.native.example.json` documents the required platform keys. This source release does not deploy the website, Cloud Functions or payment/model services.
