import 'package:flutter/material.dart';

import 'ui.dart';
import 'vault.dart';

class ProfilePanel extends StatefulWidget {
  final LocalVault vault;
  final Future<void> Function() signOut, removeAccount;
  const ProfilePanel({
    super.key,
    required this.vault,
    required this.signOut,
    required this.removeAccount,
  });
  @override
  State<ProfilePanel> createState() => _ProfilePanelState();
}

class _ProfilePanelState extends State<ProfilePanel> {
  bool _busy = false;
  String? _error;
  Future<void> _run(Future<void> Function() operation) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await operation();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.vault,
    builder: (context, _) => SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Avatar(widget.vault.avatar),
                  title: Text(widget.vault.username ?? ''),
                  subtitle: const Text('Signed in as'),
                ),
              ),
              IconButton(
                tooltip: 'Close',
                onPressed: _busy ? null : () => Navigator.pop(context),
                icon: const Glyph('x'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text('Profile avatar'),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < 5; i++)
                Semantics(
                  selected: widget.vault.avatar == i,
                  child: IconButton(
                    tooltip: 'Avatar ${i + 1}',
                    onPressed: _busy
                        ? null
                        : () => _run(() => widget.vault.setAvatar(i)),
                    style: IconButton.styleFrom(
                      side: BorderSide(
                        color: widget.vault.avatar == i
                            ? green
                            : Colors.transparent,
                      ),
                    ),
                    icon: Avatar(i),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: const Glyph('fingerprint'),
            title: const Text('Face ID / fingerprint sign-in'),
            subtitle: const Text(
              'Uses the biometrics enrolled on this phone. Password sign-in stays available. Automatic sign-in is turned off when enabled.',
            ),
            value: widget.vault.biometricEnabled,
            onChanged: _busy
                ? null
                : (value) => _run(() => widget.vault.setBiometrics(value)),
          ),
          if (_busy) const LinearProgressIndicator(),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Glyph('log-out'),
            title: const Text('Sign out'),
            enabled: !_busy,
            onTap: widget.signOut,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Glyph('trash-2'),
            title: const Text('Remove account'),
            enabled: !_busy,
            onTap: widget.removeAccount,
          ),
        ],
      ),
    ),
  );
}
