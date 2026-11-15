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
      const Icon(Icons.check_circle_rounded, color: Color(0xFF34D399)),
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
    barrierColor: AppColors.ink.withValues(alpha: 0.4),
    builder: (c) => AlertDialog(
      icon: GradientIcon(destructive ? Icons.warning_amber_rounded : Icons.help_outline_rounded,
          colors: destructive ? AppGradients.ruby : AppGradients.primary, size: 44),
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
    barrierColor: AppColors.ink.withValues(alpha: 0.4),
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

// ------------------------------------------------------------------ surfaces & primitives
/// Card surface: white, hairline border, very light shadow.
/// (Name kept from the earlier glass design so every screen uses the new look.)
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.margin,
    this.color,
    this.radius = 10,
    this.blur = false,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final Color? color;
  final double radius;
  final bool blur; // unused, kept for compatibility

  @override
  Widget build(BuildContext context) {
    final c = color;
    return Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        // Translucent colours from the old design become solid white.
        color: c == null || c.a < 1 ? Colors.white : c,
        borderRadius: BorderRadius.circular(radius > 12 ? 12 : radius),
        border: Border.all(color: AppColors.line),
        boxShadow: const [BoxShadow(color: Color(0x0A111827), blurRadius: 2, offset: Offset(0, 1))],
      ),
      child: child,
    );
  }
}

/// Small rounded square with a tinted background and a coloured icon.
class GradientIcon extends StatelessWidget {
  const GradientIcon(this.icon, {super.key, this.colors = AppGradients.primary, this.size = 40});
  final IconData icon;
  final List<Color> colors;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = colors.first;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(size * 0.22),
      ),
      child: Icon(icon, color: c, size: size * 0.5),
    );
  }
}

/// Primary button: solid accent colour, subtle hover.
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

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null && !widget.busy;
    final base = widget.colors.first;
    final bg = !enabled ? AppColors.line : (_hover ? Color.lerp(base, Colors.black, 0.12)! : base);
    final fg = enabled ? Colors.white : AppColors.faint;
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: enabled ? widget.onPressed : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: EdgeInsets.symmetric(horizontal: widget.dense ? 12 : 18, vertical: widget.dense ? 9 : 13),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
          child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
            if (widget.busy)
              SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: fg))
            else if (widget.icon != null)
              Icon(widget.icon, color: fg, size: 17),
            if (widget.busy || widget.icon != null) const SizedBox(width: 8),
            Text(widget.label, style: TextStyle(color: fg, fontWeight: FontWeight.w600, fontSize: widget.dense ? 13 : 14)),
          ]),
        ),
      ),
    );
  }
}

/// Short, quiet fade-in when content first appears.
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({super.key, required this.child, this.delay = Duration.zero, this.offset = 0.04});
  final Widget child;
  final Duration delay; // ignored: content appears together
  final double offset; // ignored: no sliding

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 180))..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(opacity: _c, child: widget.child);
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

/// Shows a value such as "$12,400.50". (Kept as a widget; no count-up animation.)
class AnimatedValueText extends StatelessWidget {
  const AnimatedValueText(this.value, {super.key, this.style});
  final String value;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Text(value, style: style, maxLines: 1, overflow: TextOverflow.ellipsis);
}

// ------------------------------------------------------------------ layout
class PageHeader extends StatelessWidget {
  const PageHeader({super.key, required this.title, this.subtitle, this.actions = const []});
  final String title;
  final String? subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: 12,
        spacing: 12,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(title, style: displayStyle(22)),
              if (subtitle != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(subtitle!, style: const TextStyle(color: AppColors.muted, fontSize: 13.5)),
                ),
            ]),
          ),
          Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: actions),
        ],
      ),
    );
  }
}

