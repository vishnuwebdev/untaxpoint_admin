import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import 'api.dart';
import 'format.dart';
import 'theme.dart';

// ------------------------------------------------------------------ feedback
void showError(BuildContext context, Object error) {
  final msg = error is ApiException ? error.friendly : '$error';
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Row(children: [
      const Icon(Icons.error_outline_rounded, color: Colors.white),
      const SizedBox(width: 12),
      Expanded(child: Text(msg)),
    ]),
    backgroundColor: AppColors.red,
    width: 520,
  ));
}

void showOk(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Row(children: [
      const Icon(Icons.check_circle_rounded, color: AppColors.teal),
      const SizedBox(width: 12),
      Expanded(child: Text(message)),
    ]),
    width: 520,
  ));
}

Future<bool> confirmDialog(BuildContext context,
    {required String title, required String message, String confirmLabel = 'Confirm', bool destructive = false}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierColor: AppColors.ink.withValues(alpha: 0.25),
    builder: (c) => AlertDialog(
      icon: GradientIcon(destructive ? Icons.warning_amber_rounded : Icons.help_outline_rounded,
          colors: destructive ? AppGradients.ruby : AppGradients.primary, size: 52),
      title: Text(title),
      content: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: Text(message, textAlign: TextAlign.center)),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        OutlinedButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        GradientButton(
          label: confirmLabel,
          colors: destructive ? AppGradients.ruby : AppGradients.primary,
          onPressed: () => Navigator.pop(c, true),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// Ask for a short text (e.g. a reason). Returns null when cancelled.
Future<String?> textDialog(BuildContext context,
    {required String title, required String label, String? message, bool required = true, String confirmLabel = 'Save'}) {
  final ctrl = TextEditingController();
  final formKey = GlobalKey<FormState>();
  return showDialog<String>(
    context: context,
    barrierColor: AppColors.ink.withValues(alpha: 0.25),
    builder: (c) => AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: 440,
        child: Form(
          key: formKey,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (message != null) Padding(padding: const EdgeInsets.only(bottom: 16), child: Text(message, style: const TextStyle(color: AppColors.muted))),
            TextFormField(
              controller: ctrl,
              autofocus: true,
              maxLines: 3,
              minLines: 1,
              decoration: InputDecoration(labelText: label),
              validator: (v) => required && (v == null || v.trim().isEmpty) ? 'Required' : null,
            ),
          ]),
        ),
      ),
      actions: [
        OutlinedButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
        GradientButton(
          label: confirmLabel,
          onPressed: () {
            if (formKey.currentState!.validate()) Navigator.pop(c, ctrl.text.trim());
          },
        ),
      ],
    ),
  );
}

// ------------------------------------------------------------------ glass & motion primitives
/// Frosted-glass surface.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.margin,
    this.color,
    this.radius = 22,
    this.blur = true,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final Color? color;
  final double radius;
  final bool blur;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    final surface = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? Colors.white.withValues(alpha: 0.62),
        borderRadius: r,
        border: Border.all(color: Colors.white.withValues(alpha: 0.85), width: 1.2),
      ),
      child: child,
    );
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: r,
        boxShadow: [
          BoxShadow(color: AppColors.violet.withValues(alpha: 0.07), blurRadius: 40, offset: const Offset(0, 18)),
          BoxShadow(color: AppColors.ink.withValues(alpha: 0.03), blurRadius: 6, offset: const Offset(0, 2)),
        ],
      ),
      child: ClipRRect(
        borderRadius: r,
        child: blur ? BackdropFilter(filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18), child: surface) : surface,
      ),
    );
  }
}

/// Rounded square with a gradient fill and a white icon.
class GradientIcon extends StatelessWidget {
  const GradientIcon(this.icon, {super.key, this.colors = AppGradients.primary, this.size = 40});
  final IconData icon;
  final List<Color> colors;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: AppGradients.linear(colors),
        borderRadius: BorderRadius.circular(size * 0.32),
        boxShadow: [BoxShadow(color: colors.first.withValues(alpha: 0.35), blurRadius: 14, offset: const Offset(0, 6))],
      ),
      child: Icon(icon, color: Colors.white, size: size * 0.5),
    );
  }
}

