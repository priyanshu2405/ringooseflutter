import 'package:app_flutter_ringaroos/Data/core/api_functions.dart';
import 'package:app_flutter_ringaroos/Data/models/user_model.dart';
import 'package:app_flutter_ringaroos/Presentation/Widgets/contact_notice_sheet.dart';
import 'package:app_flutter_ringaroos/Themes/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sizer/sizer.dart';

/// The emergency contacts notice that replaced contact confirmations.
void main() {
  final posted = <String>[];

  setUp(() {
    posted.clear();
    ApiFun.client = MockClient((request) async {
      posted.add('${request.method} ${request.url.path}');
      return http.Response('{}', 200);
    });
  });
  tearDown(ApiFun.resetClient);

  Widget app(Widget Function(BuildContext) button) => Sizer(
    builder: (_, _, _) => MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: Builder(builder: button)),
    ),
  );

  testWidgets('can only be closed with I Understand', (tester) async {
    var closed = false;
    await tester.pumpWidget(
      app(
        (context) => TextButton(
          onPressed: () async {
            await ContactNoticeSheet.show(context);
            closed = true;
          },
          child: const Text('open'),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text(ContactNoticeSheet.title), findsOneWidget);
    expect(find.textContaining('on your behalf'), findsOneWidget);
    expect(find.textContaining('does not take responsibility'), findsOneWidget);

    // Tapping outside or Back does nothing.
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(ContactNoticeSheet.title), findsOneWidget);
    expect(closed, isFalse);

    await tester.tap(find.text(ContactNoticeSheet.buttonText));
    await tester.pumpAndSettle();
    expect(find.text(ContactNoticeSheet.title), findsNothing);
    expect(closed, isTrue);
  });

  testWidgets('an existing user who accepted is not asked again', (
    tester,
  ) async {
    final user = UserModel.fromJson({
      'id': 1,
      'contact_notice_accepted_at': '2026-12-22T10:00:00Z',
    });
    await tester.pumpWidget(
      app(
        (context) => TextButton(
          onPressed: () => ContactNoticeSheet.showOnceIfNeeded(context, user),
          child: const Text('open'),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text(ContactNoticeSheet.title), findsNothing);
  });

  testWidgets('an existing user who did not is asked, and it is recorded', (
    tester,
  ) async {
    final user = UserModel.fromJson({'id': 1});
    await tester.pumpWidget(
      app(
        (context) => TextButton(
          onPressed: () => ContactNoticeSheet.showOnceIfNeeded(context, user),
          child: const Text('open'),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text(ContactNoticeSheet.title), findsOneWidget);

    await tester.tap(find.text(ContactNoticeSheet.buttonText));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    expect(posted, contains('POST /api/me/contact-notice'));
  });
}
