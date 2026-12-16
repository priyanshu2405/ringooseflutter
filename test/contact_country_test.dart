import 'package:app_flutter_ringaroos/Presentation/Widgets/app_phone_field.dart';
import 'package:app_flutter_ringaroos/Themes/app_theme.dart';
import 'package:app_flutter_ringaroos/Utils/phone_number_parser.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

/// Emergency contacts can only have numbers from the user's own country.
void main() {
  group('userPhoneCountry', () {
    test('the sign-up country when the number matches it', () {
      expect(userPhoneCountry(country: 'IN', phone: '+919009992557'), 'IN');
      expect(userPhoneCountry(country: 'us', phone: '+17805550142'), 'US');
      expect(userPhoneCountry(country: 'CA', phone: '7805550142'), 'CA');
      expect(userPhoneCountry(country: 'IN', phone: null), 'IN');
    });

    test('the number decides when the two disagree', () {
      expect(userPhoneCountry(country: 'CA', phone: '+919009992557'), 'IN');
      // +44 is shared (GB, GG, IM, JE): any of them has the same code.
      expect(
        dialCodeFor(userPhoneCountry(country: null, phone: '+447700900123')),
        '+44',
      );
    });

    test('Canada when nothing is known', () {
      expect(userPhoneCountry(country: null, phone: null), 'CA');
      expect(userPhoneCountry(country: 'XX', phone: '12345'), 'CA');
    });
  });

  test('00 is read as the international prefix', () {
    final parsed = parsePhoneNumber('0091 98765 43210');
    expect(parsed.dialCode, '+91');
    expect(parsed.nationalNumber, '9876543210');
  });

  group('AppPhoneField countryLocked', () {
    Widget field({required bool locked}) => Sizer(
      builder: (_, _, _) => MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: AppPhoneField(
            initialCountryCode: 'IN',
            countryLocked: locked,
            helperText: locked ? 'Only India (+91) numbers' : null,
          ),
        ),
      ),
    );

    testWidgets('shows the country without a chevron and does not open', (
      tester,
    ) async {
      await tester.pumpWidget(field(locked: true));
      expect(find.text('+91'), findsOneWidget);
      expect(find.byIcon(Icons.keyboard_arrow_down), findsNothing);
      expect(find.text('Only India (+91) numbers'), findsOneWidget);

      await tester.tap(find.text('+91'));
      await tester.pumpAndSettle();
      expect(find.text('Search country'), findsNothing);
    });

    testWidgets('unlocked still opens the country list', (tester) async {
      await tester.pumpWidget(field(locked: false));
      expect(find.byIcon(Icons.keyboard_arrow_down), findsOneWidget);

      await tester.tap(find.text('+91'));
      await tester.pumpAndSettle();
      expect(find.text('Search country'), findsOneWidget);
    });
  });
}