/// Primary call-to-action with a gradient, hover glow and press feedback.
class GradientButton extends StatefulWidget {
  const GradientButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
    this.colors = AppGradients.primary,
    this.dense = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool busy;
  final List<Color> colors;
  final bool dense;

  @override
  State<GradientButton> createState() => _GradientButtonState();
}

class _GradientButtonState extends State<GradientButton> {
  bool _hover = false;
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null && !widget.busy;
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() {
        _hover = false;
        _down = false;
      }),
      child: GestureDetector(
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapCancel: () => setState(() => _down = false),
        onTapUp: enabled ? (_) => setState(() => _down = false) : null,
        onTap: enabled ? widget.onPressed : null,
        child: AnimatedScale(
          scale: _down ? 0.97 : 1,
          duration: const Duration(milliseconds: 120),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: EdgeInsets.symmetric(horizontal: widget.dense ? 14 : 22, vertical: widget.dense ? 10 : 15),
            decoration: BoxDecoration(
              gradient: AppGradients.linear(enabled ? widget.colors : [AppColors.faint, AppColors.faint]),
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                if (enabled)
                  BoxShadow(
                    color: widget.colors.last.withValues(alpha: _hover ? 0.45 : 0.25),
                    blurRadius: _hover ? 24 : 14,
                    offset: Offset(0, _hover ? 10 : 6),
                  ),
              ],
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (widget.busy)
                const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              else if (widget.icon != null)
                Icon(widget.icon, color: Colors.white, size: 18),
              if (widget.busy || widget.icon != null) const SizedBox(width: 8),
              Text(widget.label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Fades and slides its child in when first shown.
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({super.key, required this.child, this.delay = Duration.zero, this.offset = 0.04});
  final Widget child;
  final Duration delay;
  final double offset;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 550));
  late final Animation<double> _a = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(widget.delay, () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _a,
      child: SlideTransition(
        position: Tween(begin: Offset(0, widget.offset), end: Offset.zero).animate(_a),
        child: widget.child,
      ),
    );
  }
}

/// Small dot that pulses (used for "live" states).
class PulsingDot extends StatefulWidget {
  const PulsingDot({super.key, required this.color, this.size = 8});
  final Color color;
  final double size;

  @override
  State<PulsingDot> createState() => _PulsingDotState();
}

class _PulsingDotState extends State<PulsingDot> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return SizedBox(
      width: s * 2.4,
      height: s * 2.4,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => Stack(alignment: Alignment.center, children: [
          Container(
            width: s * (1 + 1.4 * _c.value),
            height: s * (1 + 1.4 * _c.value),
            decoration: BoxDecoration(shape: BoxShape.circle, color: widget.color.withValues(alpha: 0.45 * (1 - _c.value))),
          ),
          Container(width: s, height: s, decoration: BoxDecoration(shape: BoxShape.circle, color: widget.color)),
        ]),
      ),
    );
  }
}

/// Counts up to the number inside a string like "$12,400.50", "42" or "3 / 10".
class AnimatedValueText extends StatelessWidget {
  const AnimatedValueText(this.value, {super.key, this.style});
  final String value;
  final TextStyle? style;

  static final _re = RegExp(r'^(-?\$?)([\d,]+)(\.\d+)?(.*)$');

