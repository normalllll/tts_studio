import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:tts_studio/intl/translations.g.dart';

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

/// Says that a model is being loaded and for how long, with a way to stop it.
/// Without [startedAt] it counts from when it was first shown.
class LoadingBanner extends StatefulWidget {
  const LoadingBanner({this.startedAt, this.onCancel, super.key});

  final DateTime? startedAt;
  final VoidCallback? onCancel;

  @override
  State<LoadingBanner> createState() => _LoadingBannerState();
}

class _LoadingBannerState extends State<LoadingBanner> {
  final _shown = DateTime.now();

  @override
  Widget build(BuildContext context) => ElapsedBuilder(
    startedAt: widget.startedAt ?? _shown,
    builder: (context, seconds) => FrostInlineBanner(
      tone: FrostBannerTone.info,
      message: t.synthesis.loadingModel(seconds: seconds),
      actionLabel: widget.onCancel == null ? null : t.common.cancel,
      onAction: widget.onCancel,
    ),
  );
}
