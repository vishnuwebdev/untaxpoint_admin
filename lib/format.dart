import 'package:flutter/material.dart';

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// Integer cents -> "$1,234.56".
String money(Object? cents) {
  if (cents == null) return '—';
  final n = (cents as num).round();
  final neg = n < 0;
  final abs = n.abs();
  final dollars = (abs ~/ 100).toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',');
  final c = (abs % 100).toString().padLeft(2, '0');
  return '${neg ? '-' : ''}\$$dollars.$c';
}

/// Cents -> "12.50" for text fields.
String centsToInput(Object? cents) => cents == null ? '' : ((cents as num) / 100).toStringAsFixed(2);

DateTime? parseDate(Object? v) => v == null ? null : DateTime.tryParse('$v')?.toLocal();

String two(int n) => n.toString().padLeft(2, '0');

/// "12 Nov 2026, 14:05" in the admin's local time.
String dateTime(Object? v) {
  final d = v is DateTime ? v.toLocal() : parseDate(v);
  if (d == null) return '—';
  return '${d.day} ${_months[d.month - 1]} ${d.year}, ${two(d.hour)}:${two(d.minute)}';
}

String dateOnly(Object? v) {
  final d = v is DateTime ? v.toLocal() : parseDate(v);
  if (d == null) return '—';
  return '${d.day} ${_months[d.month - 1]} ${d.year}';
}

/// "in 3h 20m" / "2d ago".
String relative(Object? v) {
  final d = v is DateTime ? v : parseDate(v);
  if (d == null) return '';
  final diff = d.difference(DateTime.now());
  final future = !diff.isNegative;
  final a = diff.abs();
  String s;
  if (a.inDays >= 1) {
    s = '${a.inDays}d ${a.inHours % 24}h';
  } else if (a.inHours >= 1) {
    s = '${a.inHours}h ${a.inMinutes % 60}m';
  } else {
    s = '${a.inMinutes}m';
  }
  return future ? 'in $s' : '$s ago';
}

/// snake_case -> "Sentence case".
/// Member statuses as admins see them ("suspended" in the database = deactivated).
const userStatusLabels = {'active': 'Active', 'suspended': 'Deactivated', 'deleted': 'Deleted'};

/// Seconds -> minutes text for inputs: 300 -> "5", 90 -> "1.5".
String secondsToMinutes(Object? s) {
  if (s == null) return '';
  final m = (s as num) / 60;
  return m == m.roundToDouble() ? '${m.round()}' : m.toStringAsFixed(2).replaceAll(RegExp(r'0+$'), '');
}

/// Minutes text -> whole seconds ("1.5" -> 90). Null when not a number.
int? minutesToSeconds(String text) {
  final m = double.tryParse(text.trim());
  return m == null ? null : (m * 60).round();
}

String humanize(Object? v) {
  final s = '${v ?? ''}'.replaceAll('_', ' ');
  return s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

/// Colors for statuses across events, withdrawals, users and transactions.
Color statusColor(String status, ColorScheme cs) {
  switch (status) {
    case 'active':
    case 'completed':
      return const Color(0xFF16A34A);
    case 'capacity_reached':
    case 'processing':
    case 'pending':
    case 'requested':
    case 'settling':
      return const Color(0xFF2563EB);
    case 'scheduled':
      return const Color(0xFF4F46E5);
    case 'paused':
    case 'on_hold':
    case 'flagged':
      return const Color(0xFFD97706);
    case 'cancelled':
    case 'failed':
    case 'rejected':
    case 'suspended':
    case 'reversed':
      return const Color(0xFFDC2626);
    default:
      return const Color(0xFF6B7280);
  }
}

/// Plain-language names for ledger transaction kinds.
const kindLabels = {
  'platform_funding': 'Platform funding',
  'event_reservation': 'Prize pool reserved',
  'event_reservation_adjustment': 'Prize pool adjusted',
  'event_release': 'Pool returned to main fund',
  'reward_credit': 'Reward credited',
  'withdrawal': 'Withdrawal',
  'withdrawal_reversal': 'Withdrawal reversed',
  'donation': 'Donation',
  'admin_adjustment': 'Admin adjustment',
};

const rejectionLabels = {
  'outside_radius': 'Outside event area',
  'already_participated': 'Duplicate entry',
  'event_ended': 'After end time',
  'event_not_started': 'Before start time',
  'event_paused': 'While paused',
  'mock_location': 'Mock location',
  'low_accuracy': 'Weak GPS accuracy',
};
