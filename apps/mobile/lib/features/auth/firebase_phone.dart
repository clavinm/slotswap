import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../core/networking/api_failure.dart';
import '../../firebase_options.dart';

class FirebasePhoneChallenge {
  const FirebasePhoneChallenge._(
    this.auth,
    this.verificationId,
    this.automatic,
  );

  final FirebaseAuth auth;
  final String? verificationId;
  final PhoneAuthCredential? automatic;

  static Future<FirebasePhoneChallenge> send(
    String phone,
    String project,
    void Function(FirebasePhoneChallenge) onAutoVerified,
  ) async {
    final FirebaseApp app;
    try {
      app = await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    } on FirebaseException {
      throw const ApiFailure(
        ApiFailureKind.unavailable,
        code: 'FIREBASE_APP_NOT_CONFIGURED',
      );
    }
    if (app.options.projectId != project) {
      throw const ApiFailure(
        ApiFailureKind.unavailable,
        code: 'FIREBASE_APP_NOT_CONFIGURED',
      );
    }

    final auth = FirebaseAuth.instanceFor(app: app);
    final result = Completer<FirebasePhoneChallenge>();
    void complete(FirebasePhoneChallenge challenge) {
      if (!result.isCompleted) result.complete(challenge);
    }

    void fail(Object error, StackTrace stack) {
      if (!result.isCompleted) result.completeError(error, stack);
    }

    unawaited(
      auth
          .verifyPhoneNumber(
            phoneNumber: phone,
            timeout: const Duration(seconds: 45),
            verificationCompleted: (credential) {
              final challenge = FirebasePhoneChallenge._(
                auth,
                null,
                credential,
              );
              if (result.isCompleted) {
                onAutoVerified(challenge);
              } else {
                complete(challenge);
              }
            },
            verificationFailed: (error) => fail(error, StackTrace.current),
            codeSent: (id, _) =>
                complete(FirebasePhoneChallenge._(auth, id, null)),
            codeAutoRetrievalTimeout: (id) =>
                complete(FirebasePhoneChallenge._(auth, id, null)),
          )
          .catchError(fail),
    );
    return result.future.timeout(const Duration(seconds: 90));
  }

  Future<String> idToken(String code) async {
    final credential =
        automatic ??
        PhoneAuthProvider.credential(
          verificationId: verificationId!,
          smsCode: code,
        );
    try {
      final response = await auth.signInWithCredential(credential);
      final token = await response.user?.getIdToken();
      if (token == null) throw const ApiFailure(ApiFailureKind.signIn);
      return token;
    } finally {
      await auth.signOut();
    }
  }
}
