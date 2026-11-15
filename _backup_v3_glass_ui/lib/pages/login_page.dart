import 'package:flutter/material.dart';

import '../api.dart';
import '../theme.dart';
import '../widgets.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _busy = false;
  bool _obscure = true;
  String? _error;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await api.login(_email.text.trim(), _password.text);
    } catch (e) {
      if (mounted) setState(() => _error = e is ApiException ? e.friendly : '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.of(context).size.width >= 1000;
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: wide ? 1080 : 460),
            child: FadeSlideIn(
              child: GlassCard(
                radius: 32,
                padding: const EdgeInsets.all(14),
                child: wide
                    ? SizedBox(
                        height: 660,
                        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          const Expanded(flex: 11, child: _ArtPanel()),
                          Expanded(flex: 10, child: _formPanel()),
                        ]),
                      )
                    : _formPanel(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _formPanel() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 44),
      child: Center(
        child: Form(
        key: _form,
        child: AutofillGroup(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Align(alignment: Alignment.centerLeft, child: GradientIcon(Icons.location_on_rounded, size: 52, colors: AppGradients.hero)),
            const SizedBox(height: 24),
            Text('Welcome back', style: displayStyle(32)),
            const SizedBox(height: 8),
            const Text('Sign in to run events, reward members and keep every cent in balance.', style: TextStyle(color: AppColors.muted, height: 1.5)),
            const SizedBox(height: 32),
            TextFormField(
              controller: _email,
              decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.alternate_email_rounded)),
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.username, AutofillHints.email],
              validator: (v) => v == null || !v.contains('@') ? 'Enter your email' : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _password,
              obscureText: _obscure,
              autofillHints: const [AutofillHints.password],
              decoration: InputDecoration(
                labelText: 'Password',
                prefixIcon: const Icon(Icons.lock_outline_rounded),
                suffixIcon: IconButton(
                  icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
              validator: (v) => v == null || v.isEmpty ? 'Enter your password' : null,
              onFieldSubmitted: (_) => _submit(),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 250),
              child: _error == null
                  ? const SizedBox(height: 0)
                  : Container(
                      margin: const EdgeInsets.only(top: 14),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: AppColors.red.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(12)),
                      child: Row(children: [
                        const Icon(Icons.error_outline_rounded, color: AppColors.red, size: 20),
                        const SizedBox(width: 10),
                        Expanded(child: Text(_error!, style: const TextStyle(color: AppColors.red))),
                      ]),
                    ),
            ),
            const SizedBox(height: 26),
            SizedBox(
              height: 54,
              child: GradientButton(
                label: _busy ? 'Signing in…' : 'Sign in',
                icon: Icons.arrow_forward_rounded,
                busy: _busy,
                onPressed: _submit,
              ),
            ),
            const SizedBox(height: 20),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.shield_outlined, size: 14, color: AppColors.faint),
              const SizedBox(width: 6),
              Text('Secured connection · ${Api.baseUrl}', style: const TextStyle(color: AppColors.faint, fontSize: 12)),
            ]),
          ]),
        ),
      ),
      ),
    );
  }
}

/// Gradient showcase panel on the left of the login card.
class _ArtPanel extends StatelessWidget {
  const _ArtPanel();

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Container(
        decoration: BoxDecoration(gradient: AppGradients.linear(AppGradients.hero)),
        child: Stack(children: [
          Positioned(top: -80, right: -60, child: _ring(260, 0.18)),
          Positioned(bottom: -100, left: -40, child: _ring(300, 0.14)),
          Positioned(top: 140, left: 220, child: _ring(90, 0.22)),
          Padding(
            padding: const EdgeInsets.all(40),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(30)),
                child: const Row(mainAxisSize: MainAxisSize.min, children: [
                  PulsingDot(color: Colors.white, size: 6),
                  SizedBox(width: 4),
                  Text('UNTAXPOINT ADMIN', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 11, letterSpacing: 1.4)),
                ]),
              ),
              const SizedBox(height: 40),
              Text('Drop a pin.\nSet a prize.\nReward the first.', style: displayStyle(40, color: Colors.white)),
              const SizedBox(height: 16),
              Text('Location-based events with automatic, to-the-cent payouts.',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 15, height: 1.5)),
              const Spacer(),
              const Wrap(spacing: 12, runSpacing: 12, children: [
                _Bubble(icon: Icons.place_rounded, title: 'Geo-verified', subtitle: 'Entries checked on the server'),
                _Bubble(icon: Icons.bolt_rounded, title: 'Auto payouts', subtitle: 'Winners paid at end time'),
                _Bubble(icon: Icons.verified_rounded, title: 'Balanced books', subtitle: 'Every cent in the ledger'),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _ring(double size, double alpha) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white.withValues(alpha: alpha), width: 22)),
      );
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.icon, required this.title, required this.subtitle});
  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 170,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: Colors.white),
        const SizedBox(height: 8),
        Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
        const SizedBox(height: 2),
        Text(subtitle, style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 12)),
      ]),
    );
  }
}

Future<void> showChangePasswordDialog(BuildContext context) async {
  final current = TextEditingController();
  final next = TextEditingController();
  final form = GlobalKey<FormState>();
  await showDialog<void>(
    context: context,
    barrierColor: AppColors.ink.withValues(alpha: 0.25),
    builder: (c) => AlertDialog(
      icon: const GradientIcon(Icons.key_rounded, size: 52),
      title: const Text('Change password'),
      content: SizedBox(
        width: 400,
        child: Form(
          key: form,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextFormField(controller: current, obscureText: true, decoration: const InputDecoration(labelText: 'Current password'),
                validator: (v) => v == null || v.isEmpty ? 'Required' : null),
            const SizedBox(height: 14),
            TextFormField(controller: next, obscureText: true, decoration: const InputDecoration(labelText: 'New password (min 10 characters)'),
                validator: (v) => v == null || v.length < 10 ? 'At least 10 characters' : null),
          ]),
        ),
      ),
      actions: [
        OutlinedButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
        GradientButton(
          label: 'Change password',
          onPressed: () async {
            if (!form.currentState!.validate()) return;
            try {
              await api.post('/auth/change-password', {'currentPassword': current.text, 'newPassword': next.text});
              if (c.mounted) Navigator.pop(c);
              if (context.mounted) showOk(context, 'Password changed. Other sessions were signed out.');
            } catch (e) {
              if (c.mounted) showError(c, e);
            }
          },
        ),
      ],
    ),
  );
}
