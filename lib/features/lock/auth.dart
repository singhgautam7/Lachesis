import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

/// Why the last [authenticate] failed, in plain words. Null when the user simply cancelled.
String? authFailureMessage;

/// Replaced in tests.
Future<bool> Function(String reason)? authOverride;

const _noLock = 'Set a screen lock (PIN, pattern or fingerprint) in your phone settings first.';

/// Asks for the phone's fingerprint, face, PIN, pattern or password. The one place that
/// talks to the system prompt: the app lock and every tracker lock use it. Never throws.
/// When it returns false, [authFailureMessage] says why (null means the user cancelled).
Future<bool> authenticate(String reason) async {
  authFailureMessage = null;
  final o = authOverride;
  if (o != null) return o(reason);
  try {
    final auth = LocalAuthentication();
    if (!await auth.isDeviceSupported()) {
      authFailureMessage = _noLock;
      return false;
    }
    return await auth.authenticate(
      localizedReason: reason,
      options: const AuthenticationOptions(stickyAuth: true),
    );
  } on PlatformException catch (e) {
    authFailureMessage = switch (e.code) {
      'NotAvailable' || 'PasscodeNotSet' || 'NotEnrolled' => _noLock,
      'LockedOut' || 'PermanentlyLockedOut' => 'Too many tries. Wait a moment, then try again.',
      _ => "Couldn't check your lock. Try again.",
    };
    return false;
  } catch (_) {
    authFailureMessage = "Couldn't check your lock. Try again.";
    return false;
  }
}
