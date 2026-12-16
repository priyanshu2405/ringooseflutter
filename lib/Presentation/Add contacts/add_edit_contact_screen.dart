import 'package:country_code_picker/country_code_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:app_flutter_ringaroos/Data/core/api_constants.dart';
import 'package:app_flutter_ringaroos/Data/core/api_functions.dart';
import 'package:app_flutter_ringaroos/Data/models/emergency_contact_model.dart';
import 'package:app_flutter_ringaroos/Services/emergency_contact_service.dart';
import 'package:app_flutter_ringaroos/Services/user_service.dart';
import 'package:app_flutter_ringaroos/Presentation/Widgets/simple_loader.dart';
import 'package:app_flutter_ringaroos/Presentation/Widgets/upgrade_required_sheet.dart';
import 'package:app_flutter_ringaroos/Utils/hive_service.dart';
import 'package:sizer/sizer.dart';
import 'package:app_flutter_ringaroos/Themes/app_color.dart';
import 'package:app_flutter_ringaroos/Themes/app_theme.dart';
import 'package:app_flutter_ringaroos/Presentation/Widgets/app_text_field.dart';
import 'package:app_flutter_ringaroos/Presentation/Widgets/app_phone_field.dart';
import 'package:app_flutter_ringaroos/Presentation/Widgets/app_elevated_button.dart';
import 'package:app_flutter_ringaroos/Presentation/Widgets/app_bottom_sheet.dart';
import 'package:app_flutter_ringaroos/Utils/validators.dart';
import 'package:app_flutter_ringaroos/Utils/phone_number_parser.dart';

class ContactModel {
  /// Server id, needed to update or delete; null until the contact is saved.
  final int? id;
  final int slot;
  final String fullName;
  final String email;

  /// International form, e.g. `+17805550199`, so the country can be restored.
  final String phoneNumber;

  /// Alert channels, from `subscription.channels` (e.g. `sms`, `email`).
  final List<String> channels;

  /// Addresses the contact has not confirmed yet: `email` / `phone`.
  final List<String> pendingChannels;

  const ContactModel({
    this.id,
    required this.slot,
    required this.fullName,
    required this.email,
    required this.phoneNumber,
    required this.channels,
    this.pendingChannels = const [],
  });
}

/// Unified Screen for Adding or Updating a Contact Slot (1, 2, or 3).
class AddEditContactScreen extends StatefulWidget {
  const AddEditContactScreen({
    super.key,
    required this.slot,
    this.existingContact,
    this.isDarkMode = false,
  });

  final int slot;
  final ContactModel? existingContact;
  final bool isDarkMode;

  bool get isUpdateMode => existingContact != null;

  @override
  State<AddEditContactScreen> createState() => _AddEditContactScreenState();
}

