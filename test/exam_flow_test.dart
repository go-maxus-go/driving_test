import 'dart:math';

import 'package:driving_exam/data/catalog_repository.dart';
import 'package:driving_exam/l10n/app_language.dart';
import 'package:driving_exam/models/answer_evaluation.dart';
import 'package:driving_exam/models/question.dart';
import 'package:driving_exam/screens/exam_player_screen.dart';
import 'package:driving_exam/services/exam_engine.dart';
import 'package:driving_exam/services/progress_storage.dart';
import 'package:driving_exam/state/app_controller.dart';
import 'package:driving_exam/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _SwapRandom implements Random {
  @override
  int nextInt(int max) => 0;

  @override
  bool nextBool() => false;

  @override
  double nextDouble() => 0.0;
}

CatalogRepository _buildExamTestRepo() {
  final questions = <Question>[];
  for (var i = 1; i <= 20; i++) {
    final id = '1.1.01-${i.toString().padLeft(3, '0')}';
    final isFirstVideo = i == 1;
    questions.add(
      Question.fromJson({
        'theme_number': 'Theme 1.1.',
        'theme_name': 'Danger Teaching',
        'chapter_number': '1.1.01 Chapter',
        'chapter_name': 'Hazards',
        'question_id': id,
        'question_number': id,
        'points': i <= 2 ? '5 Points' : '3 Points',
        'licenses': ['Basic material'],
        'question_text': 'Exam Basic Question $i',
        'answer_prefix': isFirstVideo ? 'The driver in front' : '',
        'options': [
          {'letter': 'A.', 'text': 'Safe action'},
          {'letter': 'B.', 'text': 'Risky action'},
        ],
        'correct_answers': [
          {'letter': 'A.', 'text': 'Safe action'},
        ],
        'comment': 'Detailed explanation for $id',
        'local_image_paths': isFirstVideo
            ? ['images/1_1_02-049.png']
            : <String>[],
        'local_video_paths': isFirstVideo
            ? ['videos/1_1_02-049.mp4']
            : <String>[],
      }),
    );
  }
  for (var i = 1; i <= 10; i++) {
    final id = '2.7.01-${i.toString().padLeft(3, '0')}';
    questions.add(
      Question.fromJson({
        'theme_number': 'Theme 2.7.',
        'theme_name': 'Technology',
        'chapter_number': '2.7.01 Chapter',
        'chapter_name': 'Brakes',
        'question_id': id,
        'question_number': id,
        'points': '3 Points',
        'licenses': ['B'],
        'question_text': 'Exam Class B Question $i',
        'answer_prefix': i == 10 ? 'You must' : '',
        'options': [
          {'letter': 'A.', 'text': 'Safe action'},
          {'letter': 'B.', 'text': 'Risky action'},
        ],
        'correct_answers': [
          {'letter': 'A.', 'text': 'Safe action'},
        ],
        'comment': 'Detailed explanation for $id',
        'local_image_paths': <String>[],
        'local_video_paths': <String>[],
      }),
    );
  }
  return CatalogRepository.fromQuestions(englishQuestions: questions);
}

