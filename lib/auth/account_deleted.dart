import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Leaves the signed-in desk after the server deleted this account.
///
/// Each auth host overrides this: it drops the saved sign-in on this computer
/// and returns to sign-in or the account list. Null outside a signed-in host.
final accountDeletedProvider = Provider<Future<void> Function()?>(
  (ref) => null,
);
