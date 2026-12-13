import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../format.dart';
import '../widgets.dart';

/// Settings shown in the form, in order. Cents settings are edited in dollars, 'min' settings (stored in seconds) in minutes.
const _fields = [
  ('default_radius_meters', 'Default entry radius for new events', 'm', false),
  ('default_stay_seconds', 'Default stay time to validate an entry (0 = instant)', 'min', false),
  ('default_return_seconds', 'Default time to come back after leaving', 'min', false),
  ('max_location_accuracy_meters', 'Reject entries when GPS accuracy is worse than', 'm', false),
  ('nearby_notification_radius_meters', 'Nearby-event notification radius', 'm', false),
  ('min_withdrawal_cents', 'Minimum withdrawal', '\$', true),
  ('max_withdrawal_cents', 'Maximum withdrawal', '\$', true),
  ('withdrawal_hold_threshold_cents', 'Hold withdrawals for review at or above', '\$', true),
  ('min_donation_cents', 'Minimum donation', '\$', true),
];

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final Map<String, TextEditingController> _ctrls = {for (final f in _fields) f.$1: TextEditingController()};
  final _form = GlobalKey<FormState>();
  bool _busy = false;
  Key _key = UniqueKey();

  void _fill(Map values) {
    for (final f in _fields) {
      final v = values[f.$1];
      _ctrls[f.$1]!.text = v == null ? '' : (f.$4 ? centsToInput(v) : f.$3 == 'min' ? secondsToMinutes(v) : '$v');
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final body = <String, dynamic>{};
    for (final f in _fields) {
      final t = _ctrls[f.$1]!.text.trim();
      body[f.$1] = f.$4 ? (double.parse(t) * 100).round() : f.$3 == 'min' ? minutesToSeconds(t)! : int.parse(t);
    }
    setState(() => _busy = true);
    try {
      final res = (await api.put('/settings', body)).map;
      _fill(res['values'] as Map);
      if (mounted) showOk(context, 'Settings saved');
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canWrite = api.can('settings:write');
    return ListView(padding: const EdgeInsets.fromLTRB(28, 28, 28, 40), children: [
      const PageHeader(title: 'Settings', subtitle: 'Platform-wide rules for events, withdrawals and donations'),
      Loader<Map<String, dynamic>>(
        key: _key,
        load: () async {
          final r = (await api.get('/settings')).map;
          _fill(r['values'] as Map);
          return r;
        },
        builder: (context, _, __) => SectionCard(
          title: 'Platform rules',
          child: Form(
            key: _form,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 16, runSpacing: 16, children: [
                for (final f in _fields)
                  SizedBox(
                    width: 340,
                    child: TextFormField(
                      controller: _ctrls[f.$1],
                      enabled: canWrite,
                      decoration: InputDecoration(
                        labelText: f.$2,
                        prefixText: f.$3 == '\$' ? '\$ ' : null,
                        suffixText: f.$3 == 'm' ? 'meters' : f.$3 == 'min' ? 'minutes' : null,
                      ),
                      keyboardType: TextInputType.numberWithOptions(decimal: f.$4 || f.$3 == 'min'),
                      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(f.$4 || f.$3 == 'min' ? r'[0-9.]' : r'[0-9]'))],
                      validator: (v) {
                        final n = double.tryParse((v ?? '').trim());
                        if (f.$1 == 'default_stay_seconds') return n == null || n < 0 || n > 1440 ? 'Between 0 and 1440 minutes' : null;
                        if (f.$1 == 'default_return_seconds') return n == null || n * 60 < 10 || n > 120 ? 'Between 0.2 and 120 minutes' : null;
                        if (n == null || n <= 0) return 'Enter a positive number';
                        return null;
                      },
                    ),
                  ),
              ]),
              const SizedBox(height: 8),
              Text('The default radius, stay time and return time only pre-fill new events; each event keeps its own values.',
                  style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
              if (canWrite) ...[
                const SizedBox(height: 16),
                GradientButton(onPressed: _save, busy: _busy, icon: Icons.save_rounded, label: 'Save settings'),
              ],
            ]),
          ),
        ),
      ),
      if (api.can('admins:manage')) const _AdminsSection(),
    ]);
  }
}

