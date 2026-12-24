import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:tts_studio/engines/models.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/production/script.dart';
import 'package:tts_studio/shared/problem.dart';

const rate = 48000;
double setting(Json values, String key, [double fallback = 0]) =>
    (values[key] as num?)?.toDouble() ?? fallback;

Future<T> _ffmpeg<T>(Future<T> Function() run) async {
  try {
    return await run();
  } on ProcessException {
    throw UserMessage(t.production.noFfmpeg);
  }
}

Future<Uint8List> pcm(
  String path, {
  List<String> filters = const [],
  double start = 0,
  double? duration,
}) async {
  final result = await _ffmpeg(
    () => Process.run('ffmpeg', [
      '-nostdin',
      '-v',
      'error',
      '-i',
      File(path).absolute.path,
      if (start > 0) ...['-ss', '$start'],
      if (duration != null) ...['-t', '$duration'],
      '-vn',
      '-ac',
      '1',
      '-ar',
      '$rate',
      if (filters.isNotEmpty) ...['-af', filters.join(',')],
      '-f',
      's16le',
      'pipe:1',
    ], stdoutEncoding: null),
  );
  final bytes = result.stdout as Uint8List;
  if (result.exitCode != 0 || bytes.isEmpty) {
    throw FormatException('$path: ${result.stderr}');
  }
  return bytes;
}

Uint8List header(int bytes) {
  if (bytes > 0xffffffff - 36) throw RangeError('WAV > 4 GiB');
  final data = ByteData(44);
  void word(int at, int n) => data.setUint32(at, n, Endian.little);
  word(0, 0x46464952);
  word(4, bytes + 36);
  word(8, 0x45564157);
  word(12, 0x20746d66);
  word(16, 16);
  word(20, 65537);
  word(24, rate);
  word(28, rate * 2);
  word(32, 0x00100002);
  word(36, 0x61746164);
  word(40, bytes);
  return data.buffer.asUint8List();
}

Future<void> wave(String path, Uint8List bytes) async {
  final sink = File(path).openWrite();
  sink.add(header(bytes.length));
  sink.add(bytes);
  await sink.close();
}

String stamp(int samples) {
  final ms = samples * 1000 ~/ rate;
  String n(int v, [int digits = 2]) => v.toString().padLeft(digits, '0');
  return '${n(ms ~/ 3600000)}:${n(ms ~/ 60000 % 60)}:${n(ms ~/ 1000 % 60)},${n(ms % 1000, 3)}';
}

typedef Alignment = ({List<int> edges, bool uncertain});

/// Search near weighted boundaries for a quiet 24 ms window. No phoneme
/// confidence is implied. Manual times refer to the original take in seconds.
Alignment align(
  Uint8List bytes,
  List<String> captions,
  List<double> cuts,
  double duration,
) {
  final samples = Int16List.view(
    bytes.buffer,
    bytes.offsetInBytes,
    bytes.length ~/ 2,
  );
  final weights = captions.map((s) => max(1, s.trim().runes.length)).toList();
  final total = weights.reduce((a, b) => a + b);
  var consumed = 0;
  final edges = [0];
  var uncertain = false;
  if (cuts.isNotEmpty && cuts.length != captions.length - 1) {
    throw const FormatException('Subtitle count');
  }
  for (int i = 0; i < captions.length - 1; i++) {
    consumed += weights[i];
    final center =
        (samples.length *
                (cuts.isEmpty ? consumed / total : cuts[i] / duration))
            .round();
    var best = center;
    if (cuts.isEmpty) {
      final span = min(
        (samples.length * min(weights[i], weights[i + 1]) / total * .43)
            .round(),
        rate ~/ 2,
      );
      var minCost = double.infinity;
      for (
        int j = max(600, center - span);
        j <= min(samples.length - 600, center + span);
        j += 120
      ) {
        double energy = 0;
        for (int s = j - 576; s < j + 576; s += 8) {
          energy += samples[s] * samples[s];
        }
        final cost =
            sqrt(energy / 144) + (j - center).abs() / max(span, 1) * 160;
        if (cost < minCost) {
          minCost = cost;
          best = j;
        }
      }
      if (minCost > 400) uncertain = true;
    }
    if (best < edges.last + 48 || best >= samples.length - 47) {
      throw const FormatException('Invalid subtitle boundary');
    }
    edges.add(best);
  }
  edges.add(samples.length);
  return (edges: edges, uncertain: uncertain);
}

