import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sizer/sizer.dart';

import '../../Services/fake_event_names.dart';
import '../../Themes/app_color.dart';
import '../../Themes/app_theme.dart';
import '../../Utils/hive_service.dart';
import '../Widgets/app_bottom_sheet.dart';
import '../Widgets/app_elevated_button.dart';

/// Settings → Alarm & Event Names: what the fake alarm and the fake event
/// are called — a ready-made name, a different one each time, or the
/// user's own. Saved on the phone only ([FakeEventNames]).
class FakeEventNamesScreen extends StatefulWidget {
  const FakeEventNamesScreen({super.key, this.isDarkMode = false});

  final bool isDarkMode;

  @override
  State<FakeEventNamesScreen> createState() => _FakeEventNamesScreenState();
}

/// One section's choice: a preset, [FakeEventNames.random] or own text.
class _Choice {
  _Choice(String? stored, List<String> presets) {
    if (stored == null || stored.trim().isEmpty) {
      value = presets.first;
    } else if (stored == FakeEventNames.random || presets.contains(stored)) {
      value = stored;
    } else {
      value = _own;
      own.text = stored;
    }
  }

  /// Marks "My own name" as selected.
  static const String _own = '*own*';

  late String value;
  final TextEditingController own = TextEditingController();

  bool get isOwn => value == _own;

  /// What is saved; null when "My own name" is empty.
  String? get stored {
    if (!isOwn) return value;
    final text = own.text.trim();
    return text.isEmpty ? null : text;
  }
}

class _FakeEventNamesScreenState extends State<FakeEventNamesScreen> {
  static final List<String> _eventTitles = [
    for (final preset in FakeEventNames.eventPresets) preset.title,
  ];

  late final _Choice _alarm = _Choice(
    HiveService.alarmLabelChoice,
    FakeEventNames.alarmPresets,
  );
  late final _Choice _event = _Choice(
    HiveService.eventTitleChoice,
    _eventTitles,
  );

  @override
  void dispose() {
    _alarm.own.dispose();
    _event.own.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    final alarm = _alarm.stored;
    final event = _event.stored;
    if (alarm == null || event == null) {
      AppBottomSheet.show(
        context: context,
        title: 'Name Missing',
        subtitle: 'Please type your own name, or choose one from the list.',
        primaryButtonText: 'Ok',
        isDarkMode: widget.isDarkMode,
      );
      return;
    }
    // The default is stored as "none", so a future change of the default
    // reaches users who never picked one.
    await HiveService.setAlarmLabelChoice(
      alarm == FakeEventNames.defaultAlarmLabel ? null : alarm,
    );
    await HiveService.setEventTitleChoice(
      event == FakeEventNames.defaultEvent.title ? null : event,
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = widget.isDarkMode;
    final bgColor = isDarkMode
        ? AppColor.darkBackground
        : AppColor.lightBackground;
    final textColor = isDarkMode ? AppColor.white : AppColor.black;
    final subtextColor = isDarkMode
        ? AppColor.darkTextSecondary
        : AppColor.lightTextSecondary;

    Widget sectionTitle(String text) => Padding(
      padding: EdgeInsets.only(top: 2.5.h, bottom: 1.2.h),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: AppTheme.fontFamily,
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: textColor,
        ),
      ),
    );

