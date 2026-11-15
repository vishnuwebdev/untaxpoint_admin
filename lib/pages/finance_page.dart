import 'package:flutter/material.dart';

import '../api.dart';
import '../format.dart';
import '../widgets.dart';

class FinancePage extends StatefulWidget {
  const FinancePage({super.key});

  @override
  State<FinancePage> createState() => _FinancePageState();
}

class _FinancePageState extends State<FinancePage> {
  String? _kind;
  String _q = '';
  int _page = 1;
  Key _summaryKey = UniqueKey();
  Key _listKey = UniqueKey();

  void _setList(VoidCallback f) => setState(() {
        f();
        _listKey = UniqueKey();
      });

  Future<void> _addFunds() async {
    final amount = TextEditingController();
    final note = TextEditingController();
    final form = GlobalKey<FormState>();
    final key = newIdempotencyKey(); // one key per dialog: double clicks never add twice
    final added = await showDialog<bool>(
      context: context,
      builder: (c) {
        var busy = false;
        return StatefulBuilder(builder: (c, setD) {
          return AlertDialog(
            title: const Text('Add funds to the main fund'),
            content: SizedBox(
              width: 420,
              child: Form(
                key: form,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  TextFormField(
                    controller: amount,
                    autofocus: true,
                    decoration: const InputDecoration(labelText: 'Amount (USD)', prefixText: '\$ '),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    validator: (v) {
                      final s = (v ?? '').trim();
                      if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(s) || (double.tryParse(s) ?? 0) <= 0) return 'Enter an amount like 2000 or 2000.50';
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(controller: note, decoration: const InputDecoration(labelText: 'Note (optional)'), maxLength: 500),
                  Text('Payments run in test mode until PayPal is connected, so no real money is charged.',
                      style: TextStyle(fontSize: 12, color: Theme.of(c).colorScheme.onSurfaceVariant)),
                ]),
              ),
            ),
            actions: [
              TextButton(onPressed: busy ? null : () => Navigator.pop(c, false), child: const Text('Cancel')),
              FilledButton(
                onPressed: busy
                    ? null
                    : () async {
                        if (!form.currentState!.validate()) return;
                        setD(() => busy = true);
                        try {
                          await api.postOnce('/finance/fund', {'amount': amount.text.trim(), if (note.text.trim().isNotEmpty) 'note': note.text.trim()}, key);
                          if (c.mounted) Navigator.pop(c, true);
                        } catch (e) {
                          setD(() => busy = false);
                          if (c.mounted) showError(c, e);
                        }
                      },
                child: const Text('Add funds'),
              ),
            ],
          );
        });
      },
    );
    if (added == true && mounted) {
      showOk(context, 'Funds added to the main fund');
      setState(() {
        _summaryKey = UniqueKey();
        _listKey = UniqueKey();
      });
    }
  }

  Future<void> _reconcile() async {
    try {
      final r = (await api.get('/finance/reconciliation')).map;
      if (!mounted) return;
      final issues = (r['issues'] as List).cast<Map>();
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: Row(children: [
            Icon(r['ok'] == true ? Icons.verified : Icons.warning_amber, color: r['ok'] == true ? const Color(0xFF1B873F) : Theme.of(c).colorScheme.error),
            const SizedBox(width: 8),
            Text(r['ok'] == true ? 'Books are balanced' : 'Problems found'),
          ]),
          content: SizedBox(
            width: 480,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('Every balance was recomputed from the ledger and compared with the stored balance.'),
              const SizedBox(height: 12),
              for (final a in (r['accounts'] as List).cast<Map>())
                InfoRow('${a['account']}', '${money(a['balanceCents'])} (ledger ${money(a['ledgerCents'])})'),
              InfoRow('Member wallets', money(r['memberWalletsTotalCents'])),
              InfoRow('Open event pools', money(r['openEventPoolsCents'])),
              if (issues.isNotEmpty) ...[
                const Divider(),
                for (final i in issues) Text('• ${humanize(i['type'])}: $i', style: TextStyle(color: Theme.of(c).colorScheme.error)),
              ],
            ]),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Close'))],
        ),
      );
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.fromLTRB(28, 28, 28, 40), children: [
      PageHeader(title: 'Funds & ledger', subtitle: 'Platform balances and every money movement', actions: [
        OutlinedButton.icon(onPressed: _reconcile, icon: const Icon(Icons.fact_check_outlined), label: const Text('Check books')),
        if (api.can('funds:write')) GradientButton(onPressed: _addFunds, icon: Icons.add_card_rounded, label: 'Add funds'),
      ]),
      Loader<Map<String, dynamic>>(
        key: _summaryKey,
        load: () async => (await api.get('/finance/summary')).map,
        builder: (context, s, _) => Wrap(spacing: 12, runSpacing: 12, children: [
          StatCard(label: 'Main fund (available)', value: money(s['mainCents']), icon: Icons.savings, hint: 'Can be used for new events'),
          StatCard(label: 'Reserved for events', value: money(s['reservedCents']), icon: Icons.lock_clock, color: const Color(0xFF6E4BC9)),
          StatCard(label: 'Donated fund', value: money(s['donationsCents']), icon: Icons.volunteer_activism, color: const Color(0xFFB26A00)),
          StatCard(label: 'Member wallets', value: money(s['memberWalletsCents']), icon: Icons.account_balance_wallet, color: const Color(0xFF0B6BCB)),
          StatCard(label: 'Withdrawals in progress', value: money(s['withdrawalsInProgressCents']), icon: Icons.hourglass_top),
          StatCard(label: 'Total funded', value: money(s['totalFundedCents']), icon: Icons.add_card),
          StatCard(label: 'Rewards paid', value: money(s['totalRewardsCents']), icon: Icons.emoji_events, color: const Color(0xFF1B873F)),
          StatCard(label: 'Pools returned', value: money(s['totalReleasedCents']), icon: Icons.undo),
        ]),
      ),
      const SizedBox(height: 24),
      Text('Transactions', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
      const SizedBox(height: 8),
      FilterBar(children: [
        SearchBox(hint: 'Member, event or note', onSearch: (v) => _setList(() {
              _q = v;
              _page = 1;
            })),
        FilterDropdown(label: 'Type', value: _kind, options: kindLabels, onChanged: (v) => _setList(() {
              _kind = v;
              _page = 1;
            })),
      ]),
      GlassCard(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Loader<ApiResult>(
            key: _listKey,
            load: () => api.get('/transactions', query: {'kind': _kind, 'q': _q, 'page': _page, 'pageSize': 25}),
            builder: (context, res, _) {
              final items = res.list;
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (_kind != null)
                  Padding(padding: const EdgeInsets.all(8), child: Text('Total of filtered transactions: ${money(res.meta?['sumCents'])}')),
                SimpleTable(
                  emptyMessage: 'No transactions',
                  columns: const ['When', 'Type', 'Amount', 'Status', 'Member', 'Event', 'Note'],
                  rows: [
                    for (final t in items)
                      [
                        Text(dateTime(t['createdAt'])),
                        Text(kindLabels['${t['kind']}'] ?? humanize(t['kind'])),
                        Text(money(t['amountCents']), style: const TextStyle(fontWeight: FontWeight.w600)),
                        StatusChip('${t['status']}'),
                        Text('${t['userName'] ?? '—'}'),
                        SizedBox(width: 180, child: Text('${t['eventTitle'] ?? '—'}', overflow: TextOverflow.ellipsis)),
                        SizedBox(width: 260, child: Text('${t['description'] ?? ''}', overflow: TextOverflow.ellipsis)),
                      ],
                  ],
                ),
                Pager(page: _page, totalPages: res.totalPages, total: res.total, onPage: (p) => _setList(() => _page = p)),
              ]);
            },
          ),
        ),
      ),
    ]);
  }
}
