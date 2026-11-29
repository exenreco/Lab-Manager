import 'package:flutter/material.dart';

import 'ui.dart';
import 'vault.dart';

class ProfilePanel extends StatelessWidget {
  final LocalVault vault;
  final Future<void> Function() signOut, removeAccount;
  const ProfilePanel({
    super.key,
    required this.vault,
    required this.signOut,
    required this.removeAccount,
  });

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: vault,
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
                  leading: Avatar(vault.avatar),
                  title: Text(vault.username ?? ''),
                  subtitle: const Text('Signed in as'),
                ),
              ),
              IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.pop(context),
                icon: const Glyph('x'),
              ),
            ],
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Glyph('log-out'),
            title: const Text('Sign out'),
            onTap: signOut,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Glyph('trash-2'),
            title: const Text('Remove account'),
            onTap: removeAccount,
          ),
        ],
      ),
    ),
  );
}