typedef MixTiming = ({
  double speed,
  double sentence,
  double pause,
  double total,
});

MixTiming lineTiming(
  double duration,
  Json fx,
  int count, {
  required bool last,
}) {
  final pause = last ? 0.0 : setting(fx, 'pause', .25);
  final target = setting(fx, 'target');
  var sentence = setting(fx, 'sentence');
  final speed = setting(fx, 'speed', 1);
  if (!duration.isFinite ||
      duration <= 0 ||
      count < 1 ||
      pause < 0 ||
      pause > 5 ||
      speed < .7 ||
      speed > 1.4 ||
      setting(fx, 'pitch').abs() > 6 ||
      sentence < 0 ||
      sentence > 3 ||
      target < 0 ||
      target > 600) {
    throw RangeError('Invalid speech or pause duration');
  }
  final gaps = count - 1;
  if (target == 0) {
    return (
      speed: speed,
      sentence: sentence,
      pause: pause,
      total: duration / speed + sentence * gaps + pause,
    );
  }
  final fixed = fx['lockGaps'] == true;
  // The closing unit has no following pause. Never create trailing silence
  // to satisfy a longer target, or silently override a protected gap.
  final available = target - duration / speed;
  final gap = fixed
      ? pause
      : (available - gaps * sentence).clamp(0.0, last ? 0.0 : max(2.0, pause));
  if (!fixed && gaps > 0 && sentence > 0) {
    sentence = ((available - gap) / gaps).clamp(0.0, max(sentence, 1.0));
  }
  final speech = target - gap - gaps * sentence;
  if (speech <= 0) throw RangeError('No room for speech');
  final adjusted = fit(duration, 0, speech, speed: speed, allowPause: false);
  return (
    speed: adjusted.speed,
    sentence: sentence,
    pause: gap.toDouble(),
    total: target,
  );
}

/// Only display absolute times when all preceding takes are current.
/// Use the same rounded sample counts as the renderer, never a sum of
/// rounded milliseconds.
List<int> timeline(List<Line> lines) {
  final offsets = [0];
  for (final (i, line) in lines.indexed) {
    final take = line.take;
    if (take == null || line.stale) break;
    try {
      final fx = line.effects;
      final t = lineTiming(
        take.duration,
        fx,
        line.captions.length,
        last: i == lines.length - 1,
      );
      final samples = setting(fx, 'target') > 0
          ? (rate * t.total).round()
          : (rate * take.duration / t.speed).round() +
                (rate * t.pause).round() +
                (line.captions.length - 1) * (rate * t.sentence).round();
      offsets.add(offsets.last + samples);
    } on RangeError {
      break;
    }
  }
  return offsets;
}

typedef Rendered = ({
  Uint8List bytes,
  Alignment alignment,
  int gap,
  int sentence,
});

