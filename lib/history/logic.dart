import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:tts_studio/src/rust/api/studio.dart' as core;

part 'logic.g.dart';

@Riverpod(keepAlive: true)
class History extends _$History {
  static const limit = 500;

  @override
  Future<List<core.HistoryEntry>> build() {
    // Jianying and API results are saved by the core; follow them live.
    final subscription = core.watchHistory().listen(add);
    ref.onDispose(subscription.cancel);
    return core.listHistory(limit: limit);
  }

  void add(core.HistoryEntry entry) {
    final current = state.value ?? const [];
    state = AsyncData([entry, ...current.where((e) => e.id != entry.id)]);
  }

  Future<void> delete(String id) async {
    await core.deleteHistory(id: id);
    final current = state.value ?? const [];
    state = AsyncData(current.where((e) => e.id != id).toList());
  }

  Future<void> reload() async {
    state = AsyncData(await core.listHistory(limit: limit));
  }
}

typedef ReviewClip = ({
  String path,
  String label,
  Duration? start,
  Duration? end,
});

@immutable
class PlaybackState {
  const PlaybackState({
    this.path,
    this.playing = false,
    this.review,
    this.position = Duration.zero,
    this.duration = Duration.zero,
  });

  final String? path;
  final bool playing;
  final String? review;
  final Duration position;
  final Duration duration;

  double get progress => duration.inMilliseconds == 0
      ? 0
      : (position.inMilliseconds / duration.inMilliseconds).clamp(0, 1);

  PlaybackState copyWith({
    String? path,
    bool? playing,
    Duration? position,
    Duration? duration,
  }) => PlaybackState(
    path: path ?? this.path,
    review: review,
    playing: playing ?? this.playing,
    position: position ?? this.position,
    duration: duration ?? this.duration,
  );
}

/// One player for the whole app: starting a clip stops the previous one.
@Riverpod(keepAlive: true)
class Playback extends _$Playback {
  late Player _player;
  List<ReviewClip> _clips = const [];

  /// Set once a clip plays to its end. The player still reports positions
  /// short of the end after that, which would pull the playhead back, so
  /// they are ignored until the next play or seek.
  bool _ended = false;

  @override
  PlaybackState build() {
    _player = Player();
    final subscriptions = [
      _player.stream.playing.listen((v) => state = state.copyWith(playing: v)),
      _player.stream.position.listen((v) {
        if (!_ended) state = state.copyWith(position: v);
      }),
      _player.stream.duration.listen(
        (v) => state = state.copyWith(duration: v),
      ),
      _player.stream.playlist.listen((list) {
        if (_clips.isEmpty ||
            list.index < 0 ||
            list.index >= list.medias.length ||
            list.index >= _clips.length) {
          return;
        }
        final clip = _clips[list.index];
        if (list.medias[list.index].extras?['review'] != clip.label) return;
        state = PlaybackState(
          path: clip.path,
          review: clip.label,
          playing: state.playing,
        );
      }),
      _player.stream.completed.listen((done) {
        if (done) {
          if (_clips.isNotEmpty) {
            // mpv emits completion for each playlist entry, before advancing.
            if (_player.state.playlist.index + 1 < _clips.length) return;
            _clips = const [];
            state = const PlaybackState();
            return;
          }
          _ended = true;
          state = state.copyWith(playing: false, position: state.duration);
        }
      }),
    ];
    ref.onDispose(() {
      for (final s in subscriptions) {
        s.cancel();
      }
      _player.dispose();
    });
    return const PlaybackState();
  }

  Future<void> toggle(String path) async {
    if (state.path == path && _clips.isEmpty) {
      if (state.playing) return _player.pause();
      if (_ended) {
        _ended = false;
        state = state.copyWith(position: Duration.zero);
        await _player.seek(Duration.zero);
      }
      return _player.play();
    }
    await play(path);
  }

  Future<void> review(List<ReviewClip> clips) async {
    if (clips.isEmpty) return;
    _ended = false;
    _clips = clips;
    state = PlaybackState(path: clips.first.path, review: clips.first.label);
    await _player.open(
      Playlist([
        for (final clip in clips)
          Media(
            Uri.file(clip.path).toString(),
            start: clip.start,
            end: clip.end,
            extras: {'review': clip.label},
          ),
      ]),
    );
  }

  Future<void> play(String path) async {
    _clips = const [];
    _ended = false;
    state = PlaybackState(path: path);
    await _player.open(Media(Uri.file(path).toString()));
  }

  Future<void> seek(String path, double fraction) async {
    if (state.path != path || _clips.isNotEmpty) await play(path);
    final total = state.duration;
    if (total > Duration.zero) {
      _ended = false;
      state = state.copyWith(position: total * fraction);
      await _player.seek(total * fraction);
    }
  }

  Future<void> stop() async {
    _clips = const [];
    _ended = false;
    await _player.stop();
    state = const PlaybackState();
  }
}

/// Peak envelope of a 16-bit PCM WAV, normalized to 0..1.
@riverpod
Future<List<double>> waveform(Ref ref, String path) async {
  final bytes = await File(path).readAsBytes();
  return compute(_peaks, bytes);
}

List<double> _peaks(Uint8List bytes) {
  const bars = 96;
  final data = ByteData.sublistView(bytes);
  var offset = 12;
  var channels = 1;
  var bits = 16;
  var start = -1;
  var length = 0;
  while (offset + 8 <= bytes.length) {
    final id = String.fromCharCodes(bytes.sublist(offset, offset + 4));
    final size = data.getUint32(offset + 4, Endian.little);
    if (id == 'fmt ') {
      channels = data.getUint16(offset + 10, Endian.little);
      bits = data.getUint16(offset + 22, Endian.little);
    } else if (id == 'data') {
      start = offset + 8;
      length = math.min(size, bytes.length - start);
      break;
    }
    offset += 8 + size + (size & 1);
  }
  if (start < 0 || bits != 16 || channels < 1) return List.filled(bars, 0.05);
  final frames = length ~/ (2 * channels);
  if (frames == 0) return List.filled(bars, 0.05);
  final peaks = List<double>.filled(bars, 0);
  for (var bar = 0; bar < bars; bar++) {
    final from = bar * frames ~/ bars;
    final to = math.max(from + 1, (bar + 1) * frames ~/ bars);
    var peak = 0;
    // Sampling every few frames is enough for a visual envelope.
    final stride = math.max(1, (to - from) ~/ 256);
    for (var frame = from; frame < to; frame += stride) {
      final sample = data
          .getInt16(start + frame * 2 * channels, Endian.little)
          .abs();
      if (sample > peak) peak = sample;
    }
    peaks[bar] = peak / 32768;
  }
  final top = peaks.reduce(math.max);
  if (top <= 0) return List.filled(bars, 0.05);
  return [for (final p in peaks) math.max(0.05, math.sqrt(p / top))];
}
