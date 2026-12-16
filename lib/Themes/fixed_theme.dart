import 'package:flutter/material.dart';

import 'app_theme.dart';

/// Forces a screen to always use the light or dark theme, ignoring the
/// app-wide theme mode. Wrap the screen's Scaffold with it:
///
/// ```dart
/// return const FixedTheme(isDark: false, child: Scaffold(...));
/// ```
class FixedTheme extends StatelessWidget {
  const FixedTheme({super.key, required this.isDark, required this.child});

  final bool isDark;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Theme(data: isDark ? AppTheme.dark : AppTheme.light, child: child);
  }
}
