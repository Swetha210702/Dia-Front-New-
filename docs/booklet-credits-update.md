# Subscription, credit and booklet changes — 26 November 2026

## Approved monthly catalogue

| Plan | INR | Included output credits |
| --- | ---: | ---: |
| Standard | 10,000 | 100 |
| Plus | 20,000 | 400 |
| Pro | 30,000 | 1,000 |

Credit packs: +10 for INR 499; +50 for INR 5,999, exactly as requested.
One completed diet-plan output costs one credit at every tier. The PDF and
editable document are representations of the same output, not separate charges.
Editing, downloading and reopening do not deduct credits. Historical usage and
balances are not rewritten. A server-only settlement helper deduplicates by
plan ID and rejects insufficient balances; the trusted model worker must call
it. Client roles cannot alter live entitlements.

## Interface

Credits replaces Token consumption and Generator performance in navigation and
the dashboard. Old route links point to Credits. Historical report code and data
are retained for compatibility but are not active navigation destinations.
Owner subscription, billing and team privileges remain unchanged.

The website and Flutter web login have Continue with Google using Firebase's
account chooser. Enable Google in Firebase Authentication and authorize the
website hostname before live use. Existing email/password access is retained.
Native Google OAuth integration has not been added in this update; the native
apps retain their existing email/password authentication.

## Booklet template

The shared dietograms-booklet-v1 specification follows the supplied 21-page
structure, including client details, the four meal-table columns, nutritionist
notes, guidance, disclaimer and closing pages. No source client's identifiers or
specific recommendations are copied into the template. New sample plans use
fictional existing preview data. Model content is mapped through outputSections
and meals; missing content is visibly unfilled rather than fabricated.

Image positions contain insert/replace/delete boxes. The web editor stores
validated PNG/JPEG images as document content (150 KB per selected image and
650 KB combined document limit); a live save still requires workspace access.
Transient controls are removed before saving/exporting. Native editor slots use
the existing image picker and remain editable. Deleting a box removes it from
the editable plan and exports.

Web PDF export renders the editable sheets into a PDF with the selected paper
size and omits editor controls. The generated-output contract requests a PDF
plus editable document and opens a newly completed output in the plan editor.
Preview generation creates a clearly fictional booklet for testing and deducts
one sample credit. It does not call a live model or collect payments.

The native PDF renderer uses the booklet's headings, image placements, green
accents, meal columns and client fields on 21 A4 pages. A fictional sample export
was rendered and inspected. Booklet rendering is not a claim of pixel-identical
reproduction of every source decoration or a guarantee that arbitrary lengthy
model text fits the fixed template. The existing editor supports page/revision
review before publication.

## Verification and release limits

91 website tests pass, including catalogue, per-output settlement idempotency,
Google auth adapter, template content escaping and image-slot sanitization.
112 Flutter tests pass in the full suite; subsequent targeted checks cover PDF,
generation contract, preview checkout, role navigation and image-box deletion.
The website build and Dart web build succeed. Original baseline checking includes
two explicitly documented user-requested overrides: credit policy and template
image sanitization; the rest of the protected source is unchanged.

Live browser automation stalled, so visual checks used local Flutter fixtures
and the rendered sample PDF. Browser PDF download and live Google sign-in still
need acceptance testing. The live model worker, payments and cloud activation
remain separate setup. No cloud configuration, real client record, subscription
or installed app was changed, and these updates were not pushed to GitHub.
