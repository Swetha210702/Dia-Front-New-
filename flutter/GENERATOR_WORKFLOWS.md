# Diet plan generator workflows

This replaces the sales/closing workflow. The product now has Owner and Diet plan generator roles. Existing records with the legacy `salesAssociate` membership role continue to be accepted; new grants and account creation write `dietPlanGenerator`. No existing account or real sales record is deleted or automatically migrated.

Generators can access all practice clients, manage clinical records, create/edit diet plans, record check-ins, review client analysis and notifications, use the Word-style editor tab, manage personal appearance/account settings and view their own model/token/credit consumption. The owner manages billing, subscriptions, practice settings, automation, team access, client responsibility assignments and consolidated reporting.

The Generator performance page replaces Sales & team. It reports assigned clients, distinct completed model plans, token/credit consumption and client check-ins, with generator/month filters. The client table shows current responsibility, status, latest check-in, weight change and adherence. Weight change is a neutral difference between first and latest recorded weights, not a clinical outcome score. Assignment changes do not reattribute historical generation events or token costs.

The `clients/{id}` payload now optionally includes `assignedGeneratorId`. Only the owner can set, clear or change it. Generators can still read/edit all clients while preserving this owner-controlled field. An owner may preserve an inactive assignment for history or reassign it to an active team member. Old clients without an assignment remain valid.

No sales stages, closing rates, booked revenue, commissions or payments are shown in the current generator workflow. Subscription billing remains separate. Historical sales helpers/collections are retained for compatibility and are not active navigation destinations.

Live account creation calls `createDietPlanGenerator`; `createSalesAssociate` remains a legacy endpoint alias. The prepared functions and `database/firestore.rules` must be deployed together before creating canonical-role members or saving owner-only assignments in production. This change does not deploy or push either application.

Preview: http://localhost:5184/?preview=plans#generators . It contains two fictional generators with assigned clients, attributed model usage and sample check-ins. Test generator view retains all practice clients and shows the selected generator's responsibilities and own consumption.

The Dart app uses the same field, role values, data and workflow. Native/web preview: http://localhost:5185/?preview=plans#/generators . Existing installed native apps require rebuilding to use the updated roles.

Dart implementation: generator_data.dart, generator_monitor.dart, website_dashboard.dart, website_business.dart and workspace.dart. The shared rules match the website.
