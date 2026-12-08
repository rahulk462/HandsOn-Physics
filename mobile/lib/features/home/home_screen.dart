import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/routing/router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/logging/debug_log.dart';
import '../../services/camera/video_file_source.dart';
import '../../state/experiment_settings.dart';
import '../../state/video_input.dart';
import '../../core/theme/app_icons.dart';
import '../learn/lesson.dart';
import '../../experiments/catalog.dart';
import '../../models/experiment_mode.dart';
import 'widgets/experiment_orbit.dart';
import 'widgets/laboratory_exhibit.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key, this.openSelected = false});

  /// Opens the chosen experiment's card at once, for a shared link.
  final bool openSelected;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  late bool _open = widget.openSelected;

  @override
  void didUpdateWidget(HomeScreen old) {
    super.didUpdateWidget(old);
    if (widget.openSelected && !old.openSelected) _open = true;
  }

  void _choose(ExperimentMode mode) {
    final settings = ref.read(experimentSettingsProvider.notifier);
    final current = ref.read(experimentSettingsProvider).mode;
    // Choosing the open experiment again closes it.
    if (_open && current == mode) {
      setState(() => _open = false);
      return;
    }
    settings.setMode(mode);
    setState(() => _open = true);
  }

  void _close() => setState(() => _open = false);

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(experimentSettingsProvider);
    final item = experimentFor(settings.mode);
    final reduced = MediaQuery.disableAnimationsOf(context);
    final link = TextButton.styleFrom(
      minimumSize: const Size(48, 48),
      foregroundColor: AppColors.instrumentAccentDark,
      textStyle: AppType.label,
    );
    return Theme(
      data: AppTheme.dark(),
      child: Scaffold(
        backgroundColor: AppColors.graphiteDeep,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final desktop = constraints.maxWidth >= 960;
              final gutter = desktop ? 48.0 : 20.0;
              final stageHeight = desktop
                  ? (constraints.maxHeight - 210).clamp(520.0, 760.0)
                  : (constraints.maxWidth * 1.45).clamp(440.0, 620.0);
              final page = SingleChildScrollView(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(gutter, AppSpace.lg, gutter, 24),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          IconButton(
                            style: IconButton.styleFrom(
                              minimumSize: const Size(48, 48),
                            ),
                            tooltip: 'How to use this app',
                            onPressed: () => context.push(Routes.about),
                            icon: const Icon(AppIcons.info, size: 22),
                          ),
                          Expanded(
                            child: Column(
                              children: [
                                Text(
                                  'HandsOn Physics',
                                  textAlign: TextAlign.center,
                                  style: AppType.title.copyWith(
                                    fontSize: desktop ? 26 : 22,
                                    color: AppColors.vellum,
                                  ),
                                ),
                                const SizedBox(height: AppSpace.xs),
                                Text(
                                  'The kinetic laboratory',
                                  textAlign: TextAlign.center,
                                  style: AppType.caption.copyWith(
                                    color: AppColors.inkMutedDark,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            style: IconButton.styleFrom(
                              minimumSize: const Size(48, 48),
                            ),
                            tooltip: 'Settings',
                            onPressed: () => context.push(Routes.settings),
                            icon: const Icon(Icons.tune, size: 22),
                          ),
                        ],
                      ),
                      SizedBox(
                        height: stageHeight,
                        child: ExperimentOrbit(
                          selected: settings.mode,
                          paused: _open,
                          onOpen: _choose,
                        ),
                      ),
                      Text(
                        'Choose an experiment',
                        textAlign: TextAlign.center,
                        style: AppType.caption.copyWith(
                          color: AppColors.inkMutedDark,
                        ),
                      ),
                      const SizedBox(height: AppSpace.lg),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: AppSpace.xl,
                        children: [
                          TextButton.icon(
                            style: link,
                            onPressed: () =>
                                context.push(Routes.lesson(Lesson.basicsId)),
                            icon: const Icon(AppIcons.arrowRight, size: 18),
                            label: const Text(
                              'New to vectors? Start with the basics',
                            ),
                          ),
                          if (canOpenVideoFiles && item.lab == null)
                            TextButton.icon(
                              style: link,
                              onPressed: () => _openVideo(context, ref),
                              icon: const Icon(AppIcons.uploadSimple, size: 18),
                              label: const Text(
                                'Analyze a recorded video instead',
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpace.lg),
                      TextButton(
                        onPressed: () => context.push(Routes.settings),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.inkMutedDark,
                        ),
                        child: Text(
                          'Backend: ${Uri.tryParse(settings.backendUrl)?.authority ?? settings.backendUrl}',
                          textAlign: TextAlign.center,
                          style: AppType.caption,
                        ),
                      ),
                    ],
                  ),
                ),
              );
              return CallbackShortcuts(
                bindings: {
                  if (_open)
                    const SingleActivator(LogicalKeyboardKey.escape): _close,
                },
                child: Stack(
                  children: [
                    Positioned.fill(child: page),
                    if (_open)
                      Positioned.fill(
                        child: GestureDetector(
                          onTap: _close,
                          child: ColoredBox(
                            color: AppColors.graphiteDeep.withValues(
                              alpha: .72,
                            ),
                          ),
                        ),
                      ),
                    Positioned.fill(
                      child: IgnorePointer(
                        ignoring: !_open,
                        child: AnimatedSwitcher(
                          duration: reduced
                              ? Duration.zero
                              : AppMotion.standard,
                          switchInCurve: AppMotion.ease,
                          transitionBuilder: (child, animation) =>
                              FadeTransition(
                                opacity: animation,
                                child: ScaleTransition(
                                  scale: Tween(
                                    begin: .94,
                                    end: 1.0,
                                  ).animate(animation),
                                  child: child,
                                ),
                              ),
                          child: _open
                              ? _ExperimentCard(
                                  key: const ValueKey('experiment-card'),
                                  mode: settings.mode,
                                  maxHeight: constraints.maxHeight,
                                  onClose: _close,
                                  onStart: () async {
                                    // A video opened earlier gives way to the
                                    // camera.
                                    await ref
                                        .read(videoInputProvider.notifier)
                                        .close();
                                    if (context.mounted) {
                                      await context.push(
                                        Routes.start(settings.mode),
                                      );
                                    }
                                  },
                                  onLearn: () => context.push(
                                    Routes.lesson(
                                      Lesson.forMode(settings.mode).id,
                                    ),
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// The chosen experiment, opened over the orbit.
class _ExperimentCard extends StatelessWidget {
  const _ExperimentCard({
    super.key,
    required this.mode,
    required this.maxHeight,
    required this.onClose,
    required this.onStart,
    required this.onLearn,
  });

  final ExperimentMode mode;
  final double maxHeight;
  final VoidCallback onClose, onStart, onLearn;

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 600;
    final inset = narrow ? AppSpace.lg : AppSpace.xl;
    return Center(
      child: Padding(
        padding: EdgeInsets.all(narrow ? AppSpace.sm : AppSpace.md),
        child: CallbackShortcuts(
          bindings: {const SingleActivator(LogicalKeyboardKey.escape): onClose},
          child: Focus(
            autofocus: true,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 680,
                maxHeight: maxHeight - AppSpace.lg,
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.graphite,
                  borderRadius: AppRadii.panelAll,
                  border: Border.all(
                    color: AppColors.instrumentAccentDark.withValues(alpha: .4),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.instrumentAccentDark.withValues(
                        alpha: .12,
                      ),
                      blurRadius: 48,
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: AppRadii.panelAll,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Align(
                        alignment: Alignment.centerRight,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(
                            0,
                            AppSpace.xs,
                            AppSpace.xs,
                            0,
                          ),
                          child: IconButton(
                            style: IconButton.styleFrom(
                              minimumSize: const Size(48, 48),
                            ),
                            tooltip: 'Close experiment',
                            onPressed: onClose,
                            icon: const Icon(Icons.close, size: 20),
                          ),
                        ),
                      ),
                      Flexible(
                        child: SingleChildScrollView(
                          padding: EdgeInsets.fromLTRB(inset, 0, inset, inset),
                          child: LaboratoryExhibit(
                            mode: mode,
                            onStart: onStart,
                            onLearn: onLearn,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens a video in place of the camera, then goes to setup with it.
Future<void> _openVideo(BuildContext context, WidgetRef ref) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    final opened = await ref.read(videoInputProvider.notifier).open();
    if (opened && context.mounted) await context.push(Routes.calibrate);
  } on VideoFileException catch (error) {
    messenger?.showSnackBar(SnackBar(content: Text(error.message)));
  } catch (error, stack) {
    log.e('Opening a video failed', error, stack);
    messenger?.showSnackBar(
      const SnackBar(
        content: Text("Couldn't open that video. Try another file."),
      ),
    );
  }
}