void main() {
  testWidgets(
    'ExamPlayer shuffles options with alphabetical letters, enforces 2-phase video lock, grades 30 questions by actual answers, filters via single Mistakes Only checkbox, and retries the exact same exam',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final repo = _buildExamTestRepo();
      final allIds = repo
          .questionsFor(AppLanguage.en)
          .map((q) => q.questionId)
          .toList();

      // Pre-fill Q2..Q29 right, leave Q30 wrong (3 error points -> PASSED with 3/10!)
      final prefilledSubs = <String, AnswerSubmission>{
        for (var i = 1; i < 29; i++)
          allIds[i]: const AnswerSubmission(selectedLetters: {'A'}),
        allIds[29]: const AnswerSubmission(selectedLetters: {'B'}),
      };

      final activeExam = ActiveExamSession(
        sessionId: 'exam_ui_test',
        questionIds: allIds,
        startedAtMs: 1000,
        submissions: prefilledSubs,
      );

      final controller = AppController(
        catalog: repo,
        storage: InMemoryProgressStorage(),
        initialData: PersistedUserData(activeExam: activeExam),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: ExamPlayerScreen(
            controller: controller,
            enableNativeVideo: false,
            random: _SwapRandom(),
          ),
        ),
      );

      // Q1 is a video question -> Phase 1 hides question text, answer prefix & options!
      expect(find.text('Exam Basic Question 1'), findsNothing);
      expect(find.byKey(const Key('question_answer_prefix')), findsNothing);
      expect(find.text('Plays remaining: 5 of 5'), findsOneWidget);

      // Watch video again -> decrements remaining plays to 4 of 5
      await tester.tap(find.byKey(const Key('exam_watch_video_again_btn')));
      await tester.pump();
      expect(find.text('Plays remaining: 4 of 5'), findsOneWidget);

      // Reveal question & answers -> locks video to freeze-frame and shows stem + answer prefix!
      await tester.tap(find.byKey(const Key('reveal_exam_video_question_btn')));
      await tester.pump();
      expect(find.text('Exam Basic Question 1'), findsOneWidget);
      expect(find.byKey(const Key('question_answer_prefix')), findsOneWidget);
      expect(find.text('The driver in front'), findsOneWidget);
      expect(find.byKey(const Key('freeze_frame_badge')), findsOneWidget);
      expect(find.text('Locked'), findsOneWidget);

      // Verify media -> question -> answer prefix -> answers vertical order
      final mediaY = tester
          .getTopLeft(find.byKey(const Key('question_image_surface')))
          .dy;
      final questionY = tester
          .getTopLeft(find.byKey(const Key('question_text')))
          .dy;
      final prefixY = tester
          .getTopLeft(find.byKey(const Key('question_answer_prefix')))
          .dy;

      // Verify options are shuffled ([B, A]) while displayed labels remain A., B.
      final yA = tester.getTopLeft(find.byKey(const Key('option_card_A'))).dy;
      final yB = tester.getTopLeft(find.byKey(const Key('option_card_B'))).dy;
      expect(mediaY, lessThan(questionY));
      expect(questionY, lessThan(prefixY));
      expect(prefixY, lessThan(yB));
      expect(yB, lessThan(yA));
      expect(
        tester.widget<Text>(find.byKey(const Key('option_letter_B'))).data,
        'A.',
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('option_letter_A'))).data,
        'B.',
      );

      // Verify points, topic name, and flag button are NOT displayed during exam
      expect(find.textContaining('Points •'), findsNothing);
      expect(find.textContaining('Grundstoff'), findsNothing);
      expect(find.byKey(const Key('flag_exam_question_btn')), findsNothing);

      // Verify Next Question button has clean label without Q suffix
      expect(find.text('Next Question'), findsOneWidget);
      expect(find.text('Next Question (Q2)'), findsNothing);

      // Attempting to submit while Q1 is unanswered prompts "Jump to Question 1"
      await tester.tap(find.byKey(const Key('header_submit_exam_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Jump to Question 1'), findsOneWidget);
      await tester.tap(find.byKey(const Key('jump_to_open_question_btn')));
      await tester.pumpAndSettle();

      // Select actual correct answer ('Safe action', displayed as 'B.') -> graded correct!
      await tester.tap(find.byKey(const Key('option_card_A')));
      await tester.pump();

      // Submit exam directly from header
      await tester.tap(find.byKey(const Key('header_submit_exam_btn')));
      await tester.pumpAndSettle();

      // Verdict screen shows PASSED with 3 / 10 Error Points, no "New Exam" button!
      expect(find.text('PASSED! (BESTANDEN)'), findsOneWidget);
      expect(find.text('3 / 10 Error Points (max 10 allowed)'), findsOneWidget);
      expect(find.byKey(const Key('verdict_new_exam_btn')), findsNothing);
      expect(find.text('New Exam'), findsNothing);

      // Single checkbox "Mistakes Only (1)" is checked by default, showing only Q30
      expect(
        find.byKey(const Key('verdict_mistakes_only_checkbox')),
        findsOneWidget,
      );
      expect(find.text('Mistakes Only (1)'), findsOneWidget);
      expect(
        find.byKey(const Key('verdict_answer_prefix_2.7.01-010')),
        findsOneWidget,
      );
      expect(find.text('You must'), findsOneWidget);
      expect(find.text('Detailed explanation for 2.7.01-010'), findsOneWidget);
      expect(find.text('Exam Basic Question 2'), findsNothing);

      // Uncheck "Mistakes Only (1)" -> all 30 questions appear!
      await tester.tap(find.byKey(const Key('verdict_mistakes_only_checkbox')));
      await tester.pumpAndSettle();
      expect(find.text('Exam Basic Question 1'), findsOneWidget);

      // Tap "Retry" -> restarts the exact same 30-question exam from Q1 with empty answers!
      expect(find.byKey(const Key('retry_exam_btn')), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      await tester.tap(find.byKey(const Key('retry_exam_btn')));
      await tester.pumpAndSettle();

      expect(controller.activeExam, isNotNull);
      expect(controller.activeExam!.questionIds, equals(allIds));
      expect(controller.activeExam!.submissions, isEmpty);
      expect(find.byKey(const Key('exam_question_counter')), findsOneWidget);
    },
  );
}