/// FFmpeg's tempo filter uses overlapping windows and is not sample exact.
/// Feed silence past the last phoneme, remove only quiet padding and retry
/// from the original if the voiced portion would overrun a target.
Future<Uint8List> _stretch(Uint8List clip, int frames, double pitch) async {
  final input = clip.length ~/ 2;
  if (frames < 48) throw const FormatException('Caption too short');
  if (input == frames && pitch == 1) return clip;
  var tempo = input / frames / pitch;
  for (var attempt = 0; attempt < 3; attempt++) {
    final filters = [
      if (pitch != 1) ...[
        'asetrate=${(rate * pitch).round()}',
        'aresample=$rate',
      ],
      if (tempo < .5) ...[
        'atempo=0.5',
        'atempo=${tempo * 2}',
      ] else
        'atempo=$tempo',
      'alimiter=limit=0.97:level=0:latency=1',
    ];
    final ff = await _ffmpeg(
      () => Process.start('ffmpeg', [
        '-v',
        'error',
        '-f',
        's16le',
        '-ar',
        '$rate',
        '-ac',
        '1',
        '-i',
        'pipe:0',
        '-af',
        filters.join(','),
        '-f',
        's16le',
        'pipe:1',
      ]),
    );
    final data = BytesBuilder(copy: false);
    final read = ff.stdout.forEach(data.add);
    final errors = ff.stderr.transform(utf8.decoder).join();
    ff.stdin.add(clip);
    ff.stdin.add(Uint8List(rate * 2 ~/ 10));
    await ff.stdin.close();
    await read;
    final status = await ff.exitCode;
    final message = await errors;
    if (status != 0 || data.isEmpty) throw FormatException('FFmpeg: $message');
    final out = data.takeBytes();
    final samples = Int16List.view(
      out.buffer,
      out.offsetInBytes,
      out.length ~/ 2,
    );
    var end = samples.length;
    while (end > frames && samples[end - 1].abs() <= 8) {
      end--;
    }
    if (end <= frames) {
      if (samples.length >= frames) {
        return Uint8List.sublistView(out, 0, frames * 2);
      }
      return Uint8List(frames * 2)..setAll(0, out);
    }
    // Compensate window rounding, not a genuinely impossible time target.
    if (end - frames > rate ~/ 20) break;
    tempo *= (end + 48) / frames;
  }
  throw const FormatException(
    'Audio exceeds target; adjust the cut or duration',
  );
}

Future<Rendered> renderLine(Line line, {bool last = false}) async {
  final take = line.take!;
  final fx = line.effects;
  final timing = lineTiming(
    take.duration,
    fx,
    line.captions.length,
    last: last,
  );
  final pitch = pow(2, setting(fx, 'pitch') / 12).toDouble();
  final raw = await pcm(
    take.path,
    filters: [
      'aresample=$rate',
      if (fx['normalize'] == true) ...[
        'loudnorm=I=-18:TP=-2:LRA=11',
        'aresample=$rate',
        'alimiter=limit=0.97:level=0:latency=1',
      ],
    ],
  );
  // Cuts live on the original clock. Change tempo between confirmed edges,
  // not across them: stretching the whole file can move a phoneme into the next cue.
  final original = align(raw, line.captions, line.cuts, take.duration);
  final gap = (timing.pause * rate).round();
  final sentence = (timing.sentence * rate).round();
  final target = setting(fx, 'target');
  final sourceFrames = raw.length ~/ 2;
  final frames = target > 0
      ? (target * rate).round() - gap - (line.captions.length - 1) * sentence
      : (sourceFrames / timing.speed).round();
  if (frames == sourceFrames && pitch == 1) {
    return (bytes: raw, alignment: original, gap: gap, sentence: sentence);
  }
  final edges = [0];
  final audio = BytesBuilder(copy: false);
  for (var i = 1; i < original.edges.length; i++) {
    final left = original.edges[i - 1], right = original.edges[i];
    final end = (frames * right / sourceFrames).round();
    final clip = Uint8List.sublistView(raw, 2 * left, 2 * right);
    audio.add(await _stretch(clip, end - edges.last, pitch));
    edges.add(end);
  }
  return (
    bytes: audio.takeBytes(),
    alignment: (edges: edges, uncertain: original.uncertain),
    gap: gap,
    sentence: sentence,
  );
}

