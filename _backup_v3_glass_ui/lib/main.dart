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
import 'widgets.dart';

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
      // The animated mesh sits behind every screen and dialog.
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
      return const Scaffold(body: Center(child: GradientIcon(Icons.location_on_rounded, size: 64)));
    }
    return ValueListenableBuilder<Map<String, dynamic>?>(
      valueListenable: api.admin,
      builder: (context, admin, _) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 500),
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
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 0, 16),
              child: _Sidebar(
                sections: visible,
                selected: index,
                collapsed: collapsed,
                onSelect: (i) => currentSection.value = visible[i].label,
                onToggle: () => setState(() => _collapsed = !collapsed),
              ),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 420),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: SlideTransition(
                    position: Tween(begin: const Offset(0.015, 0.01), end: Offset.zero).animate(anim),
                    child: child,
                  ),
                ),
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
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      width: collapsed ? 84 : 260,
      child: GlassCard(
        radius: 28,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // Brand
          Row(children: [
            const GradientIcon(Icons.location_on_rounded, size: 44, colors: AppGradients.hero),
            if (!collapsed) ...[
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('UNTAXPOINT', style: displayStyle(16, weight: FontWeight.w900).copyWith(letterSpacing: 1.2), overflow: TextOverflow.clip, maxLines: 1),
                  const Text('Admin console', style: TextStyle(color: AppColors.muted, fontSize: 12)),
                ]),
              ),
            ],
          ]),
          const SizedBox(height: 28),
          if (!collapsed)
            const Padding(
              padding: EdgeInsets.only(left: 12, bottom: 8),
              child: Text('MENU', style: TextStyle(color: AppColors.faint, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.4)),
            ),
          Expanded(
            child: ListView(padding: EdgeInsets.zero, children: [
              for (var i = 0; i < sections.length; i++)
                _NavItem(section: sections[i], selected: i == selected, collapsed: collapsed, onTap: () => onSelect(i)),
            ]),
          ),
          _NavToggle(collapsed: collapsed, onTap: onToggle),
          const SizedBox(height: 10),
          _AccountCard(name: '${admin['name'] ?? ''}', role: '${admin['role'] ?? ''}', collapsed: collapsed),
        ]),
      ),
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
    final item = MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          margin: const EdgeInsets.only(bottom: 6),
          padding: EdgeInsets.symmetric(horizontal: widget.collapsed ? 0 : 14, vertical: 12),
          transform: Matrix4.translationValues(_hover && !sel && !widget.collapsed ? 4 : 0, 0, 0),
          decoration: BoxDecoration(
            gradient: sel ? AppGradients.linear(AppGradients.primary) : null,
            color: sel ? null : (_hover ? Colors.white.withValues(alpha: 0.75) : Colors.transparent),
            borderRadius: BorderRadius.circular(16),
            boxShadow: sel ? [BoxShadow(color: AppColors.pink.withValues(alpha: 0.35), blurRadius: 18, offset: const Offset(0, 8))] : null,
          ),
          child: Row(
            mainAxisAlignment: widget.collapsed ? MainAxisAlignment.center : MainAxisAlignment.start,
            children: [
              Icon(sel ? widget.section.selectedIcon : widget.section.icon, size: 21, color: sel ? Colors.white : (_hover ? AppColors.violet : AppColors.muted)),
              if (!widget.collapsed) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: Text(widget.section.label,
                      style: TextStyle(
                        color: sel ? Colors.white : AppColors.ink,
                        fontWeight: sel ? FontWeight.w700 : FontWeight.w600,
                        fontSize: 14,
                      ),
                      overflow: TextOverflow.ellipsis),
                ),
                if (sel) const Icon(Icons.chevron_right_rounded, color: Colors.white, size: 18),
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
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(shape: BoxShape.circle, gradient: AppGradients.linear(AppGradients.ocean)),
      child: Text(name.isEmpty ? '?' : name[0].toUpperCase(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
    );
    return PopupMenuButton<String>(
      tooltip: 'Account',
      offset: const Offset(0, -120),
      onSelected: (v) async {
        if (v == 'logout') await api.logout();
        if (v == 'password' && context.mounted) await showChangePasswordDialog(context);
      },
      itemBuilder: (c) => const [
        PopupMenuItem(value: 'password', child: ListTile(dense: true, leading: Icon(Icons.key_rounded), title: Text('Change password'))),
        PopupMenuItem(value: 'logout', child: ListTile(dense: true, leading: Icon(Icons.logout_rounded), title: Text('Log out'))),
      ],
      child: Container(
        padding: EdgeInsets.all(collapsed ? 4 : 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: collapsed ? 0 : 0.7),
          borderRadius: BorderRadius.circular(18),
        ),
        child: collapsed
            ? Center(child: avatar)
            : Row(children: [
                avatar,
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(name, style: const TextStyle(fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis),
                    Text(role.replaceAll('_', ' '), style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                  ]),
                ),
                const Icon(Icons.more_vert_rounded, color: AppColors.muted, size: 18),
              ]),
      ),
    );
  }
}
