class MusicPackage {
  final String id;
  final String streamUrl;
  final int durationMs;
  final int bitrate;
  final int sampleRate;
  final int fileSize;

  const MusicPackage({
    required this.id,
    required this.streamUrl,
    required this.durationMs,
    required this.bitrate,
    required this.sampleRate,
    required this.fileSize,
  });

  factory MusicPackage.fromJson(Map<String, dynamic> json) {
    return MusicPackage(
      id: json['id'],
      streamUrl: json['streamUrl'],
      durationMs: json['durationMs'],
      bitrate: json['bitrate'],
      sampleRate: json['sampleRate'],
      fileSize: json['fileSize'],
    );
  }
}