Future<List<({String path, double seconds})>> splitAudio(
  Line line,
  Directory dir, {
  int at = 1,
}) async {
  final take = line.take!;
  final data = await pcm(take.path);
  final a = align(data, line.captions, line.cuts, take.duration);
  if (a.uncertain) {
    throw UserMessage(t.production.uncertainSplit);
  }
  if (at <= 0 || at >= line.captions.length) {
    throw RangeError.index(at, line.captions);
  }
  final cut = a.edges[at] * 2;
  final result = <({String path, double seconds})>[];
  for (final clip in [
    Uint8List.sublistView(data, 0, cut),
    Uint8List.sublistView(data, cut),
  ]) {
    final path = p.join(
      dir.path,
      'split-${DateTime.now().microsecondsSinceEpoch}-${result.length}.wav',
    );
    await wave(path, clip);
    result.add((path: path, seconds: clip.length / (rate * 2)));
  }
  return result;
}

/// Write the mix incrementally; one frame counter drives WAVs and SRT.
/// Pauses are added exactly once outside the adjacent captions.
Future<({String path, List<int> review})> exportMix(
  List<Line> lines,
  Directory out, {
  bool parts = true,
  bool includesEnd = true,
}) async {
  if (lines.isEmpty) throw StateError('Empty script');
  for (final (i, line) in lines.indexed) {
    if (line.take == null ||
        line.stale ||
        !File(line.take!.path).existsSync()) {
      throw UserMessage(t.production.missingTake(n: i + 1));
    }
    try {
      lineTiming(
        line.take!.duration,
        line.effects,
        line.captions.length,
        last: includesEnd && i == lines.length - 1,
      );
    } on RangeError {
      throw UserMessage(t.production.badTiming(n: i + 1));
    }
  }
  await out.create(recursive: true);
  final track = File(p.join(out.path, 'mix.wav'));
  if (await track.exists()) throw StateError('Output already exists');
  final stream = await track.open(mode: FileMode.write);
  final srt = StringBuffer();
  final review = <int>[];
  var cursor = 0, number = 0;
  try {
    await stream.writeFrom(header(0));
    for (final (i, line) in lines.indexed) {
      final Rendered rendered;
      try {
        rendered = await renderLine(
          line,
          last: includesEnd && i == lines.length - 1,
        );
      } on Object catch (error) {
        throw error is UserMessage
            ? error
            : UserMessage('#${i + 1} · ${errorText(error)}');
      }
      final edges = rendered.alignment.edges;
      if (rendered.alignment.uncertain) review.add(i + 1);
      final role = line.role.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1f]'), '_');
      final prefix =
          '${(i + 1).toString().padLeft(4, "0")}-${String.fromCharCodes(role.runes.take(48))}';
      final block = BytesBuilder(copy: false);
      for (final (j, text) in line.captions.indexed) {
        if (j > 0) {
          final gap = rendered.sentence;
          block.add(Uint8List(gap * 2));
          cursor += gap;
        }
        final clip = Uint8List.sublistView(
          rendered.bytes,
          edges[j] * 2,
          edges[j + 1] * 2,
        );
        final start = cursor;
        cursor += clip.length ~/ 2;
        block.add(clip);
        srt.writeln(++number);
        srt.writeln('${stamp(start)} --> ${stamp(cursor)}');
        srt.writeln(text.trim().replaceAll(RegExp(r'[\r\n]+'), ' '));
        srt.writeln();
        if (parts && line.captions.length > 1) {
          await wave(
            p.join(
              out.path,
              '$prefix-${(j + 1).toString().padLeft(3, "0")}.wav',
            ),
            clip,
          );
        }
      }
      final segment = block.takeBytes();
      if (parts) await wave(p.join(out.path, '$prefix.wav'), segment);
      await stream.writeFrom(segment);
      await stream.writeFrom(Uint8List(rendered.gap * 2));
      cursor += rendered.gap;
    }
    await stream.setPosition(0);
    await stream.writeFrom(header(cursor * 2));
  } finally {
    await stream.close();
  }
  if (parts) {
    await File(p.join(out.path, 'mix.srt')).writeAsString(srt.toString());
  }
  return (path: track.path, review: review);
}
