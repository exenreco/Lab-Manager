import 'package:flutter/material.dart';

import 'ui.dart';

class Walkthrough extends StatefulWidget {
  final ValueChanged<int> onPage;
  const Walkthrough({super.key, required this.onPage});
  static const steps = [
    (
      'Your workspace',
      'Keep your lab in one place',
      'Devices shows your saved servers. Search by name, IP, group or tag, then use the view button to switch between list and grid.',
      'server',
      0,
    ),
    (
      'Add devices',
      'Start with one device or many',
      'Tap + Add Device, enter an IP address, choose an icon and review web and SSH settings. Network scans and desktop QR transfers always ask before saving devices.',
      'plus',
      0,
    ),
    (
      'Monitoring',
      'See what is reachable',
      'Choose a device to see its web and SSH availability. Refresh checks manually or pause them with the switch. Checks run only while Lab Manager is open.',
      'activity',
      1,
    ),
    (
      'SSH terminals',
      'Connect securely',
      'Open a device’s actions and choose SSH shell. Confirm its host fingerprint and use a password or SSH key. Escape, arrows and Ctrl shortcuts are in the terminal controls. Update commands need your review.',
      'terminal',
      2,
    ),
    (
      'Settings',
      'Back up your devices',
      'Export your inventory before changing phones. Restore a backup or scan a desktop transfer QR here. Backups do not include account passwords or private keys.',
      'settings',
      3,
    ),
    (
      'Your profile',
      'Make sign-in yours',
      'Tap your avatar at the top right to change your portrait or enable Face ID / fingerprint. Local accounts stay on this device; biometric sign-in always asks your phone to verify you. Replay this guide from Help.',
      'fingerprint',
      0,
    ),
  ];
  @override
  State<Walkthrough> createState() => _WalkthroughState();
}

class _WalkthroughState extends State<Walkthrough> {
  int _step = 0;
  void _move(int value) {
    setState(() => _step = value);
    widget.onPage(Walkthrough.steps[value].$5);
  }

  @override
  Widget build(BuildContext context) {
    final step = Walkthrough.steps[_step];
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Glyph('route', color: green),
              const SizedBox(width: 10),
              const Expanded(
                child: Text('App walkthrough', style: TextStyle(fontSize: 20)),
              ),
              IconButton(
                tooltip: 'Skip walkthrough',
                onPressed: () => Navigator.pop(context, false),
                icon: const Glyph('x'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          AnimatedSwitcher(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 220),
            child: Column(
              key: ValueKey(_step),
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: navigation,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: line),
                  ),
                  child: Glyph(step.$4, size: 48, color: green),
                ),
                const SizedBox(height: 22),
                Text(
                  step.$1,
                  style: const TextStyle(color: green, fontSize: 12),
                ),
                const SizedBox(height: 8),
                Text(
                  step.$2,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 14),
                Text(
                  step.$3,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.grey, height: 1.5),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < Walkthrough.steps.length; i++)
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  height: 5,
                  width: i == _step ? 22 : 6,
                  decoration: BoxDecoration(
                    color: i == _step ? green : line,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            '${_step + 1} of ${Walkthrough.steps.length}',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.grey, fontSize: 12),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextButton(
                  onPressed: () {
                    if (_step > 0) {
                      _move(_step - 1);
                    } else {
                      Navigator.pop(context, false);
                    }
                  },
                  child: Text(
                    _step > 0 ? 'Back' : 'Skip',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: () {
                    if (_step == Walkthrough.steps.length - 1) {
                      Navigator.pop(context, true);
                    } else {
                      _move(_step + 1);
                    }
                  },
                  child: Text(
                    _step == Walkthrough.steps.length - 1
                        ? 'Get started'
                        : 'Next',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
