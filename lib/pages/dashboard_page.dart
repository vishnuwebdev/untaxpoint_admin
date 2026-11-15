import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../api.dart';
import '../format.dart';
import '../main.dart' show currentSection;
import '../theme.dart';
import '../widgets.dart';
import 'event_detail_page.dart';
import 'event_form_page.dart';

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
          child: ListView(padding: const EdgeInsets.fromLTRB(28, 24, 28, 40), children: [
            _Hero(funds: funds, onHold: (wd['onHold'] as num).toInt(), onRefresh: reload),
            const SizedBox(height: 16),
            Wrap(spacing: 16, runSpacing: 16, children: [
              StatCard(label: 'Members', value: '${users['total']}', icon: Icons.people_rounded, gradient: AppGradients.ocean,
                  hint: '+${users['newLast30Days']} new · ${users['activeLast30Days']} active in 30 days', onTap: () => currentSection.value = 'Members'),
              StatCard(label: 'Live events', value: '${events['active']}', icon: Icons.bolt_rounded, gradient: AppGradients.sunset,
                  hint: '${events['scheduled']} scheduled · ${events['draft']} drafts', onTap: () => currentSection.value = 'Events'),
              StatCard(label: 'Rewards paid', value: money(funds['totalRewardsCents']), icon: Icons.emoji_events_rounded, gradient: AppGradients.gold,
                  hint: '${events['completed']} events completed'),
              StatCard(label: 'Withdrawn by members', value: money(funds['totalWithdrawnCents']), icon: Icons.north_east_rounded, gradient: AppGradients.mint,
                  hint: '${wd['inProgress']} in progress · ${wd['failed']} failed', onTap: () => currentSection.value = 'Withdrawals'),
              StatCard(label: 'Total funded', value: money(funds['totalFundedCents']), icon: Icons.add_card_rounded, gradient: AppGradients.berry,
                  hint: '${money(funds['totalReleasedCents'])} returned from unused pools', onTap: () => currentSection.value = 'Funds & ledger'),
            ]),
            const SizedBox(height: 24),
            LayoutBuilder(builder: (context, c) {
              final donut = _FundsDonut(funds: funds);
              final liveCard = _LiveEvents(live: live);
              if (c.maxWidth < 980) return Column(children: [donut, liveCard]);
              return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 400, child: donut),
                const SizedBox(width: 20),
                Expanded(child: liveCard),
              ]);
            }),
            _Activity(recent: recent),
          ]),
        );
      },
    );
  }
}

// ------------------------------------------------------------------ summary header
class _Hero extends StatelessWidget {
  const _Hero({required this.funds, required this.onHold, required this.onRefresh});
  final Map<String, dynamic> funds;
  final int onHold;
  final Future<void> Function() onRefresh;

  String get _greeting {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final name = '${api.admin.value?['name'] ?? ''}'.split(' ').first;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // Page title row with actions
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: 12,
        spacing: 12,
        children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('Dashboard', style: displayStyle(22)),
            const SizedBox(height: 4),
            Text('$_greeting${name.isEmpty ? '' : ', $name'}. Here is an overview of the platform.',
                style: const TextStyle(color: AppColors.muted, fontSize: 13.5)),
          ]),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _HeroAction(icon: Icons.refresh_rounded, label: 'Refresh', onTap: onRefresh),
            if (api.can('withdrawals:read'))
              _HeroAction(
                icon: Icons.pending_actions_rounded,
                label: onHold > 0 ? '$onHold to review' : 'Withdrawals',
                highlight: onHold > 0,
                onTap: () => currentSection.value = 'Withdrawals',
              ),
            if (api.can('funds:write'))
              _HeroAction(icon: Icons.add_card_rounded, label: 'Add funds', onTap: () => currentSection.value = 'Funds & ledger'),
            if (api.can('events:write'))
              GradientButton(
                icon: Icons.add_rounded,
                label: 'New event',
                onPressed: () async {
                  final created = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const EventFormPage()));
                  if (created == true) onRefresh();
                },
              ),
          ]),
        ],
      ),
      const SizedBox(height: 20),
      // Main fund summary
      GlassCard(
        padding: const EdgeInsets.all(20),
        child: Wrap(
          spacing: 40,
          runSpacing: 16,
          crossAxisAlignment: WrapCrossAlignment.end,
          children: [
            Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              const Text('Main fund available', style: TextStyle(color: AppColors.muted, fontSize: 13, fontWeight: FontWeight.w500)),
              const SizedBox(height: 6),
              AnimatedValueText(money(funds['mainCents']), style: displayStyle(32)),
            ]),
            _figure('Reserved for events', money(funds['reservedCents'])),
            _figure('Donated fund', money(funds['donationsCents'])),
            _figure('Member wallets', money(funds['memberWalletsCents'])),
          ],
        ),
      ),
    ]);
  }

  Widget _figure(String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
        ]),
      );
}

