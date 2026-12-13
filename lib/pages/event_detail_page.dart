import 'package:flutter/material.dart';

import '../api.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets.dart';
import 'event_form_page.dart';
import 'map_picker.dart';
import 'user_detail_page.dart';

class EventDetailPage extends StatefulWidget {
  const EventDetailPage({super.key, required this.eventId});
  final String eventId;

  @override
  State<EventDetailPage> createState() => _EventDetailPageState();
}

class _EventDetailPageState extends State<EventDetailPage> {
  final _loader = GlobalKey<LoaderState<Map<String, dynamic>>>();

  Future<void> _action(String action, Map<String, dynamic> e) async {
    Map<String, dynamic> body = {};
    if (action == 'cancel') {
      final reason = await textDialog(context,
          title: 'Cancel event',
          label: 'Reason',
          message: 'The prize pool of ${money(e['poolCents'])} goes back to the main fund. This cannot be undone.',
          confirmLabel: 'Cancel event');
      if (reason == null) return;
      body = {'reason': reason};
    } else if (action == 'pause') {
      if (!mounted) return;
      final ok = await confirmDialog(context,
          title: 'Pause event',
          message: 'Members cannot enter while the event is paused. Entries so far are kept, and the event still settles at its end time.',
          confirmLabel: 'Pause');
      if (!ok) return;
    } else if (action == 'publish') {
      if (!mounted) return;
      final ok = await confirmDialog(context, title: 'Publish event', message: 'Members will be able to see this event in the app.', confirmLabel: 'Publish');
      if (!ok) return;
    }
    try {
      await api.post('/events/${widget.eventId}/$action', body);
      const done = {'cancel': 'cancelled', 'pause': 'paused', 'resume': 'resumed', 'publish': 'published'};
      if (mounted) showOk(context, 'Event ${done[action]}');
      _loader.currentState?.reload();
    } catch (err) {
      if (mounted) showError(context, err);
    }
  }

