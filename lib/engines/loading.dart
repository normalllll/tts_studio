import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:tts_studio/shared/steady.dart';

/// Rebuilds [builder] with the whole seconds since [startedAt].
class ElapsedBuilder extends StatefulWidget {
  const ElapsedBuilder({
    required this.startedAt,
    required this.builder,
    super.key,
  });

  final DateTime startedAt;
  final Widget Function(BuildContext context, int seconds) builder;

  @override
  State<ElapsedBuilder> createState() => _ElapsedBuilderState();
}

class _ElapsedBuilderState extends State<ElapsedBuilder> {
  late final Timer _ticker = Timer.periodic(
    const Duration(seconds: 1),
    (_) => setState(() {}),
  );

  @override
  void initState() {
    super.initState();
    _ticker;
  }

  @override
  void dispose() {
    _ticker.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(
    context,
    DateTime.now().difference(widget.startedAt).inSeconds,
  );
}

/// Seconds as minutes and seconds.
String clock(int seconds) =>
    '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

/// [text] with the time since [startedAt] at its end, where a changed figure
/// moves nothing else. Without [startedAt] it counts from when it was first
/// shown.
class ElapsedText extends StatefulWidget {
  const ElapsedText({required this.text, this.startedAt, super.key});

  final String Function(String time) text;
  final DateTime? startedAt;

  @override
  State<ElapsedText> createState() => _ElapsedTextState();
}

class _ElapsedTextState extends State<ElapsedText> {
  final _shown = DateTime.now();

  @override
  Widget build(BuildContext context) => ElapsedBuilder(
    startedAt: widget.startedAt ?? _shown,
    builder: (context, seconds) => Steady(
      reserve: [FigureText(widget.text(clock(seconds < 600 ? 599 : 5999)))],
      child: FigureText(widget.text(clock(seconds))),
    ),
  );
}
