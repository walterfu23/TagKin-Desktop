import 'package:flutter/material.dart';
import 'package:tagkin_desktop/api/api_client.dart';
import 'package:tagkin_desktop/prefs/delete_account_controller.dart';
import 'package:tagkin_desktop/widgets/selectable_scope.dart';

/// Confirms and runs account deletion. Resolves true once the server has
/// deleted the account; false when the user cancels.
Future<bool> showDeleteAccountDialog(
  BuildContext context, {
  required String? email,
  required DeleteAccountController controller,
}) async {
  final done = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _DeleteAccountDialog(email: email, controller: controller),
  );
  return done == true;
}

class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog({required this.email, required this.controller});

  final String? email;
  final DeleteAccountController controller;

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final TextEditingController _typed = TextEditingController();
  var _busy = false;
  String? _error;

  String? get _knownEmail {
    final value = widget.email?.trim() ?? '';
    return value.isEmpty ? null : value;
  }

  bool get _matches =>
      deleteAccountConfirmationMatches(widget.email, _typed.text);

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    if (_busy || !_matches) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.controller.delete(_typed.text);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      _fail(e.message);
    } on UnauthorizedException catch (e) {
      _fail(e.message);
    } catch (e) {
      _fail('$e');
    }
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final email = _knownEmail;
    return AlertDialog(
      key: const Key('delete-account-dialog'),
      title: const Text('Delete account?'),
      content: SizedBox(
        width: 440,
        child: SelectableScope(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'This permanently deletes your TagKin account now: your '
                'library, people, faces, tags, comments, corrections, '
                'credits, and sign-in. It cannot be undone.',
              ),
              const SizedBox(height: 8),
              const Text(
                'Your original photos and videos are never touched. A '
                'record of any paid credit purchase stays for accounting, '
                'with no link to you.',
              ),
              const SizedBox(height: 16),
              TextField(
                key: const Key('delete-account-confirm-field'),
                controller: _typed,
                enabled: !_busy,
                autofocus: true,
                decoration: InputDecoration(
                  border: const OutlineInputBorder(),
                  labelText: email == null
                      ? 'Type $kDeleteAccountNoEmailWord to confirm'
                      : 'Type your email to confirm',
                  helperText: email,
                ),
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _delete(),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  key: const Key('delete-account-error'),
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ],
              if (_busy) ...[
                const SizedBox(height: 12),
                const LinearProgressIndicator(key: Key('delete-account-busy')),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          key: const Key('delete-account-cancel'),
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('delete-account-confirm'),
          style: FilledButton.styleFrom(
            backgroundColor: theme.colorScheme.error,
            foregroundColor: theme.colorScheme.onError,
          ),
          onPressed: _busy || !_matches ? null : _delete,
          child: const Text('Delete account'),
        ),
      ],
    );
  }
}
