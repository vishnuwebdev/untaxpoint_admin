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
import 'theme.dart';

void main() => runApp(const AdminApp());

class AdminApp extends StatelessWidget {
  const AdminApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'UNTAXPOINT Admin',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      themeMode: ThemeMode.light,
      // Plain neutral background behind every screen.
      builder: (context, child) => MeshBackground(child: child ?? const SizedBox.shrink()),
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
    if (_restoring) {
      return const Scaffold(body: Center(child: SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2.5))));
    }
    return ValueListenableBuilder<Map<String, dynamic>?>(
      valueListenable: api.admin,
      builder: (context, admin, _) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        child: admin == null ? const LoginPage(key: ValueKey('login')) : const Shell(key: ValueKey('shell')),
      ),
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
  _Section('Dashboard', Icons.grid_view_outlined, Icons.grid_view_rounded, 'dashboard:read', () => const DashboardPage()),
  _Section('Events', Icons.place_outlined, Icons.place_rounded, 'events:read', () => const EventsPage()),
  _Section('Members', Icons.people_outline_rounded, Icons.people_rounded, 'users:read', () => const UsersPage()),
  _Section('Withdrawals', Icons.north_east_rounded, Icons.north_east_rounded, 'withdrawals:read', () => const WithdrawalsPage()),
  _Section('Donations', Icons.volunteer_activism_outlined, Icons.volunteer_activism_rounded, 'donations:read', () => const DonationsPage()),
  _Section('Funds & ledger', Icons.account_balance_wallet_outlined, Icons.account_balance_wallet_rounded, 'finance:read', () => const FinancePage()),
  _Section('Settings', Icons.tune_outlined, Icons.tune_rounded, 'settings:read', () => const SettingsPage()),
  _Section('Audit log', Icons.history_rounded, Icons.history_rounded, 'audit:read', () => const AuditPage()),
];

/// Lets any page switch the main section (e.g. dashboard card -> Withdrawals).
final ValueNotifier<String> currentSection = ValueNotifier('Dashboard');

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  bool? _collapsed; // null = automatic by width

  @override
  Widget build(BuildContext context) {
    final visible = _sections.where((s) => api.can(s.permission)).toList();
    final width = MediaQuery.of(context).size.width;
    final collapsed = _collapsed ?? width < 1150;
    return ValueListenableBuilder<String>(
      valueListenable: currentSection,
      builder: (context, current, _) {
        var index = visible.indexWhere((s) => s.label == current);
        if (index < 0) index = 0;
        return Scaffold(
          body: Row(children: [
            _Sidebar(
              sections: visible,
              selected: index,
              collapsed: collapsed,
              onSelect: (i) => currentSection.value = visible[i].label,
              onToggle: () => setState(() => _collapsed = !collapsed),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 150),
                transitionBuilder: (child, anim) => FadeTransition(opacity: anim, child: child),
                child: KeyedSubtree(key: ValueKey(visible[index].label), child: visible[index].builder()),
              ),
            ),
          ]),
        );
      },
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.sections, required this.selected, required this.collapsed, required this.onSelect, required this.onToggle});
  final List<_Section> sections;
  final int selected;
  final bool collapsed;
  final ValueChanged<int> onSelect;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final admin = api.admin.value ?? const {};
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      width: collapsed ? 72 : 248,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(right: BorderSide(color: AppColors.line)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // Brand
        SizedBox(
          height: 40,
          child: Row(mainAxisAlignment: collapsed ? MainAxisAlignment.center : MainAxisAlignment.start, children: [
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: AppColors.violet, borderRadius: BorderRadius.circular(8)),
              child: const Text('U', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
            ),
            if (!collapsed) ...[
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text('UNTAXPOINT', style: displayStyle(14).copyWith(letterSpacing: 0.6), overflow: TextOverflow.clip, maxLines: 1),
                  const Text('Admin console', style: TextStyle(color: AppColors.muted, fontSize: 11.5)),
                ]),
              ),
            ],
          ]),
        ),
        const SizedBox(height: 20),
        const Divider(height: 1),
        const SizedBox(height: 12),
        Expanded(
          child: ListView(padding: EdgeInsets.zero, children: [
            for (var i = 0; i < sections.length; i++)
              _NavItem(section: sections[i], selected: i == selected, collapsed: collapsed, onTap: () => onSelect(i)),
          ]),
        ),
        _NavToggle(collapsed: collapsed, onTap: onToggle),
        const SizedBox(height: 8),
        const Divider(height: 1),
        const SizedBox(height: 8),
        _AccountCard(name: '${admin['name'] ?? ''}', role: '${admin['role'] ?? ''}', collapsed: collapsed),
      ]),
    );
  }
}

