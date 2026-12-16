import 'package:flutter/cupertino.dart';
import 'package:sizer/sizer.dart';
import 'package:app_flutter_ringaroos/Themes/app_color.dart';
import 'package:app_flutter_ringaroos/Themes/app_theme.dart';
import 'package:app_flutter_ringaroos/Data/models/fake_event_type.dart';

export 'package:app_flutter_ringaroos/Data/models/fake_event_type.dart';

/// Call / Alarm / Event switch on Home, styled like [MediaToggle]. The parent
/// owns the value.
class FakeEventTypeToggle extends StatelessWidget {
  const FakeEventTypeToggle({
    super.key,
    required this.isDarkMode,
    required this.selected,
    required this.onChanged,
  });

  final bool isDarkMode;
  final FakeEventType selected;
  final ValueChanged<FakeEventType> onChanged;

  @override
  Widget build(BuildContext context) {
    final bgColor = isDarkMode
        ? const Color(0xFFE0E5EC)
        : const Color(0xFFE2E8F0);

    return Container(
      padding: EdgeInsets.all(1.w),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final type in FakeEventType.values)
            _buildOption(type, isSelected: type == selected),
        ],
      ),
    );
  }

  Widget _buildOption(FakeEventType type, {required bool isSelected}) {
    return GestureDetector(
      onTap: () {
        if (!isSelected) onChanged(type);
      },
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 5.w, vertical: 1.2.h),
        decoration: BoxDecoration(
          color: isSelected ? AppColor.primary : AppColor.transparent,
          borderRadius: BorderRadius.circular(25),
        ),
        child: Row(
          children: [
            Icon(
              type.icon,
              size: 4.w,
              color: isSelected ? AppColor.white : AppColor.black,
            ),
            SizedBox(width: 1.5.w),
            Text(
              type.label,
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                color: isSelected ? AppColor.white : AppColor.black,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
