# Your exact Dietograms web application

Packaged 30 November 2026. This is the current working website, including local changes that have not been pushed to GitHub. It includes the ready-built website and all editable application source/assets, tests, backend function source, database rules/indexes, and documentation.

## Open the ready-built demo

1. Extract the whole ZIP into a normal folder. Do not run it from inside the ZIP.
2. With Node.js installed, double-click **START-DEMO-MAC.command** on Mac or **START-DEMO-WINDOWS.cmd** on Windows. On Linux use `sh start-demo.sh`.
3. The original fruit sign-in page opens in your browser. Keep the launcher window open while using the website.

If the launcher does not open your browser, copy the Sign in address printed in its window. The launcher automatically chooses another local port if 5184 is occupied. You can also start it with `node start-demo.mjs` in this folder. The ready-built demo does **not** need `npm install` or internet access. Node.js itself must be installed (18+ for the launcher; 24+ recommended for editing/running the bundled development checks).

### Demo login

| Role | Email | Password |
| --- | --- | --- |
| Owner | owner@demo.invalid | DemoOwner123! |
| Diet plan generator | jordan@demo.invalid | DemoGenerator123! |

Use only fictional information in the demo. Created employees, clients, drafts and settings stay in the current tab. **Refreshing resets the demo.** The local fake login never sends these passwords to Firebase.

### Demonstration flow

- Sign in as owner, or create a fake employee under Demo employees and sign in with its credentials.
- The assessment is prefilled. Review its sections and click Generate.
- Four explicitly simulated generation stages run, then the filled sample plan opens in the editor.
- Table headings are black and bold. Table titles and column headers are part of the website draft itself.
- Edit text, images, logos, tables and layout; change templates; save/publish sample plans; try clients, progress, notifications, settings, and sample subscriptions/credit packs.
- Export PDF creates text/table content with editable PDF fields, rather than page screenshots.
- The Corrected draft link printed by the launcher opens Maya Patel's reconstructed text/table draft. The examples folder includes its validated editable PDF and structured content.

The original 21-page booklet, four distinct alternatives and blank custom template are included. The simulation uses the compact sample plan to avoid empty pages. Images/decorations are omitted from the editable text/table PDF export.

## Edit or rebuild the website

The editable code is in `src/`; logos and bundled fonts are in `public/`. Install Node.js 24 or later, open a terminal here, then run:

```
npm ci
npm run dev
```

This installs the exact locked package versions. The development website uses localhost:5184. To check and rebuild:

```
npm test
npm run test:demo
npm run build
```

The current prebuilt `dist/` is already included. After editing, rebuild it before using the double-click launcher again. `npm ci` needs internet the first time. Dependencies are deliberately not shipped as platform-specific node_modules folders; lockfiles are included at the root and in `functions/`.

## Real services versus the demo

The demo works without live Firebase, model calls or payments. Real sign-in uses the existing public Firebase web configuration in `src/services/firebase-config.js` and still requires that project's providers, authorized domains, security rules and deployed services. The ZIP includes `functions/`, `database/` and Firebase configuration files; it does not deploy them or create live accounts automatically.

Live model generation, payment processing and worker integration retain their existing setup requirements. No private service-account keys, signing credentials, real client database, or account passwords are included. This is a portable copy of the current web application, not an automatically deployed production service. Android/iOS/macOS/Windows native Flutter projects are separate and are not part of this web-application archive.

## Files and verification

`PACKAGE-MANIFEST.json` records every shipped file's SHA-256 hash. `PACKAGE-VERIFICATION.txt` records the checks performed on this package. The original protected UI baseline and documented user-requested changes remain recorded in `original-ui.sha256.json`. Historical documentation is included for completeness; this START-HERE file describes the latest package behavior.
