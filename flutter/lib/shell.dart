import 'brand.dart';
import 'design.dart';
import 'credits.dart';
import 'generator_tools.dart';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'screens.dart';
import 'studio.dart';
import 'workspace.dart';
import 'website_business.dart';
import 'website_dashboard.dart';
import 'website_plans.dart';
import 'forms.dart' show persist;

const navCodes = [
  '01',
  '02',
  '03',
  '+',
  '04',
  '05',
  '06',
  '07',
  '08',
  '09',
  'C',
  '10',
  'E',
];
const navColours = [
  Color(0xff246147),
  Color(0xff24678b),
  Color(0xff705399),
  Color(0xff08783e),
  Color(0xff16746d),
  Color(0xff4c6297),
  Color(0xff8a651e),
  Color(0xff9a583e),
  Color(0xff9b6030),
  Color(0xff52636a),
  Color(0xff705399),
  Color(0xff705399),
  Color(0xff24678b),
];
const destinations = [
  (Icons.space_dashboard_outlined, 'Overview', 'dashboard'),
  (Icons.people_outline, 'Clients', 'clients'),
  (Icons.description_outlined, 'Diet plans', 'plans'),
  (Icons.add, 'Create diet plan', 'create'),
  (Icons.insights_outlined, 'Track progress', 'progress'),
  (Icons.bar_chart_outlined, 'Client & business analysis', 'analysis'),
  (Icons.workspace_premium_outlined, 'Subscription & credits', 'subscription'),
  (Icons.receipt_long_outlined, 'Billing', 'billing'),
  (Icons.notifications_outlined, 'Notifications', 'notifications'),
  (Icons.settings_outlined, 'Settings', 'settings'),
  (Icons.account_balance_wallet_outlined, 'Credits', 'credits'),
  (Icons.group_add_outlined, 'Team access', 'team'),
  (Icons.edit_document, 'Diet plan editor', 'report-editor'),
];

class PracticeShell extends StatefulWidget {
  const PracticeShell({
    super.key,
    required this.workspace,
    required this.dark,
    required this.toggle,
    required this.signOut,
    this.initialRoute,
    this.onSwitchWorkspace,
  });
  final Workspace workspace;
  final bool dark;
  final VoidCallback toggle, signOut;
  final VoidCallback? onSwitchWorkspace;
  final String? initialRoute;
  @override
  State<PracticeShell> createState() => _PracticeShellState();
}