  @override
  Widget build(BuildContext context) {
    final m = _re.firstMatch(value);
    if (m == null) return Text(value, style: style, maxLines: 1, overflow: TextOverflow.ellipsis);
    final prefix = m.group(1) ?? '';
    final decimals = (m.group(3) ?? '').length > 1 ? m.group(3)!.length - 1 : 0;
    final suffix = m.group(4) ?? '';
    final target = double.tryParse('${m.group(2)!.replaceAll(',', '')}${m.group(3) ?? ''}') ?? 0;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: target),
      duration: const Duration(milliseconds: 1100),
      curve: Curves.easeOutExpo,
      builder: (context, v, _) {
        final whole = v.truncate().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (x) => ',');
        final frac = decimals > 0 ? '.${((v - v.truncate()) * 100).round().clamp(0, 99).toString().padLeft(decimals, '0')}' : '';
        return Text('$prefix$whole$frac$suffix', style: style, maxLines: 1, overflow: TextOverflow.ellipsis);
      },
    );
  }
}

// ------------------------------------------------------------------ layout
class PageHeader extends StatelessWidget {
  const PageHeader({super.key, required this.title, this.subtitle, this.actions = const []});
  final String title;
  final String? subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return FadeSlideIn(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 24),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: 14,
          spacing: 14,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                ShaderMask(
                  shaderCallback: (r) => AppGradients.linear(const [AppColors.ink, Color(0xFF4B3FA8)]).createShader(r),
                  child: Text(title, style: displayStyle(30, color: Colors.white)),
                ),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(subtitle!, style: const TextStyle(color: AppColors.muted, fontSize: 14.5)),
                  ),
              ]),
            ),
            Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: actions),
          ],
        ),
      ),
    );
  }
}

class SectionCard extends StatelessWidget {
  const SectionCard({super.key, this.title, required this.child, this.trailing, this.padding = const EdgeInsets.all(22)});
  final String? title;
  final Widget child;
  final Widget? trailing;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return FadeSlideIn(
      delay: const Duration(milliseconds: 120),
      child: GlassCard(
        margin: const EdgeInsets.only(bottom: 20),
        padding: padding,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Row(children: [
                Container(
                  width: 4,
                  height: 18,
                  decoration: BoxDecoration(gradient: AppGradients.linear(AppGradients.primary), borderRadius: BorderRadius.circular(4)),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(title!, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800))),
                if (trailing != null) trailing!,
              ]),
            ),
          child,
        ]),
      ),
    );
  }
}

class StatCard extends StatefulWidget {
  const StatCard({super.key, required this.label, required this.value, this.icon, this.color, this.hint, this.onTap, this.gradient});
  final String label;
  final String value;
  final IconData? icon;
  final Color? color;
  final String? hint;
  final VoidCallback? onTap;
  final List<Color>? gradient;

  @override
  State<StatCard> createState() => _StatCardState();
}