class _NavItem extends StatefulWidget {
  const _NavItem({required this.section, required this.selected, required this.collapsed, required this.onTap});
  final _Section section;
  final bool selected;
  final bool collapsed;
  final VoidCallback onTap;

  @override
  State<_NavItem> createState() => _NavItemState();
}

class _NavItemState extends State<_NavItem> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final sel = widget.selected;
    final fg = sel ? AppColors.violet : (_hover ? AppColors.ink : const Color(0xFF4B5563));
    final item = MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          margin: const EdgeInsets.only(bottom: 2),
          padding: EdgeInsets.symmetric(horizontal: widget.collapsed ? 0 : 12, vertical: 9),
          decoration: BoxDecoration(
            color: sel ? AppColors.violet.withValues(alpha: 0.08) : (_hover ? AppColors.subtle : Colors.transparent),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            mainAxisAlignment: widget.collapsed ? MainAxisAlignment.center : MainAxisAlignment.start,
            children: [
              Icon(sel ? widget.section.selectedIcon : widget.section.icon, size: 19, color: fg),
              if (!widget.collapsed) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: Text(widget.section.label,
                      style: TextStyle(color: fg, fontWeight: sel ? FontWeight.w600 : FontWeight.w500, fontSize: 13.5),
                      overflow: TextOverflow.ellipsis),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    return widget.collapsed ? Tooltip(message: widget.section.label, waitDuration: const Duration(milliseconds: 300), child: item) : item;
  }
}

class _NavToggle extends StatelessWidget {
  const _NavToggle({required this.collapsed, required this.onTap});
  final bool collapsed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: collapsed ? Alignment.center : Alignment.centerRight,
      child: IconButton(
        tooltip: collapsed ? 'Expand menu' : 'Collapse menu',
        onPressed: onTap,
        iconSize: 18,
        icon: Icon(collapsed ? Icons.keyboard_double_arrow_right_rounded : Icons.keyboard_double_arrow_left_rounded),
      ),
    );
  }
}

class _AccountCard extends StatelessWidget {
  const _AccountCard({required this.name, required this.role, required this.collapsed});
  final String name;
  final String role;
  final bool collapsed;

  @override
  Widget build(BuildContext context) {
    final avatar = Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.violet.withValues(alpha: 0.10)),
      child: Text(name.isEmpty ? '?' : name[0].toUpperCase(),
          style: const TextStyle(color: AppColors.violet, fontWeight: FontWeight.w600, fontSize: 14)),
    );
    return PopupMenuButton<String>(
      tooltip: 'Account',
      offset: const Offset(0, -110),
      onSelected: (v) async {
        if (v == 'logout') await api.logout();
        if (v == 'password' && context.mounted) await showChangePasswordDialog(context);
      },
      itemBuilder: (c) => const [
        PopupMenuItem(value: 'password', child: ListTile(dense: true, leading: Icon(Icons.key_rounded, size: 18), title: Text('Change password'))),
        PopupMenuItem(value: 'logout', child: ListTile(dense: true, leading: Icon(Icons.logout_rounded, size: 18), title: Text('Log out'))),
      ],
      child: Padding(
        padding: EdgeInsets.all(collapsed ? 2 : 6),
        child: collapsed
            ? Center(child: avatar)
            : Row(children: [
                avatar,
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5), overflow: TextOverflow.ellipsis),
                    Text(humanRole(role), style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                  ]),
                ),
                const Icon(Icons.unfold_more_rounded, color: AppColors.faint, size: 18),
              ]),
      ),
    );
  }
}

/// "super_admin" -> "Super admin"
String humanRole(String role) {
  final r = role.replaceAll('_', ' ').trim();
  return r.isEmpty ? '' : '${r[0].toUpperCase()}${r.substring(1)}';
}