class _PracticeShellState extends State<PracticeShell>
    with WidgetsBindingObserver {
  int screen = 0;
  final search = TextEditingController();
  Workspace get workspace => widget.workspace;
  void changed() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant PracticeShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.workspace != widget.workspace) {
      oldWidget.workspace.removeListener(changed);
      workspace.addListener(changed);
    }
  }

  @override
  void initState() {
    super.initState();
    workspace.addListener(changed);
    screen = routeIndex(
      widget.initialRoute ??
          WidgetsBinding.instance.platformDispatcher.defaultRouteName,
    );
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      openReportRoute(
        widget.initialRoute ??
            WidgetsBinding.instance.platformDispatcher.defaultRouteName,
      );
      if (mounted &&
          workspace.isOwner &&
          !workspace.preview &&
          workspace.get('settings/profile')['tourDone'] != true) {
        await tour();
      }
    });
  }

  int routeIndex(String route) {
    final path =
        route
            .replaceAll('#', '')
            .split('?')
            .first
            .split('/')
            .where((part) => part.isNotEmpty)
            .lastOrNull ??
        'dashboard';
    final canonical =
        const {
          'diet-plans': 'plans',
          'subscriptions': 'subscription',
          'generation-history': 'analysis',
          'team-access': 'team',
          'sales': 'credits',
          'usage': 'credits',
          'generators': 'credits',
        }[path] ??
        path;
    final index = destinations.indexWhere((item) => item.$3 == canonical);
    return index < 0 || !workspace.canOpen(destinations[index].$3) ? 0 : index;
  }

  void openReportRoute(String route) {
    if (!mounted || !route.contains('report-editor') || !route.contains('?')) {
      return;
    }
    final uri = Uri.tryParse(
      route.replaceFirst('/#', '/').replaceFirst('#', '/'),
    );
    final id = uri?.queryParameters['planId'] ?? uri?.queryParameters['id'];
    final plan = id == null
        ? workspace.list('plans').firstOrNull
        : workspace.get('plans/$id');
    if (plan != null && plan.isNotEmpty && workspace.canOpen('plans')) {
      openReport(context, workspace, plan);
    }
  }

  @override
  Future<bool> didPushRouteInformation(RouteInformation information) async {
    setState(() => screen = routeIndex(information.uri.toString()));
    openReportRoute(information.uri.toString());
    return true;
  }

  Future<void> tour() async {
    await showWorkspaceTour(
      context,
      onNavigate: (route) {
        final index = destinations.indexWhere((d) => d.$3 == route);
        if (index >= 0) go(index);
      },
    );
    if (!mounted || workspace.preview || !workspace.isOwner) return;
    final settings = workspace.get('settings/profile')..remove('id');
    if (settings['tourDone'] != true) {
      await persist(
        context,
        workspace.save({
          'settings/profile': {...settings, 'tourDone': true},
        }, workspace.revisions()),
      );
    }
  }

  void go(int index) {
    if (!workspace.canOpen(destinations[index].$3)) return;
    setState(() => screen = index);
    SystemNavigator.routeInformationUpdated(
      uri: Uri(path: '/${destinations[index].$3}'),
    );
  }

  // Dashboard actions retain the indexes used by the record and intake screens.
  void dashboardGo(int index) =>
      go(const {0: 0, 1: 1, 2: 3, 3: 2, 4: 4, 5: 6}[index] ?? index);
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    workspace.removeListener(changed);
    search.dispose();
    super.dispose();
  }

  Widget sidebar(BuildContext context, bool drawer) {
    final theme = Theme.of(context);
    final profile = record(workspace.get('settings/profile')['profile']);
    final entitlement = workspace.get('entitlements/current');
    final company = label(profile['company']);
    final name = workspace.isOwner
        ? label(profile['name'])
        : workspace.displayName;
    return Material(
      color: theme.brightness == Brightness.dark
          ? theme.colorScheme.surface
          : logoBackground,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(23, 24, 23, 25),
              child: const DietogramsLogo(height: 60),
            ),
            Container(
              margin: const EdgeInsets.fromLTRB(14, 0, 14, 25),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                border: Border.all(color: theme.colorScheme.outline),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 14,
                    backgroundColor: theme.colorScheme.primary.withValues(
                      alpha: .1,
                    ),
                    child: Text(
                      'N',
                      style: TextStyle(
                        color: theme.colorScheme.primary,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          company.isEmpty ? 'Your practice' : company,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          workspace.roleLabel,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 0, 14),
                    child: Text(
                      'WORKSPACE',
                      style: theme.textTheme.bodySmall?.copyWith(
                        letterSpacing: 2,
                        fontSize: 10,
                      ),
                    ),
                  ),
                  for (final (index, destination) in destinations.indexed)
                    if (workspace.canOpen(destination.$3))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 5),
                        child: ListTile(
                          dense: true,
                          minTileHeight: 42,
                          minLeadingWidth: 18,
                          horizontalTitleGap: 11,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          selected: screen == index,
                          selectedTileColor: theme.colorScheme.primary
                              .withValues(alpha: .1),
                          selectedColor: theme.colorScheme.primary,
                          leading: Container(
                            width: 20,
                            height: 20,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: navColours[index].withValues(alpha: .09),
                              border: Border.all(
                                color: theme.colorScheme.outline,
                              ),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              navCodes[index],
                              style: TextStyle(
                                fontFamily: 'Lato',
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                color: navColours[index],
                              ),
                            ),
                          ),
                          title: Text(
                            !workspace.isOwner && destination.$3 == 'analysis'
                                ? 'Client analysis'
                                : !workspace.isOwner &&
                                      destination.$3 == 'settings'
                                ? 'Personal settings'
                                : destination.$2,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: screen == index
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                          onTap: () {
                            if (drawer) Navigator.pop(context);
                            go(index);
                          },
                        ),
                      ),
                ],
              ),
            ),
            if (workspace.isOwner)
              Container(
                margin: const EdgeInsets.all(14),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  border: Border.all(color: theme.colorScheme.outline),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '${entitlement['tier'] ?? 'No subscription'} · ${entitlement['credits'] ?? 0} credits',
                      style: theme.textTheme.bodySmall,
                    ),
                    TextButton(
                      onPressed: () {
                        if (drawer) Navigator.pop(context);
                        go(6);
                      },
                      child: const Text(
                        'Manage subscription',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            if (widget.onSwitchWorkspace != null)
              ListTile(
                leading: const Icon(Icons.swap_horiz),
                title: const Text('Switch workspace'),
                onTap: () {
                  if (drawer) Navigator.pop(context);
                  widget.onSwitchWorkspace!();
                },
              ),
            ListTile(
              leading: const Icon(Icons.account_circle_outlined),
              title: Text(
                name.isEmpty ? 'Your account' : name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12),
              ),
              trailing: IconButton(
                tooltip: 'Sign out',
                onPressed: widget.signOut,
                icon: const Icon(Icons.logout, size: 19),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Widget topbar(BuildContext context, bool wide) {
    if (MediaQuery.sizeOf(context).width < 600) {
      return Container(
        key: const ValueKey('phone-header'),
        height: 60,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: widget.dark
              ? Theme.of(context).colorScheme.surface
              : logoBackground,
          border: Border(
            bottom: BorderSide(color: Theme.of(context).colorScheme.outline),
          ),
        ),
        child: Row(
          children: [
            Builder(
              builder: (context) => IconButton(
                tooltip: 'Open navigation',
                onPressed: () => Scaffold.of(context).openDrawer(),
                icon: const Icon(Icons.menu),
              ),
            ),
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: const DietogramsLogo(height: 38, width: 125),
              ),
            ),
            IconButton(
              tooltip: widget.dark ? 'Light theme' : 'Dark theme',
              onPressed: widget.toggle,
              icon: Icon(
                widget.dark
                    ? Icons.light_mode_outlined
                    : Icons.dark_mode_outlined,
              ),
            ),
            if (workspace.canOpen('notifications'))
              IconButton(
                tooltip: 'Notifications',
                onPressed: () => go(8),
                icon: const Icon(Icons.notifications_outlined),
              ),
          ],
        ),
      );
    }
    final compact = MediaQuery.sizeOf(context).width <= 900;
    final controls = <Widget>[
      if (!wide)
        Builder(
          builder: (context) => IconButton(
            tooltip: 'Open navigation',
            icon: const Icon(Icons.menu, size: 20),
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        ),
      IconButton(
        tooltip: widget.dark ? 'Light theme' : 'Dark theme',
        onPressed: widget.toggle,
        icon: Icon(
          widget.dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
          size: 20,
        ),
      ),
      if (wide)
        IconButton(
          tooltip: 'Help',
          onPressed: tour,
          icon: const Icon(Icons.help_outline, size: 20),
        ),
      if (workspace.canOpen('notifications'))
        IconButton(
          tooltip: 'Notifications',
          onPressed: () => go(8),
          icon: const Icon(Icons.notifications_outlined, size: 20),
        ),
    ];
    final searchField = TextField(
      controller: search,
      decoration: const InputDecoration(
        hintText: 'Search clients by name or ID',
        prefixIcon: Icon(Icons.search, size: 20),
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      ),
      onChanged: (_) => setState(() => screen = 1),
      onSubmitted: (_) => go(1),
    );
    return Container(
      height: compact ? 116 : 70,
      padding: EdgeInsets.symmetric(horizontal: wide ? 24 : 12, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(
          bottom: BorderSide(color: Theme.of(context).colorScheme.outline),
        ),
      ),
      child: compact
          ? Column(
              children: [
                Row(
                  children: [
                    for (final control in controls)
                      if (control is OutlinedButton)
                        SizedBox(width: 142, height: 38, child: control)
                      else
                        SizedBox(width: 36, height: 38, child: control),
                  ],
                ),
                const SizedBox(height: 8),
                Expanded(child: searchField),
              ],
            )
          : Row(
              children: [
                Expanded(child: searchField),
                const SizedBox(width: 12),
                ...controls,
              ],
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 761;
    if (!workspace.canOpen(destinations[screen].$3)) screen = 0;
    final pages = <Widget Function()>[
      () => WebsiteDashboard(workspace, go),
      () => Clients(workspace, globalSearch: search.text),
      () => WebsitePlans(workspace, onCreate: () => go(3)),
      () => IntakeStudio(workspace),
      () => Progress(workspace),
      () => PracticeAnalysis(workspace),
      () => WebsiteSubscription(workspace),
      () => WebsiteBilling(workspace),
      () => Notifications(workspace),
      () => workspace.isOwner
          ? SettingsScreen(
              workspace,
              onTheme: widget.toggle,
              onTour: tour,
              onSignOut: widget.signOut,
            )
          : PersonalSettings(
              workspace,
              onTheme: widget.toggle,
              onTour: tour,
              onSignOut: widget.signOut,
            ),
      () => CreditsScreen(workspace, onSubscription: () => go(6)),
      () => TeamWorkspace(workspace, onCredits: () => go(10)),
      () => DietPlanEditorTab(workspace),
    ];
    final body = IndexedStack(
      index: screen,
      children: [
        for (final (index, page) in pages.indexed)
          workspace.canOpen(destinations[index].$3)
              ? page()
              : const SizedBox.shrink(),
      ],
    );
    final nativePhone =
        !kIsWeb &&
        !wide &&
        (defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.android);
    final colours = Theme.of(context).colorScheme;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarBrightness: widget.dark ? Brightness.dark : Brightness.light,
        statusBarIconBrightness: widget.dark
            ? Brightness.light
            : Brightness.dark,
        systemNavigationBarColor: colours.surface,
        systemNavigationBarIconBrightness: widget.dark
            ? Brightness.light
            : Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: !wide && !widget.dark
            ? logoBackground
            : colours.surface,
        bottomNavigationBar: nativePhone
            ? Builder(
                builder: (context) => NavigationBar(
                  key: const ValueKey('phone-navigation'),
                  height: 64,
                  backgroundColor: colours.surface,
                  surfaceTintColor: Colors.transparent,
                  selectedIndex: const [0, 1, 3, 2].contains(screen)
                      ? const [0, 1, 3, 2].indexOf(screen)
                      : 4,
                  onDestinationSelected: (index) {
                    if (index == 4) {
                      Scaffold.of(context).openDrawer();
                    } else {
                      go(const [0, 1, 3, 2][index]);
                    }
                  },
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(Icons.space_dashboard_outlined),
                      selectedIcon: Icon(Icons.space_dashboard),
                      label: 'Overview',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.people_outline),
                      selectedIcon: Icon(Icons.people),
                      label: 'Clients',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.add_circle_outline),
                      selectedIcon: Icon(Icons.add_circle),
                      label: 'Create',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.description_outlined),
                      selectedIcon: Icon(Icons.description),
                      label: 'Plans',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.menu),
                      label: 'More',
                    ),
                  ],
                ),
              )
            : null,
        drawer: wide ? null : Drawer(width: 285, child: sidebar(context, true)),
        body: SafeArea(
          bottom: !nativePhone,
          child: Row(
            children: [
              if (wide)
                SizedBox(
                  width: 210,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border(
                        right: BorderSide(
                          color: Theme.of(context).colorScheme.outline,
                        ),
                      ),
                    ),
                    child: sidebar(context, false),
                  ),
                ),
              Expanded(
                child: Column(
                  children: [
                    topbar(context, wide),
                    Expanded(
                      child: Material(color: colours.surface, child: body),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showWorkspaceTour(
  BuildContext context, {
  void Function(String)? onNavigate,
}) async {
  const steps = [
    (
      'Overview',
      'Monitor clients, plans and activity in one place.',
      'dashboard',
    ),
    (
      'Clients',
      'Open client records, questionnaire, plan history, progress and notes.',
      'clients',
    ),
    (
      'Create diet plan',
      'Complete Personal, Routine, Medical and Food habits. Save each stage, review answers and submit when the model service is connected.',
      'create',
    ),
    (
      'Diet plans',
      'Review and customise the document, save drafts, export and publish.',
      'plans',
    ),
    (
      'Track progress',
      'Record check-ins and link them to the relevant plan version.',
      'progress',
    ),
  ];
  var page = 0;
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text('${page + 1} / ${steps.length} · ${steps[page].$1}'),
        content: Text(steps[page].$2),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Skip tour'),
          ),
          if (page > 0)
            TextButton(
              onPressed: () => setState(() => page--),
              child: const Text('Back'),
            ),
          if (onNavigate != null)
            TextButton(
              onPressed: () {
                onNavigate(steps[page].$3);
                Navigator.pop(context);
              },
              child: const Text('Open screen'),
            ),
          FilledButton(
            onPressed: () {
              if (page == steps.length - 1) {
                Navigator.pop(context);
              } else {
                setState(() => page++);
              }
            },
            child: Text(page == steps.length - 1 ? 'Finish' : 'Next'),
          ),
        ],
      ),
    ),
  );
}
