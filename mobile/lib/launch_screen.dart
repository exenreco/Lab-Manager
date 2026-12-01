import 'package:flutter/material.dart';

import 'ui.dart';

/// Continues the native splash while the encrypted local account is loading.
class MobileLaunchScreen extends StatelessWidget {
  const MobileLaunchScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: navigation,
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(
            'assets/app-icon.png',
            width: 160,
            height: 160,
            fit: BoxFit.contain,
          ),
          const SizedBox(height: 16),
          const Text(
            'Lab Manager',
            style: TextStyle(fontSize: 22, color: Color(0xffeeeeee)),
          ),
          const SizedBox(height: 8),
          const Text(
            'Version 0.1.0',
            style: TextStyle(fontSize: 13, color: Color(0xff999999)),
          ),
          const SizedBox(height: 24),
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ],
      ),
    ),
  );
}
