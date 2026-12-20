import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:tts_studio/engines/models.dart';

import 'package:tts_studio/production/script.dart';

const rate = 48000;
double setting(Json values, String key, [double fallback = 0]) =>
    (values[key] as num?)?.toDouble() ?? fallback;

Future<Uint8List> pcm(
  String path, {
  List<String> filters = const [],
  double start = 0,
  double? duration,
}) async {
  final result = await Process.run('ffmpeg', [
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
  ], stdoutEncoding: null);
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

Timing lineTiming(double duration, Json fx, int count, {required bool last}) {
  final pause = last ? 0.0 : setting(fx, 'pause', .25);
  final target = setting(fx, 'target');
  final speech = target - setting(fx, 'sentence') * (count - 1);
  final speed = setting(fx, 'speed', 1);
  if (pause < 0 ||
      pause > 5 ||
      speed < .7 ||
      speed > 1.4 ||
      setting(fx, 'pitch').abs() > 6 ||
      setting(fx, 'sentence') < 0 ||
      setting(fx, 'sentence') > 3 ||
      target < 0 ||
      target > 600 ||
      (target > 0 && speech <= 0)) {
    throw RangeError('Invalid speech or pause duration');
  }
  return fit(duration, pause, target > 0 ? speech : 0, speed: speed);
}

Future<({Uint8List bytes, Alignment alignment, int gap})> renderLine(
  Line line, {
  bool last = false,
}) async {
  final take = line.take!;
  final fx = line.effects;
  final timing = lineTiming(
    take.duration,
    fx,
    line.captions.length,
    last: last,
  );
  final pitch = pow(2, setting(fx, 'pitch') / 12);
  final speed = timing.speed / pitch;
  final raw = await pcm(
    take.path,
    filters: [
      'aresample=$rate',
      if (pitch != 1) ...[
        'asetrate=${(rate * pitch).round()}',
        'aresample=$rate',
      ],
      if (speed != 1) 'atempo=$speed',
      if (fx['normalize'] == true) 'loudnorm=I=-18:TP=-2:LRA=11',
      if (pitch != 1 || speed != 1 || fx['normalize'] == true) ...[
        'aresample=$rate',
        'alimiter=limit=0.97:level=0:latency=1',
      ],
    ],
  );
  final a = align(raw, line.captions, line.cuts, take.duration);
  final target = setting(fx, 'target');
  final gap = target > 0
      ? (target * rate).round() -
            raw.length ~/ 2 -
            (line.captions.length - 1) *
                (setting(fx, 'sentence') * rate).round()
      : (timing.pause * rate).round();
  return (bytes: raw, alignment: a, gap: max(0, gap));
}

Future<List<({String path, double seconds})>> splitAudio(
  Line line,
  Directory dir,
) async {
  final take = line.take!;
  final data = await pcm(take.path);
  final a = align(data, line.captions, line.cuts, take.duration);
  if (a.uncertain) {
    throw const FormatException(
      'Set caption cuts before splitting an uncertain boundary.',
    );
  }
  final cut = a.edges[1] * 2;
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
}) async {
  if (lines.isEmpty) throw StateError('Empty script');
  for (final (i, line) in lines.indexed) {
    if (line.take == null ||
        line.stale ||
        !File(line.take!.path).existsSync()) {
      throw StateError('#${i + 1}: missing or outdated recording');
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
      final rendered = await renderLine(line, last: i == lines.length - 1);
      final edges = rendered.alignment.edges;
      if (rendered.alignment.uncertain) review.add(i + 1);
      final role = line.role.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1f]'), '_');
      final prefix =
          '${(i + 1).toString().padLeft(4, "0")}-${String.fromCharCodes(role.runes.take(48))}';
      final block = BytesBuilder(copy: false);
      for (final (j, text) in line.captions.indexed) {
        if (j > 0) {
          final gap = (setting(line.effects, 'sentence') * rate).round();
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
