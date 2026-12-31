import 'package:app_flutter_ringaroos/Data/models/plans_response.dart';
import 'package:app_flutter_ringaroos/Presentation/Take a Tour/tour_content.dart';
import 'package:app_flutter_ringaroos/Presentation/Widgets/plan_card.dart';
import 'package:app_flutter_ringaroos/main.dart' show appOrientations;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

/// Client test matrix V1.0 (Dec 2026).
void main() {
  PlanModel plan(String slug, double price, String interval, int count) =>
      PlanModel(
        id: 1,
        name: slug,
        slug: slug,
        price: price,
        durationLabel: '',
        billingInterval: interval,
        billingIntervalCount: count,
        features: const ['Fake emergency calls', 'Cancel anytime'],
        isFeatured: false,
      );

  final monthly = plan('monthly', 6.99, 'month', 1);
  final sixMonth = plan('six_month', 34.50, 'month', 6);
  final yearly = plan('yearly', 64.00, 'year', 1);
  const limits = PaidLimits(
    emailsPerMonth: 50,
    smsPerMonth: 30,
    whatsappPerMonth: 50,
    whatsappOffered: true,
  );

  group('Six-Month and Yearly plans', () {
    test('show their saving against Monthly', () {
      expect(sixMonth.months, 6);
      expect(yearly.months, 12);
      expect(sixMonth.savingsAgainst(monthly), 18); // 34.50 vs 41.94
      expect(yearly.savingsAgainst(monthly), 24); // 64.00 vs 83.88
      expect(monthly.savingsAgainst(monthly), isNull);
      expect(PlanModel.monthlyIn([yearly, monthly, sixMonth]), monthly);
    });

    test('say "same as Monthly" instead of listing the features', () {
      expect(sixMonth.cardFeatures(limits), [
        'Same features as the Monthly Plan',
      ]);
      expect(yearly.cardFeatures(limits), [
        'Same features as the Monthly Plan',
      ]);
      expect(monthly.cardFeatures(limits), [
        'Up to 50 emails per month',
        'Up to 30 SMS per month',
        'Up to 50 WhatsApp per month',
        'Fake emergency calls',
        'Cancel anytime',
      ]);
    });

    testWidgets('the card shows the saving at the top', (tester) async {
      await tester.pumpWidget(
        Sizer(
          builder: (_, _, _) => MaterialApp(
            home: Scaffold(
              body: PlanCard(
                title: 'SIX-MONTH PLAN',
                price: sixMonth.formattedPrice,
                period: '6 Months',
                features: sixMonth.cardFeatures(limits),
                isDarkMode: false,
                savingsPercent: sixMonth.savingsAgainst(monthly),
              ),
            ),
          ),
        ),
      );

      expect(find.text('SAVE 18%'), findsOneWidget);
      expect(find.text('Same features as the Monthly Plan'), findsOneWidget);
      expect(find.text('Fake emergency calls'), findsNothing);
      // At the top: above the price.
      expect(
        tester.getTopLeft(find.text('SAVE 18%')).dy,
        lessThan(tester.getTopLeft(find.text(r'$34.50')).dy),
      );
    });
  });

  test('the app is portrait only', () {
    expect(appOrientations, [DeviceOrientation.portraitUp]);
  });

  test('the tour matches the current app', () {
    final text = [
      for (final page in buildTourPages(whatsapp: true))
        for (final block in page.blocks) block.text,
    ].join('\n');

    expect(text, isNot(contains('confirmation link')));
    expect(text, contains('don’t need to confirm'));
    expect(text, contains('E. Alarm & Event Names:'));
    expect(text, contains('F. Show Calls Full Screen:'));
    expect(text, contains('closes to the background'));
    expect(text, contains('“Alarm Now”'));
    expect(text, isNot(contains('Ring Now')));
    expect(text, contains('renewal day'));
  });

  test('the iPhone tour has the iPhone way, not Android-only parts', () {
    final text = [
      for (final page in buildTourPages(whatsapp: true, android: false))
        for (final block in page.blocks) block.text,
    ].join('\n');

    expect(text, isNot(contains('Show Calls Full Screen:')));
    expect(text, isNot(contains('With “Show Calls Full Screen” on')));
    expect(text, isNot(contains('closes to the background')));
    expect(text, contains('F. iPhone notifications:'));
    expect(text, contains('Banner Style'));
    expect(text, contains('“Persistent”'));
    expect(text, contains('“Alarm Now”'));
    expect(text, contains('E. Alarm & Event Names:'));
  });
}
