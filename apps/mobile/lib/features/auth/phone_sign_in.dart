import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/api_config.dart';
import '../../core/networking/api_failure.dart';
import '../../shared/design.dart';
import 'auth_repository.dart';
import 'auth_session.dart';
import 'firebase_phone.dart';
import 'sign_in_backdrop.dart';
import '../../shared/motion.dart';

class PhoneSignIn extends ConsumerStatefulWidget {
  const PhoneSignIn({
    super.key,
    required this.onBack,
    required this.onSignedIn,
  });

  final VoidCallback onBack, onSignedIn;

  @override
  ConsumerState<PhoneSignIn> createState() => _PhoneSignInState();
}

class _PhoneSignInState extends ConsumerState<PhoneSignIn> {
  final _form = GlobalKey<FormState>();
  final _number = TextEditingController();
  final _code = TextEditingController();
  String? _sentTo;
  FirebasePhoneChallenge? _firebase;
  String? _error;
  Timer? _timer;
  int _seconds = 0;
  bool _busy = false;
  int _attempt = 0;

  String get _phone {
    final input = _number.text.replaceAll(RegExp(r'[\s()-]'), '');
    return RegExp(r'^\d{10}$').hasMatch(input) ? '+91$input' : input;
  }

  bool get _validPhone {
    final phone = _phone;
    if (RegExp(r'^\+91[6-9]\d{9}$').hasMatch(phone)) return true;
    if (phone != '+911234567890') return false;
    final origin = ref.read(apiConfigProvider).origin;
    return (const bool.fromEnvironment('SLOTSWAP_ALLOW_DEMO_SIGN_IN') &&
            origin?.scheme == 'https') ||
        (kDebugMode &&
            const {'localhost', '127.0.0.1', '::1'}.contains(origin?.host));
  }

