import 'package:flutter/material.dart';

import '../api.dart';
import '../download_js.dart';
import '../format.dart';
import '../widgets.dart';
import 'user_detail_page.dart';

class UsersPage extends StatefulWidget {
  const UsersPage({super.key});

  @override
  State<UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends State<UsersPage> {
  String _q = '';
  String? _status;
  String? _sort;
  int _page = 1;
  Key _key = UniqueKey();
  bool _exporting = false;

  /// Downloads a PDF of every member matching the current search and status filter.
  Future<void> _exportPdf() async {
    setState(() => _exporting = true);
    try {
      final bytes = await api.getBytes('/users/export.pdf', query: {'q': _q, 'status': _status, 'sort': _sort});
      final d = DateTime.now();
      downloadFile(bytes, 'untaxpoint-members-${d.year}-${two(d.month)}-${two(d.day)}.pdf', 'application/pdf');
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  void _set(VoidCallback f) => setState(() {
        f();
        _key = UniqueKey();
      });

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.fromLTRB(28, 28, 28, 40), children: [
      PageHeader(title: 'Members', subtitle: 'Wallets, event history, withdrawals and donations of every member', actions: [
        OutlinedButton.icon(
          onPressed: _exporting ? null : _exportPdf,
          icon: _exporting
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.picture_as_pdf_outlined, size: 18),
          label: const Text('Download PDF'),
        ),
      ]),
      FilterBar(children: [
        SearchBox(hint: 'Name, email or phone', onSearch: (v) => _set(() {
              _q = v;
              _page = 1;
            })),
        FilterDropdown(
            label: 'Status',
            value: _status,
            options: const {'active': 'Active', 'suspended': 'Deactivated'},
            onChanged: (v) => _set(() {
                  _status = v;
                  _page = 1;
                })),
        FilterDropdown(
            label: 'Sort by',
            value: _sort,
            options: const {'wallet': 'Wallet balance', 'name': 'Name'},
            onChanged: (v) => _set(() => _sort = v)),
      ]),
      GlassCard(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Loader<ApiResult>(
            key: _key,
            load: () => api.get('/users', query: {'q': _q, 'status': _status, 'sort': _sort, 'page': _page, 'pageSize': 25}),
            builder: (context, res, reload) {
              final items = res.list;
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                SimpleTable(
                  emptyMessage: 'No members found',
                  columns: const ['Member', 'Status', 'Wallet', 'Events entered', 'Won', 'Total earned', 'Withdrawn', 'Donated', 'Joined'],
                  rows: [
                    for (final u in items)
                      [
                        Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                          Text('${u['fullName']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                          Text('${u['email']}', style: Theme.of(context).textTheme.bodySmall),
                        ]),
                        Row(mainAxisSize: MainAxisSize.min, children: [
                          StatusChip('${u['status']}', label: userStatusLabels['${u['status']}']),
                          if (u['isFlagged'] == true) const Padding(padding: EdgeInsets.only(left: 4), child: StatusChip('flagged')),
                        ]),
                        Text(money(u['walletCents']), style: const TextStyle(fontWeight: FontWeight.w600)),
                        Text('${(u['stats'] as Map)['eventsEntered']}'),
                        Text('${(u['stats'] as Map)['eventsWon']}'),
                        Text(money((u['stats'] as Map)['totalEarnedCents'])),
                        Text(money((u['stats'] as Map)['totalWithdrawnCents'])),
                        Text(money((u['stats'] as Map)['totalDonatedCents'])),
                        Text(dateOnly(u['createdAt'])),
                      ],
                  ],
                  onTap: (i) async {
                    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => UserDetailPage(userId: '${items[i]['id']}')));
                    reload();
                  },
                ),
                Pager(page: _page, totalPages: res.totalPages, total: res.total, onPage: (p) => _set(() => _page = p)),
              ]);
            },
          ),
        ),
      ),
    ]);
  }
}
