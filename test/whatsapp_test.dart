import 'package:app_flutter_ringaroos/Data/models/plans_response.dart';
import 'package:app_flutter_ringaroos/Data/models/user_model.dart';
import 'package:app_flutter_ringaroos/Presentation/Take a Tour/tour_content.dart';
import 'package:flutter_test/flutter_test.dart';

String _tourText(List<TourContent> pages) =>
    pages.expand((page) => page.blocks).map((block) => block.text).join('\n');

void main() {
  group('plan card lines', () {
    test('no WhatsApp line while WhatsApp is off', () {
      final plans = PlansResponse.fromJson({
        'plans': [],
        'paid_limits': {'emails_per_month': 50, 'sms_per_month': 30},
        'paid_channels': ['sms', 'email'],
      });

      expect(plans.paidLimits!.features, [
        'Up to 50 emails per month',
        'Up to 30 SMS per month',
      ]);
      expect(plans.paidLimits!.channelsKnown, isTrue);
    });

    test('"Up to N WhatsApp per month" once it is on', () {
      final limits = PlansResponse.fromJson({
        'plans': [],
        'paid_limits': {
          'emails_per_month': null,
          'sms_per_month': 30,
          'whatsapp_per_month': 20,
        },
        'paid_channels': ['sms', 'email', 'whatsapp'],
      }).paidLimits!;

      expect(limits.whatsappOffered, isTrue);
      expect(limits.features, [
        'Unlimited emails',
        'Up to 30 SMS per month',
        'Up to 20 WhatsApp per month',
      ]);
    });

    test('an older server without paid_channels shows no WhatsApp', () {
      final limits = PlansResponse.fromJson({
        'plans': [],
        'paid_limits': {'emails_per_month': 50, 'sms_per_month': 30},
      }).paidLimits!;

      expect(limits.whatsappOffered, isFalse);
      expect(limits.channelsKnown, isFalse);
    });
  });

  test('the subscription reads WhatsApp remaining and limit', () {
    final subscription = UserSubscription.fromJson({
      'type': 'paid',
      'channels': ['sms', 'email', 'whatsapp'],
      'whatsapp_remaining': 12,
      'whatsapp_limit': 20,
    });

    expect(subscription.hasWhatsApp, isTrue);
    expect(subscription.whatsappRemaining, 12);
    expect(subscription.whatsappLimit, 20);
    expect(
      UserSubscription.fromJson({
        'type': 'paid',
        'channels': ['sms', 'email'],
      }).hasWhatsApp,
      isFalse,
    );
  });

  test('the tour mentions WhatsApp only once it is on', () {
    final off = _tourText(buildTourPages(whatsapp: false));
    final on = _tourText(buildTourPages(whatsapp: true));

    expect(off, isNot(contains('WhatsApp')));
    expect(off, contains('email, text or both'));
    expect(on, contains('email, text, WhatsApp or a mix'));
    expect(on, contains('by email, text or WhatsApp'));
    expect(
      buildTourPages(whatsapp: true).length,
      buildTourPages(whatsapp: false).length,
    );
  });
}
