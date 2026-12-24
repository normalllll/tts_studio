// app-owned: audio waveform of a generated clip, played part in the accent, click to seek
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';

import 'package:tts_studio/history/logic.dart';
import 'package:tts_studio/intl/translations.g.dart';

/// The peak envelope of a WAV file; bars left of the playhead take the
/// accent. A click seeks there, starting the clip when another one plays.
class Waveform extends ConsumerWidget {
  const Waveform({
    required this.path,
    required this.progress,
    required this.active,
    super.key,
  });

  /// Null keeps an empty space for a recording to come.
  final String? path;

  /// Playback position in 0..1 while [active].
  final double progress;
  final bool active;

  static const height = 36.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final path = this.path;
    if (path == null) return const SizedBox(height: height);
    final peaks = ref.watch(waveformProvider(path)).value;
    final tokens = FrostThemeTokens.of(context);
    return LayoutBuilder(
      builder: (context, constraints) => MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (details) => ref
              .read(playbackProvider.notifier)
              .seek(
                path,
                (details.localPosition.dx / constraints.maxWidth).clamp(0, 1),
              ),
          child: Semantics(
            label: t.history.waveform,
            child: CustomPaint(
              size: Size(constraints.maxWidth, height),
              painter: _WavePainter(
                peaks: peaks ?? const [],
                progress: active ? progress : 0,
                played: tokens.accent,
                idle: tokens.fillStrong,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WavePainter extends CustomPainter {
  _WavePainter({
    required this.peaks,
    required this.progress,
    required this.played,
    required this.idle,
  });

  final List<double> peaks;
  final double progress;
  final Color played;
  final Color idle;

  static const _gap = 2.0;
  static const _minBar = 2.0;
  static const _maxBarWidth = 6.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (peaks.isEmpty) return;
    final width = (size.width - _gap * (peaks.length - 1)) / peaks.length;
    final barWidth = width.clamp(1.0, _maxBarWidth);
    final radius = Radius.circular(barWidth / 2);
    final paint = Paint();
    for (var i = 0; i < peaks.length; i++) {
      final x = i * (width + _gap);
      final h = (peaks[i] * size.height).clamp(_minBar, size.height);
      paint.color = (i + 0.5) / peaks.length <= progress ? played : idle;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, (size.height - h) / 2, barWidth, h),
          radius,
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) =>
      old.peaks != peaks ||
      old.progress != progress ||
      old.played != played ||
      old.idle != idle;
}
