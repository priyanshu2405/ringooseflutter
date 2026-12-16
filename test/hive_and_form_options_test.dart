import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:app_flutter_ringaroos/Constants/form_options.dart';
import 'package:app_flutter_ringaroos/Utils/hive_service.dart';

import 'test_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('HiveService Onboarding Skip', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('hive_test_dir');
      mockPathProvider(tempDir);
      await HiveService.init();
    });

    tearDown(() async {
      await Hive.deleteFromDisk();
      clearPathProviderMock();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('default hasSkippedOnboarding is false', () {
      expect(HiveService.hasSkippedOnboarding, isFalse);
    });

    test('setting hasSkippedOnboarding to true persists in Hive', () async {
      await HiveService.setHasSkippedOnboarding(true);
      expect(HiveService.hasSkippedOnboarding, isTrue);
    });
  });

  group('FormOptions Age Group', () {
    test('offers 18_plus then under_18, as POST /register expects', () {
      expect(FormOptions.ageGroups, equals(['18_plus', 'under_18']));
    });

    test('shows readable labels', () {
      expect(FormOptions.ageGroupLabel('18_plus'), equals('18 or older'));
      expect(FormOptions.ageGroupLabel('under_18'), equals('Under 18'));
    });
  });
}
