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
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Container(
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: AppColors.violet, borderRadius: BorderRadius.circular(8)),
                  child: const Text('U', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 18)),
                ),
                const SizedBox(width: 10),
                Text('UNTAXPOINT', style: displayStyle(18).copyWith(letterSpacing: 0.6)),
              ]),
              const SizedBox(height: 24),
              GlassCard(child: _formPanel()),
              const SizedBox(height: 16),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Icons.lock_outline_rounded, size: 13, color: AppColors.faint),
                const SizedBox(width: 6),
                Flexible(
                  child: Text('Secure admin access · ${Api.baseUrl}',
                      style: const TextStyle(color: AppColors.faint, fontSize: 12), overflow: TextOverflow.ellipsis),
                ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _formPanel() {
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Center(
        child: Form(
        key: _form,
        child: AutofillGroup(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Sign in', style: displayStyle(20)),
            const SizedBox(height: 6),
            const Text('Use your admin email and password.', style: TextStyle(color: AppColors.muted, fontSize: 13.5)),
            const SizedBox(height: 24),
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
                      decoration: BoxDecoration(
                        color: AppColors.red.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.red.withValues(alpha: 0.25)),
                      ),
                      child: Row(children: [
                        const Icon(Icons.error_outline_rounded, color: AppColors.red, size: 20),
                        const SizedBox(width: 10),
                        Expanded(child: Text(_error!, style: const TextStyle(color: AppColors.red))),
                      ]),
                    ),
            ),
            const SizedBox(height: 22),
            GradientButton(
              label: _busy ? 'Signing in…' : 'Sign in',
              busy: _busy,
              onPressed: _submit,
            ),
          ]),
        ),
      ),
      ),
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
      icon: const GradientIcon(Icons.key_rounded, size: 44),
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