    List<Widget> section({
      required _Choice choice,
      required List<String> presets,
      required String ownHint,
      String? Function(String)? subtitleFor,
    }) {
      return [
        for (final preset in presets)
          _ChoiceTile(
            title: preset,
            subtitle: subtitleFor?.call(preset),
            isSelected: choice.value == preset,
            isDarkMode: isDarkMode,
            onTap: () => setState(() => choice.value = preset),
          ),
        _ChoiceTile(
          title: 'A different one each time',
          subtitle: 'Picked at random from the list above',
          isSelected: choice.value == FakeEventNames.random,
          isDarkMode: isDarkMode,
          onTap: () => setState(() => choice.value = FakeEventNames.random),
        ),
        _ChoiceTile(
          title: 'My own name',
          isSelected: choice.isOwn,
          isDarkMode: isDarkMode,
          onTap: () => setState(() => choice.value = _Choice._own),
          below: choice.isOwn
              ? TextField(
                  controller: choice.own,
                  autofocus: choice.own.text.isEmpty,
                  maxLength: FakeEventNames.maxLength,
                  textCapitalization: TextCapitalization.sentences,
                  inputFormatters: [
                    LengthLimitingTextInputFormatter(FakeEventNames.maxLength),
                    FilteringTextInputFormatter.deny(RegExp(r'[\n\r]')),
                  ],
                  cursorColor: AppColor.primary,
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 14,
                    color: textColor,
                  ),
                  decoration: InputDecoration(
                    filled: false,
                    isDense: true,
                    hintText: ownHint,
                    hintStyle: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 14,
                      color: subtextColor,
                    ),
                    counterStyle: TextStyle(color: subtextColor),
                    enabledBorder: UnderlineInputBorder(
                      borderSide: BorderSide(color: subtextColor),
                    ),
                    focusedBorder: const UnderlineInputBorder(
                      borderSide: BorderSide(color: AppColor.primary),
                    ),
                  ),
                )
              : null,
        ),
      ];
    }

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(horizontal: 5.w, vertical: 1.h),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: IconButton(
                  padding: EdgeInsets.zero,
                  alignment: Alignment.centerLeft,
                  icon: Icon(
                    Icons.arrow_back_ios_new,
                    color: textColor,
                    size: 5.w,
                  ),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
              SizedBox(height: 1.5.h),
              Text(
                'Alarm & Event Names',
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: AppColor.primary,
                ),
              ),
              SizedBox(height: 1.5.h),
              Text(
                'Choose what your fake alarm and event reminder are called, '
                'so they look like your own.',
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 14,
                  height: 1.4,
                  color: subtextColor,
                ),
              ),
              sectionTitle('Alarm label'),
              ...section(
                choice: _alarm,
                presets: FakeEventNames.alarmPresets,
                ownHint: 'e.g. Gym class',
              ),
              sectionTitle('Event reminder'),
              ...section(
                choice: _event,
                presets: _eventTitles,
                ownHint: 'e.g. Book club',
                subtitleFor: (title) => FakeEventNames.eventFor(title).body,
              ),
              SizedBox(height: 3.h),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(5.w, 1.h, 5.w, 2.h),
          child: AppElevatedButton(text: 'Save', onPressed: _save),
        ),
      ),
    );
  }
}

/// One option: radio and name (and note), with an optional field below.
class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.title,
    required this.isSelected,
    required this.isDarkMode,
    required this.onTap,
    this.subtitle,
    this.below,
  });

  final String title;
  final String? subtitle;
  final bool isSelected;
  final bool isDarkMode;
  final VoidCallback onTap;
  final Widget? below;

  @override
  Widget build(BuildContext context) {
    final textColor = isDarkMode ? AppColor.white : AppColor.black;
    final subtextColor = isDarkMode
        ? AppColor.darkTextSecondary
        : AppColor.lightTextSecondary;
    final borderColor = isSelected
        ? AppColor.primary
        : (isDarkMode ? AppColor.darkBorder : AppColor.lightBorder);
    final radius = BorderRadius.circular(14);

    return Container(
      margin: EdgeInsets.only(bottom: 1.2.h),
      decoration: BoxDecoration(
        color: isDarkMode ? AppColor.darkSurface : AppColor.white,
        borderRadius: radius,
        border: Border.all(color: borderColor, width: isSelected ? 1.5 : 1),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            ListTile(
              contentPadding: EdgeInsets.symmetric(horizontal: 4.w),
              onTap: onTap,
              leading: Icon(
                isSelected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off,
                color: isSelected ? AppColor.primary : subtextColor,
              ),
              title: Text(
                title,
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: textColor,
                ),
              ),
              subtitle: subtitle == null
                  ? null
                  : Text(
                      subtitle!,
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 12,
                        color: subtextColor,
                      ),
                    ),
            ),
            if (below != null)
              Padding(
                padding: EdgeInsets.fromLTRB(4.w, 0, 4.w, 1.h),
                child: below,
              ),
          ],
        ),
      ),
    );
  }
}
