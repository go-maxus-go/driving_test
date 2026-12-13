import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:fvp/fvp.dart' as fvp;
import 'package:material_ui/material_ui.dart';

import 'screens/app_shell.dart';
import 'screens/exam_player_screen.dart';
import 'screens/home_screen.dart';
import 'screens/practice_player_screen.dart';
import 'screens/progress_screen.dart';
import 'screens/topics_screen.dart';
import 'state/app_controller.dart';
import 'theme/app_theme.dart';
import 'widgets/app_loading_screen.dart';
import 'widgets/first_launch_language_dialog.dart';
import 'widgets/media_cache_scope.dart';

bool get _isMobilePlatform =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

Future<void> configureSystemUi() async {
  if (!_isMobilePlatform) return;
  await SystemChrome.setSystemUIChangeCallback(null);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
}

void main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  binding.deferFirstFrame();
  await configureSystemUi();

  if (!kIsWeb) {
    try {
      fvp.registerWith(
        options: {
          'platforms': ['linux', 'windows'],
        },
      );
    } catch (_) {
      // Safe fallback when headless or unsupported environment.
    }
  }

  try {
    final ctrl = await AppController.initialize();
    runApp(DrivingExamApp(controller: ctrl));
  } catch (e) {
    runApp(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        home: AppLoadingScreen(statusText: e.toString()),
      ),
    );
  } finally {
    binding.allowFirstFrame();
  }
}

class DrivingExamApp extends StatelessWidget {
  const DrivingExamApp({
    super.key,
    required this.controller,
    this.topicsBuilder,
    this.progressBuilder,
    this.onOpenPractice,
    this.onOpenExam,
    this.enableNativeVideo = true,
    this.promptFirstLaunchLanguage = true,
  });

  final AppController controller;
  final WidgetBuilder? topicsBuilder;
  final WidgetBuilder? progressBuilder;
  final void Function(BuildContext context, PracticeLaunchRequest request)?
  onOpenPractice;
  final void Function(BuildContext context)? onOpenExam;
  final bool enableNativeVideo;
  final bool promptFirstLaunchLanguage;

  void _defaultOpenPractice(BuildContext context, PracticeLaunchRequest req) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PracticePlayerScreen(
          controller: controller,
          request: req,
          enableNativeVideo: enableNativeVideo,
        ),
      ),
    );
  }

  void _defaultOpenExam(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ExamPlayerScreen(
          controller: controller,
          onPracticeMistakes: (req) =>
              (onOpenPractice ?? _defaultOpenPractice)(context, req),
          enableNativeVideo: enableNativeVideo,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        return MediaCacheScope(
          cache: controller.mediaCache,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            title: controller.strings.appTitle,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: controller.themeMode,
            home: _AppHomeHost(
              controller: controller,
              promptFirstLaunchLanguage: promptFirstLaunchLanguage,
              topicsBuilder: topicsBuilder,
              progressBuilder: progressBuilder,
              onOpenPractice: onOpenPractice ?? _defaultOpenPractice,
              onOpenExam: onOpenExam ?? _defaultOpenExam,
            ),
          ),
        );
      },
    );
  }
}

class _AppHomeHost extends StatefulWidget {
  const _AppHomeHost({
    required this.controller,
    required this.promptFirstLaunchLanguage,
    required this.topicsBuilder,
    required this.progressBuilder,
    required this.onOpenPractice,
    required this.onOpenExam,
  });

  final AppController controller;
  final bool promptFirstLaunchLanguage;
  final WidgetBuilder? topicsBuilder;
  final WidgetBuilder? progressBuilder;
  final void Function(BuildContext context, PracticeLaunchRequest request)
  onOpenPractice;
  final void Function(BuildContext context) onOpenExam;

  @override
  State<_AppHomeHost> createState() => _AppHomeHostState();
}

class _AppHomeHostState extends State<_AppHomeHost> {
  @override
  void initState() {
    super.initState();
    if (widget.promptFirstLaunchLanguage &&
        !widget.controller.hasChosenLanguage) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          FirstLaunchLanguageDialog.showIfNeeded(context, widget.controller);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      controller: widget.controller,
      topicsBuilder:
          widget.topicsBuilder ??
          (_) => TopicsScreen(
            controller: widget.controller,
            onStartPractice: (req) => widget.onOpenPractice(context, req),
          ),
      progressBuilder:
          widget.progressBuilder ??
          (_) => ProgressScreen(
            controller: widget.controller,
            onStartPractice: (req) => widget.onOpenPractice(context, req),
            onStartExam: () => widget.onOpenExam(context),
          ),
      onOpenPractice: (req) => widget.onOpenPractice(context, req),
      onOpenExam: () => widget.onOpenExam(context),
    );
  }
}
