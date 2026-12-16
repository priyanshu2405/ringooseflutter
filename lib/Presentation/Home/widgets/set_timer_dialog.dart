import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sizer/sizer.dart';
import 'package:app_flutter_ringaroos/Themes/app_color.dart';
import 'package:app_flutter_ringaroos/Themes/app_theme.dart';
import 'package:app_flutter_ringaroos/Presentation/Widgets/app_elevated_button.dart';
import 'package:app_flutter_ringaroos/Presentation/Widgets/app_outlined_button.dart';

class SetTimerDialog extends StatefulWidget {
  final bool isDarkMode;
  const SetTimerDialog({super.key, required this.isDarkMode});

  @override
  State<SetTimerDialog> createState() => _SetTimerDialogState();
}

class _SetTimerDialogState extends State<SetTimerDialog> {
  String _selectedTime = '05:00';
  final TextEditingController _minController = TextEditingController(
    text: '05',
  );
  final TextEditingController _secController = TextEditingController(
    text: '00',
  );

  final List<String> _predefinedTimes = ['01:00', '05:00', '10:00', '30:00'];

  @override
  void dispose() {
    _minController.dispose();
    _secController.dispose();
    super.dispose();
  }

  void _selectPredefinedTime(String time) {
    setState(() {
      _selectedTime = time;
      final parts = time.split(':');
      _minController.text = parts[0];
      _secController.text = parts[1];
    });
  }

  void _onTimeManualEdit() {
    setState(() {
      _selectedTime = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    final bgColor = widget.isDarkMode
        ? AppColor.darkSurface
        : AppColor.lightSurface;
    final textColor = widget.isDarkMode ? AppColor.white : AppColor.black;

    return Dialog(
      backgroundColor: bgColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.all(5.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Set Timer',
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  color: textColor,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(height: 3.h),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildTimeField(_minController),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 2.w),
                    child: Text(
                      ':',
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        color: textColor,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  _buildTimeField(_secController),
                ],
              ),
              SizedBox(height: 3.h),
              Wrap(
                spacing: 2.w,
                runSpacing: 2.w,
                alignment: WrapAlignment.center,
                children: _predefinedTimes.map((time) {
                  final isSelected = _selectedTime == time;
                  return ChoiceChip(
                    label: Text(time),
                    selected: isSelected,
                    selectedColor: AppColor.primary,
                    labelStyle: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      color: isSelected ? AppColor.white : textColor,
                      fontWeight: isSelected
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                    backgroundColor: widget.isDarkMode
                        ? AppColor.darkBackground
                        : AppColor.lightBackground,
                    onSelected: (selected) {
                      if (selected) _selectPredefinedTime(time);
                    },
                  );
                }).toList(),
              ),
              SizedBox(height: 4.h),
              Row(
                children: [
                  Expanded(
                    child: AppOutlinedButton(
                      text: 'Cancel',
                      textColor: textColor,
                      borderColor: textColor.withValues(alpha: 0.5),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                  SizedBox(width: 4.w),
                  Expanded(
                    child: AppElevatedButton(
                      text: 'Start',
                      onPressed: () {
                        final min = _minController.text.padLeft(2, '0');
                        final sec = _secController.text.padLeft(2, '0');
                        final time = '$min:$sec';
                        Navigator.pop(context, time);
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTimeField(TextEditingController controller) {
    return SizedBox(
      width: 20.w,
      child: TextField(
        controller: controller,
        keyboardType: TextInputType.number,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontFamily: AppTheme.fontFamily,
          color: widget.isDarkMode ? AppColor.white : AppColor.black,
          fontSize: 24,
          fontWeight: FontWeight.bold,
        ),
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(2),
        ],
        onChanged: (_) => _onTimeManualEdit(),
        decoration: InputDecoration(
          filled: true,
          fillColor: widget.isDarkMode
              ? AppColor.darkBackground
              : AppColor.lightBackground,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide.none,
          ),
          contentPadding: EdgeInsets.symmetric(vertical: 2.h),
        ),
      ),
    );
  }
}
