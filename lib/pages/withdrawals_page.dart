import 'package:flutter/material.dart';

import '../api.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets.dart';
import 'user_detail_page.dart';

const withdrawalStatuses = {
  'on_hold': 'On hold (needs review)',
  'requested': 'Requested',
  'processing': 'Processing',
  'pending': 'Pending at provider',
  'completed': 'Completed',
  'failed': 'Failed',
  'rejected': 'Rejected',
};

class WithdrawalsPage extends StatefulWidget {
  const WithdrawalsPage({super.key});

  @override
  State<WithdrawalsPage> createState() => _WithdrawalsPageState();
}

class _WithdrawalsPageState extends State<WithdrawalsPage> {
  String? _status;
  String _q = '';
  int _page = 1;
  Key _key = UniqueKey();

  void _set(VoidCallback f) => setState(() {
        f();
        _key = UniqueKey();
      });

  Future<void> _review(Map w, bool approve) async {
    try {
      if (approve) {
        final ok = await confirmDialog(context,
            title: 'Approve withdrawal',
            message: 'Send ${money(w['amountCents'])} to ${w['destination']} for ${w['userName']}?',
            confirmLabel: 'Approve and send');
        if (!ok) return;
        final r = (await api.post('/withdrawals/${w['id']}/approve', {})).map;
        if (mounted) showOk(context, 'Withdrawal ${humanize(r['status']).toLowerCase()}');
      } else {
        final note = await textDialog(context,
            title: 'Reject withdrawal',
            label: 'Reason (shown to the member)',
            message: '${money(w['amountCents'])} goes back to ${w['userName']}\'s wallet.',
            confirmLabel: 'Reject');
        if (note == null) return;
        await api.post('/withdrawals/${w['id']}/reject', {'note': note});
        if (mounted) showOk(context, 'Withdrawal rejected; money returned to the wallet');
      }
      _set(() {});
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.fromLTRB(28, 28, 28, 40), children: [
      const PageHeader(
        title: 'Withdrawals',
        subtitle: 'Normal withdrawals are sent automatically. Large ones and flagged members are held here for review.',
      ),
      FilterBar(children: [
        SearchBox(hint: 'Member name or email', onSearch: (v) => _set(() {
              _q = v;
              _page = 1;
            })),
        FilterDropdown(label: 'Status', value: _status, options: withdrawalStatuses, onChanged: (v) => _set(() {
              _status = v;
              _page = 1;
            })),
      ]),
      Loader<ApiResult>(
        key: _key,
        load: () => api.get('/withdrawals', query: {'status': _status, 'q': _q, 'page': _page, 'pageSize': 25}),
        builder: (context, res, reload) {
          final items = res.list;
          final summary = Map<String, dynamic>.from((res.meta?['summary'] as Map?) ?? const {});
          Map s(String k) => (summary[k] as Map?) ?? const {'count': 0, 'amountCents': 0};
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Wrap(spacing: 12, runSpacing: 12, children: [
              StatCard(label: 'On hold', value: '${s('on_hold')['count']}', hint: money(s('on_hold')['amountCents']), icon: Icons.pending_actions,
                  color: const Color(0xFFB26A00), onTap: () => _set(() => _status = 'on_hold')),
              StatCard(label: 'Completed', value: '${s('completed')['count']}', hint: money(s('completed')['amountCents']), icon: Icons.task_alt,
                  color: const Color(0xFF1B873F)),
              StatCard(label: 'Failed', value: '${s('failed')['count']}', hint: money(s('failed')['amountCents']), icon: Icons.error_outline,
                  color: const Color(0xFFC62828)),
              StatCard(label: 'Rejected', value: '${s('rejected')['count']}', hint: money(s('rejected')['amountCents']), icon: Icons.block),
            ]),
            const SizedBox(height: 16),
            GlassCard(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  SimpleTable(
                    emptyMessage: 'No withdrawals',
                    columns: const ['Requested', 'Member', 'Amount', 'To', 'Status', 'Note', ''],
                    rows: [
                      for (final w in items)
                        [
                          Text(dateTime(w['createdAt'])),
                          InkWell(
                            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => UserDetailPage(userId: '${w['userId']}'))),
                            child: Text('${w['userName']}\n${w['userEmail']}', style: const TextStyle(fontSize: 13)),
                          ),
                          Text(money(w['amountCents']), style: const TextStyle(fontWeight: FontWeight.w600)),
                          Text('${humanize(w['method'])} · ${w['destination']}'),
                          StatusChip('${w['status']}'),
                          SizedBox(width: 240, child: Text('${w['holdReason'] ?? w['failureReason'] ?? w['reviewNote'] ?? ''}', overflow: TextOverflow.ellipsis, maxLines: 2)),
                          w['status'] == 'on_hold' && api.can('withdrawals:review')
                              ? Row(mainAxisSize: MainAxisSize.min, children: [
                                  GradientButton(dense: true, colors: AppGradients.forest, onPressed: () => _review(w, true), label: 'Approve'),
                                  const SizedBox(width: 6),
                                  OutlinedButton(onPressed: () => _review(w, false), child: const Text('Reject')),
                                ])
                              : const SizedBox.shrink(),
                        ],
                    ],
                  ),
                  Pager(page: _page, totalPages: res.totalPages, total: res.total, onPage: (p) => _set(() => _page = p)),
                ]),
              ),
            ),
          ]);
        },
      ),
    ]);
  }
}
