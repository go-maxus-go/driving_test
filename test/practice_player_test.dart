import 'dart:math';

import 'package:driving_exam/data/catalog_repository.dart';
import 'package:driving_exam/models/question.dart';
import 'package:driving_exam/screens/home_screen.dart';
import 'package:driving_exam/screens/practice_player_screen.dart';
import 'package:driving_exam/services/progress_storage.dart';
import 'package:driving_exam/state/app_controller.dart';
import 'package:driving_exam/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

CatalogRepository _buildPlayerTestRepo() {
  final q1En = Question.fromJson({
    'theme_number': 'Theme 1.1.',
    'theme_name': 'Danger Teaching',
    'chapter_number': '1.1.01 Chapter',
    'chapter_name': 'Basic Forms',
    'question_id': '1.1.01-001-M',
    'question_number': '1.1.01-001-M',
    'points': '4 Points',
    'licenses': ['Basic material'],
    'question_text': 'What should you understand by defensive driving?',
    'options': [
      {'letter': 'A.', 'text': 'Not insisting on your rights'},
      {'letter': 'B.', 'text': 'Allowing for others mistakes'},
      {'letter': 'C.', 'text': 'Stopping at every crossroads'},
    ],
    'correct_answers': [
      {'letter': 'A.', 'text': 'Not insisting on your rights'},
      {'letter': 'B.', 'text': 'Allowing for others mistakes'},
    ],
    'comment': 'Defensive driving means anticipating mistakes.',
    'local_image_paths': <String>[],
    'local_video_paths': <String>[],
  });

  final q2En = Question.fromJson({
    'theme_number': 'Theme 2.7.',
    'theme_name': 'Technology',
    'chapter_number': '2.7.01 Chapter',
    'chapter_name': 'Tires',
    'question_id': '2.7.01-010',
    'question_number': '2.7.01-010',
    'points': '3 Points',
    'licenses': ['B'],
    'question_text': 'Minimum tire tread depth in mm?',
    'options': <Map<String, dynamic>>[],
    'correct_answers': [
      {'letter': '1,6', 'text': ''},
    ],
    'comment': 'Minimum legal tread depth is 1.6 mm.',
    'local_image_paths': <String>[],
    'local_video_paths': <String>[],
  });

  return CatalogRepository.fromQuestions(englishQuestions: [q1En, q2En]);
}

/// Deterministic RNG that forces a known non-identity permutation for 3 options
/// (`['A', 'B', 'C']` -> `['C', 'A', 'B']`).
class _ReversingRandom implements Random {
  @override
  int nextInt(int max) => 0;

  @override
  bool nextBool() => false;

  @override
  double nextDouble() => 0.0;
}

