import 'package:apna_sbte/core/constants/app_constants.dart';
import 'package:apna_sbte/core/providers/app_preferences_provider.dart';
import 'package:apna_sbte/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets(
    'Onboarding -> Home -> Syllabus -> Checkbox persists across restart',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();

      // 1. First launch opens Onboarding.
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
          ],
          child: const ApnaSbteApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Apna SBTE'), findsOneWidget);
      expect(find.text('1. Choose Diploma Branch'), findsOneWidget);

      // Select 3rd Semester (keeps default CSE branch) and complete onboarding.
      final thirdSemChip = find.text('3rd Sem');
      await tester.ensureVisible(thirdSemChip);
      await tester.tap(thirdSemChip);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Get Started'));
      await tester.pumpAndSettle();

      // 2. Verify navigation to Home and saved onboarding preferences.
      expect(find.text('View Notice Board'), findsOneWidget);
      expect(find.text('SBTE Syllabus'), findsOneWidget);
      expect(find.text('0% completed'), findsOneWidget);
      expect(prefs.getBool(AppConstants.prefOnboardingCompletedKey), isTrue);
      expect(prefs.getInt(AppConstants.prefSelectedSemesterKey), 3);
      expect(
        prefs.getString(AppConstants.prefSelectedBranchKey),
        'Computer Science & Engineering',
      );

      // 3. Open Syllabus tab from the Home dashboard card.
      final syllabusCard = find.text('SBTE Syllabus');
      await tester.ensureVisible(syllabusCard);
      await tester.tap(syllabusCard);
      await tester.pumpAndSettle();

      expect(
        find.text('0% Completed'),
        findsOneWidget,
        reason: 'Visible texts: '
            '${find.byType(Text).evaluate().map((e) => (e.widget as Text).data).whereType<String>().take(40).toList()}',
      );
      expect(find.text('Data Structures Using C'), findsOneWidget);

      // 4. Open subject details and check the first topic.
      await tester.tap(find.text('Data Structures Using C'));
      await tester.pumpAndSettle();

      final firstCheckbox = find.byType(Checkbox).first;
      expect(tester.widget<Checkbox>(firstCheckbox).value, isFalse);

      await tester.tap(firstCheckbox);
      await tester.pumpAndSettle();

      expect(tester.widget<Checkbox>(firstCheckbox).value, isTrue);
      expect(find.text('1/4 done'), findsOneWidget);
      expect(
        prefs.getStringList(AppConstants.prefCompletedTopicIdsKey),
        contains('cse_s3_dsa_u1_t1'),
      );

      // 5. Simulate a full app restart with a fresh ProviderScope.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();

      final restartedPrefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(restartedPrefs),
          ],
          child: const ApnaSbteApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Skips Onboarding and reflects 1/80 topics (~1%) on Home.
      expect(find.text('View Notice Board'), findsOneWidget);
      expect(find.text('1% completed'), findsOneWidget);

      await tester.tap(find.text('SBTE Syllabus'));
      await tester.pumpAndSettle();
      expect(find.text('1% Completed'), findsOneWidget);

      await tester.tap(find.text('Data Structures Using C'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Checkbox>(find.byType(Checkbox).first).value,
        isTrue,
      );
      expect(find.text('1/4 done'), findsOneWidget);
    },
  );
}
