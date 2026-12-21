/// Stream containers understood by the native Android playback backend.
///
/// [StreamType.auto] lets the backend inspect the URL and response content type
/// for formats supported by ExoPlayer's extractor pipeline.
enum StreamType {
  hls('HLS'),
  mp4('MP4'),
  mpegTs('MPEG-TS'),
  dash('DASH'),
  webm('WebM'),
  mkv('MKV'),
  mov('MOV'),
  flv('FLV'),
  auto('Stream');

  const StreamType(this.label);

  final String label;

  /// Only finite MP4 playback exposes a position bar; live-style containers do
  /// not offer misleading seek controls.
  bool get isSeekable => this == StreamType.mp4;

  bool get isLiveStyle => !isSeekable;

  static StreamType? tryParse(String raw) {
    switch (raw.trim().toLowerCase()) {
      case 'hls':
      case 'm3u8':
      case 'mpegurl':
        return StreamType.hls;
      case 'mp4':
      case 'm4v':
        return StreamType.mp4;
      case 'ts':
      case 'mpegts':
      case 'mpeg-ts':
      case 'm2ts':
        return StreamType.mpegTs;
      case 'dash':
      case 'mpd':
        return StreamType.dash;
      case 'webm':
        return StreamType.webm;
      case 'mkv':
      case 'matroska':
        return StreamType.mkv;
      case 'mov':
      case 'qt':
        return StreamType.mov;
      case 'flv':
        return StreamType.flv;
      case 'auto':
      case 'other':
      case 'stream':
        return StreamType.auto;
      default:
        return null;
    }
  }
}
