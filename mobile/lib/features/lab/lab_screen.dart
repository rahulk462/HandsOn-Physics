import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/routing/router.dart';
import '../../core/theme/app_icons.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../experiments/catalog.dart';
import '../../models/experiment_mode.dart';
import '../learn/lesson.dart';

/// The screen for an experiment with its own lab, such as sound, which
/// measures with the microphone instead of tracking an object.
class LabScreen extends StatelessWidget {
  const LabScreen({super.key, required this.mode});

  final ExperimentMode mode;

  @override
  Widget build(BuildContext context) {
    final experiment = experimentFor(mode);
    final lab = experiment.lab;
    return Theme(
      data: AppTheme.dark(),
      child: Scaffold(
        backgroundColor: AppColors.graphite,
        appBar: AppBar(
          title: Text(experiment.label),
          leading: IconButton(
            tooltip: 'Back',
            icon: const Icon(AppIcons.arrowLeft),
            onPressed: () =>
                context.canPop() ? context.pop() : context.go(Routes.home),
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  context.push(Routes.lesson(Lesson.forMode(mode).id)),
              child: const Text('How it works'),
            ),
            const SizedBox(width: AppSpace.sm),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.lg,
                  0,
                  AppSpace.lg,
                  AppSpace.xxxl,
                ),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpace.sm),
                    child: Text(
                      experiment.question,
                      style: AppType.body.copyWith(
                        color: AppColors.inkMutedDark,
                      ),
                    ),
                  ),
                  if (lab != null) lab(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
