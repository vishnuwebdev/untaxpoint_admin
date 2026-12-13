import 'package:flutter/material.dart';

import '../api.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets.dart';
import 'event_detail_page.dart';

class UserDetailPage extends StatefulWidget {
  const UserDetailPage({super.key, required this.userId});
  final String userId;

  @override
  State<UserDetailPage> createState() => _UserDetailPageState();
}

class _UserDetailPageState extends State<UserDetailPage> {
  final _loader = GlobalKey<LoaderState<Map<String, dynamic>>>();

  Future<void> _action(String action) async {
    String? reason;
    if (action == 'suspend' || action == 'flag') {
      reason = await textDialog(context,
          title: action == 'suspend' ? 'Deactivate member' : 'Flag member',
          label: 'Reason',
          message: action == 'suspend'
              ? 'The member is signed out right away and cannot sign in to the app until you activate the account again. Their wallet balance is kept.'
              : 'Flagged members can still use the app, but all their withdrawals are held for review.',
          confirmLabel: action == 'suspend' ? 'Deactivate' : 'Flag');
      if (reason == null) return;
    }
    try {
      await api.post('/users/${widget.userId}/$action', {if (reason != null) 'reason': reason});
      if (mounted) showOk(context, const {'suspend': 'Member deactivated', 'reactivate': 'Member activated'}[action] ?? 'Done');
      _loader.currentState?.reload();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _edit(Map<String, dynamic> u) async {
    final name = TextEditingController(text: '${u['fullName'] ?? ''}');
    final email = TextEditingController(text: '${u['email'] ?? ''}');
    final phone = TextEditingController(text: '${u['phone'] ?? ''}');
    final formKey = GlobalKey<FormState>();
    var saving = false;
    final saved = await showDialog<bool>(
      context: context,
      barrierColor: AppColors.ink.withValues(alpha: 0.4),
      builder: (c) => StatefulBuilder(
        builder: (c, setDialog) => AlertDialog(
          title: const Text('Edit member profile'),
          content: SizedBox(
            width: 440,
            child: Form(
              key: formKey,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextFormField(
                  controller: name,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: 'Full name'),
                  validator: (v) => (v ?? '').trim().isEmpty ? 'Required' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email'),
                  validator: (v) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch((v ?? '').trim()) ? null : 'Enter a valid email',
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Phone (optional)'),
                  validator: (v) => (v ?? '').trim().length > 32 ? 'Too long' : null,
                ),
              ]),
            ),
          ),
          actions: [
            OutlinedButton(onPressed: saving ? null : () => Navigator.pop(c), child: const Text('Cancel')),
            GradientButton(
              label: saving ? 'Saving…' : 'Save',
              onPressed: saving
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      setDialog(() => saving = true);
                      try {
                        await api.patch('/users/${widget.userId}', {
                          'fullName': name.text.trim(),
                          'email': email.text.trim(),
                          'phone': phone.text.trim().isEmpty ? null : phone.text.trim(),
                        });
                        if (c.mounted) Navigator.pop(c, true);
                      } catch (e) {
                        setDialog(() => saving = false);
                        if (mounted) showError(context, e);
                      }
                    },
            ),
          ],
        ),
      ),
    );
    if (saved == true) {
      if (mounted) showOk(context, 'Profile updated');
      _loader.currentState?.reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Member')),
      body: Loader<Map<String, dynamic>>(
        key: _loader,
        load: () async => (await api.get('/users/${widget.userId}')).map,
        builder: (context, u, reload) => DefaultTabController(
          length: 5,
          child: NestedScrollView(
            headerSliverBuilder: (context, _) => [
              SliverToBoxAdapter(child: _header(context, u)),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: TabBar(isScrollable: true, tabAlignment: TabAlignment.start, tabs: [
                    Tab(text: 'Events (${(u['participations'] as List).length})'),
                    Tab(text: 'Transactions (${(u['transactions'] as List).length})'),
                    Tab(text: 'Withdrawals (${(u['withdrawals'] as List).length})'),
                    Tab(text: 'Donations (${(u['donations'] as List).length})'),
                    Tab(text: 'Referrals (${(u['referrals'] as List).length})'),
                  ]),
                ),
              ),
            ],
            body: TabBarView(children: [
              _tab(_events(context, u)),
              _tab(_transactions(u)),
              _tab(_withdrawals(u)),
              _tab(_donations(u)),
              _tab(_referrals(context, u)),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _tab(Widget child) => ListView(padding: const EdgeInsets.fromLTRB(28, 28, 28, 40), children: [GlassCard(child: Padding(padding: const EdgeInsets.all(8), child: child))]);

  Widget _header(BuildContext context, Map<String, dynamic> u) {
    final w = Map<String, dynamic>.from(u['wallet'] as Map);
    final payout = u['payoutAccount'] == null ? null : Map<String, dynamic>.from(u['payoutAccount'] as Map);
    final canWrite = api.can('users:write');
    final status = '${u['status']}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        PageHeader(
          title: '${u['fullName']}',
          subtitle: '${u['email']}${u['phone'] != null ? ' · ${u['phone']}' : ''} · joined ${dateOnly(u['createdAt'])}',
          actions: [
            StatusChip(status, label: userStatusLabels[status]),
            if (canWrite && status != 'deleted') OutlinedButton.icon(onPressed: () => _edit(u), icon: const Icon(Icons.edit_outlined, size: 18), label: const Text('Edit profile')),
            if (u['isFlagged'] == true) const StatusChip('flagged'),
            if (canWrite && status == 'active') OutlinedButton(onPressed: () => _action('suspend'), child: const Text('Deactivate')),
            if (canWrite && status == 'suspended') GradientButton(colors: AppGradients.forest, onPressed: () => _action('reactivate'), label: 'Activate'),
            if (canWrite && u['isFlagged'] != true) TextButton(onPressed: () => _action('flag'), child: const Text('Flag')),
            if (canWrite && u['isFlagged'] == true) TextButton(onPressed: () => _action('unflag'), child: const Text('Remove flag')),
          ],
        ),
        Wrap(spacing: 12, runSpacing: 12, children: [
          StatCard(label: 'Wallet balance', value: money(w['availableCents']), icon: Icons.account_balance_wallet),
          StatCard(label: 'Total won', value: money(w['totalEarnedCents']), icon: Icons.emoji_events, color: const Color(0xFF1B873F),
              hint: '${w['eventsWon']} wins from ${w['eventsEntered']} events'),
          StatCard(label: 'Withdrawn', value: money(w['totalWithdrawnCents']), icon: Icons.north_east,
              hint: (w['pendingWithdrawalCents'] as num) > 0 ? '${money(w['pendingWithdrawalCents'])} in progress' : null),
          StatCard(label: 'Donated', value: money(w['totalDonatedCents']), icon: Icons.volunteer_activism, color: const Color(0xFFB26A00)),
        ]),
        const SizedBox(height: 12),
        SectionCard(
          child: Wrap(spacing: 32, children: [
            SizedBox(
              width: 420,
              child: Column(children: [
                InfoRow('Payout account', payout == null
                    ? 'Not added yet'
                    : payout['method'] == 'paypal'
                        ? 'PayPal · ${payout['paypalEmail']}'
                        : 'Bank · ${payout['bankName']} ****${payout['bankAccountLast4']} (${payout['accountHolderName']})'),
                InfoRow('Referral code', '${u['referralCode']}'),
                InfoRow('Referred by', u['referredBy'] == null ? '—' : '${(u['referredBy'] as Map)['fullName']}'),
              ]),
            ),
            SizedBox(
              width: 420,
              child: Column(children: [
                if (u['statusReason'] != null) InfoRow('Deactivation reason', '${u['statusReason']}'),
                if (u['flagReason'] != null) InfoRow('Flag reason', '${u['flagReason']}'),
                InfoRow('Last known location', u['lastLocation'] == null
                    ? '—'
                    : '${(u['lastLocation'] as Map)['latitude']}, ${(u['lastLocation'] as Map)['longitude']} (${dateTime((u['lastLocation'] as Map)['at'])})'),
                InfoRow('Member ID', '${u['id']}'),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _events(BuildContext context, Map<String, dynamic> u) {
    final items = (u['participations'] as List).cast<Map>();
    final rejected = (u['rejectedRequests'] as List).cast<Map>();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SimpleTable(
        emptyMessage: 'This member has not entered any events',
        columns: const ['Event', 'Entered', 'Entry #', 'Result', 'Payout'],
        rows: [
          for (final p in items)
            [
              SizedBox(width: 260, child: Text('${p['eventTitle']}', overflow: TextOverflow.ellipsis)),
              Text(dateTime(p['acceptedAt'])),
              Text('${p['sequence']}'),
              p['result'] == 'won'
                  ? const StatusChip('completed', label: 'Won')
                  : p['result'] == 'pending'
                      ? StatusChip('pending', label: p['isWinner'] == true ? 'In winner slots' : 'Waiting for end')
                      : const StatusChip('none', label: 'Did not win'),
              Text(money(p['payoutCents'])),
            ],
        ],
        onTap: (i) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => EventDetailPage(eventId: '${items[i]['eventId']}'))),
      ),
      if (rejected.isNotEmpty) ...[
        const Divider(height: 32),
        Padding(padding: const EdgeInsets.only(left: 12), child: Text('Rejected attempts', style: Theme.of(context).textTheme.titleSmall)),
        SimpleTable(
          columns: const ['Event', 'When', 'Reason', 'Distance'],
          rows: [
            for (final r in rejected)
              [
                Text('${r['eventTitle']}'),
                Text(dateTime(r['at'])),
                Text(rejectionLabels['${r['reason']}'] ?? humanize(r['reason'])),
                Text(r['distanceMeters'] == null ? '—' : '${(r['distanceMeters'] as num).round()} m'),
              ],
          ],
        ),
      ],
    ]);
  }

  Widget _transactions(Map<String, dynamic> u) {
    final items = (u['transactions'] as List).cast<Map>();
    return SimpleTable(
      emptyMessage: 'No transactions',
      columns: const ['When', 'Type', 'Amount', 'Status', 'Details'],
      rows: [
        for (final t in items)
          [
            Text(dateTime(t['createdAt'])),
            Text(kindLabels['${t['kind']}'] ?? humanize(t['kind'])),
            Text(_signed(t), style: TextStyle(color: _isCredit(t) ? const Color(0xFF1B873F) : null, fontWeight: FontWeight.w600)),
            StatusChip('${t['status']}'),
            SizedBox(width: 320, child: Text('${t['description'] ?? ''}', overflow: TextOverflow.ellipsis)),
          ],
      ],
    );
  }

  bool _isCredit(Map t) => t['kind'] == 'reward_credit' || t['kind'] == 'withdrawal_reversal';
  String _signed(Map t) => '${_isCredit(t) ? '+' : '-'}${money(t['amountCents'])}';

  Widget _withdrawals(Map<String, dynamic> u) {
    final items = (u['withdrawals'] as List).cast<Map>();
    return SimpleTable(
      emptyMessage: 'No withdrawals',
      columns: const ['Requested', 'Amount', 'Status', 'To', 'Note'],
      rows: [
        for (final w in items)
          [
            Text(dateTime(w['createdAt'])),
            Text(money(w['amountCents'])),
            StatusChip('${w['status']}'),
            Text('${w['destination']}'),
            SizedBox(width: 280, child: Text('${w['failureReason'] ?? w['holdReason'] ?? w['reviewNote'] ?? ''}', overflow: TextOverflow.ellipsis)),
          ],
      ],
    );
  }

  Widget _donations(Map<String, dynamic> u) {
    final items = (u['donations'] as List).cast<Map>();
    return SimpleTable(
      emptyMessage: 'No donations',
      columns: const ['When', 'Amount', 'Note'],
      rows: [
        for (final d in items) [Text(dateTime(d['createdAt'])), Text(money(d['amountCents'])), Text('${d['description'] ?? ''}')],
      ],
    );
  }

  Widget _referrals(BuildContext context, Map<String, dynamic> u) {
    final items = (u['referrals'] as List).cast<Map>();
    return SimpleTable(
      emptyMessage: 'Nobody has joined with this member\'s referral code yet',
      columns: const ['Member', 'Email', 'Joined'],
      rows: [
        for (final r in items) [Text('${r['fullName']}'), Text('${r['email']}'), Text(dateOnly(r['joinedAt']))],
      ],
      onTap: (i) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => UserDetailPage(userId: '${items[i]['id']}'))),
    );
  }
}