/// Secondary header action (outlined button). A highlighted one shows a count to review.
class _HeroAction extends StatelessWidget {
  const _HeroAction({required this.icon, required this.label, required this.onTap, this.highlight = false});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onTap,
      style: highlight
          ? OutlinedButton.styleFrom(
              foregroundColor: AppColors.amber,
              backgroundColor: AppColors.amber.withValues(alpha: 0.08),
              side: BorderSide(color: AppColors.amber.withValues(alpha: 0.5)),
            )
          : null,
      icon: Icon(icon, size: 17),
      label: Text(label),
    );
  }
}

// ------------------------------------------------------------------ funds donut
class _FundsDonut extends StatelessWidget {
  const _FundsDonut({required this.funds});
  final Map<String, dynamic> funds;

  @override
  Widget build(BuildContext context) {
    int v(String k) => ((funds[k] as num?) ?? 0).toInt();
    final parts = [
      ('Main fund', v('mainCents'), AppColors.violet),
      ('Reserved for events', v('reservedCents'), AppColors.pink),
      ('Member wallets', v('memberWalletsCents'), AppColors.sky),
      ('Donated fund', v('donationsCents'), AppColors.amber),
      ('Withdrawals in progress', v('withdrawalsInProgressCents'), AppColors.teal),
    ];
    final total = parts.fold<int>(0, (s, p) => s + (p.$2 > 0 ? p.$2 : 0));
    return SectionCard(
      title: 'Where the money is',
      child: Column(children: [
        SizedBox(
          height: 210,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 1400),
            curve: Curves.easeOutCubic,
            builder: (context, t, _) => Stack(alignment: Alignment.center, children: [
              CustomPaint(
                size: const Size(210, 210),
                painter: _DonutPainter(values: [for (final p in parts) p.$2.toDouble()], colors: [for (final p in parts) p.$3], progress: t),
              ),
              Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('On platform', style: TextStyle(color: AppColors.muted, fontSize: 12)),
                const SizedBox(height: 4),
                AnimatedValueText(money(total), style: displayStyle(22)),
              ]),
            ]),
          ),
        ),
        const SizedBox(height: 18),
        for (final p in parts)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(children: [
              Container(width: 10, height: 10, decoration: BoxDecoration(color: p.$3, borderRadius: BorderRadius.circular(3))),
              const SizedBox(width: 10),
              Expanded(child: Text(p.$1, style: const TextStyle(color: AppColors.muted, fontSize: 13))),
              Text(money(p.$2), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              SizedBox(
                width: 48,
                child: Text(total == 0 ? '' : '${(p.$2 * 100 / total).round()}%',
                    textAlign: TextAlign.right, style: const TextStyle(color: AppColors.faint, fontSize: 12)),
              ),
            ]),
          ),
      ]),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter({required this.values, required this.colors, required this.progress});
  final List<double> values;
  final List<Color> colors;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 18.0;
    final rect = Rect.fromCircle(center: size.center(Offset.zero), radius: size.shortestSide / 2 - stroke / 2);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = AppColors.subtle;
    canvas.drawArc(rect, 0, 2 * math.pi, false, track);
    final total = values.fold<double>(0, (s, v) => s + (v > 0 ? v : 0));
    if (total <= 0) return;
    var start = -math.pi / 2;
    const gap = 0.02;
    for (var i = 0; i < values.length; i++) {
      if (values[i] <= 0) continue;
      final sweep = (values[i] / total) * 2 * math.pi * progress;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.butt
        ..color = colors[i];
      canvas.drawArc(rect, start + gap / 2, math.max(sweep - gap, 0.001), false, paint);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) => old.progress != progress || old.values != values;
}