class _StatCardState extends State<StatCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final g = widget.gradient ?? AppGradients.forColor(widget.color) ?? AppGradients.forKey(widget.label);
    return FadeSlideIn(
      offset: 0.08,
      child: MouseRegion(
        cursor: widget.onTap != null ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            width: 236,
            transform: Matrix4.translationValues(0, _hover ? -6 : 0, 0),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                  color: g.last.withValues(alpha: _hover ? 0.28 : 0.08),
                  blurRadius: _hover ? 36 : 24,
                  offset: Offset(0, _hover ? 18 : 10),
                ),
              ],
            ),
            child: GlassCard(
              blur: false,
              color: Colors.white.withValues(alpha: _hover ? 0.9 : 0.7),
              padding: const EdgeInsets.all(18),
              child: Stack(children: [
                // Soft color wash in the corner
                Positioned(
                  right: -30,
                  top: -30,
                  child: Container(
                    width: 110,
                    height: 110,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(colors: [g.first.withValues(alpha: 0.18), g.first.withValues(alpha: 0)]),
                    ),
                  ),
                ),
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    if (widget.icon != null) GradientIcon(widget.icon!, colors: g, size: 38),
                    if (widget.icon != null) const SizedBox(width: 10),
                    Expanded(
                      child: Text(widget.label,
                          style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600, fontSize: 13),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis),
                    ),
                    if (widget.onTap != null)
                      AnimatedOpacity(
                        opacity: _hover ? 1 : 0,
                        duration: const Duration(milliseconds: 200),
                        child: Icon(Icons.arrow_outward_rounded, size: 18, color: g.last),
                      ),
                  ]),
                  const SizedBox(height: 16),
                  AnimatedValueText(widget.value, style: displayStyle(26)),
                  if (widget.hint != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(widget.hint!, style: const TextStyle(color: AppColors.muted, fontSize: 12), maxLines: 2, overflow: TextOverflow.ellipsis),
                    ),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key, this.label});
  final String status;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final c = statusColor(status, Theme.of(context).colorScheme);
    final live = status == 'active';
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 4, 12, 4),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: c.withValues(alpha: 0.25)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        live
            ? PulsingDot(color: c, size: 7)
            : Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Container(width: 7, height: 7, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
              ),
        const SizedBox(width: 4),
        Text(label ?? (live ? 'Live' : humanize(status)), style: TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

/// Label/value rows for detail panels.
class InfoRow extends StatelessWidget {
  const InfoRow(this.label, this.value, {super.key, this.valueWidget});
  final String label;
  final String? value;
  final Widget? valueWidget;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 170, child: Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 13.5))),
        Expanded(child: valueWidget ?? SelectableText(value ?? '—', style: const TextStyle(fontWeight: FontWeight.w600))),
      ]),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState(this.message, {super.key, this.icon = Icons.inbox_outlined});
  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36),
      child: Column(children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(shape: BoxShape.circle, gradient: AppGradients.linear([
            AppColors.violet.withValues(alpha: 0.12),
            AppColors.pink.withValues(alpha: 0.12),
          ])),
          child: Icon(icon, size: 30, color: AppColors.violet),
        ),
        const SizedBox(height: 12),
        Text(message, style: const TextStyle(color: AppColors.muted), textAlign: TextAlign.center),
      ]),
    );
  }
}

class ErrorView extends StatelessWidget {
  const ErrorView(this.error, {super.key, this.onRetry});
  final Object error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: GlassCard(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const GradientIcon(Icons.cloud_off_rounded, colors: AppGradients.ruby, size: 52),
            const SizedBox(height: 14),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Text(error is ApiException ? (error as ApiException).friendly : '$error', textAlign: TextAlign.center),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              GradientButton(onPressed: onRetry, icon: Icons.refresh_rounded, label: 'Try again'),
            ],
          ]),
        ),
      ),
    );
  }
}

/// Loads data with a shimmer skeleton, error + retry, and gives the builder a reload callback.
class Loader<T> extends StatefulWidget {
  const Loader({super.key, required this.load, required this.builder});
  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data, Future<void> Function() reload) builder;

  @override
  State<Loader<T>> createState() => LoaderState<T>();
}

class LoaderState<T> extends State<Loader<T>> {
  T? _data;
  Object? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    reload();
  }

  Future<void> reload() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = await widget.load();
      if (!mounted) return;
      setState(() {
        _data = d;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null && _data == null) return ErrorView(_error!, onRetry: reload);
    if (_data == null) return const _Skeleton();
    return Stack(children: [
      widget.builder(context, _data as T, reload),
      if (_loading)
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: const LinearProgressIndicator(minHeight: 3, backgroundColor: Colors.transparent),
          ),
        ),
    ]);
  }
}

/// Animated placeholder shown while data loads.
class _Skeleton extends StatefulWidget {
  const _Skeleton();

  @override
  State<_Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<_Skeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget bar(double w, double h) => AnimatedBuilder(
          animation: _c,
          builder: (context, _) => Container(
            width: w,
            height: h,
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              gradient: LinearGradient(
                begin: Alignment(-1 + 3 * _c.value - 1, 0),
                end: Alignment(1 + 3 * _c.value - 1, 0),
                colors: [
                  Colors.white.withValues(alpha: 0.5),
                  AppColors.violet.withValues(alpha: 0.10),
                  Colors.white.withValues(alpha: 0.5),
                ],
              ),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 12, children: [bar(220, 110), bar(220, 110), bar(220, 110)]),
        const SizedBox(height: 8),
        bar(double.infinity, 44),
        bar(double.infinity, 44),
        bar(double.infinity, 44),
      ]),
    );
  }
}

