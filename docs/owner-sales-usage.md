# Owner sales, team access and usage

Local preview: http://localhost:5184/?preview=plans

All sample subscriptions, prices, invoices, credentials and model usage are in-memory examples only. Reloading resets them. Actual clinical records, credentials, subscription entitlements and usage are never seeded from the preview. The temporary password form is cleared after submitting and passwords never enter Firestore, browser storage, logs or responses.

## Preview walkthrough

1. Open Subscription & credits, try a tier and confirm the sample checkout.
2. Open Billing to view/download the sample invoice. A sample top-up and cancellation are also available.
3. Open Token consumption and run a sample plan for a client and associate. This creates a fictional draft, deducts 3/5/8 sample credits for Standard/Pro/Plus, and appends fixed simulated token counts.
4. Open Sales & team to record opportunities, update stages, close deals, record receipts and assign/complete follow-ups. Booked, received and outstanding values are separate. Closed won deals are locked; receipts cannot exceed the outstanding balance.
5. Team access supports adding a sample associate. This does not create a real login.
6. Test associate view hides owner administration, team sales and billing. Only clinical work and the associate's own usage page remain.

## Live activation remaining

The callable server function and updated rules are prepared locally, not deployed by this change. The existing live model and payment services remain unconnected. The UI never treats sample usage or sample subscription balances as verified live entitlements.

After review, deploy only the specific intended resources from this checkout:

    firebase deploy --project dia-frontend --only functions:createSalesAssociate,firestore:rules

The function dependencies are installed and locked in functions/package-lock.json. The deployment runtime is Node 22. A project capable of hosting Cloud Functions is required; this change does not change the Firebase plan.

`createSalesAssociate` rechecks ownership on the server, creates a Firebase Authentication account, then atomically writes membership, workspace discovery and an employee profile. Failed membership creation attempts roll back the newly created auth account. Existing emails are not overwritten or assigned silently; owners can use the existing UID access form. The owner session is never replaced by the new associate session. No invitation email is sent automatically. New associates can use the existing password-reset flow to set their own password.

## Real model usage integration

`functions/usage-ledger.js` exports `recordGenerationUsage(db,event,timestamp)`. It is a server-only helper, not a callable endpoint. Invoke it from the trusted generation worker after receiving the model provider's usage, using the authenticated job actor ID and actual server-side credit settlement. Never accept browser-posted usage values as trusted data.

Event fields: workspaceId, actorId, generationId, attemptId, planId, model (Standard/Pro/Plus), providerModel (actual model ID), inputTokens, outputTokens, cachedInputTokens, credits, status (Completed/Failed/Cancelled), at (ISO timestamp). A completed event requires a plan ID. Failed/cancelled attempts can use an empty plan ID and their actual token usage. The generation/attempt pair is immutable and idempotent; each paid retry gets its own attempt ID. Cached input is a subset of input and is not added twice to total tokens. Actual credits are separate from tokens and must come from settlement, not a token-based guess.

Stored at workspaces/{workspaceId}/usageEvents/{generationId}_{attemptId} in the standard envelope. Owner reads all events; associates query payload.actorId == their authenticated UID. All client writes are denied. The workspace repository loads usage without making it writable or tombstoning server records. Refresh usage fetches the latest server records.

Missing optional reporting permissions show an in-page notice and do not prevent the original workspace opening. Deploy the reporting rules to activate those queries. Existing website screens and the Flutter app projects are preserved.

## Verification

84 JavaScript unit tests, including provisioning authorization/rollback, immutable usage deduplication, sample checkout/generation and sales aggregation. 29 local Firestore emulator tests, including private associate usage and denied client usage writes. The original 42 UI/assets/core file hashes remain unchanged; requested visual changes are separate CSS overrides.
