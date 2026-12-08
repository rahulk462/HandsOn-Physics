import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../features/about/about_screen.dart';
import '../../features/calibration/calibration_screen.dart';
import '../../features/experiment/experiment_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/home/open_experiment.dart';
import '../../features/lab/lab_screen.dart';
import '../../features/learn/learn_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../experiments/catalog.dart';
import '../../models/experiment_mode.dart';
import '../logging/debug_log.dart';

/// Route paths, so screens never type raw strings.
abstract final class Routes {
  static const home = '/';
  static const calibrate = '/calibrate';
  static const experiment = '/experiment';
  static const settings = '/settings';
  static const about = '/about';
  static const learn = '/learn/:lesson';

  /// A shareable link that opens home with one experiment chosen.
  static const experiments = '/experiments';

  /// The learn page for one lesson, by its id.
  static String lesson(String id) => '/learn/$id';

  /// The lab screen of an experiment that has its own, by wire name.
  static const lab = '/lab/:mode';

  /// Where starting [mode] goes: its own lab screen, or setup for the
  /// tracker.
  static String start(ExperimentMode mode) =>
      experimentFor(mode).lab == null ? calibrate : '/lab/${mode.wireName}';
}

/// Flow: home (pick an experiment) → calibrate → experiment, or home →
/// lab for experiments with their own screen (sound, waves, optics).
/// Settings and the how-to-use page are reachable from home and from the experiment's banners.
/// Learn pages open from home and lead into setup. `/experiments/<id>`
/// links straight to one experiment on home, for teachers to share.
final appRouter = buildAppRouter();

/// A fresh router; tests build their own so each starts at [initialLocation].
GoRouter buildAppRouter({String initialLocation = Routes.home}) => GoRouter(
  initialLocation: initialLocation,
  observers: [_LogRoutes()],
  routes: [
    GoRoute(
      path: Routes.home,
      // A shared link opens its experiment's card straight away.
      builder: (_, state) => HomeScreen(openSelected: state.extra == true),
    ),
    GoRoute(
      path: Routes.calibrate,
      builder: (_, _) => const CalibrationScreen(),
    ),
    GoRoute(
      path: Routes.experiment,
      builder: (_, _) => const ExperimentScreen(),
    ),
    GoRoute(path: Routes.settings, builder: (_, _) => const SettingsScreen()),
    GoRoute(path: Routes.about, builder: (_, _) => const AboutScreen()),
    GoRoute(
      path: '${Routes.experiments}/:id',
      builder: (_, state) => OpenExperiment(id: state.pathParameters['id']!),
    ),
    GoRoute(
      path: Routes.lab,
      builder: (_, state) => LabScreen(
        mode: ExperimentMode.fromWire(state.pathParameters['mode']!),
      ),
    ),
    GoRoute(
      path: Routes.learn,
      builder: (_, state) =>
          LearnScreen(lessonId: state.pathParameters['lesson']!),
    ),
  ],
);

/// Writes each screen change to the debug log.
class _LogRoutes extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      log.i('Opened ${_name(route)} over ${_name(previousRoute)}');

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      log.i('Closed ${_name(route)}, back to ${_name(previousRoute)}');

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      log.i('Replaced ${_name(oldRoute)} with ${_name(newRoute)}');

  static String _name(Route<dynamic>? route) => route == null
      ? 'nothing'
      : (route.settings.name ?? '${route.runtimeType}');
}
