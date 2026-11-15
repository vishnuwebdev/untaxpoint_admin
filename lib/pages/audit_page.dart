import 'dart:convert';

import 'package:flutter/material.dart';

import '../api.dart';
import '../format.dart';
import '../widgets.dart';

class AuditPage extends StatefulWidget {
  const AuditPage({super.key});

  @override
  State<AuditPage> createState() => _AuditPageState();
}

class _AuditPageState extends State<AuditPage> {
  String? _actor;
  int _page = 1;
  Key _key = UniqueKey();

  void _set(VoidCallback f) => setState(() {
        f();
        _key = UniqueKey();
      });

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.fromLTRB(28, 28, 28, 40), children: [
      const PageHeader(title: 'Audit log', subtitle: 'Every admin action, member money action and automatic settlement'),
      FilterBar(children: [
        FilterDropdown(
          label: 'Done by',
          value: _actor,
          options: const {'admin': 'Admins', 'user': 'Members', 'system': 'System'},
          onChanged: (v) => _set(() {
            _actor = v;
            _page = 1;
          }),
        ),
      ]),
      GlassCard(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Loader<ApiResult>(
            key: _key,
            load: () => api.get('/audit-logs', query: {'actorType': _actor, 'page': _page, 'pageSize': 50}),
            builder: (context, res, _) {
              final items = res.list;
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                SimpleTable(
                  emptyMessage: 'No activity yet',
                  columns: const ['When', 'Who', 'Action', 'Target', 'Details'],
                  rows: [
                    for (final a in items)
                      [
                        Text(dateTime(a['createdAt'])),
                        Text('${a['actorName'] ?? humanize(a['actorType'])}'),
                        Text(humanize(a['action'])),
                        Text(a['targetType'] == null ? '—' : '${a['targetType']} ${a['targetId'] ?? ''}', style: const TextStyle(fontSize: 12)),
                        SizedBox(
                          width: 320,
                          child: Text(a['details'] == null ? '' : jsonEncode(a['details']), overflow: TextOverflow.ellipsis, maxLines: 2,
                              style: const TextStyle(fontSize: 12)),
                        ),
                      ],
                  ],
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
