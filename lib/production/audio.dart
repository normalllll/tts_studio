import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:tts_studio/engines/models.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/production/script.dart';
import 'package:tts_studio/shared/problem.dart';
import 'package:tts_studio/src/rust/api/speech.dart';

const rate = 48000;
double setting(Json values, String key, [double fallback = 0]) =>
    (values[key] as num?)?.toDouble() ?? fallback;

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
  final file = await File(path).open(mode: FileMode.write);
  try {
    await file.writeFrom(header(bytes.length));
    await file.writeFrom(bytes);
  } finally {
    await file.close();
  }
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

/// [clip] with exactly [frames] samples.
Future<Uint8List> _stretch(Uint8List clip, int frames, double pitch) async {
  if (frames < 48) throw const FormatException('Caption too short');
  if (clip.length ~/ 2 == frames && pitch == 1) return clip;
  return await fitSpeech(samples: clip, frames: frames, pitch: pitch) ??
      (throw const FormatException(
        'Audio exceeds target; adjust the cut or duration',
      ));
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
  final raw = await speechSamples(
    path: take.path,
    evenLevel: fx['normalize'] == true,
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
  final data = await speechSamples(path: take.path, evenLevel: false);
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
///
/// Stops with [ExportCancelled] before the next segment once [cancelled]
/// returns true. An export that does not finish removes the files and folders
/// it made, and nothing else.
Future<({String path, List<int> review})> exportMix(
  List<Line> lines,
  Directory out, {
  bool parts = true,
  bool includesEnd = true,
  bool Function()? cancelled,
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
  final track = File(p.join(out.path, 'mix.wav'));
  if (await track.exists()) throw StateError('Output already exists');
  // Innermost first, the order they can be removed in.
  final folders = <Directory>[];
  for (
    var folder = out.absolute;
    !await folder.exists() && folder.path != folder.parent.path;
    folder = folder.parent
  ) {
    folders.add(folder);
  }
  final files = <File>[];
  Future<void> part(String name, Uint8List bytes) {
    final file = File(p.join(out.path, name));
    files.add(file);
    return wave(file.path, bytes);
  }

  try {
    await out.create(recursive: true);
    files.add(track);
    final stream = await track.open(mode: FileMode.write);
    final srt = StringBuffer();
    final review = <int>[];
    var cursor = 0, number = 0;
    try {
      await stream.writeFrom(header(0));
      for (final (i, line) in lines.indexed) {
        if (cancelled?.call() ?? false) throw const ExportCancelled();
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
        final role = line.role.replaceAll(
          RegExp(r'[<>:"/\\|?*\x00-\x1f]'),
          '_',
        );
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
            await part(
              '$prefix-${(j + 1).toString().padLeft(3, "0")}.wav',
              clip,
            );
          }
        }
        final segment = block.takeBytes();
        if (parts) await part('$prefix.wav', segment);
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
      final captions = File(p.join(out.path, 'mix.srt'));
      files.add(captions);
      await captions.writeAsString(srt.toString());
    }
    if (cancelled?.call() ?? false) throw const ExportCancelled();
    return (path: track.path, review: review);
  } on Object {
    // A folder someone else has put a file into stays.
    for (final made in <FileSystemEntity>[...files, ...folders]) {
      try {
        await made.delete();
      } on FileSystemException {
        continue;
      }
    }
    rethrow;
  }
}

/// The user stopped an export.
class ExportCancelled implements Exception {
  const ExportCancelled();
}
