> Historical restoration record: the access-only baseline described below was subsequently extended with the user-approved styling, owner sales dashboard, team login form and usage/billing previews. See README.md and docs/owner-sales-usage.md for the current feature set and verification counts. Original protected files still match their baseline hashes.

# Original website with workspace access

This web project restores GitHub commit `a20af859ed567685bbf970feac6bbae7fe7654fb` from `Swetha210702/Dia-Front-Ml`. It is the original HTML/CSS/JavaScript website, not a reconstruction of its screens in Flutter.

## What stays identical

Every original view module, stylesheet, logo, font, fruit asset, document/table editor helper, questionnaire definition and workflow helper is retained. `npm run verify:original` compares 42 protected files against their original SHA-256 values. The ten original module screens and seven client tabs use their original implementations. No sales dashboard or employee portal is added to this web copy.

## Access-only additions

- Firebase sign-in opens a workspace choice. My practice is the account's owner workspace; shared practices come from the private discovery index.
- Owners keep the full original interface and have one added Team access entry.
- Sales associates use the original Overview, Clients, Diet plans, Create diet plan, Report editor and Progress screens. Owner administration and destructive deletion controls are excluded.
- Owners grant, revoke or restore access using an existing associate's Firebase account UID. The UI does not request their password or create authentication accounts.
- Canonical membership, not the discovery index or a client-side role label, authorizes shared workspace reads/writes.
- Each new audit event identifies the actual signed-in actor. Cross-role edits preserve the original creator and record the current editor.
- Revocation clears the loaded shared workspace. Initial access requests have bounded waits and actionable retry/choice paths.

The existing Flutter projects and the original Desktop checkout's uncommitted files were not changed by this restoration.

## Run and verify

From this folder, install dependencies if `node_modules` is not available, then run:

```
npm run dev
npm run verify:original
npm test
npm run build
npm run test:rules
```

The local web preview uses `http://localhost:5184/`; the separate Dart preview remains on port 5183. `node_modules` is locally linked to the existing installation during this review; it is not part of the source archive. Vite uses a checkout-local cache and the native configuration loader, so it does not write into the original installation.

The Firebase rules in `database/firestore.rules` are the canonical role-aware rules shared with the native app project. They must be published before shared workspace access can be used against production Firebase. This restoration does not publish rules, deploy the website, or push GitHub changes.

The original UI's pending model generation, checkout, secure certificate storage and scheduled execution remain pending. They have not been replaced with simulations or new services. The new preview origin may require signing in again.


## Verification of this restoration

- 42 original UI/assets/core files verified unchanged against the uploaded commit.
- 74 JavaScript/domain/access tests pass, including the original 67 tests.
- 28 database emulator tests pass. The added end-to-end repository case creates a client as owner, edits it as an associate, preserves creator attribution and saves actor-specific history under the actual security rules.
- The production build completes, and the local entry page and application modules respond successfully.
- Live account sign-in and production rules publication remain separate checks; no real clinical records were modified during these tests.