// ------------------------------------------------------------------ live events
class _LiveEvents extends StatelessWidget {
  const _LiveEvents({required this.live});
  final List<Map> live;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: 'Live right now',
      trailing: TextButton(onPressed: () => currentSection.value = 'Events', child: const Text('All events →')),
      child: live.isEmpty
          ? const EmptyState('No events are running right now', icon: Icons.event_busy_rounded)
          : Column(children: [for (final e in live) _LiveEventTile(e: e)]),
    );
  }
}

class _LiveEventTile extends StatefulWidget {
  const _LiveEventTile({required this.e});
  final Map e;

  @override
  State<_LiveEventTile> createState() => _LiveEventTileState();
}

class _LiveEventTileState extends State<_LiveEventTile> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final e = widget.e;
    final winners = (e['winners'] as num).toInt();
    final max = (e['maxWinners'] as num).toInt();
    final g = AppGradients.forKey('${e['title']}');
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => EventDetailPage(eventId: '${e['id']}'))),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _hover ? const Color(0xFFF9FAFB) : Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.line),
          ),
          child: Row(children: [
            GradientIcon(Icons.place_rounded, colors: g, size: 36),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text('${e['title']}', style: const TextStyle(fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis)),
                  const StatusChip('active'),
                ]),
                const SizedBox(height: 8),
                GradientProgress(value: max == 0 ? 0 : winners / max, colors: g),
                const SizedBox(height: 6),
                Text('$winners of $max winner slots · ${e['participants']} entries · ends ${relative(e['endsAt'])}',
                    style: const TextStyle(color: AppColors.muted, fontSize: 12)),
              ]),
            ),
            const SizedBox(width: 16),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              const Text('Prize', style: TextStyle(color: AppColors.faint, fontSize: 11)),
              Text(money(e['poolCents']), style: displayStyle(16)),
            ]),
          ]),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ activity
const _kindStyle = <String, (IconData, List<Color>)>{
  'platform_funding': (Icons.add_card_rounded, AppGradients.berry),
  'event_reservation': (Icons.lock_clock_rounded, AppGradients.primary),
  'event_reservation_adjustment': (Icons.tune_rounded, AppGradients.primary),
  'event_release': (Icons.undo_rounded, AppGradients.ocean),
  'reward_credit': (Icons.emoji_events_rounded, AppGradients.gold),
  'withdrawal': (Icons.north_east_rounded, AppGradients.mint),
  'withdrawal_reversal': (Icons.south_west_rounded, AppGradients.ruby),
  'donation': (Icons.volunteer_activism_rounded, AppGradients.sunset),
  'admin_adjustment': (Icons.build_rounded, AppGradients.forest),
};

class _Activity extends StatelessWidget {
  const _Activity({required this.recent});
  final List<Map> recent;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: 'Recent activity',
      trailing: api.can('finance:read') ? TextButton(onPressed: () => currentSection.value = 'Funds & ledger', child: const Text('Full ledger →')) : null,
      child: recent.isEmpty
          ? const EmptyState('No transactions yet')
          : Column(children: [
              for (var i = 0; i < recent.length; i++)
                FadeSlideIn(
                  delay: Duration(milliseconds: 60 * i),
                  child: _ActivityRow(t: recent[i]),
                ),
            ]),
    );
  }
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({required this.t});
  final Map t;

  @override
  Widget build(BuildContext context) {
    final style = _kindStyle['${t['kind']}'] ?? (Icons.swap_horiz_rounded, AppGradients.primary);
    final who = [t['userName'], t['eventTitle']].where((x) => x != null).join(' · ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(children: [
        GradientIcon(style.$1, colors: style.$2, size: 32),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(kindLabels['${t['kind']}'] ?? humanize(t['kind']), style: const TextStyle(fontWeight: FontWeight.w700)),
            Text(who.isEmpty ? '${t['description'] ?? ''}' : who, style: const TextStyle(color: AppColors.muted, fontSize: 12.5), overflow: TextOverflow.ellipsis),
          ]),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(money(t['amountCents']), style: const TextStyle(fontWeight: FontWeight.w600)),
          Text(relative(t['createdAt']), style: const TextStyle(color: AppColors.faint, fontSize: 12)),
        ]),
      ]),
    );
  }
}
