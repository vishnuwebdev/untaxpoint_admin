import 'package:flutter/material.dart';

import 'api.dart';
import 'pages/audit_page.dart';
import 'pages/dashboard_page.dart';
import 'pages/donations_page.dart';
import 'pages/events_page.dart';
import 'pages/finance_page.dart';
import 'pages/login_page.dart';
import 'pages/settings_page.dart';
import 'pages/users_page.dart';
import 'pages/withdrawals_page.dart';

void main() => runApp(const AdminApp());

class AdminApp extends StatelessWidget {
  const AdminApp({super.key});

  ThemeData _theme(Brightness b) {
    final base = ThemeData(useMaterial3: true, colorSchemeSeed: const Color(0xFF0F766E), brightness: b);
    return base.copyWith(
      cardTheme: base.cardTheme.copyWith(
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: base.colorScheme.outlineVariant)),
      ),
      inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'UNTAXPOINT Admin',
      debugShowCheckedModeBanner: false,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      home: const AuthGate(),
    );
  }
}

/// Shows the login page or the dashboard depending on the session.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool _restoring = true;

  @override
  void initState() {
    super.initState();
    api.restoreSession().whenComplete(() {
      if (mounted) setState(() => _restoring = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_restoring) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    return ValueListenableBuilder<Map<String, dynamic>?>(
      valueListenable: api.admin,
      builder: (context, admin, _) => admin == null ? const LoginPage() : const Shell(),
    );
  }
}

class _Section {
  const _Section(this.label, this.icon, this.selectedIcon, this.permission, this.builder);
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final String permission;
  final Widget Function() builder;
}

final _sections = <_Section>[
  _Section('Dashboard', Icons.space_dashboard_outlined, Icons.space_dashboard, 'dashboard:read', () => const DashboardPage()),
  _Section('Events', Icons.event_outlined, Icons.event, 'events:read', () => const EventsPage()),
  _Section('Members', Icons.people_outline, Icons.people, 'users:read', () => const UsersPage()),
  _Section('Withdrawals', Icons.account_balance_outlined, Icons.account_balance, 'withdrawals:read', () => const WithdrawalsPage()),
  _Section('Donations', Icons.volunteer_activism_outlined, Icons.volunteer_activism, 'donations:read', () => const DonationsPage()),
  _Section('Funds & ledger', Icons.savings_outlined, Icons.savings, 'finance:read', () => const FinancePage()),
  _Section('Settings', Icons.settings_outlined, Icons.settings, 'settings:read', () => const SettingsPage()),
  _Section('Audit log', Icons.history_outlined, Icons.history, 'audit:read', () => const AuditPage()),
];

/// Lets any page switch the main section (e.g. dashboard card -> Withdrawals).
final ValueNotifier<String> currentSection = ValueNotifier('Dashboard');

class Shell extends StatelessWidget {
  const Shell({super.key});

  @override
  Widget build(BuildContext context) {
    final visible = _sections.where((s) => api.can(s.permission)).toList();
    return ValueListenableBuilder<String>(
      valueListenable: currentSection,
      builder: (context, current, _) {
        var index = visible.indexWhere((s) => s.label == current);
        if (index < 0) index = 0;
        final wide = MediaQuery.of(context).size.width >= 1100;
        final cs = Theme.of(context).colorScheme;
        final admin = api.admin.value ?? const {};
        return Scaffold(
          body: Row(children: [
            NavigationRail(
              extended: wide,
              minExtendedWidth: 220,
              selectedIndex: index,
              onDestinationSelected: (i) => currentSection.value = visible[i].label,
              labelType: wide ? NavigationRailLabelType.none : NavigationRailLabelType.all,
              leading: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: wide
                    ? Row(children: [
                        Icon(Icons.location_on, color: cs.primary),
                        const SizedBox(width: 8),
                        Text('UNTAXPOINT', style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1, color: cs.primary)),
                      ])
                    : Icon(Icons.location_on, color: cs.primary),
              ),
              trailing: Expanded(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: _AccountMenu(name: '${admin['name'] ?? ''}', role: '${admin['role'] ?? ''}', wide: wide),
                  ),
                ),
              ),
              destinations: [
                for (final s in visible)
                  NavigationRailDestination(icon: Icon(s.icon), selectedIcon: Icon(s.selectedIcon), label: Text(s.label)),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(
              child: KeyedSubtree(key: ValueKey(visible[index].label), child: visible[index].builder()),
            ),
          ]),
        );
      },
    );
  }
}

class _AccountMenu extends StatelessWidget {
  const _AccountMenu({required this.name, required this.role, required this.wide});
  final String name;
  final String role;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'Account',
      onSelected: (v) async {
        if (v == 'logout') await api.logout();
        if (v == 'password' && context.mounted) await showChangePasswordDialog(context);
      },
      itemBuilder: (c) => [
        PopupMenuItem(enabled: false, child: Text('$name\n${role.replaceAll('_', ' ')}')),
        const PopupMenuDivider(),
        const PopupMenuItem(value: 'password', child: Text('Change password')),
        const PopupMenuItem(value: 'logout', child: Text('Log out')),
      ],
      child: wide
          ? Row(mainAxisSize: MainAxisSize.min, children: [
              CircleAvatar(radius: 16, child: Text(name.isEmpty ? '?' : name[0].toUpperCase())),
              const SizedBox(width: 8),
              SizedBox(width: 130, child: Text(name, overflow: TextOverflow.ellipsis)),
            ])
          : CircleAvatar(radius: 16, child: Text(name.isEmpty ? '?' : name[0].toUpperCase())),
    );
  }
}
