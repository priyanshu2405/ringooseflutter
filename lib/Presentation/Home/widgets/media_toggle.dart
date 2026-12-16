import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';
import 'package:app_flutter_ringaroos/Themes/app_color.dart';
import 'package:app_flutter_ringaroos/Themes/app_theme.dart';

/// Photo / Video switch. The parent owns the value ([isVideo]) and saves it.
class MediaToggle extends StatelessWidget {
  final bool isDarkMode;
  final bool isVideo;

  /// Called with true for Video, false for Photo, when the choice changes.
  final ValueChanged<bool>? onChanged;

  const MediaToggle({
    super.key,
    required this.isDarkMode,
    required this.isVideo,
    this.onChanged,
  });

  bool get _isPhotoSelected => !isVideo;

  void _select({required bool photo}) {
    if (photo == _isPhotoSelected) return;
    onChanged?.call(!photo);
  }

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
          _buildToggleOption(
            icon: Icons.camera_alt_outlined,
            label: 'Photo',
            isSelected: _isPhotoSelected,
            onTap: () => _select(photo: true),
          ),
          _buildToggleOption(
            icon: Icons.videocam_outlined,
            label: 'Video',
            isSelected: !_isPhotoSelected,
            onTap: () => _select(photo: false),
          ),
        ],
      ),
    );
  }

  Widget _buildToggleOption({
    required IconData icon,
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 1.5.h),
        decoration: BoxDecoration(
          color: isSelected ? AppColor.white : AppColor.transparent,
          borderRadius: BorderRadius.circular(25),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppColor.black.withValues(alpha: 0.05),
                    blurRadius: 5,
                    spreadRadius: 1,
                  ),
                ]
              : [],
        ),
        child: Row(
          children: [
            Icon(icon, size: 4.5.w, color: AppColor.black),
            SizedBox(width: 2.w),
            Text(
              label,
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                color: AppColor.black,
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
