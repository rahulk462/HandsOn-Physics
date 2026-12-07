import 'video_file_source.dart';

const supported = false;

Future<VideoFileSource?> pickVideoFile() =>
    throw UnsupportedError('Opening a video file needs the web app.');
