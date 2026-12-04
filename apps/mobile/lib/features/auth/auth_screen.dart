import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/networking/api_failure.dart';
import '../../shared/design.dart';
import 'auth_session.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({
    super.key,
    this.registration = false,
    this.returnToCaller = false,
  });
  final bool registration, returnToCaller;

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final form = GlobalKey<FormState>();
  final email = TextEditingController();
  final password = TextEditingController();
  final name = TextEditingController();
  bool visible = false;
  bool busy = false;
  String? message;

  late bool registration = widget.registration;

  void _exit(String destination) {
    if (widget.returnToCaller && context.canPop()) {
      context.pop();
    } else {
      context.go(destination);
    }
  }

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (busy || !form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      message = null;
    });
    try {
      await ref
          .read(authSessionProvider.notifier)
          .authenticate(
            email.text.trim(),
            password.text,
            name: registration ? name.text.trim() : null,
          );
      if (!mounted) return;
      TextInput.finishAutofillContext(shouldSave: false);
      password.clear();
      _exit('/account');
    } on ApiFailure catch (error) {
      if (!mounted) return;
      if (error.kind == ApiFailureKind.signIn &&
          error.code != 'SESSION_NOT_ESTABLISHED' &&
          !registration) {
        password.clear();
      }
      setState(
        () => message = switch (error.kind) {
          ApiFailureKind.signIn when error.code == 'SESSION_NOT_ESTABLISHED' =>
            'SlotSwap could not open a session. Try signing in again.',
          ApiFailureKind.signIn when !registration =>
            'Email or password is incorrect.',
          ApiFailureKind.invalidInput when registration => 'Could not create this account. Check the details or sign in if you already have an account.',
          ApiFailureKind.forbidden when error.code == 'INVALID_ORIGIN' =>
            'The app and server origins do not match.',
          _ => error.message,
        },
      );
    } catch (_) {
      if (mounted) {
        setState(() => message = 'Could not complete the request. Try again.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final title = registration ? 'Create an account' : 'Sign in';
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back to account',
          onPressed: busy ? null : () => _exit('/account'),
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: AutofillGroup(
              onDisposeAction: AutofillContextAction.cancel,
              child: Form(
                key: form,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                  children: [
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Wordmark(),
                    ),
                    const SizedBox(height: 22),
                    Text(title, style: type(34, weight: 800)),
                    const SizedBox(height: 20),
                    if (registration) ...[
                      TextFormField(
                        key: const ValueKey('auth-name'),
                        controller: name,
                        enabled: !busy,
                        autofillHints: const [AutofillHints.name],
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        decoration: _field('Name', Icons.person_outline),
                        validator: (value) {
                          final text = (value ?? '').trim();
                          return text.isEmpty || text.length > 100
                              ? 'Enter a name of up to 100 characters.'
                              : null;
                        },
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextFormField(
                      key: const ValueKey('auth-email'),
                      controller: email,
                      enabled: !busy,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      textInputAction: TextInputAction.next,
                      decoration: _field('Email address', Icons.mail_outline),
                      validator: (value) =>
                          RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                              .hasMatch((value ?? '').trim())
                          ? null
                          : 'Enter a valid email address.',
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      key: const ValueKey('auth-password'),
                      controller: password,
                      enabled: !busy,
                      obscureText: !visible,
                      keyboardType: TextInputType.visiblePassword,
                      autocorrect: false,
                      enableSuggestions: false,
                      autofillHints: [
                        registration
                            ? AutofillHints.newPassword
                            : AutofillHints.password,
                      ],
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _submit(),
                      decoration: _field('Password', Icons.lock_outline)
                          .copyWith(
                            helperText: registration
                                ? 'Use 12–128 characters.'
                                : null,
                            suffixIcon: IconButton(
                              tooltip: visible
                                  ? 'Hide password'
                                  : 'Show password',
                              onPressed: busy
                                  ? null
                                  : () => setState(() => visible = !visible),
                              icon: Icon(
                                visible
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                              ),
                            ),
                          ),
                      validator: (value) {
                        final length = (value ?? '').length;
                        if (length == 0) return 'Enter your password.';
                        return registration && (length < 12 || length > 128)
                            ? 'Use 12–128 characters.'
                            : null;
                      },
                    ),
                    if (message != null) ...[
                      const SizedBox(height: 12),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          message!,
                          style: TextStyle(color: colors.error),
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    PrimaryAction(
                      busy
                          ? (registration ? 'Creating account…' : 'Signing in…')
                          : title,
                      onPressed: busy ? null : _submit,
                    ),
                    if (busy)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: LinearProgressIndicator(
                          semanticsLabel: 'Submitting authentication',
                        ),
                      ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: busy
                          ? null
                          : () {
                              password.clear();
                              if (widget.returnToCaller) {
                                setState(() {
                                  registration = !registration;
                                  message = null;
                                  visible = false;
                                });
                                return;
                              }
                              context.pushReplacement(
                                registration
                                    ? '/account/sign-in'
                                    : '/account/register',
                              );
                            },
                      child: Text(
                        registration
                            ? 'Already have an account? Sign in'
                            : 'Create an account',
                      ),
                    ),
                    TextButton(
                      onPressed: busy ? null : () => _exit('/home'),
                      child: const Text('Continue as guest'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _field(String label, IconData icon) => InputDecoration(
    labelText: label,
    prefixIcon: Icon(icon),
    filled: true,
    fillColor: Theme.of(context).colorScheme.surface,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
  );
}