void main() {
  testWidgets(
    'PracticePlayer shuffles answers with alphabetical A/B/C labels, keeps nav buttons visible & disabled at ends, stabilizes numeric keypad, and grades by actual answers',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final controller = AppController(
        catalog: _buildPlayerTestRepo(),
        storage: InMemoryProgressStorage(),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: PracticePlayerScreen(
            controller: controller,
            enableNativeVideo: false,
            random: _ReversingRandom(),
            request: const PracticeLaunchRequest(
              title: 'Practice',
              questionIds: ['1.1.01-001-M', '2.7.01-010'],
              allowContinueSmartBatch: true,
            ),
          ),
        ),
      );

      // Initial live session counter: 0 right, 0 wrong, 2 left
      expect(find.byKey(const Key('session_correct_count')), findsOneWidget);
      expect(
        tester
            .widget<Text>(find.byKey(const Key('session_remaining_count')))
            .data,
        '2 left',
      );

      // On first question: Previous button IS visible (not hidden) and DISABLED;
      // Next/Skip button IS visible and ENABLED.
      final prevBtnQ1 = tester.widget<IconButton>(
        find.byKey(const Key('prev_question_btn')),
      );
      expect(prevBtnQ1.onPressed, isNull);

      final skipBtnQ1 = tester.widget<IconButton>(
        find.byKey(const Key('skip_question_btn')),
      );
      expect(skipBtnQ1.onPressed, isNotNull);
      expect(
        find.descendant(
          of: find.byKey(const Key('skip_question_btn')),
          matching: find.byIcon(Icons.arrow_forward_rounded),
        ),
        findsOneWidget,
      );
      expect(find.text('Skip'), findsNothing);

      // Verify answers are shuffled (not in canonical A, B, C order), yet
      // their displayed letters from top to bottom are strictly A., B., C.!
      final yA = tester.getTopLeft(find.byKey(const Key('option_card_A'))).dy;
      final yB = tester.getTopLeft(find.byKey(const Key('option_card_B'))).dy;
      final yC = tester.getTopLeft(find.byKey(const Key('option_card_C'))).dy;
      final orderedByY = [
        (y: yA, canonical: 'A'),
        (y: yB, canonical: 'B'),
        (y: yC, canonical: 'C'),
      ]..sort((a, b) => a.y.compareTo(b.y));

      expect(
        orderedByY.map((e) => e.canonical).toList(),
        isNot(equals(['A', 'B', 'C'])),
      );
      for (var i = 0; i < orderedByY.length; i++) {
        final canonical = orderedByY[i].canonical;
        final labelText = tester
            .widget<Text>(find.byKey(Key('option_letter_$canonical')))
            .data;
        expect(labelText, QuestionOption.alphabeticalLabelForIndex(i));
      }

      // No -M badge clutter on header
      expect(find.text('-M'), findsNothing);

      // Select canonical A (correct) and C (wrong), leaving B (correct) unselected
      await tester.tap(find.byKey(const Key('option_card_A')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('option_card_C')));
      await tester.pump();

      await tester.tap(find.byKey(const Key('primary_practice_cta')));
      await tester.pump();

      // Checkboxes remain visible
      expect(find.byIcon(Icons.check_box_rounded), findsNWidgets(2));
      expect(
        find.byIcon(Icons.check_box_outline_blank_rounded),
        findsOneWidget,
      );

      // Badges reflect actual answers (canonical A correct, B missed, C wrong)
      expect(find.byKey(const Key('badge_correct_A')), findsOneWidget);
      expect(find.byKey(const Key('badge_missed_B')), findsOneWidget);
      expect(find.byKey(const Key('badge_wrong_C')), findsOneWidget);
      expect(find.text('Wrong'), findsOneWidget);

      // Explanation card is displayed without Exam Variation Question (-M) box
      expect(find.byKey(const Key('explanation_card')), findsOneWidget);
      expect(find.text('Explanation'), findsOneWidget);
      expect(
        find.text('Defensive driving means anticipating mistakes.'),
        findsOneWidget,
      );
      expect(find.textContaining('Exam Variation Question'), findsNothing);

      // Retry button is an icon button (Icons.replay_rounded) with no 'Retry' text
      expect(find.byKey(const Key('retry_question_btn')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('retry_question_btn')),
          matching: find.byIcon(Icons.replay_rounded),
        ),
        findsOneWidget,
      );
      expect(find.text('Retry'), findsNothing);

      await tester.tap(find.byKey(const Key('retry_question_btn')));
      await tester.pump();

      expect(find.byKey(const Key('badge_wrong_C')), findsNothing);
      expect(find.text('Check Answer'), findsOneWidget);

      // Answer correctly by tapping the actual correct answers regardless of
      // their shuffled positions -> graded as correct!
      await tester.tap(find.byKey(const Key('option_card_A')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('option_card_B')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('primary_practice_cta')));
      await tester.pump();

      expect(find.byKey(const Key('badge_correct_A')), findsOneWidget);
      expect(find.byKey(const Key('badge_correct_B')), findsOneWidget);
      expect(
        tester
            .widget<Text>(find.byKey(const Key('session_correct_count')))
            .data,
        '1',
      );
      expect(find.byKey(const Key('explanation_card')), findsOneWidget);

      // Advance to Question 2 (last question, Numeric Input)
      await tester.tap(find.byKey(const Key('primary_practice_cta')));
      await tester.pump();

      expect(find.text('Minimum tire tread depth in mm?'), findsOneWidget);

      // On the last question: Previous button is ENABLED, and Next/Skip button
      // IS visible (not hidden) and DISABLED!
      final prevBtnQ2 = tester.widget<IconButton>(
        find.byKey(const Key('prev_question_btn')),
      );
      expect(prevBtnQ2.onPressed, isNotNull);

      final skipBtnQ2 = tester.widget<IconButton>(
        find.byKey(const Key('skip_question_btn')),
      );
      expect(skipBtnQ2.onPressed, isNull);

      // Navigate back to Q1 via Previous button
      await tester.tap(find.byKey(const Key('prev_question_btn')));
      await tester.pump();

      expect(
        find.text('What should you understand by defensive driving?'),
        findsOneWidget,
      );

      // Skip forward via right-arrow icon button to Question 2
      await tester.tap(find.byKey(const Key('skip_question_btn')));
      await tester.pump();

      // Measure display box height & numpad position BEFORE entering first digit
      final boxHeightBefore = tester
          .getSize(find.byKey(const Key('numeric_display_box')))
          .height;
      final keypadTopBefore = tester
          .getTopLeft(find.byKey(const Key('numpad_key_1')))
          .dy;

      // Enter first digit '1' -> display box height and keypad position must NOT jump!
      await tester.tap(find.byKey(const Key('numpad_key_1')));
      await tester.pump();

      final boxHeightAfter = tester
          .getSize(find.byKey(const Key('numeric_display_box')))
          .height;
      final keypadTopAfter = tester
          .getTopLeft(find.byKey(const Key('numpad_key_1')))
          .dy;
      expect(boxHeightAfter, boxHeightBefore);
      expect(keypadTopAfter, keypadTopBefore);

      // Finish entering 1.6 on custom numpad
      await tester.tap(find.byKey(const Key('numpad_key_decimal')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('numpad_key_6')));
      await tester.pump();

      await tester.tap(find.byKey(const Key('primary_practice_cta')));
      await tester.pump();

      // Explanation is expanded immediately without needing an extra tap!
      expect(find.text('Minimum legal tread depth is 1.6 mm.'), findsOneWidget);

      // Finish session -> verify Continue practice & Back to Menu (never Cockpit)
      await tester.tap(find.byKey(const Key('primary_practice_cta')));
      await tester.pumpAndSettle();

      expect(find.text('Session Complete!'), findsOneWidget);
      expect(find.text('Continue practice'), findsOneWidget);
      expect(find.text('Back to Menu'), findsOneWidget);
      expect(find.textContaining('25'), findsNothing);
      expect(find.textContaining('Cockpit'), findsNothing);
    },
  );

  testWidgets(
    'PracticePlayer renders question number, image, question, optional answer prefix, and answers in strict vertical order',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final qWithPrefix = Question.fromJson({
        'theme_number': 'Theme 1.2.',
        'theme_name': 'Behaviour In Traffic',
        'chapter_number': '1.2.06 Chapter',
        'chapter_name': 'Passing',
        'question_id': '1.2.06-002-B',
        'question_number': '1.2.06-002-B',
        'points': '4 Points',
        'licenses': ['Basic material'],
        'question_text': 'What must you heed in this situation?',
        'answer_prefix': 'You may',
        'options': [
          {'letter': 'A.', 'text': '- pass at walking speed'},
          {'letter': 'B.', 'text': '- overtake without slowing down'},
        ],
        'correct_answers': [
          {'letter': 'A.', 'text': '- pass at walking speed'},
        ],
        'comment': '',
        'local_image_paths': ['images/1_2_06-002-B.png'],
        'local_video_paths': <String>[],
      });

      final qWithoutPrefix = Question.fromJson({
        'theme_number': 'Theme 1.1.',
        'theme_name': 'Danger Teaching',
        'chapter_number': '1.1.01 Chapter',
        'chapter_name': 'Basic Forms',
        'question_id': '1.1.01-001',
        'question_number': '1.1.01-001',
        'points': '4 Points',
        'licenses': ['Basic material'],
        'question_text': 'What should you understand by defensive driving?',
        'answer_prefix': '',
        'options': [
          {'letter': 'A.', 'text': 'Not insisting on your rights'},
          {'letter': 'B.', 'text': 'Stopping at every crossroads'},
        ],
        'correct_answers': [
          {'letter': 'A.', 'text': 'Not insisting on your rights'},
        ],
        'comment': '',
        'local_image_paths': <String>[],
        'local_video_paths': <String>[],
      });

      final controller = AppController(
        catalog: CatalogRepository.fromQuestions(
          englishQuestions: [qWithPrefix, qWithoutPrefix],
        ),
        storage: InMemoryProgressStorage(),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: PracticePlayerScreen(
            controller: controller,
            enableNativeVideo: false,
            random: _ReversingRandom(),
            request: const PracticeLaunchRequest(
              title: 'Practice',
              questionIds: ['1.2.06-002-B', '1.1.01-001'],
            ),
          ),
        ),
      );

      final metaY = tester
          .getTopLeft(find.byKey(const Key('question_header_meta')))
          .dy;
      final mediaY = tester
          .getTopLeft(find.byKey(const Key('question_image_surface')))
          .dy;
      final questionY = tester
          .getTopLeft(find.byKey(const Key('question_text')))
          .dy;
      final prefixY = tester
          .getTopLeft(find.byKey(const Key('question_answer_prefix')))
          .dy;
      final firstOptionY = [
        tester.getTopLeft(find.byKey(const Key('option_card_A'))).dy,
        tester.getTopLeft(find.byKey(const Key('option_card_B'))).dy,
      ].reduce((a, b) => a < b ? a : b);

      expect(find.text('1.2.06-002-B • Behaviour In Traffic'), findsOneWidget);
      expect(find.text('You may'), findsOneWidget);
      expect(metaY, lessThan(mediaY));
      expect(mediaY, lessThan(questionY));
      expect(questionY, lessThan(prefixY));
      expect(prefixY, lessThan(firstOptionY));

      // Skip to question with empty answer_prefix -> prefix widget is omitted
      await tester.tap(find.byKey(const Key('skip_question_btn')));
      await tester.pump();

      expect(find.byKey(const Key('question_answer_prefix')), findsNothing);
      expect(find.text('You may'), findsNothing);
    },
  );
}