class SectionCard extends StatelessWidget {
  const SectionCard({super.key, this.title, required this.child, this.trailing, this.padding = const EdgeInsets.all(20)});
  final String? title;
  final Widget child;
  final Widget? trailing;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      margin: const EdgeInsets.only(bottom: 16),
      padding: padding,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (title != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(children: [
              Expanded(child: Text(title!, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.ink))),
              if (trailing != null) trailing!,
            ]),
          ),
        child,
      ]),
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
    final g = widget.gradient ?? AppGradients.forColor(widget.color) ?? AppGradients.primary;
    final clickable = widget.onTap != null;
    return MouseRegion(
      cursor: clickable ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          width: 236,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: clickable && _hover ? const Color(0xFFC7CBD3) : AppColors.line),
            boxShadow: const [BoxShadow(color: Color(0x0A111827), blurRadius: 2, offset: Offset(0, 1))],
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text(widget.label,
                    style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w500, fontSize: 13),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis),
              ),
              if (widget.icon != null) Icon(widget.icon, size: 18, color: g.first),
            ]),
            const SizedBox(height: 10),
            AnimatedValueText(widget.value, style: displayStyle(24)),
            if (widget.hint != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(widget.hint!, style: const TextStyle(color: AppColors.muted, fontSize: 12), maxLines: 2, overflow: TextOverflow.ellipsis),
              ),
            if (clickable)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text('View details →',
                    style: TextStyle(color: _hover ? AppColors.violet : AppColors.faint, fontSize: 12, fontWeight: FontWeight.w600)),
              ),
          ]),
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(6)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 6, height: 6, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(label ?? (live ? 'Live' : humanize(status)), style: TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.w600)),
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
          padding: const EdgeInsets.all(14),
          decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.subtle),
          child: Icon(icon, size: 26, color: AppColors.faint),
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
            const GradientIcon(Icons.cloud_off_rounded, colors: AppGradients.ruby, size: 44),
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
              borderRadius: BorderRadius.circular(8),
              gradient: LinearGradient(
                begin: Alignment(-1 + 3 * _c.value - 1, 0),
                end: Alignment(1 + 3 * _c.value - 1, 0),
                colors: const [Color(0xFFECEEF1), Color(0xFFF6F7F9), Color(0xFFECEEF1)],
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
          color: onTap == null ? AppColors.bg : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6), side: const BorderSide(color: AppColors.line)),
          child: InkWell(
            borderRadius: BorderRadius.circular(6),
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
          child: Text('Page $page of $pages', style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13)),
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
            headingRowHeight: 40,
            dataRowMinHeight: 48,
            dataRowMaxHeight: 64,
            horizontalMargin: 16,
            columnSpacing: 28,
            dividerThickness: 1,
            headingRowColor: const WidgetStatePropertyAll(Color(0xFFF9FAFB)),
            headingTextStyle: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.muted, fontSize: 11.5, letterSpacing: 0.4),
            dataTextStyle: const TextStyle(color: AppColors.ink, fontSize: 13.5),
            dataRowColor: WidgetStateProperty.resolveWith((s) =>
                s.contains(WidgetState.hovered) ? const Color(0xFFF9FAFB) : Colors.white),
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
const double kFilterHeight = 40;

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
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: widget.focused ? AppColors.violet : (active ? const Color(0xFFB8BDC7) : const Color(0xFFD1D5DB)),
            width: widget.focused ? 1.4 : 1,
          ),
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
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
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
              borderRadius: BorderRadius.circular(8),
              dropdownColor: Colors.white,
              icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: AppColors.muted),
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: selected ? AppColors.violet : AppColors.ink),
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
  const GradientProgress({super.key, required this.value, this.colors = AppGradients.primary, this.height = 6});
  final double value;
  final List<Color> colors;
  final double height;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      return Container(
        height: height,
        decoration: BoxDecoration(color: AppColors.subtle, borderRadius: BorderRadius.circular(height)),
        alignment: Alignment.centerLeft,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: value.clamp(0, 1).toDouble()),
          duration: const Duration(milliseconds: 900),
          curve: Curves.easeOutCubic,
          builder: (context, v, _) => Container(
            width: c.maxWidth * v,
            height: height,
            decoration: BoxDecoration(color: colors.first, borderRadius: BorderRadius.circular(height)),
          ),
        ),
      );
    });
  }
}
