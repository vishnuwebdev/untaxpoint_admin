import 'package:flutter/material.dart';

import '../api.dart';
import '../format.dart';
import '../main.dart' show currentSection;
import '../widgets.dart';
import 'event_detail_page.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Loader<Map<String, dynamic>>(
      load: () async => (await api.get('/dashboard')).map,
      builder: (context, d, reload) {
        final users = Map<String, dynamic>.from(d['users'] as Map);
        final events = Map<String, dynamic>.from(d['events'] as Map);
        final funds = Map<String, dynamic>.from(d['funds'] as Map);
        final wd = Map<String, dynamic>.from(d['withdrawals'] as Map);
        final live = (d['liveEvents'] as List).cast<Map>();
        final recent = (d['recentTransactions'] as List).cast<Map>();
        return RefreshIndicator(
          onRefresh: reload,
          child: ListView(padding: const EdgeInsets.all(24), children: [
            PageHeader(title: 'Dashboard', subtitle: 'Overview of funds, events and members', actions: [
              IconButton(tooltip: 'Refresh', onPressed: reload, icon: const Icon(Icons.refresh)),
            ]),
            _group(context, 'Money', [
              StatCard(label: 'Main fund (available)', value: money(funds['mainCents']), icon: Icons.savings, hint: 'Used to create new events',
                  onTap: () => currentSection.value = 'Funds & ledger'),
              StatCard(label: 'Reserved for events', value: money(funds['reservedCents']), icon: Icons.lock_clock, color: const Color(0xFF6E4BC9),
                  hint: 'Prize pools of open events'),
              StatCard(label: 'Donated fund', value: money(funds['donationsCents']), icon: Icons.volunteer_activism, color: const Color(0xFFB26A00),
                  hint: 'Kept separate from the main fund', onTap: () => currentSection.value = 'Donations'),
              StatCard(label: 'Member wallets', value: money(funds['memberWalletsCents']), icon: Icons.account_balance_wallet, color: const Color(0xFF0B6BCB),
                  hint: 'Owed to members'),
            ]),
            _group(context, 'Totals', [
              StatCard(label: 'Total funded', value: money(funds['totalFundedCents']), icon: Icons.add_card),
              StatCard(label: 'Rewards paid to winners', value: money(funds['totalRewardsCents']), icon: Icons.emoji_events, color: const Color(0xFF1B873F)),
              StatCard(label: 'Unused pools returned', value: money(funds['totalReleasedCents']), icon: Icons.undo),
              StatCard(label: 'Withdrawn by members', value: money(funds['totalWithdrawnCents']), icon: Icons.north_east),
            ]),
            _group(context, 'Activity', [
              StatCard(label: 'Members', value: '${users['total']}', icon: Icons.people, hint: '${users['newLast30Days']} new · ${users['activeLast30Days']} active (30 days)',
                  onTap: () => currentSection.value = 'Members'),
              StatCard(label: 'Live events', value: '${events['active']}', icon: Icons.bolt, color: const Color(0xFF1B873F),
                  hint: '${events['scheduled']} scheduled · ${events['draft']} drafts', onTap: () => currentSection.value = 'Events'),
              StatCard(label: 'Completed events', value: '${events['completed']}', icon: Icons.task_alt, hint: '${events['expired']} ended with no winners'),
              StatCard(
                  label: 'Withdrawals to review',
                  value: '${wd['onHold']}',
                  icon: Icons.pending_actions,
                  color: (wd['onHold'] as num) > 0 ? const Color(0xFFB26A00) : null,
                  hint: '${wd['inProgress']} in progress · ${wd['failed']} failed',
                  onTap: () => currentSection.value = 'Withdrawals'),
            ]),
            LayoutBuilder(builder: (context, c) {
              final liveCard = SectionCard(
                title: 'Live events',
                child: live.isEmpty
                    ? const EmptyState('No events are running right now', icon: Icons.event_busy)
                    : Column(children: [
                        for (final e in live)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text('${e['title']}'),
                            subtitle: Text('Ends ${relative(e['endsAt'])} · ${e['participants']} entries · ${e['winners']}/${e['maxWinners']} winner slots'),
                            trailing: Text(money(e['poolCents']), style: const TextStyle(fontWeight: FontWeight.w600)),
                            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => EventDetailPage(eventId: '${e['id']}'))),
                          ),
                      ]),
              );
              final recentCard = SectionCard(
                title: 'Recent transactions',
                child: recent.isEmpty
                    ? const EmptyState('No transactions yet')
                    : Column(children: [
                        for (final t in recent)
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(kindLabels['${t['kind']}'] ?? humanize(t['kind'])),
                            subtitle: Text([t['userName'], t['eventTitle'], dateTime(t['createdAt'])].where((x) => x != null).join(' · ')),
                            trailing: Text(money(t['amountCents'])),
                          ),
                      ]),
              );
              if (c.maxWidth < 900) return Column(children: [liveCard, recentCard]);
              return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: liveCard),
                const SizedBox(width: 16),
                Expanded(child: recentCard),
              ]);
            }),
          ]),
        );
      },
    );
  }

  Widget _group(BuildContext context, String title, List<Widget> cards) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        const SizedBox(height: 8),
        Wrap(spacing: 12, runSpacing: 12, children: cards),
      ]),
    );
  }
}