const _roles = {
  'super_admin': 'Super admin (everything)',
  'finance_admin': 'Finance (funds, withdrawals, donations)',
  'event_admin': 'Events (create and manage events)',
  'support': 'Support (members, read-only finance)',
};

class _AdminsSection extends StatefulWidget {
  const _AdminsSection();

  @override
  State<_AdminsSection> createState() => _AdminsSectionState();
}

class _AdminsSectionState extends State<_AdminsSection> {
  Key _key = UniqueKey();

  Future<void> _addAdmin() async {
    final name = TextEditingController();
    final email = TextEditingController();
    final password = TextEditingController();
    var role = 'event_admin';
    final form = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setD) => AlertDialog(
          title: const Text('Add administrator'),
          content: SizedBox(
            width: 420,
            child: Form(
              key: form,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextFormField(controller: name, decoration: const InputDecoration(labelText: 'Name'), validator: (v) => (v ?? '').trim().isEmpty ? 'Required' : null),
                const SizedBox(height: 12),
                TextFormField(controller: email, decoration: const InputDecoration(labelText: 'Email'), validator: (v) => (v ?? '').contains('@') ? null : 'Enter an email'),
                const SizedBox(height: 12),
                TextFormField(controller: password, obscureText: true, decoration: const InputDecoration(labelText: 'Temporary password (min 10)'),
                    validator: (v) => (v ?? '').length < 10 ? 'At least 10 characters' : null),
                const SizedBox(height: 12),
                InputDecorator(
                  decoration: const InputDecoration(labelText: 'Role', isDense: true),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      isExpanded: true,
                      isDense: true,
                      value: role,
                      items: _roles.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
                      onChanged: (v) => setD(() => role = v ?? role),
                    ),
                  ),
                ),
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
            FilledButton(
              onPressed: () async {
                if (!form.currentState!.validate()) return;
                try {
                  await api.post('/admins', {'name': name.text.trim(), 'email': email.text.trim(), 'password': password.text, 'role': role});
                  if (c.mounted) Navigator.pop(c, true);
                } catch (e) {
                  if (c.mounted) showError(c, e);
                }
              },
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) setState(() => _key = UniqueKey());
  }

  Future<void> _update(Map a, Map<String, dynamic> body) async {
    try {
      await api.patch('/admins/${a['id']}', body);
      setState(() => _key = UniqueKey());
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = api.admin.value?['id'];
    return SectionCard(
      title: 'Administrators',
      trailing: GradientButton(dense: true, onPressed: _addAdmin, icon: Icons.person_add_alt_rounded, label: 'Add admin'),
      child: Loader<ApiResult>(
        key: _key,
        load: () => api.get('/admins'),
        builder: (context, res, _) {
          final items = res.list;
          return SimpleTable(
            columns: const ['Name', 'Email', 'Role', 'Status', 'Last login', ''],
            rows: [
              for (final a in items)
                [
                  Text('${a['name']}${a['id'] == me ? ' (you)' : ''}'),
                  Text('${a['email']}'),
                  a['id'] == me
                      ? Text(humanize(a['role']))
                      : DropdownButton<String>(
                          value: '${a['role']}',
                          underline: const SizedBox.shrink(),
                          items: _roles.keys.map((r) => DropdownMenuItem(value: r, child: Text(humanize(r)))).toList(),
                          onChanged: (v) => v == null ? null : _update(a, {'role': v}),
                        ),
                  StatusChip(a['status'] == 'active' ? 'active' : 'suspended', label: humanize(a['status'])),
                  Text(dateTime(a['lastLoginAt'])),
                  a['id'] == me
                      ? const SizedBox.shrink()
                      : TextButton(
                          onPressed: () => _update(a, {'status': a['status'] == 'active' ? 'disabled' : 'active'}),
                          child: Text(a['status'] == 'active' ? 'Disable' : 'Enable'),
                        ),
                ],
            ],
          );
        },
      ),
    );
  }
}
