import 'package:flutter_test/flutter_test.dart';
import 'package:hands_on_physics/models/video_timing.dart';

void main() {
  test('a normal speed video keeps video time as real time', () {
    const timing = VideoTiming(fileFps: 30);
    expect(timing.isSlowMotion, isFalse);
    expect(timing.realTime(2.5), 2.5);
    expect(timing.slowdown, 1);
  });

  test('240 fps slow motion saved at 30 fps runs 8 times slower', () {
    const timing = VideoTiming(fileFps: 30, cameraFps: 240);
    expect(timing.isSlowMotion, isTrue);
    expect(timing.slowdown, 8);
    expect(timing.realTime(1), closeTo(0.125, 1e-12));
    expect(timing.videoTime(0.125), closeTo(1, 1e-12));
    // A ball that falls 1.226 m in 0.5 s real (g = 9.81) takes 4 s of
    // video. Video time would give g / 64.
    const fall = 0.5 * 9.81 * 0.5 * 0.5;
    final t = timing.realTime(4);
    expect(2 * fall / (t * t), closeTo(9.81, 1e-9));
  });

  test('a file that already plays at the camera rate is not scaled', () {
    const timing = VideoTiming(fileFps: 240, cameraFps: 240);
    expect(timing.isSlowMotion, isFalse);
    expect(timing.realTime(0.5), 0.5);
  });

  test('measured frame rates snap to the standard rate they round from', () {
    expect(VideoTiming.snapFps(29.97), 30);
    expect(VideoTiming.snapFps(30.4), 30);
    expect(VideoTiming.snapFps(239.0), 240);
    expect(VideoTiming.snapFps(59.9), 60);
    expect(VideoTiming.snapFps(37.123), 37.12);
  });
}
