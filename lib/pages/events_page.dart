import 'package:flutter/material.dart';

import '../api.dart';
import '../format.dart';
import '../widgets.dart';
import 'event_detail_page.dart';
import 'event_form_page.dart';

const eventStatusFilters = {
  'active': 'Live',
  'scheduled': 'Scheduled',
  'draft': 'Draft',
  'paused': 'Paused',
  'capacity_reached': 'All slots taken',
  'settling': 'Settling',
  'completed': 'Completed',
  'expired': 'Ended, no winners',
  'cancelled': 'Cancelled',
};

class EventsPage extends StatefulWidget {
  const EventsPage({super.key});

  @override
  State<EventsPage> createState() => _EventsPageState();
}

class _EventsPageState extends State<EventsPage> {
  String? _status;
  String _q = '';
  int _page = 1;
  Key _key = UniqueKey();

  void _refresh() => setState(() => _key = UniqueKey());

  Future<void> _openForm() async {
    final created = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const EventFormPage()));
    if (created == true) _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.fromLTRB(28, 28, 28, 40), children: [
      PageHeader(title: 'Events', subtitle: 'Create location-based events and follow their entries and payouts', actions: [
        if (api.can('events:write')) GradientButton(onPressed: _openForm, icon: Icons.add_location_alt_rounded, label: 'New event'),
      ]),
      FilterBar(children: [
        SearchBox(hint: 'Search title or address', onSearch: (v) => setState(() {
              _q = v;
              _page = 1;
              _key = UniqueKey();
            })),
        FilterDropdown(label: 'Status', value: _status, options: eventStatusFilters, onChanged: (v) => setState(() {
              _status = v;
              _page = 1;
              _key = UniqueKey();
            })),
      ]),
      GlassCard(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Loader<ApiResult>(
            key: _key,
            load: () => api.get('/events', query: {'status': _status, 'q': _q, 'page': _page, 'pageSize': 20}),
            builder: (context, res, reload) {
              final items = res.list;
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                SimpleTable(
                  emptyMessage: 'No events found',
                  columns: const ['Event', 'Status', 'Prize pool', 'Winner slots', 'Entries', 'Reactions', 'Starts', 'Ends'],
                  rows: [
                    for (final e in items)
                      [
                        SizedBox(
                          width: 260,
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                            Text('${e['title']}', style: const TextStyle(fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis),
                            if (e['address'] != null) Text('${e['address']}', style: Theme.of(context).textTheme.bodySmall, overflow: TextOverflow.ellipsis),
                          ]),
                        ),
                        StatusChip('${e['status']}'),
                        Text(money(e['poolCents'])),
                        Text('${e['winnersCount']}/${e['maxWinners']}'),
                        Text('${e['participantsCount']}'),
                        Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.thumb_up_alt_outlined, size: 15, color: Color(0xFF4F46E5)),
                          Text(' ${(e['reactions'] as Map?)?['like'] ?? 0}    '),
                          const Icon(Icons.favorite_border, size: 15, color: Color(0xFFDB2777)),
                          Text(' ${(e['reactions'] as Map?)?['love'] ?? 0}'),
                        ]),
                        Text(dateTime(e['startsAt'])),
                        Text(dateTime(e['endsAt'])),
                      ],
                  ],
                  onTap: (i) async {
                    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => EventDetailPage(eventId: '${items[i]['id']}')));
                    reload();
                  },
                ),
                Pager(page: _page, totalPages: res.totalPages, total: res.total, onPage: (p) => setState(() {
                      _page = p;
                      _key = UniqueKey();
                    })),
              ]);
            },
          ),
        ),
      ),
    ]);
  }
}