  Future<void> _edit(Map<String, dynamic> e) async {
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => EventFormPage(event: e)));
    if (saved == true) _loader.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Event')),
      body: Loader<Map<String, dynamic>>(
        key: _loader,
        load: () async => (await api.get('/events/${widget.eventId}')).map,
        builder: (context, e, reload) => _body(context, e, reload),
      ),
    );
  }

  Widget _body(BuildContext context, Map<String, dynamic> e, Future<void> Function() reload) {
    final cs = Theme.of(context).colorScheme;
    final stored = '${e['storedStatus']}';
    final status = '${e['status']}';
    final stats = Map<String, dynamic>.from(e['stats'] as Map);
    final rejections = Map<String, dynamic>.from(stats['rejectionsByReason'] as Map);
    final participants = (e['participants'] as List).cast<Map>();
    final settlement = e['settlement'] == null ? null : Map<String, dynamic>.from(e['settlement'] as Map);
    final images = (e['images'] as List).cast<Map>();
    final txns = (e['transactions'] as List).cast<Map>();
    final canWrite = api.can('events:write');
    final open = !['completed', 'expired', 'cancelled'].contains(stored) && status != 'settling';

    return RefreshIndicator(
      onRefresh: reload,
      child: ListView(padding: const EdgeInsets.fromLTRB(28, 28, 28, 40), children: [
        PageHeader(
          title: '${e['title']}',
          subtitle: '${e['address'] ?? 'No address'} · ${dateTime(e['startsAt'])} → ${dateTime(e['endsAt'])}',
          actions: [
            StatusChip(status),
            if (canWrite && open) OutlinedButton.icon(onPressed: () => _edit(e), icon: const Icon(Icons.edit_outlined), label: const Text('Edit')),
            if (canWrite && stored == 'draft') GradientButton(onPressed: () => _action('publish', e), icon: Icons.rocket_launch_rounded, label: 'Publish'),
            if (canWrite && open && ['scheduled', 'active', 'capacity_reached'].contains(stored))
              OutlinedButton.icon(onPressed: () => _action('pause', e), icon: const Icon(Icons.pause), label: const Text('Pause')),
            if (canWrite && stored == 'paused' && open)
              GradientButton(onPressed: () => _action('resume', e), icon: Icons.play_arrow_rounded, label: 'Resume', colors: AppGradients.forest),
            if (canWrite && open && (e['participantsCount'] as num) == 0)
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: cs.error),
                onPressed: () => _action('cancel', e),
                icon: const Icon(Icons.cancel_outlined),
                label: const Text('Cancel event'),
              ),
          ],
        ),
        Wrap(spacing: 12, runSpacing: 12, children: [
          StatCard(label: 'Prize pool', value: money(e['poolCents']), icon: Icons.emoji_events),
          StatCard(label: 'Winner slots taken', value: '${e['winnersCount']} / ${e['maxWinners']}', icon: Icons.military_tech),
          StatCard(label: 'Accepted entries', value: '${stats['acceptedParticipants']}', icon: Icons.how_to_reg, hint: '${stats['uniqueUsers']} members tried'),
          StatCard(label: 'Rejected attempts', value: '${stats['rejectedRequests']}', icon: Icons.block, color: const Color(0xFFC62828)),
          StatCard(label: 'Stay check-ins', icon: Icons.timer_outlined,
              value: '${(e['checkins'] as Map?)?['in_progress'] ?? 0} staying now',
              hint: '${(e['checkins'] as Map?)?['confirmed'] ?? 0} completed · ${(e['checkins'] as Map?)?['failed'] ?? 0} failed · '
                  'stay ${secondsToMinutes(e['staySeconds'])} min, return ${secondsToMinutes(e['returnSeconds'])} min'),
          StatCard(label: 'Reactions', icon: Icons.favorite, color: const Color(0xFFDB2777),
              value: '${(e['reactions'] as Map?)?['like'] ?? 0} likes · ${(e['reactions'] as Map?)?['love'] ?? 0} loves',
              hint: 'Members can react only while the event is live'),
          if (status != 'completed' && status != 'expired' && status != 'cancelled')
            StatCard(label: status == 'scheduled' || stored == 'draft' ? 'Starts' : 'Ends',
                value: relative(status == 'scheduled' || stored == 'draft' ? e['startsAt'] : e['endsAt']), icon: Icons.timer_outlined),
        ]),
        const SizedBox(height: 16),
        LayoutBuilder(builder: (context, c) {
          final info = SectionCard(
            title: 'Details',
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if ('${e['description']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('${e['description']}')),
              InfoRow('Coordinates', '${e['latitude']}, ${e['longitude']}'),
              InfoRow('Entry radius', '${e['radiusMeters']} m'),
              InfoRow('Timezone', '${e['timezone']}'),
              InfoRow('Created', dateTime(e['createdAt'])),
              if (e['publishedAt'] != null) InfoRow('Published', dateTime(e['publishedAt'])),
              if (e['cancelledAt'] != null) InfoRow('Cancelled', '${dateTime(e['cancelledAt'])} — ${e['cancelReason'] ?? ''}'),
              InfoRow('Event ID', '${e['id']}'),
              if (rejections.isNotEmpty) ...[
                const Divider(height: 24),
                Text('Rejected attempts by reason', style: Theme.of(context).textTheme.titleSmall),
                for (final r in rejections.entries) InfoRow(rejectionLabels[r.key] ?? humanize(r.key), '${r.value}'),
              ],
            ]),
          );
          final media = SectionCard(
            title: 'Location & pictures',
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (mapsEnabled)
                EventMapPreview(
                  latitude: (e['latitude'] as num).toDouble(),
                  longitude: (e['longitude'] as num).toDouble(),
                  radiusMeters: (e['radiusMeters'] as num).toInt(),
                ),
              if (mapsEnabled) const SizedBox(height: 12),
              images.isEmpty
                  ? const EmptyState('No pictures', icon: Icons.photo_library_outlined)
                  : Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final i in images)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.network('${i['url']}', width: 140, height: 100, fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const SizedBox(width: 140, height: 100, child: Icon(Icons.broken_image))),
                        ),
                    ]),
            ]),
          );
          if (c.maxWidth < 900) return Column(children: [info, media]);
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: info),
            const SizedBox(width: 16),
            Expanded(child: media),
          ]);
        }),
        if (settlement != null) _settlementCard(context, settlement),
        SectionCard(
          title: 'Entries (${participants.length})',
          child: SimpleTable(
            emptyMessage: 'No accepted entries yet',
            columns: const ['#', 'Member', 'Entered at', 'Distance', 'Result', 'Payout'],
            rows: [
              for (final p in participants)
                [
                  Text('${p['sequence']}'),
                  Text('${(p['user'] as Map)['fullName']}\n${(p['user'] as Map)['email']}', style: const TextStyle(fontSize: 13)),
                  Text(dateTime(p['acceptedAt'])),
                  Text(p['distanceMeters'] == null ? '—' : '${(p['distanceMeters'] as num).round()} m'),
                  p['isWinner'] == true
                      ? const StatusChip('completed', label: 'Winner slot')
                      : const StatusChip('none', label: 'After slots filled'),
                  Text(p['payoutCents'] == null ? (p['isWinner'] == true ? 'Paid at end' : '—') : money(p['payoutCents'])),
                ],
            ],
            onTap: (i) => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => UserDetailPage(userId: '${(participants[i]['user'] as Map)['id']}'))),
          ),
        ),
        SectionCard(
          title: 'Money movements for this event',
          child: SimpleTable(
            columns: const ['When', 'Type', 'Amount', 'Note'],
            rows: [
              for (final t in txns)
                [
                  Text(dateTime(t['createdAt'])),
                  Text(kindLabels['${t['kind']}'] ?? humanize(t['kind'])),
                  Text(money(t['amountCents'])),
                  SizedBox(width: 320, child: Text('${t['description'] ?? ''}', overflow: TextOverflow.ellipsis)),
                ],
            ],
          ),
        ),
      ]),
    );
  }

  Widget _settlementCard(BuildContext context, Map<String, dynamic> s) {
    final report = Map<String, dynamic>.from((s['report'] as Map?) ?? const {});
    final balanced = ((report['accounting'] as Map?)?['balanced']) == true;
    return SectionCard(
      title: 'Settlement report',
      trailing: StatusChip(balanced ? 'completed' : 'failed', label: balanced ? 'Balanced' : 'Check accounting'),
      child: Wrap(spacing: 32, runSpacing: 4, children: [
        SizedBox(
          width: 360,
          child: Column(children: [
            InfoRow('Settled at', dateTime(s['settledAt'])),
            InfoRow('Prize pool', money(s['poolCents'])),
            InfoRow('Paid to winners', money(s['distributedCents'])),
            InfoRow('Returned to main fund', money(s['releasedCents'])),
            InfoRow('Winners', '${s['winnerCount']} of max ${s['maxWinners']}'),
            if ((s['winnerCount'] as num) > 0)
              InfoRow('Each winner got', '${money(s['payoutBaseCents'])}${(s['remainderCents'] as num) > 0 ? ' (+1¢ for the first ${s['remainderCents']})' : ''}'),
          ]),
        ),
        SizedBox(
          width: 360,
          child: Column(children: [
            InfoRow('Total attempts', '${s['totalRequests']}'),
            InfoRow('Unique members', '${s['uniqueUsers']}'),
            InfoRow('Accepted entries', '${s['acceptedParticipants']}'),
            InfoRow('Rejected attempts', '${s['rejectedRequests']}'),
            InfoRow('Duplicates', '${s['duplicateRequests']}'),
            InfoRow('Outside the area', '${s['outOfRadius']}'),
            InfoRow('Outside the time window', '${s['outsideWindow']}'),
          ]),
        ),
      ]),
    );
  }
}
