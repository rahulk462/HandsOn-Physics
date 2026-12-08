import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/logging/debug_log.dart';
import '../../core/routing/router.dart';
import '../../models/experiment_mode.dart';
import '../../state/experiment_settings.dart';

/// Opens the home screen with one experiment chosen, for links a teacher
/// shares, such as `#/experiments/pendulum`.
class OpenExperiment extends ConsumerStatefulWidget {
  const OpenExperiment({super.key, required this.id});

  /// The experiment's wire name; `free-fall` works as well as `free_fall`.
  final String id;

  @override
  ConsumerState<OpenExperiment> createState() => _OpenExperimentState();
}

class _OpenExperimentState extends ConsumerState<OpenExperiment> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final mode = ExperimentMode.fromWire(widget.id.replaceAll('-', '_'));
      log.i('Opened a link to ${mode.wireName}');
      ref.read(experimentSettingsProvider.notifier).setMode(mode);
      context.go(Routes.home, extra: true);
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// The link [OpenExperiment] answers, on the page the app is served from.
Uri experimentLink(ExperimentMode mode, {Uri? base}) =>
    (base ?? Uri.base).replace(
      fragment: '${Routes.experiments}/${mode.wireName.replaceAll('_', '-')}',
    );