class _AddEditContactScreenState extends State<AddEditContactScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  late final TextEditingController _phoneController;

  /// The country of the user's own registered number. Contacts can only
  /// have numbers from it: the picker is locked to it (the server checks
  /// it too).
  late final String _selectedCountryCode = userPhoneCountry(
    country: HiveService.userProfile?.country,
    phone: HiveService.userProfile?.phone,
  );

  /// A saved number from another country (e.g. `+1`), from before this
  /// rule: it has to be replaced. Null once the number is changed.
  String? _foreignDialCode;
  String _foreignNationalNumber = '';

  final _phoneFieldKey = GlobalKey<FormFieldState<String>>();
  bool _isSaving = false;

  /// Ticked alert channels; a new contact starts with email (allowed on every
  /// plan).
  final Set<String> _channels = {EmergencyContactService.alertEmail};

  /// Shown under the checkboxes when Save is tapped with none ticked.
  bool _showChannelError = false;

  /// The checkboxes, exactly as `subscription.channels` in the saved
  /// `GET /me` lists them (any new channel, e.g. Messenger, shows up by
  /// itself).
  List<String> get _channelOptions =>
      HiveService.userProfile?.subscription?.channels ?? const [];

  /// "email" → "Email", "whatsapp" → "Whatsapp".
  static String _channelLabel(String channel) => channel.isEmpty
      ? channel
      : '${channel[0].toUpperCase()}${channel.substring(1)}';

  void _toggleChannel(String channel) {
    final isTicked = _channels.contains(channel);
    setState(() {
      isTicked ? _channels.remove(channel) : _channels.add(channel);
      if (_channels.isNotEmpty) _showChannelError = false;
    });
  }

  // Email needs an email address; SMS and WhatsApp need a phone number. The
  // other field is optional but must be valid when filled in.
  bool get _needsEmail =>
      _channels.contains(EmergencyContactService.alertEmail);
  bool get _needsPhone =>
      _channels.contains(EmergencyContactService.alertSms) ||
      _channels.contains(EmergencyContactService.alertWhatsapp);

  String? _validateEmail(String? value) {
    if (!_needsEmail && (value ?? '').trim().isEmpty) return null;
    return Validators.email(value);
  }

  String? _validatePhone(String? value) {
    final text = (value ?? '').trim();
    if (_foreignDialCode != null && text == _foreignNationalNumber) {
      return 'This saved number is from another country '
          '($_foreignDialCode $text). Please enter a $_dialCode number, '
          'or clear it.';
    }
    if (!_needsPhone && text.isEmpty) return null;
    return Validators.phone(value);
  }

  /// "India (+91)", for the line under the phone field.
  String get _countryLabel {
    try {
      final country = CountryCode.fromCountryCode(_selectedCountryCode);
      final name = country.name;
      return name == null || name.isEmpty ? _dialCode : '$name ($_dialCode)';
    } catch (_) {
      return _dialCode;
    }
  }

  /// Dial code of the selected country, e.g. `+1` for `CA`.
  String get _dialCode {
    try {
      return CountryCode.fromCountryCode(_selectedCountryCode).dialCode ?? '';
    } catch (_) {
      return '';
    }
  }

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.existingContact?.fullName ?? '',
    );
    _emailController = TextEditingController(
      text: widget.existingContact?.email ?? '',
    );

    final existingPhone = widget.existingContact?.phoneNumber ?? '';
    if (existingPhone.isNotEmpty) {
      final parsed = parsePhoneNumber(
        existingPhone,
        fallbackCountryCode: _selectedCountryCode,
      );
      _phoneController = TextEditingController(text: parsed.nationalNumber);
      if (parsed.dialCode.isNotEmpty && parsed.dialCode != _dialCode) {
        // Saved before contacts had to be from the user's country: show why
        // it has to change, straight away.
        _foreignDialCode = parsed.dialCode;
        _foreignNationalNumber = parsed.nationalNumber;
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _phoneFieldKey.currentState?.validate(),
        );
      }
    } else {
      _phoneController = TextEditingController();
    }

    final existingChannels = widget.existingContact?.channels;
    if (existingChannels != null && existingChannels.isNotEmpty) {
      _channels
        ..clear()
        ..addAll(existingChannels);
    }

    // No channels saved yet: load them from GET /me.
    if (_channelOptions.isEmpty) {
      UserService.fetchMe().then((_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _importFromPhone() async {
    // Strictly request read-only permission
    final isAllowed = await FlutterContacts.requestPermission(readonly: true);

    if (!mounted) return;

    if (!isAllowed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Contact permission is required to import from phone. Please allow permission to proceed.',
          ),
          backgroundColor: AppColor.primary,
        ),
      );
      return;
    }

    try {
      final pickedContact = await FlutterContacts.openExternalPick();
      if (pickedContact == null) return;

      final fullContact = await FlutterContacts.getContact(pickedContact.id);
      final contactToUse = fullContact ?? pickedContact;

      final name = contactToUse.displayName.isNotEmpty
          ? contactToUse.displayName
          : '${contactToUse.name.first} ${contactToUse.name.last}'.trim();

      final rawPhone = contactToUse.phones.isNotEmpty
          ? contactToUse.phones.first.number
          : '';

      final email = contactToUse.emails.isNotEmpty
          ? contactToUse.emails.first.address
          : '';

      if (name.isNotEmpty) _nameController.text = name;
      if (email.isNotEmpty) _emailController.text = email;

      String? rejectedDial;
      if (rawPhone.isNotEmpty) {
        final parsed = parsePhoneNumber(
          rawPhone,
          fallbackCountryCode: _selectedCountryCode,
        );
        if (parsed.dialCode.isNotEmpty && parsed.dialCode != _dialCode) {
          // Only numbers from the user's own country can be added.
          rejectedDial = parsed.dialCode;
        } else {
          _phoneController.text = _withoutOwnDialCode(parsed);
        }
      }

      setState(() {});
      if (rejectedDial != null && mounted) {
        final who = name.isNotEmpty ? "$name's" : "This contact's";
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '$who number is from another country ($rejectedDial). '
              'Only $_dialCode numbers can be added.',
            ),
            backgroundColor: AppColor.primary,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to import contact: $e'),
          backgroundColor: AppColor.primary,
        ),
      );
    }
  }

  /// A local number saved with the country code but no '+'
  /// ("919876543210" for India): drop the code.
  String _withoutOwnDialCode(ParsedPhone parsed) {
    final number = parsed.nationalNumber;
    final ownDigits = _dialCode.replaceAll('+', '');
    if (parsed.dialCode.isEmpty &&
        ownDigits.isNotEmpty &&
        number.length > 10 &&
        number.startsWith(ownDigits)) {
      return number.substring(ownDigits.length);
    }
    return number;
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final fieldsValid = _formKey.currentState!.validate();
    // Only the ticked channels still offered, in the checkbox order.
    final channels = [
      for (final channel in _channelOptions)
        if (_channels.contains(channel)) channel,
    ];
    setState(() => _showChannelError = channels.isEmpty);
    if (!fieldsValid || channels.isEmpty) return;

    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final phone = _phoneController.text.trim();
    final existingId = widget.existingContact?.id;

    setState(() => _isSaving = true);
    final (saved, response) = existingId == null
        ? await EmergencyContactService.createContact(
            name: name,
            email: email,
            phone: phone,
            phoneCountryCode: _dialCode,
            channels: channels,
          )
        : await EmergencyContactService.updateContact(
            id: existingId,
            name: name,
            email: email,
            phone: phone,
            phoneCountryCode: _dialCode,
            channels: channels,
          );
    if (!mounted) return;
    setState(() => _isSaving = false);

    if (saved == null) {
      _showError(response);
      return;
    }

    await _showSuccessAndClose(
      message:
          '${existingId == null ? 'Contact added' : 'Contact updated'} '
          'successfully.${_confirmationNote(saved)}',
      result: ContactModel(
        id: saved.id,
        slot: widget.slot,
        fullName: saved.name,
        email: saved.email ?? '',
        phoneNumber: saved.phone ?? '',
        channels: saved.channels,
        pendingChannels: saved.pendingChannels,
      ),
    );
  }

  /// Tells the user which confirmation links went out (`verification_sent`).
  String _confirmationNote(EmergencyContactModel saved) {
    final sentTo = [
      if (saved.verificationSentEmail) 'email',
      if (saved.verificationSentPhone) 'phone',
    ];
    if (sentTo.isEmpty) return '';
    return '\n\nA confirmation link has been sent to their '
        '${sentTo.join(' and ')}. Alerts reach them once they open it and '
        'tap Confirm.';
  }

  /// Shows a success message; closing it returns to the list with [result].
  Future<void> _showSuccessAndClose({
    required String message,
    required Object result,
  }) async {
    final navigator = Navigator.of(context);
    await AppBottomSheet.show(
      context: context,
      title: 'Message',
      subtitle: message,
      primaryButtonText: 'Ok',
      isDarkMode: widget.isDarkMode,
      autoCloseAfter: AppBottomSheet.successShownFor,
      onPrimaryPressed: () => navigator.pop(),
    );
    // Also runs when the sheet is swiped away or closes by itself.
    if (mounted) navigator.pop(result);
  }

  void _confirmDelete() {
    final navigator = Navigator.of(context);
    AppBottomSheet.show(
      context: context,
      title: 'Delete Contact',
      subtitle:
          'Are you sure you want to delete ${widget.existingContact!.fullName}? '
          'They will no longer receive your emergency alerts.',
      secondaryButtonText: 'Cancel',
      primaryButtonText: 'Delete',
      isDarkMode: widget.isDarkMode,
      onPrimaryPressed: () {
        navigator.pop(); // Close the bottom sheet
        _delete();
      },
    );
  }

  Future<void> _delete() async {
    final id = widget.existingContact?.id;
    if (id == null) {
      // Not saved on the server yet; nothing to delete there.
      Navigator.pop(context, 'delete');
      return;
    }

    setState(() => _isSaving = true);
    final response = await EmergencyContactService.deleteContact(id);
    if (!mounted) return;
    setState(() => _isSaving = false);

    if (!response.isSuccess) {
      _showError(response);
      return;
    }
    // Back to the list, which reloads without this contact.
    await _showSuccessAndClose(
      message: 'Contact deleted successfully.',
      result: 'delete',
    );
  }

  /// `POST /emergency-contacts/{id}/verification` for one channel
  /// (`email` / `phone`).
  Future<void> _resendConfirmation(String channel) async {
    final id = widget.existingContact?.id;
    if (id == null) return;

    setState(() => _isSaving = true);
    final response = await EmergencyContactService.resendVerification(
      id: id,
      channel: channel,
    );
    if (!mounted) return;
    setState(() => _isSaving = false);

    // 502 here means the confirmation could not be sent (e.g. SMS is down);
    // the server's message says so, unlike a general server error.
    if (response.statusCode == 502 && response.message.isNotEmpty) {
      AppBottomSheet.show(
        context: context,
        title: 'Message',
        subtitle: response.message,
        primaryButtonText: 'Ok',
        isDarkMode: widget.isDarkMode,
      );
      return;
    }
    if (!response.isSuccess) {
      _showError(response);
      return;
    }
    // "Confirmation sent." or "Already confirmed."
    AppBottomSheet.show(
      context: context,
      title: 'Message',
      subtitle: response.message.isEmpty
          ? 'Confirmation sent.'
          : response.message,
      primaryButtonText: 'Ok',
      isDarkMode: widget.isDarkMode,
    );
  }

  /// Shows why a save or delete failed, following the API's error codes.
  void _showError(ApiResponse response) {
    // Already handled by ApiFun: no internet (snackbar), 401 (sign-in).
    if (response.code == ApiErrorCodes.noInternet ||
        response.statusCode == 401) {
      return;
    }
    if (response.code == ApiErrorCodes.upgradeRequired) {
      UpgradeRequiredSheet.show(
        context,
        message: response.message,
        isDarkMode: widget.isDarkMode,
      );
      return;
    }
    final String message;
    if (response.code == ApiErrorCodes.channelUnavailable) {
      // The saved plan was out of date: refresh it so the option disappears.
      UserService.fetchMe().then((_) {
        if (mounted) setState(() {});
      });
      message = response.message.isEmpty
          ? 'This alert option is not available right now. Please choose '
                'another one.'
          : response.message;
    } else if (response.code == ApiErrorCodes.duplicateContact) {
      message = response.message.isEmpty
          ? 'A contact with this phone number or email has already been added.'
          : response.message;
    } else if (response.statusCode >= 500) {
      message = 'Something went wrong!';
    } else {
      // verification_required, contact_limit_reached, forbidden, not_found
      // and validation errors all carry a message to show as is.
      message =
          response.fieldError('name') ??
          response.fieldError('email') ??
          response.fieldError('phone') ??
          response.fieldError('channels') ??
          response.fieldError('send_option') ??
          response.message;
    }
    AppBottomSheet.show(
      context: context,
      title: 'Message',
      subtitle: message,
      primaryButtonText: 'Ok',
      isDarkMode: widget.isDarkMode,
    );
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

    final titleText = widget.isUpdateMode
        ? 'Update Contact ${widget.slot}'
        : 'Add Contact ${widget.slot}';
    final buttonText = widget.isUpdateMode ? 'Update Contact' : 'Add Contact';

    return LoadingOverlay(
      isLoading: _isSaving,
      child: Scaffold(
        backgroundColor: bgColor,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(horizontal: 5.w, vertical: 1.h),
            child: Form(
              key: _formKey,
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
                    titleText,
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

                  SizedBox(height: 2.5.h),

                  // Action row: Import from phone + optional Trash Delete button
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      GestureDetector(
                        onTap: _importFromPhone,
                        child: Row(
                          children: [
                            const Icon(
                              Icons.add_circle_outline,
                              color: AppColor.primary,
                              size: 22,
                            ),
                            SizedBox(width: 2.w),
                            Text(
                              'Import from phone',
                              style: TextStyle(
                                fontFamily: AppTheme.fontFamily,
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: AppColor.primary,
                                decoration: TextDecoration.underline,
                                decorationColor: AppColor.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Only an already-added contact can be deleted.
                      if (widget.isUpdateMode)
                        IconButton(
                          tooltip: 'Delete contact',
                          onPressed: _confirmDelete,
                          icon: const Icon(
                            Icons.delete_outline,
                            color: AppColor.primary,
                            size: 24,
                          ),
                        ),
                    ],
                  ),

                  SizedBox(height: 2.5.h),

                  // Full Name field
                  AppTextField(
                    label: 'Full Name',
                    hint: 'Enter Full name',
                    controller: _nameController,
                    validator: (v) => Validators.required(v, 'Full Name'),
                  ),

                  SizedBox(height: 2.h),

                  // Email field
                  AppTextField(
                    label: 'Email',
                    hint: 'Enter Email Address',
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    validator: _validateEmail,
                  ),

                  SizedBox(height: 2.h),

                  // Phone Number field
                  // Locked to the user's own country.
                  AppPhoneField(
                    label: 'Phone Number',
                    hint: 'Enter Phone Number',
                    fieldKey: _phoneFieldKey,
                    controller: _phoneController,
                    initialCountryCode: _selectedCountryCode,
                    countryLocked: true,
                    helperText:
                        'Only $_countryLabel numbers, the same country as '
                        'your own number.',
                    validator: _validatePhone,
                  ),

                  SizedBox(height: 3.5.h),

                  // Confirm send option title
                  Text(
                    'Confirm send option',
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: textColor,
                    ),
                  ),

                  SizedBox(height: 2.h),

                  // Channel checkboxes
                  Wrap(
                    spacing: 5.w,
                    runSpacing: 1.5.h,
                    children: [
                      for (final channel in _channelOptions)
                        _ChannelCheckbox(
                          label: _channelLabel(channel),
                          isChecked: _channels.contains(channel),
                          textColor: textColor,
                          onTap: () => _toggleChannel(channel),
                        ),
                    ],
                  ),
                  if (_showChannelError) ...[
                    SizedBox(height: 1.h),
                    Text(
                      'Choose at least one way to alert this contact',
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],

                  // Waiting for confirmation + resend (update mode only)
                  if (widget.isUpdateMode &&
                      widget.existingContact!.pendingChannels.isNotEmpty) ...[
                    SizedBox(height: 3.h),
                    _PendingConfirmation(
                      pendingChannels: widget.existingContact!.pendingChannels,
                      onResend: _resendConfirmation,
                    ),
                  ],

                  SizedBox(height: 4.h),

                  // Submit Button
                  AppElevatedButton(text: buttonText, onPressed: _submit),

                  SizedBox(height: 3.h),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Amber box on Update Contact: which channels still wait for the contact to
/// open their confirmation link, with a resend link for each.
class _PendingConfirmation extends StatelessWidget {
  const _PendingConfirmation({
    required this.pendingChannels,
    required this.onResend,
  });

  /// `email` / `phone`.
  final List<String> pendingChannels;
  final ValueChanged<String> onResend;

  static const Color _amber = Color(0xFFD97706);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 1.5.h),
      decoration: BoxDecoration(
        color: _amber.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _amber.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Waiting for ${pendingChannels.join(' & ')} confirmation',
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: _amber,
            ),
          ),
          SizedBox(height: 0.5.h),
          Text(
            'Alerts reach this contact only on the channels they confirm. '
            'Ask them to open the link we sent and tap Confirm, or send it '
            'again.',
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 13,
              color: _amber,
              height: 1.4,
            ),
          ),
          for (final channel in pendingChannels)
            TextButton(
              onPressed: () => onResend(channel),
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: Size(0, 4.h),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                'Resend ${channel == 'phone' ? 'phone' : 'email'} confirmation',
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppColor.primary,
                  decoration: TextDecoration.underline,
                  decorationColor: AppColor.primary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Square checkbox + label for one alert channel.
class _ChannelCheckbox extends StatelessWidget {
  const _ChannelCheckbox({
    required this.label,
    required this.isChecked,
    required this.textColor,
    required this.onTap,
  });

  final String label;
  final bool isChecked;
  final Color textColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = textColor;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: isChecked ? AppColor.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(5),
              border: Border.all(
                color: isChecked ? AppColor.primary : color,
                width: 2,
              ),
            ),
            child: isChecked
                ? const Icon(Icons.check, size: 14, color: AppColor.white)
                : null,
          ),
          SizedBox(width: 2.w),
          Text(
            label,
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