class Pager extends StatelessWidget {
  const Pager({super.key, required this.page, required this.totalPages, required this.total, required this.onPage});
  final int page;
  final int totalPages;
  final int total;
  final ValueChanged<int> onPage;

  @override
  Widget build(BuildContext context) {
    final pages = totalPages < 1 ? 1 : totalPages;
    Widget btn(IconData icon, VoidCallback? onTap) => Material(
          color: Colors.white.withValues(alpha: onTap == null ? 0.3 : 0.85),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: const BorderSide(color: AppColors.line)),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onTap,
            child: Padding(padding: const EdgeInsets.all(6), child: Icon(icon, size: 20, color: onTap == null ? AppColors.faint : AppColors.ink)),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
        Text('$total total', style: const TextStyle(color: AppColors.muted, fontSize: 13)),
        const SizedBox(width: 14),
        btn(Icons.chevron_left_rounded, page > 1 ? () => onPage(page - 1) : null),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text('$page / $pages', style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
        btn(Icons.chevron_right_rounded, page < pages ? () => onPage(page + 1) : null),
      ]),
    );
  }
}

/// A compact, horizontally scrollable table with hover highlight.
class SimpleTable extends StatelessWidget {
  const SimpleTable({super.key, required this.columns, required this.rows, this.onTap, this.emptyMessage = 'Nothing here yet'});
  final List<String> columns;
  final List<List<Widget>> rows;
  final void Function(int index)? onTap;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return EmptyState(emptyMessage);
    return LayoutBuilder(builder: (context, constraints) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: constraints.maxWidth),
          child: DataTable(
            showCheckboxColumn: false,
            headingRowHeight: 44,
            dataRowMinHeight: 54,
            dataRowMaxHeight: 68,
            horizontalMargin: 16,
            columnSpacing: 28,
            dividerThickness: 0.6,
            headingTextStyle: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.faint, fontSize: 11.5, letterSpacing: 0.8),
            dataTextStyle: const TextStyle(color: AppColors.ink, fontSize: 13.5),
            dataRowColor: WidgetStateProperty.resolveWith((s) =>
                s.contains(WidgetState.hovered) ? AppColors.violet.withValues(alpha: 0.06) : Colors.transparent),
            columns: columns.map((c) => DataColumn(label: Text(c.toUpperCase()))).toList(),
            rows: [
              for (var i = 0; i < rows.length; i++)
                DataRow(
                  onSelectChanged: onTap == null ? null : (_) => onTap!(i),
                  cells: rows[i].map((w) => DataCell(w)).toList(),
                ),
            ],
          ),
        ),
      );
    });
  }
}

/// Search box + filter dropdown row used above lists.
class FilterBar extends StatelessWidget {
  const FilterBar({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => FadeSlideIn(
        delay: const Duration(milliseconds: 60),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: children),
        ),
      );
}

/// Shared look for every filter control: same height, radius, border and padding.
const double kFilterHeight = 44;

class _FilterShell extends StatefulWidget {
  const _FilterShell({required this.child, required this.width, this.focused = false});
  final Widget child;
  final double width;
  final bool focused;

  @override
  State<_FilterShell> createState() => _FilterShellState();
}

class _FilterShellState extends State<_FilterShell> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final active = widget.focused || _hover;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: widget.width,
        height: kFilterHeight,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: active ? 0.95 : 0.8),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: widget.focused ? AppColors.violet : (_hover ? AppColors.violet.withValues(alpha: 0.35) : AppColors.line),
            width: widget.focused ? 1.4 : 1,
          ),
          boxShadow: widget.focused ? [BoxShadow(color: AppColors.violet.withValues(alpha: 0.12), blurRadius: 12, offset: const Offset(0, 4))] : null,
        ),
        child: widget.child,
      ),
    );
  }
}

