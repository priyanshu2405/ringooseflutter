import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

import 'package:app_flutter_ringaroos/Presentation/Authentication/device_change_request_screen.dart';
import 'package:app_flutter_ringaroos/Presentation/Authentication/forgot_password_screen.dart';
import 'package:app_flutter_ringaroos/Presentation/Authentication/login_screen.dart';
import 'package:app_flutter_ringaroos/Presentation/Authentication/sign_up_screen.dart';
import 'package:app_flutter_ringaroos/Presentation/Authentication/Widgets/terms_agreement.dart';
import 'package:app_flutter_ringaroos/Themes/app_theme.dart';

Future<void> _pump(WidgetTester tester, Widget screen) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    Sizer(
      builder: (_, _, _) => MaterialApp(theme: AppTheme.light, home: screen),
    ),
  );
}

Future<void> _tapButton(WidgetTester tester, String text) async {
  final button = find.widgetWithText(ElevatedButton, text);
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

Finder _field(String hint) =>
    find.ancestor(of: find.text(hint), matching: find.byType(TextFormField));

void main() {
  testWidgets('Sign Up shows errors for an empty form', (tester) async {
    await _pump(tester, const SignUpScreen());
    await _tapButton(tester, 'Sign Up');

    for (final error in [
      'First name is required',
      'Last name is required',
      'Please select your age group',
      'Please select your gender',
      'Phone number is required',
      'Email is required',
      'Password is required',
      'Confirm password is required',
    ]) {
      expect(find.text(error), findsOneWidget, reason: error);
    }
    // Shown under the checkbox and in a snackbar.
    expect(find.text(TermsAgreement.errorText), findsNWidgets(2));
  });

  testWidgets('Sign Up validates while typing', (tester) async {
    await _pump(tester, const SignUpScreen());

    await tester.enterText(_field('Enter Email Address'), 'abc');
    await tester.pump();
    expect(find.text('Enter a valid email address'), findsOneWidget);

    await tester.enterText(_field('Enter Email Address'), 'abc@mail.com');
    await tester.pump();
    expect(find.text('Enter a valid email address'), findsNothing);

    await tester.enterText(_field('Enter your Password'), 'abcd1234');
    await tester.enterText(_field('Enter your Confirm Password'), 'abcd');
    await tester.pump();
    expect(find.text('Passwords do not match'), findsOneWidget);

    await tester.enterText(_field('Enter your Confirm Password'), 'abcd1234');
    await tester.pump();
    expect(find.text('Passwords do not match'), findsNothing);
  });

  testWidgets('Typing in one field does not validate the others', (
    tester,
  ) async {
    await _pump(tester, const SignUpScreen());

    await tester.enterText(_field('Enter First Name'), 'J');
    await tester.pump();

    expect(
      find.text('First name must be at least 2 characters'),
      findsOneWidget,
    );
    for (final error in [
      'Last name is required',
      'Please select your age group',
      'Please select your gender',
      'Phone number is required',
      'Email is required',
      'Password is required',
      'Confirm password is required',
      TermsAgreement.errorText,
    ]) {
      expect(find.text(error), findsNothing, reason: error);
    }
  });

  testWidgets('Changing password re-checks a filled confirm field', (
    tester,
  ) async {
    await _pump(tester, const SignUpScreen());

    await tester.enterText(_field('Enter your Password'), 'abcd1234');
    await tester.enterText(_field('Enter your Confirm Password'), 'abcd1234');
    await tester.pump();
    expect(find.text('Passwords do not match'), findsNothing);

    await tester.enterText(_field('Enter your Password'), 'abcd12345');
    await tester.pump();
    expect(find.text('Passwords do not match'), findsOneWidget);
  });

  testWidgets('Phone field accepts digits only', (tester) async {
    await _pump(tester, const LoginScreen());
    await tester.enterText(_field('Enter Phone Number'), '41a6-555');
    await tester.pump();
    expect(find.text('416555'), findsOneWidget);
  });

  testWidgets('Login shows errors for an empty form', (tester) async {
    await _pump(tester, const LoginScreen());
    await _tapButton(tester, 'Log In');
    expect(find.text('Phone number is required'), findsOneWidget);
    expect(find.text('Password is required'), findsOneWidget);
  });

  testWidgets('Forgot Password validates the phone number', (tester) async {
    await _pump(tester, const ForgotPasswordScreen());
    await _tapButton(tester, 'Send Code');
    expect(find.text('Phone number is required'), findsOneWidget);

    await tester.enterText(_field('Enter Phone Number'), '4165550123');
    await tester.pump();
    expect(find.text('Phone number is required'), findsNothing);
    expect(find.text('Enter a valid phone number'), findsNothing);
  });

  testWidgets('Device Change Request shows errors for an empty form', (
    tester,
  ) async {
    await _pump(tester, const DeviceChangeRequestScreen());
    await _tapButton(tester, 'Submit');
    expect(find.text('Phone number is required'), findsOneWidget);
    expect(find.text('Email is required'), findsOneWidget);
    expect(find.text('Password is required'), findsOneWidget);
  });
}
