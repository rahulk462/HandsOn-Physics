import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hands_on_physics/models/experiment_mode.dart';
import 'package:hands_on_physics/models/physics_state.dart';
import 'package:hands_on_physics/models/session_config.dart';
import 'package:hands_on_physics/models/vec2.dart';
import 'package:hands_on_physics/models/video_timing.dart';
import 'package:hands_on_physics/services/camera/video_file_source.dart';
import 'package:hands_on_physics/services/network/recorded_analysis.dart';
import 'package:hands_on_physics/state/calibration_controller.dart';
import 'package:hands_on_physics/state/experiment_settings.dart';
import 'package:hands_on_physics/state/session_controller.dart';
import 'package:hands_on_physics/state/video_input.dart';

EncodedFrame _frame(double t) => EncodedFrame(
  jpeg: Uint8List.fromList([1, 2, 3]),
  size: const FrameSize(320, 240),
  captureTime: t,
);

/// A 4 s clip at 30 fps: frame k shows video time k / 30.
class _FakeVideo implements VideoFileSource {
  @override
  String get name => 'video file';
  @override
  String get fileName => 'drop.mov';
  @override
  double get duration => 4;
  @override
  double? get fileFps => 30;
  final _position = ValueNotifier<double>(0);
  @override
  ValueListenable<double> get position => _position;
  @override
  final ValueNotifier<bool> playing = ValueNotifier(false);
  @override
  bool isRunning = false;
  int captures = 0;
  double? extractedFrom, extractedTo;

  @override
  Future<void> start() async => isRunning = true;
  @override
  Future<void> stop() async {}
  @override
  FrameSize? get frameSize => const FrameSize(320, 240);
  @override
  Future<EncodedFrame?> capture({int width = 320}) async {
    captures++;
    return _frame(position.value);
  }

  @override
  Future<void> seek(double t) async => _position.value = t;
  @override
  Future<void> step(int frames) async => _position.value += frames / 30;
  @override
  void play() {}
  @override
  void pause() {}
  @override
  Future<List<EncodedFrame>> extractFrames({
    required double from,
    required double to,
    required double fileFps,
    required int maxFrames,
    void Function(double)? progress,
    bool Function()? cancelled,
  }) async {
    extractedFrom = from;
    extractedTo = to;
    final first = (from * fileFps).round() + 1;
    final last = (to * fileFps).floor();
    return [
      for (var k = first; k <= last && k - first < maxFrames; k++)
        _frame(k / fileFps),
    ];
  }

  @override
  void dispose() {}
  @override
  Widget buildPreview(BuildContext context) => const SizedBox.expand();
}

/// Answers every image the way the backend does, echoing its timestamp.
Future<(HttpServer, List<Map<String, dynamic>>)> _backend() async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  final sent = <Map<String, dynamic>>[];
  server.transform(WebSocketTransformer()).listen((ws) {
    Map<String, dynamic>? meta;
    ws.listen((data) {
      if (data is String) {
        final m = jsonDecode(data) as Map<String, dynamic>;
        if (m['type'] != 'config') meta = m;
        return;
      }
      final m = meta!;
      sent.add(m);
      ws.add(
        jsonEncode(
          m['type'] == 'initialize'
              ? {
                  'type': 'initialization',
                  'frame_id': m['frame_id'],
                  'status': 'initialized',
                }
              : {
                  'type': 'state',
                  'frame_id': m['frame_id'],
                  'timestamp': m['timestamp'],
                  'tracked': true,
                  'pixel': {'x': 100, 'y': 100},
                  'position': {'x': 0.1, 'y': 0.2},
                },
        ),
      );
    });
  });
  return (server, sent);
}

void main() {
  late _FakeVideo video;
  late ProviderContainer container;

  setUp(() {
    video = _FakeVideo();
    container = ProviderContainer(
      overrides: [
        frameSourceProvider.overrideWithValue(video),
        videoInputProvider.overrideWith(_SlowMotionInput.new),
      ],
    );
    addTearDown(container.dispose);
    container
        .read(experimentSettingsProvider.notifier)
        .setMode(ExperimentMode.freeFall);
  });

  SessionController session() => container.read(sessionProvider.notifier);

  void selectAt(double videoSeconds) {
    container.read(calibrationProvider.notifier)
      ..setRulerStart(const Vec2(0, 0))
      ..setRulerEnd(const Vec2(100, 0))
      ..selectObject(
        const Vec2(80, 90),
        const PixelRect(64, 74, 32, 32),
        _frame(videoSeconds),
      )
      ..confirmSelection();
  }

  test('a video session streams nothing until analysis is asked for', () async {
    await session().start();
    final state = container.read(sessionProvider);
    expect(state.fromVideo, isTrue);
    expect(state.phase, SessionPhase.paused);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(video.captures, 0);
    session().resume();
    expect(container.read(sessionProvider).phase, SessionPhase.paused);
    await session().stop();
  });

  test('slow motion frames reach the backend in real time', () async {
    final (server, sent) = await _backend();
    addTearDown(() => server.close(force: true));
    container
        .read(experimentSettingsProvider.notifier)
        .setBackendUrl('ws://127.0.0.1:${server.port}/ws/frames');
    selectAt(1.0);
    await session().start();
    await session().analyzeVideo();

    final state = container.read(sessionProvider);
    expect(state.recordingPhase, RecordingPhase.complete, reason: '$state');
    // 10 s of real time is 80 s of 8x slow motion, so the clip's end
    // limits this run.
    expect(video.extractedFrom, 1.0);
    expect(video.extractedTo, 4.0);
    expect(sent.first['type'], 'initialize');
    expect(sent.first['timestamp'], closeTo(1.0 / 8, 1e-9));
    final times = [for (final m in sent.skip(1)) m['timestamp'] as num];
    expect(times, hasLength(90));
    expect(times.first, closeTo((31 / 30) / 8, 1e-9));
    // 240 real frames per second.
    expect(times[1] - times[0], closeTo(1 / 240, 1e-9));

    // Scrubbing the video picks the measurement for the frame on screen.
    await video.seek(2.0);
    final shown = container.read(sessionProvider).latest!;
    expect(shown.tracked, isTrue);
    expect(shown.t, closeTo(2.0 / 8, 1e-9));
    await video.seek(0.5);
    expect(container.read(sessionProvider).latest!.tracked, isFalse);
    await session().stop();
  });

  test('analysis needs a confirmed selection first', () async {
    await session().start();
    await session().analyzeVideo();
    final state = container.read(sessionProvider);
    expect(state.recordingPhase, RecordingPhase.failed);
    expect(state.recordingMessage, contains('confirm the object'));
    await session().stop();
  });

  test('picks the measurement nearest a time, within tolerance', () {
    const states = [
      PhysicsState(frameId: 1, t: 1.0, tracked: true),
      PhysicsState(frameId: 2, t: 1.1, tracked: true),
    ];
    expect(
      SessionController.measurementAt(states, 1.06, tolerance: .05)?.frameId,
      2,
    );
    expect(SessionController.measurementAt(states, 1.3, tolerance: .05), null);
  });
}

class _SlowMotionInput extends VideoInputController {
  @override
  VideoInput? build() => const VideoInput(
    fileName: 'drop.mov',
    duration: 4,
    timing: VideoTiming(fileFps: 30, cameraFps: 240),
    fpsMeasured: true,
  );
}
