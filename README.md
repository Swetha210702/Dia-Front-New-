# Dietograms website

The latest approved website, restored from the original JavaScript UI and extended with owner/associate workspace access, team sales reporting, usage tracking and sample subscription workflows.

## Run locally

```sh
npm ci
npm run dev
```

Open http://localhost:5184/ for the sign-in flow or http://localhost:5184/?preview=plans#sales for fictional preview data. Preview changes reset when you reload; no real account, payment or model request is created.

## Latest features

- White backgrounds, Lato fonts, coordinated navigation colours, lighter borders and a notification bell.
- Original clinical workspace screens and report editor.
- Owner sales dashboard: opportunities, closed deals, collected/outstanding payments, associate performance and follow-ups.
- Team access and a server-verified associate login creation function.
- Per-associate, per-model and per-plan token/credit ledger; associates see only their own consumption.
- Sample subscriptions, invoices, credit top-ups and a simulated plan-generation workflow.

## Checks

```sh
npm test
npm run build
npm run test:rules
```

The original 42 protected UI/assets/core files retain their original hashes. The requested visual updates use separate stylesheets. The latest checks passed 84 JavaScript tests and 29 Firestore emulator tests. Rules tests need Java 21+ and use an isolated local demo project.

## Deployment status

This repository push does **not** deploy Firebase rules, server functions or the live website. Pushes run the website build/check workflow; the GitHub Pages deployment job runs only on a manual workflow dispatch and requires Pages setup.

Real associate login creation needs the prepared callable function deployed. Actual model consumption needs the trusted generation worker to report provider usage. Live payment processing is not connected. Sample subscriptions do not grant live entitlements.

See [owner sales and usage setup](docs/owner-sales-usage.md) for the preview walkthrough and server integration/deployment details. See [restoration notes](ACCESS_RESTORE.md) for the original baseline provenance.

Public Firebase web identifiers are in src/services/firebase-config.js. Privileged credentials must stay on the server. Dependencies, build output, caches and local environment files are excluded from Git. Flutter/iOS/Android/desktop projects are not included in this website repository.

