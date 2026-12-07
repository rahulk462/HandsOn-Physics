import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:ui_web' as ui_web;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

import '../../core/config/app_config.dart';
import '../../core/logging/debug_log.dart';
import '../../models/session_config.dart';
import '../../models/video_timing.dart';
import 'video_file_source.dart';

const supported = true;

Future<VideoFileSource?> pickVideoFile() async {
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = 'video/*';
  final picked = Completer<web.File?>();
  void finish(web.Event _) {
    if (!picked.isCompleted) picked.complete(input.files?.item(0));
  }

  input
    ..addEventListener('change', finish.toJS)
    // Browsers without a cancel event leave the future waiting, which is
    // harmless: nothing else waits on it.
    ..addEventListener('cancel', finish.toJS);
  input.click();
  final file = await picked.future;
  if (file == null) {
    log.i('No video picked');
    return null;
  }
  log.i(
    'Video picked: ${file.name}, ${(file.size / 1e6).toStringAsFixed(1)} MB, '
    '${file.type}',
  );
  return WebVideoFileSource(file);
}

/// Plays a picked file in a `<video>` kept on the page (browsers only send
/// frame callbacks for videos on the page), and draws each frame it shows
/// into every preview canvas. The previews never decode on their own, so
/// what the student sees is always the frame [capture] sends.
class WebVideoFileSource implements VideoFileSource {
  WebVideoFileSource(this._file) : _url = web.URL.createObjectURL(_file) {
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int _) {
      final canvas = web.HTMLCanvasElement();
      canvas.style
        ..width = '100%'
        ..height = '100%'
        ..objectFit = 'contain'
        ..pointerEvents = 'none';
      _previews.add(canvas);
      _paint(canvas);
      return canvas;
    });
  }

  static int _nextViewId = 0;

  /// Previews draw at most this wide; enough for a laptop screen.
  static const _previewWidth = 1280;

  final web.File _file;
  final String _url;
  final String _viewType = 'hands-on-video-${_nextViewId++}';
  final Set<web.HTMLCanvasElement> _previews = {};
  final web.HTMLCanvasElement _frame = web.HTMLCanvasElement();
  final web.HTMLCanvasElement _scaled = web.HTMLCanvasElement();
  web.HTMLVideoElement? _video;
  final _position = ValueNotifier<double>(0);
  final _playing = ValueNotifier<bool>(false);
  double? _fileFps;
  bool _started = false;
  bool _disposed = false;
  Future<void>? _starting;

  /// Presentation time of the frame last drawn into [_frame].
  double? _frameTime;
  bool _callbacks = false;
  Completer<double>? _nextFrame;

  @override
  String get name => 'video file';

  @override
  String get fileName => _file.name;

  @override
  double get duration {
    final d = _video?.duration ?? 0;
    return d.isFinite ? d : 0;
  }

  @override
  double? get fileFps => _fileFps;

  @override
  ValueListenable<double> get position => _position;

  @override
  ValueListenable<bool> get playing => _playing;

  @override
  bool get isRunning => _started && !_disposed;

  @override
  FrameSize? get frameSize => isRunning ? _sizeFor(AppConfig.frameWidth) : null;

  @override
  Future<void> start() =>
      _starting ??= _start().whenComplete(() => _starting = null);

  Future<void> _start() async {
    if (_disposed) throw const VideoFileException('Open the video again.');
    if (_started) return;
    final video = _video = web.HTMLVideoElement()
      ..muted = true
      ..preload = 'auto'
      ..setAttribute('playsinline', 'true');
    // Barely visible, but on the page: frame callbacks need that.
    video.style
      ..position = 'fixed'
      ..left = '0'
      ..top = '0'
      ..width = '2px'
      ..height = '2px'
      ..opacity = '0.01'
      ..pointerEvents = 'none';
    web.document.body!.appendChild(video);
    final loaded = Completer<void>();
    video
      ..addEventListener(
        'loadeddata',
        ((web.Event _) {
          if (!loaded.isCompleted) loaded.complete();
        }).toJS,
      )
      ..addEventListener(
        'error',
        ((web.Event _) {
          if (!loaded.isCompleted) {
            loaded.completeError(
              const VideoFileException(
                "This browser can't play that file. Try an MP4 or MOV "
                'video, or export it again from your phone.',
              ),
            );
          }
        }).toJS,
      )
      ..addEventListener('seeked', ((web.Event _) => _onSeeked()).toJS)
      ..addEventListener('play', ((web.Event _) => _playing.value = true).toJS)
      ..addEventListener(
        'pause',
        ((web.Event _) => _playing.value = false).toJS,
      )
      ..addEventListener(
        'ended',
        ((web.Event _) => _playing.value = false).toJS,
      )
      ..src = _url;
    try {
      await loaded.future.timeout(
        const Duration(seconds: 20),
        onTimeout: () => throw const VideoFileException(
          'The video took too long to load. Try a shorter clip.',
        ),
      );
    } catch (_) {
      video.remove();
      _video = null;
      rethrow;
    }
    _callbacks = video.has('requestVideoFrameCallback');
    if (_callbacks) _watchFrames();
    _fileFps = await _measureFps(video);
    await seek(0);
    _started = true;
    log.i(
      'Video ready: ${video.videoWidth}x${video.videoHeight}, '
      '${duration.toStringAsFixed(2)} s, '
      '${_fileFps?.toStringAsFixed(2) ?? 'unknown'} fps',
    );
  }

  /// Plays the start of the clip silently and times its frames, since
  /// browsers don't report a video's frame rate. It plays at a fifth of
  /// normal speed: a screen shows at most 60 frames a second, so a 240 fps
  /// file at full speed would skip frames and look slower than it is.
  Future<double?> _measureFps(web.HTMLVideoElement video) async {
    if (!_callbacks) return null;
    final times = <double>[];
    final done = Completer<void>();
    void onFrame(double now, _VideoFrameMetadata metadata) {
      times.add(metadata.mediaTime);
      if (times.length >= 16) {
        if (!done.isCompleted) done.complete();
      } else if (!done.isCompleted) {
        video.requestVideoFrameCallback(onFrame.toJS);
      }
    }

    video.requestVideoFrameCallback(onFrame.toJS);
    video.playbackRate = 0.2;
    try {
      await video.play().toDart;
      await done.future.timeout(
        const Duration(seconds: 2),
        onTimeout: () {}, // A slow file gives fewer frames, still enough.
      );
    } catch (error) {
      log.w('Could not time the video frames: $error');
    } finally {
      video
        ..pause()
        ..playbackRate = 1;
    }
    final gaps = <double>[
      for (var i = 1; i < times.length; i++)
        if (times[i] > times[i - 1]) times[i] - times[i - 1],
    ]..sort();
    if (gaps.length < 3) return null;
    // Files store times rounded, often to the millisecond (240 fps
    // alternates 4 and 5 ms gaps), and a busy page skips frames, so no one
    // gap is the interval. Count the frames in each gap from a first guess,
    // then divide the whole span by the whole count.
    var interval = gaps[gaps.length ~/ 4];
    for (var pass = 0; pass < 3; pass++) {
      var frames = 0;
      for (final gap in gaps) {
        frames += (gap / interval).round().clamp(1, 1000);
      }
      interval = gaps.reduce((a, b) => a + b) / frames;
    }
    return VideoTiming.snapFps(1 / interval);
  }

  void _watchFrames() {
    final video = _video;
    if (video == null || _disposed) return;
    video.requestVideoFrameCallback(
      ((double now, _VideoFrameMetadata metadata) {
        _frameTime = metadata.mediaTime;
        _drawFrame();
        _position.value = metadata.mediaTime;
        final waiting = _nextFrame;
        _nextFrame = null;
        waiting?.complete(metadata.mediaTime);
        _watchFrames();
      }).toJS,
    );
  }

  void _onSeeked() {
    // Frame callbacks report the exact frame time after a seek; without
    // them, the seek target is the best estimate.
    if (_callbacks) return;
    final video = _video;
    if (video == null) return;
    _frameTime = video.currentTime;
    _drawFrame();
    _position.value = video.currentTime;
    final waiting = _nextFrame;
    _nextFrame = null;
    waiting?.complete(video.currentTime);
  }

  /// Copies the frame on show into [_frame] and every preview.
  void _drawFrame() {
    final video = _video;
    if (video == null || video.videoWidth == 0) return;
    final size = _sizeFor(AppConfig.frameWidth);
    _frame
      ..width = size.width
      ..height = size.height;
    _context(_frame).drawImage(video, 0, 0, size.width, size.height);
    // Previews from closed screens leave the page. One that is new may
    // not be on it yet, so only a long list is pruned.
    if (_previews.length > 8) _previews.removeWhere((c) => !c.isConnected);
    for (final canvas in _previews) {
      _paint(canvas);
    }
  }

  void _paint(web.HTMLCanvasElement canvas) {
    final video = _video;
    if (video == null || video.videoWidth == 0) return;
    final size = _sizeFor(
      video.videoWidth < _previewWidth ? video.videoWidth : _previewWidth,
    );
    if (canvas.width != size.width) canvas.width = size.width;
    if (canvas.height != size.height) canvas.height = size.height;
    _context(canvas).drawImage(video, 0, 0, size.width, size.height);
  }

  @override
  Future<void> seek(double videoSeconds) async {
    final video = _video;
    if (video == null) return;
    pause();
    final target = videoSeconds.clamp(0.0, duration).toDouble();
    final shown = Completer<double>();
    _nextFrame?.complete(_frameTime ?? 0);
    _nextFrame = shown;
    video.currentTime = target;
    await shown.future.timeout(
      const Duration(seconds: 2),
      // A seek to the frame already on show presents nothing new.
      onTimeout: () {
        if (identical(_nextFrame, shown)) _nextFrame = null;
        _frameTime ??= target;
        _drawFrame();
        _position.value = _frameTime!;
        return _frameTime!;
      },
    );
  }

  double get _frameInterval => 1 / (_fileFps ?? 30);

  @override
  Future<void> step(int frames) {
    final from = _frameTime ?? _position.value;
    // Aim at the middle of the next frame, so rounding never lands back on
    // the one on show.
    final frameIndex = (from / _frameInterval).round() + frames;
    return seek((frameIndex + 0.5) * _frameInterval);
  }

  @override
  void play() {
    final video = _video;
    if (video == null) return;
    if (video.ended || duration - video.currentTime < _frameInterval) {
      video.currentTime = 0;
    }
    unawaited(video.play().toDart.catchError((Object _) => null));
  }

  @override
  void pause() => _video?.pause();

  @override
  Future<void> stop() async => pause();

  @override
  Future<EncodedFrame?> capture({int width = AppConfig.frameWidth}) async {
    final time = _frameTime;
    if (!isRunning || time == null || _frame.width == 0) return null;
    return _encode(time, width);
  }

  @override
  Future<List<EncodedFrame>> extractFrames({
    required double from,
    required double to,
    required double fileFps,
    required int maxFrames,
    void Function(double progress)? progress,
    bool Function()? cancelled,
  }) async {
    final interval = 1 / fileFps;
    final first = (from / interval).round() + 1;
    final last = (to.clamp(0.0, duration) / interval).floor();
    final count = (last - first + 1).clamp(0, maxFrames);
    final frames = <EncodedFrame>[];
    log.i(
      'Extracting $count frames from ${from.toStringAsFixed(3)} s '
      'at ${(1 / interval).toStringAsFixed(2)} fps',
    );
    for (var i = 0; i < count; i++) {
      if (cancelled?.call() == true) {
        throw StateError('Video analysis cancelled.');
      }
      await seek((first + i + 0.5) * interval);
      final time = _frameTime;
      if (time != null &&
          (frames.isEmpty || time > frames.last.captureTime + 1e-6) &&
          time > from + 1e-6) {
        frames.add(_encode(time, AppConfig.frameWidth));
      }
      progress?.call((i + 1) / count);
    }
    return frames;
  }

  EncodedFrame _encode(double time, int width) {
    final size = _sizeFor(width);
    var canvas = _frame;
    if (size.width != _frame.width) {
      canvas = _scaled
        ..width = size.width
        ..height = size.height;
      _context(canvas).drawImage(_frame, 0, 0, size.width, size.height);
    }
    final clock = Stopwatch()..start();
    final dataUrl = canvas.toDataURL('image/jpeg', AppConfig.jpegQuality.toJS);
    return EncodedFrame(
      jpeg: base64Decode(dataUrl.substring(dataUrl.indexOf(',') + 1)),
      size: size,
      captureTime: time,
      encodeMs: clock.elapsedMicroseconds / 1000,
    );
  }

  @override
  Widget buildPreview(BuildContext context) =>
      HtmlElementView(viewType: _viewType);

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _video
      ?..pause()
      ..removeAttribute('src')
      ..remove();
    _video = null;
    web.URL.revokeObjectURL(_url);
    log.i('Video closed: $fileName');
  }

  FrameSize _sizeFor(int width) {
    final video = _video;
    if (video == null || video.videoWidth == 0) {
      return FrameSize(width, (width * 3 / 4).round());
    }
    return FrameSize(
      width,
      (width * video.videoHeight / video.videoWidth).round(),
    );
  }

  static web.CanvasRenderingContext2D _context(web.HTMLCanvasElement c) =>
      c.getContext('2d') as web.CanvasRenderingContext2D;
}

extension type _VideoFrameMetadata._(JSObject _) implements JSObject {
  external double get mediaTime;
}
