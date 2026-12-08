import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/config/app_config.dart';
import '../core/logging/debug_log.dart';
import '../features/settings/backend_url.dart';
import '../services/network/local_tracker.dart';
import '../models/experiment_mode.dart';
import '../models/rolling_shape.dart';

/// What the user has chosen for the current experiment: mode, mass, which
/// vectors to draw, and which backend measures it.
class ExperimentSettings {
  const ExperimentSettings({
    this.mode = ExperimentMode.ramp,
    this.massKg = AppConfig.defaultMassKg,
    this.secondMassKg = AppConfig.defaultMassKg,
    this.slidingBody = false,
    this.rollingShape = RollingShape.cylinder,
    this.showVelocity = true,
    this.showAcceleration = true,
    this.showForces = true,
    this.backendUrl = AppConfig.defaultBackendUrl,
  });

  final ExperimentMode mode;
  final double massKg;

  /// In a two-object experiment, the mass of the object marked second.
  /// Only momentum sends it; collision uses [massKg] for both.
  final double secondMassKg;

  /// On the ramp: a block that slides (true) or a ball that rolls (false).
  /// Only a sliding block has a friction coefficient and heat to report.
  final bool slidingBody;

  /// In the rolling race: which shape is rolling, for its I / (mR²).
  final RollingShape rollingShape;
  final bool showVelocity;
  final bool showAcceleration;
  final bool showForces;
  final String backendUrl;

  ExperimentSettings copyWith({
    ExperimentMode? mode,
    double? massKg,
    double? secondMassKg,
    bool? slidingBody,
    RollingShape? rollingShape,
    bool? showVelocity,
    bool? showAcceleration,
    bool? showForces,
    String? backendUrl,
  }) => ExperimentSettings(
    mode: mode ?? this.mode,
    massKg: massKg ?? this.massKg,
    secondMassKg: secondMassKg ?? this.secondMassKg,
    slidingBody: slidingBody ?? this.slidingBody,
    rollingShape: rollingShape ?? this.rollingShape,
    showVelocity: showVelocity ?? this.showVelocity,
    showAcceleration: showAcceleration ?? this.showAcceleration,
    showForces: showForces ?? this.showForces,
    backendUrl: backendUrl ?? this.backendUrl,
  );
}

class ExperimentSettingsController extends Notifier<ExperimentSettings> {
  @override
  ExperimentSettings build() {
    final linked = linkedBackendUrl();
    if (linked != null) log.i('Backend from the classroom link: $linked');
    // Tracking on this device keeps up with the camera; the shared online
    // server is slower and lags. The session falls back to the server if this
    // device can't start the tracker or runs it too slowly.
    final local = linked == null && LocalTracker.supported;
    if (local) LocalTracker.preload();
    return ExperimentSettings(
      backendUrl:
          linked ?? (local ? LocalTracker.url : AppConfig.defaultBackendUrl),
    );
  }

  void setMode(ExperimentMode mode) {
    state = state.copyWith(mode: mode);
    log.i('Mode set to ${mode.wireName}');
  }

  /// Mass is clamped to a sensible tabletop range: 1 g to 10 kg.
  void setMass(double kg) {
    state = state.copyWith(massKg: kg.clamp(0.001, 10.0));
    log.i('Mass set to ${state.massKg} kg');
  }

  /// The second object's mass, clamped like [setMass].
  void setSecondMass(double kg) {
    state = state.copyWith(secondMassKg: kg.clamp(0.001, 10.0));
    log.i('Second mass set to ${state.secondMassKg} kg');
  }

  void setSlidingBody(bool sliding) {
    if (sliding == state.slidingBody) return;
    state = state.copyWith(slidingBody: sliding);
    log.i('Ramp body set to ${sliding ? 'sliding block' : 'rolling ball'}');
  }

  void setRollingShape(RollingShape shape) {
    if (shape == state.rollingShape) return;
    state = state.copyWith(rollingShape: shape);
    log.i('Rolling shape set to ${shape.wireName}');
  }

  void toggleVelocity() {
    state = state.copyWith(showVelocity: !state.showVelocity);
    log.i('Velocity arrows ${state.showVelocity ? 'on' : 'off'}');
  }

  void toggleAcceleration() {
    state = state.copyWith(showAcceleration: !state.showAcceleration);
    log.i('Acceleration arrows ${state.showAcceleration ? 'on' : 'off'}');
  }

  void toggleForces() {
    state = state.copyWith(showForces: !state.showForces);
    log.i('Force arrows ${state.showForces ? 'on' : 'off'}');
  }

  void setBackendUrl(String url) {
    state = state.copyWith(backendUrl: url.trim());
    log.i('Backend set to ${state.backendUrl}');
  }
}

final experimentSettingsProvider =
    NotifierProvider<ExperimentSettingsController, ExperimentSettings>(
      ExperimentSettingsController.new,
    );
