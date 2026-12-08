# Document templates and element editing — 26 November 2026

The report editor offers five prebuilt layouts and one blank starting document:

- Signature booklet: the supplied 21-page structure, with editable image positions.
- Clinical clarity: client summary, meal schedule and review (3 pages).
- Weekly planner: overview, meal schedule, preparation and shopping (3 pages).
- Wellness journal: cover, goals, meals and reflections (4 pages).
- Performance plan: training context, meals and recovery notes (3 pages).
- Blank custom document: one blank starting page.

Choosing a template creates a new draft revision. Original versions remain in plan history. Client identity, structured meals, generation metadata and historical credit cost are preserved. Changing templates, editing and exporting do not generate a new model output or consume credits. Template selection is also available in sample generation.

Website editing includes direct rich text, fonts, colours, alignment, lists, links, tables and page controls, plus insertable image boxes, selection, move up/down, duplicate, delete, undo and redo. Images can be inserted/replaced or their entire box deleted. Image controls and selection markers are stripped from saved/exported content. Local preview edits stay in the current tab and do not modify live records.

The shared Flutter editor has the same catalogue and revision behavior, existing rich text/table/page controls, image insertion/replacement, and per-element move/duplicate/delete menus with undo/redo. Edited free layouts use the general PDF renderer so deleted/reordered elements are reflected in PDF output.

This is a Word-style diet-plan editor, not the full Microsoft Word application. Word export remains the existing HTML-based .doc format, not native .docx; track changes, collaborative editing and arbitrary Word import are not included. Model, payment and live authentication setup remain as described in booklet-credits-update.md.

Validation: shared catalogue tests, preservation of meals/credit metadata, safe escaping/sanitizing, element identity and movement, undo/redo, native draft-picker interaction, PDF regression, desktop visual review and production web builds. Native installers must be rebuilt to deliver these source updates to installed apps.

## 27 November: movement, sizing and distinct layout update

Image insertion is now an explicit **Insert image** action using a local file chooser, independent of the unused legacy secure-file-storage button. New boxes go beside the selected content or on the first visible page, and scroll into view. Image slots support a drag-to-resize control and **Size & alignment** (page-relative width, image height, fit/crop, alignment and alt text). Text blocks and tables also accept page-relative widths; their typography and table properties remain in the existing toolbar.

Website elements can be reordered with the selected-element drag handle, up/down and previous/next-page buttons. The header logo can be dragged or moved into the body, where it becomes a movable/resizable document element. The header copy is hidden and excluded from Word-compatible export. Shared Flutter supports long-press drag handles, element menus for movement between pages, sizing, and moving the logo into the body. These are document-flow positions, keeping content within printable margins.

Four alternatives now differ structurally:

- Clinical: formal report, clinical-context table, prescribed meal schedule and care review/sign-off.
- Weekly: landscape seven-day breakfast/lunch/dinner/snack grid, detailed portion guide, shopping/preparation checklists.
- Wellness: editorial image cover, individual meal cards, seven-day habit tracker and reflection pages.
- Performance: bold fuelling introduction, energy summary, session timeline with protein/carbs/fat columns, recovery review.

Catalogue cards show different thumbnails and offer first-page previews. Reference booklet structure remains available. Additional insert tools include headings, lists, checklists, callouts, dividers and sign-off blocks, alongside images, tables, links and pages.

### JSON presentation contract

The formatter accepts a plan containing `meals`, or structured data in `generatedOutput` / `output`. Nested `days: [{day, meals: [...]}]` and `mealPlan` day arrays also work. Each meal can contain `name`/`meal`/`type`, `day`, `time`, `food`/`description`/`items`, `portion`/`serving`, `calories`/`kcal`, `rationale`/`why`/`notes`, and macro values directly or under `macros`. Food item objects with `name` and `quantity` become readable text rather than object dumps. Bound workspace client details take precedence over generated client fields.

Optional `sections` / `outputSections` include summary, nutritionistNotes, shopping/shoppingList, mealPreparation/preparation, goals, personalisedNotes, lifestyle/habits, training, recovery, and progress/followUp. Values may be strings, arrays or structured objects. Missing values show editable prompts or dashes; no clinical values are invented. The canonical stored plan and historical credit metadata remain unchanged by formatting.

All generated strings are escaped. Arbitrary model HTML is not executed. Images remain user-selected PNG/JPEG content. Existing image/document size limits remain in force. Website pagination unwraps oversized layout containers before splitting tables by complete rows. Long table cells continue into extra rows; native PDF export repeats headers and continues to additional pages. Extremely long output increases page count instead of being truncated. Pathological merged-cell layouts still require practitioner review; these are not model-generated by the provided templates.

### Research and verification

Reviewed [Canva meal planner templates](https://www.canva.com/planners/templates/meal/) and [Adobe Express meal planners](https://www.adobe.com/express/templates/planner/meal) for daily/weekly grids, shopping sections and editable document patterns. The layouts here are original; no third-party template assets were copied. These sources illustrate established patterns, not statistical evidence of which layouts are most used.

Verified DOM element insertion, resizing/sanitization, logo movement and cross-page drag; preservation of structured records; nested JSON placement; simulated long-table pagination; native editor interactions; and PDF export for each alternative. A pathological long-cell PDF retained all 700 test phrases and its final marker across 24 pages. Exported samples were rendered for visual review. Browser-level drag/upload testing across Safari, Chrome, Brave, Firefox and Edge remains a separate check; no claim of full browser certification is made.
