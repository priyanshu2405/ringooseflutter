import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../Widgets/app_logo.dart';

/// Optional red logo, a red title and an optional description.
class AuthHeader extends StatelessWidget {
  const AuthHeader({
    super.key,
    required this.title,
    this.description,
    this.showLogo = false,
  });

  final String title;
  final String? description;
  final bool showLogo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showLogo) ...[
          const AppLogo(widthPercent: 68),
          SizedBox(height: 4.h),
        ],
        Text(
          title,
          style: theme.textTheme.headlineMedium?.copyWith(
            color: theme.colorScheme.primary,
            fontSize: 20,
          ),
        ),
        if (description != null) ...[
          SizedBox(height: 2.h),
          Text(
            description!,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontSize: 15,
              height: 1.6,
            ),
          ),
        ],
        SizedBox(height: 3.h),
      ],
    );
  }
}
