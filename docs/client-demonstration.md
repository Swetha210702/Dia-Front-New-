# Temporary client demonstration — 27 November 2026

Open `http://localhost:5184/?preview=demo#create` while the local website server is running.

The site starts as the fictional owner with 100 sample credits. The existing assessment is filled with fictional sample answers. Review the four assessment sections, continue to Review & generate, then click Generate. The client-agreement/review values apply only to the fictional scenario; they do not represent consent from an actual client.

Four explicitly simulated stages run for approximately 6.4 seconds. Completion charges one sample credit and automatically opens the compact, filled two-page editable sample plan. Cancel or sign out during the simulation charges nothing. The prepared output includes five sample meal entries, example portions/energy, a shopping list, preparation notes and a review guide. The demo contains no empty image boxes or sections requiring manual completion. The original 21-page booklet remains in the template library. PDF is available through the editor’s Export action.

This is prepared fixture content, not actual ML inference. The sample diet is not personalised to the viewer. Changed assessment demographics are reflected in the document; the prepared sample meals remain illustrative. Every document footer carries a demonstration disclaimer. All state is in memory; refresh resets the presentation. Real authentication, repositories, credits and model endpoints are not contacted in demo mode.

## Employee demonstration

Choose **Demo employees** as owner, create a fictional account with an address ending in `@demo.invalid`, then use **Demo sign out** and sign in with that account. Generator permissions show all practice clients and the clinical/editor modules while hiding owner billing/subscription/team controls. The original owner can sign back in to see the consolidated sample credit balance and completed output count.

Built-in demo credentials:

| Role | Email | Demo password |
| --- | --- | --- |
| Owner | owner@demo.invalid | DemoOwner123! |
| Generator | jordan@demo.invalid | DemoGenerator123! |

These are intentionally public, local fake credentials. Never reuse actual passwords. Created employees persist only within the current tab and are never Firebase users. Leaving the `preview=demo` URL returns to the normal website and its real authentication.

Validation: `npm test` covers valid sample assessment, fully populated booklet, one-credit settlement/idempotence, cancellation, and owner-controlled fake account creation/login. `npm run test:demo` builds the website, loads the compiled application in a DOM integration harness, creates/logs in a new generator, completes all assessment screens, runs the timed stages and checks automatic arrival at the compact sample editor with zero network calls. This harness is not a substitute for visual testing in each browser.

## Full interactive demo update

The demo now authorizes local writes for signed-in demo identities, while leaving real authentication requirements unchanged. Clients can be created/edited; check-ins, automation settings and practice settings can be saved; drafts can be published; trash/restore actions use the original local transformations; sample subscriptions/top-ups update demo balances. Team access can be revoked/restored for fake accounts. File uploads remain local to the tab. Scheduled follow-up retry creates a labelled sample notification rather than contacting a scheduler or sending external messages. Owner/generator restrictions remain enforced.

The compiled-site integration test covers client creation/editing, check-in saving, automation settings, practice settings, sample billing, fake employee creation/login, generation and publishing with no live network requests. It verifies that the real-account sign-in warning does not appear in those workflows. This is a functional DOM check; browser PDF/download and pointer behavior still require visual browser verification.

## Original sign-in appearance

The demo sign-in reuses the original website sign-in renderer, preserving its logo, two-column layout, fruit artwork (apple, pear and orange), illustration card and existing responsive styles. Only the form handler and demo-specific account guidance differ. Open `?preview=demo&signin=1#create` to start on this sign-in screen, or use Demo sign out. The owner/generator quick-fill buttons populate fake credentials without making an authentication request.
