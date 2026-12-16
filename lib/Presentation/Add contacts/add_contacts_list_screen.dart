import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';
import 'package:app_flutter_ringaroos/Themes/app_color.dart';
import 'package:app_flutter_ringaroos/Themes/app_theme.dart';
import 'package:app_flutter_ringaroos/Data/core/api_constants.dart';
import 'package:app_flutter_ringaroos/Data/models/emergency_contact_model.dart';
import 'package:app_flutter_ringaroos/Presentation/Widgets/app_bottom_sheet.dart';
import 'package:app_flutter_ringaroos/Presentation/Widgets/app_settings_tile.dart';
import 'package:app_flutter_ringaroos/Presentation/Widgets/simple_loader.dart';
import 'package:app_flutter_ringaroos/Services/emergency_contact_service.dart';
import 'add_edit_contact_screen.dart';

/// Screen listing the 3 contact slots (Add Contact 1, 2, 3), filled from
/// `GET /emergency-contacts`. A saved contact shows its name, a green check,
/// and "Waiting for … confirmation" until the contact confirms.
class AddContactsListScreen extends StatefulWidget {
  const AddContactsListScreen({super.key, this.isDarkMode = false});

  final bool isDarkMode;

  @override
  State<AddContactsListScreen> createState() => _AddContactsListScreenState();
}

class _AddContactsListScreenState extends State<AddContactsListScreen> {
  /// A user can have at most 3 contacts.
  static const int _maxContacts = 3;

  /// Server contacts, ordered by name; slot N shows the contact at N - 1.
  List<EmergencyContactModel> _contacts = const [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadContacts();
  }

  Future<void> _loadContacts() async {
    setState(() => _isLoading = true);
    final (contacts, response) = await EmergencyContactService.fetchContacts();
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      if (contacts != null) _contacts = contacts;
    });

    // No internet (snackbar) and 401 (sign-in) are handled by ApiFun.
    if (contacts == null &&
        response.code != ApiErrorCodes.noInternet &&
        response.statusCode != 401) {
      AppBottomSheet.show(
        context: context,
        title: 'Message',
        subtitle: response.message,
        primaryButtonText: 'Ok',
        isDarkMode: widget.isDarkMode,
      );
    }
  }

  EmergencyContactModel? _contactAt(int slot) =>
      slot <= _contacts.length ? _contacts[slot - 1] : null;

  /// The edit screen works with its own [ContactModel].
  ContactModel _toEditModel(EmergencyContactModel contact, int slot) {
    return ContactModel(
      id: contact.id,
      slot: slot,
      fullName: contact.name,
      email: contact.email ?? '',
      phoneNumber: contact.phone ?? '',
      channels: contact.channels,
      pendingChannels: contact.pendingChannels,
    );
  }

  Future<void> _openContactSlot(int slot) async {
    final contact = _contactAt(slot);
    final result = await Navigator.of(context).push(
      MaterialPageRoute<dynamic>(
        builder: (_) => AddEditContactScreen(
          slot: slot,
          existingContact: contact == null ? null : _toEditModel(contact, slot),
          isDarkMode: widget.isDarkMode,
        ),
      ),
    );

    // Added, updated or deleted: reload so the list matches the server
    // (including the confirmation status and the name order).
    if (result != null && mounted) await _loadContacts();
  }

  @override
  Widget build(BuildContext context) {
    final bgColor = widget.isDarkMode
        ? AppColor.darkBackground
        : AppColor.lightBackground;
    final textColor = widget.isDarkMode ? AppColor.white : AppColor.black;
    final subtextColor = widget.isDarkMode
        ? AppColor.darkTextSecondary
        : AppColor.lightTextSecondary;

    return LoadingOverlay(
      isLoading: _isLoading,
      child: Scaffold(
        backgroundColor: bgColor,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(horizontal: 5.w, vertical: 1.h),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Back button header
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

                // Red Title
                Text(
                  'Add Contacts',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: AppColor.primary,
                  ),
                ),

                SizedBox(height: 1.5.h),

                // Description
                Text(
                  'Your contacts will automatically receive 3 photos or a short video clip of your selected subject, your pre-written message, and your current location soon after you answer the Ringaroos fake call.',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    color: subtextColor,
                    height: 1.4,
                  ),
                ),

                SizedBox(height: 3.h),

                // 3 Contact Slots
                for (int slot = 1; slot <= _maxContacts; slot++)
                  _buildContactSlotTile(slot),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContactSlotTile(int slot) {
    final contact = _contactAt(slot);

    if (contact == null) {
      return AppSettingsTile(
        icon: Icons.check_circle_outline,
        title: 'Add Contact $slot',
        isDarkMode: widget.isDarkMode,
        onTap: () => _openContactSlot(slot),
      );
    }

    return AppSettingsTile(
      icon: Icons.check_circle,
      iconColor: const Color(0xFF22C55E),
      title: contact.name,
      subtitle: contact.isWaitingForConfirmation
          ? 'Waiting for ${contact.pendingChannels.join(' & ')} confirmation'
          : null,
      subtitleColor: const Color(0xFFD97706),
      isDarkMode: widget.isDarkMode,
      onTap: () => _openContactSlot(slot),
    );
  }
}