  @override
  void dispose() {
    _timer?.cancel();
    _number.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_seconds > 0 && _sentTo != null) return;
    if (_sentTo == null && !_form.currentState!.validate()) return;
    final phone = _sentTo ?? _phone;
    await _perform(() async {
      final attempt = ++_attempt;
      final project = await ref
          .read(authRepositoryProvider)
          .requestPhoneCode(phone);
      if (!mounted) return;
      final challenge = project == null
          ? null
          : await FirebasePhoneChallenge.send(phone, project, (automatic) {
              if (!mounted ||
                  _attempt != attempt ||
                  _sentTo != phone ||
                  _busy) {
                return;
              }
              unawaited(
                _perform(() async {
                  await _completeSignIn(phone, await automatic.idToken(''));
                }, verifying: true),
              );
            });
      if (!mounted) return;
      if (challenge?.automatic != null) {
        await _completeSignIn(phone, await challenge!.idToken(''));
        return;
      }
      _firebase = challenge;
      _code.clear();
      _timer?.cancel();
      setState(() {
        _sentTo = phone;
        _seconds = 60;
      });
      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        setState(() => _seconds--);
        if (_seconds == 0) timer.cancel();
      });
    }, verifying: false);
  }

  Future<void> _verify() async {
    final phone = _sentTo;
    if (phone == null || !_form.currentState!.validate()) return;
    await _perform(() async {
      final challenge = _firebase;
      final proof = challenge == null
          ? _code.text
          : await challenge.idToken(_code.text);
      if (mounted) await _completeSignIn(phone, proof);
    }, verifying: true);
  }

  Future<void> _completeSignIn(String phone, String proof) async {
    if (!mounted) return;
    await ref
        .read(authSessionProvider.notifier)
        .authenticatePhone(phone, proof);
    if (!mounted) return;
    _code.clear();
    _attempt++;
    widget.onSignedIn();
  }

  Future<void> _perform(
    Future<void> Function() action, {
    required bool verifying,
  }) async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on ApiFailure catch (error) {
      if (!mounted) return;
      setState(
        () => _error = switch (error.kind) {
          ApiFailureKind.invalidInput when verifying => 'That code is incorrect or expired. Check the latest text message or request a new code.',
          ApiFailureKind.rateLimited => 'Wait a minute before trying again.',
          ApiFailureKind.unavailable
              when error.code == 'FIREBASE_APP_NOT_CONFIGURED' =>
            'Firebase phone sign-in isn’t configured for this build.',
          ApiFailureKind.unavailable when error.code == 'SMS_NOT_CONFIGURED' =>
            'SMS sign-in hasn’t been set up on this server.',
          ApiFailureKind.unavailable =>
            'SMS sign-in is temporarily unavailable.',
          _ => error.message,
        },
      );
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      setState(
        () => _error = switch (error.code) {
          'invalid-verification-code' || 'session-expired' =>
            'That code is incorrect or expired. Request a new code if needed.',
          'too-many-requests' || 'quota-exceeded' =>
            'SMS requests are temporarily limited. Try again later.',
          'billing-not-enabled' =>
            'SMS delivery is unavailable for this Firebase project.',
          _ => 'Could not send or verify the code. Please try again.',
        },
      );
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not complete sign-in. Try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _editNumber() {
    _timer?.cancel();
    _code.clear();
    setState(() {
      _attempt++;
      _sentTo = null;
      _firebase = null;
      _seconds = 0;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final sentTo = _sentTo;
    final colors = Theme.of(context).colorScheme;
    return PopScope(
      canPop: sentTo == null && !_busy,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && !_busy && sentTo != null) _editNumber();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: (Festival.of(context)?.sky ?? Brand.deep),
          body: SafeArea(
            bottom: false,
            child: LayoutBuilder(
              builder: (context, bounds) {
                final compact =
                    MediaQuery.viewInsetsOf(context).bottom > 0 ||
                    sentTo != null;
                final headerHeight = (bounds.maxHeight * (compact ? .32 : .54))
                    .clamp(114.0, compact ? 215.0 : 440.0);
                return Container(
                  height: bounds.maxHeight,
                  color: colors.surface,
                  child: SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    child: Column(
                      children: [
                        SignInBackdrop(
                          height: headerHeight,
                          compact: compact,
                          verifying: sentTo != null,
                          onBack: _busy
                              ? null
                              : sentTo == null
                              ? widget.onBack
                              : _editNumber,
                        ),
                        Container(
                          width: double.infinity,
                          color:
                              (Festival.of(context)?.primary ?? Brand.strong),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: colors.surface,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(28),
                              ),
                            ),
                            child: Align(
                              alignment: Alignment.topCenter,
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 480,
                                ),
                                child: Padding(
                                  padding: EdgeInsets.fromLTRB(
                                    24,
                                    compact ? 20 : 28,
                                    24,
                                    18 + MediaQuery.paddingOf(context).bottom,
                                  ),
                                  child: _fields(context, sentTo),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _fields(BuildContext context, String? sentTo) {
    final colors = Theme.of(context).colorScheme;
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (sentTo == null) ...[
            Text('Sign in to SlotSwap', style: type(33, weight: 850)),
            const SizedBox(height: 8),
            Text(
              'Enter your mobile number to get a one-time code.',
              style: type(
                15,
                weight: 500,
                height: 1.4,
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 24),
            TextFormField(
              key: const ValueKey('auth-phone'),
              controller: _number,
              enabled: !_busy,
              keyboardType: TextInputType.phone,
              autofillHints: const [AutofillHints.telephoneNumberNational],
              textInputAction: TextInputAction.send,
              style: type(19, weight: 650, tracking: .5),
              decoration: InputDecoration(
                labelText: 'Mobile number',
                fillColor: colors.surfaceContainerLow,
                contentPadding: const EdgeInsets.symmetric(
                  vertical: 20,
                  horizontal: 14,
                ),
                prefixIconConstraints: const BoxConstraints(minWidth: 64),
                prefixIcon: Container(
                  margin: const EdgeInsets.only(right: 12),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    border: Border(
                      right: BorderSide(color: colors.outlineVariant),
                    ),
                  ),
                  child: Text(
                    '+91',
                    style: type(16, weight: 750, color: colors.onSurface),
                  ),
                ),
              ),
              validator: (_) =>
                  _validPhone ? null : 'Enter a valid Indian mobile number.',
              onFieldSubmitted: (_) => _send(),
            ),
          ] else ...[
            Text('Check your messages', style: type(31, weight: 850)),
            const SizedBox(height: 8),
            Text.rich(
              TextSpan(
                children: [
                  const TextSpan(text: 'Enter the six-digit code sent to '),
                  TextSpan(
                    text: sentTo,
                    style: type(15, weight: 800, color: colors.onSurface),
                  ),
                ],
              ),
              style: type(
                15,
                weight: 500,
                height: 1.4,
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 24),
            Stack(
              alignment: Alignment.center,
              children: [
                Opacity(
                  opacity: 0,
                  alwaysIncludeSemantics: true,
                  child: TextField(
                    key: const ValueKey('auth-sms-code'),
                    controller: _code,
                    autofocus: true,
                    enabled: !_busy,
                    keyboardType: TextInputType.number,
                    autofillHints: const [AutofillHints.oneTimeCode],
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(6),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Six-digit verification code',
                    ),
                    onChanged: (value) {
                      setState(() => _error = null);
                      if (value.length == 6) {
                        _verify();
                      }
                    },
                  ),
                ),
                IgnorePointer(
                  child: ExcludeSemantics(
                    child: Row(
                      children: [
                        for (var i = 0; i < 6; i++) ...[
                          if (i > 0) const SizedBox(width: 7),
                          Expanded(
                            child: AnimatedContainer(
                              duration: motionDuration(context, responseMotion),
                              height: 57,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: i < _code.text.length
                                    ? colors.primaryContainer
                                    : colors.surfaceContainerLow,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  width: i == _code.text.length ? 2 : 1,
                                  color: i == _code.text.length
                                      ? colors.primary
                                      : colors.outlineVariant,
                                ),
                              ),
                              child: Text(
                                i < _code.text.length ? _code.text[i] : '',
                                style: type(22, weight: 750),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Semantics(
                liveRegion: true,
                child: Text(_error!, style: TextStyle(color: colors.error)),
              ),
            ),
          const SizedBox(height: 18),
          if (sentTo == null)
            PrimaryAction(
              _busy ? 'Sending code…' : 'Continue',
              onPressed: _busy ? null : _send,
            )
          else if (_busy)
            const LinearProgressIndicator(semanticsLabel: 'Verifying code')
          else ...[
            if (_error != null && _code.text.length == 6)
              PrimaryAction('Retry verification', onPressed: _verify),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              children: [
                TextButton(
                  onPressed: _editNumber,
                  child: const Text('Change number'),
                ),
                TextButton(
                  onPressed: _seconds > 0 ? null : _send,
                  child: Text(
                    _seconds > 0 ? 'Resend in ${_seconds}s' : 'Resend code',
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
