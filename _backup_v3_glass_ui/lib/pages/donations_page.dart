import 'package:flutter/material.dart';

import '../api.dart';
import '../format.dart';
import '../widgets.dart';
import 'user_detail_page.dart';

class DonationsPage extends StatefulWidget {
  const DonationsPage({super.key});

  @override
  State<DonationsPage> createState() => _DonationsPageState();
}

class _DonationsPageState extends State<DonationsPage> {
  String _q = '';
  int _page = 1;
  Key _key = UniqueKey();

  void _set(VoidCallback f) => setState(() {
        f();
        _key = UniqueKey();
      });

  void _openUser(String id) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => UserDetailPage(userId: id)));

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.fromLTRB(28, 28, 28, 40), children: [
      const PageHeader(
        title: 'Donations',
        subtitle: 'Money members donated from their wallets. It is kept in a separate donated fund and is not used for events automatically.',
      ),
      FilterBar(children: [
        SearchBox(hint: 'Member name or email', onSearch: (v) => _set(() {
              _q = v;
              _page = 1;
            })),
      ]),
      Loader<ApiResult>(
        key: _key,
        load: () => api.get('/donations', query: {'q': _q, 'page': _page, 'pageSize': 25}),
        builder: (context, res, reload) {
          final d = res.map;
          final summary = Map<String, dynamic>.from(d['summary'] as Map);
          final top = (d['topDonors'] as List).cast<Map>();
          final items = (d['donations'] as List).cast<Map>();
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Wrap(spacing: 12, runSpacing: 12, children: [
              StatCard(label: 'Donated fund balance', value: money(summary['donatedFundCents']), icon: Icons.volunteer_activism, color: const Color(0xFFB26A00)),
              StatCard(label: 'Total donated', value: money(summary['totalDonatedCents']), icon: Icons.summarize),
              StatCard(label: 'Donations', value: '${summary['donationCount']}', icon: Icons.receipt_long),
              StatCard(label: 'Donors', value: '${summary['donorCount']}', icon: Icons.people),
            ]),
            const SizedBox(height: 16),
            LayoutBuilder(builder: (context, c) {
              final donors = SectionCard(
                title: 'Donors',
                child: SimpleTable(
                  emptyMessage: 'No donors yet',
                  columns: const ['Member', 'Donations', 'Total', 'Last donation'],
                  rows: [
                    for (final t in top)
                      [
                        Text('${t['fullName']}\n${t['email']}', style: const TextStyle(fontSize: 13)),
                        Text('${t['donations']}'),
                        Text(money(t['totalCents']), style: const TextStyle(fontWeight: FontWeight.w600)),
                        Text(dateOnly(t['lastDonationAt'])),
                      ],
                  ],
                  onTap: (i) => _openUser('${top[i]['userId']}'),
                ),
              );
              final list = SectionCard(
                title: 'All donations',
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  SimpleTable(
                    emptyMessage: 'No donations yet',
                    columns: const ['When', 'Member', 'Amount', 'Note'],
                    rows: [
                      for (final t in items)
                        [
                          Text(dateTime(t['createdAt'])),
                          Text('${t['userName']}'),
                          Text(money(t['amountCents'])),
                          SizedBox(width: 220, child: Text('${t['description'] ?? ''}', overflow: TextOverflow.ellipsis)),
                        ],
                    ],
                    onTap: (i) => _openUser('${items[i]['userId']}'),
                  ),
                  Pager(page: _page, totalPages: res.totalPages, total: res.total, onPage: (p) => _set(() => _page = p)),
                ]),
              );
              if (c.maxWidth < 1000) return Column(children: [donors, list]);
              return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: donors),
                const SizedBox(width: 16),
                Expanded(child: list),
              ]);
            }),
          ]);
        },
      ),
    ]);
  }
}