class SearchBox extends StatefulWidget {
  const SearchBox({super.key, required this.onSearch, this.hint = 'Search', this.width = 280});
  final ValueChanged<String> onSearch;
  final String hint;
  final double width;

  @override
  State<SearchBox> createState() => _SearchBoxState();
}

class _SearchBoxState extends State<SearchBox> {
  final _ctrl = TextEditingController();
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
    _ctrl.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _FilterShell(
      width: widget.width,
      focused: _focus.hasFocus,
      child: Row(children: [
        Icon(Icons.search_rounded, size: 18, color: _focus.hasFocus ? AppColors.violet : AppColors.muted),
        const SizedBox(width: 8),
        Expanded(
          child: TextField(
            controller: _ctrl,
            focusNode: _focus,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              isCollapsed: true,
              isDense: true,
              filled: false,
              contentPadding: EdgeInsets.zero,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              disabledBorder: InputBorder.none,
              hintText: widget.hint,
              hintStyle: const TextStyle(fontSize: 13.5, color: AppColors.faint, fontWeight: FontWeight.w500),
            ),
            onSubmitted: (v) => widget.onSearch(v.trim()),
          ),
        ),
        if (_ctrl.text.isNotEmpty)
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () {
              _ctrl.clear();
              widget.onSearch('');
            },
            child: const Padding(padding: EdgeInsets.all(4), child: Icon(Icons.close_rounded, size: 16, color: AppColors.muted)),
          ),
      ]),
    );
  }
}

/// Dropdown filter with an "All" option (value null). The label sits inside the pill.
class FilterDropdown extends StatelessWidget {
  const FilterDropdown({super.key, required this.label, required this.value, required this.options, required this.onChanged, this.width = 220});
  final String label;
  final String? value;
  final Map<String, String> options;
  final ValueChanged<String?> onChanged;
  final double width;

  @override
  Widget build(BuildContext context) {
    final selected = value != null;
    return _FilterShell(
      width: width,
      focused: selected,
      child: Row(children: [
        Text('$label:', style: const TextStyle(fontSize: 13, color: AppColors.muted, fontWeight: FontWeight.w500)),
        const SizedBox(width: 6),
        Expanded(
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String?>(
              isExpanded: true,
              isDense: true,
              value: value,
              borderRadius: BorderRadius.circular(16),
              dropdownColor: Colors.white,
              icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: AppColors.muted),
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: selected ? AppColors.violet : AppColors.ink),
              items: [
                const DropdownMenuItem<String?>(value: null, child: Text('All', overflow: TextOverflow.ellipsis)),
                ...options.entries.map((e) => DropdownMenuItem<String?>(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis))),
              ],
              onChanged: onChanged,
            ),
          ),
        ),
      ]),
    );
  }
}

/// Gradient progress bar (e.g. winner slots filled).
class GradientProgress extends StatelessWidget {
  const GradientProgress({super.key, required this.value, this.colors = AppGradients.primary, this.height = 8});
  final double value;
  final List<Color> colors;
  final double height;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      return Container(
        height: height,
        decoration: BoxDecoration(color: AppColors.violet.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(height)),
        alignment: Alignment.centerLeft,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: value.clamp(0, 1).toDouble()),
          duration: const Duration(milliseconds: 900),
          curve: Curves.easeOutCubic,
          builder: (context, v, _) => Container(
            width: c.maxWidth * v,
            height: height,
            decoration: BoxDecoration(
              gradient: AppGradients.linear(colors),
              borderRadius: BorderRadius.circular(height),
              boxShadow: [BoxShadow(color: colors.last.withValues(alpha: 0.35), blurRadius: 8, offset: const Offset(0, 2))],
            ),
          ),
        ),
      );
    });
  }
}
