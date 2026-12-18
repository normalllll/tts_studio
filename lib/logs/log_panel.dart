import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';

import 'package:tts_studio/app/logic.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/src/rust/api/studio.dart';
import 'package:tts_studio/ui/custom/log_lines.dart';

/// Which log sources the panel shows. Studio covers the host and the gateway;
/// Jianying the gateway's Jianying endpoints; engines every engine id.
enum LogFilter {
  all,
  studio,
  jianying,
  engines;

  String get label => switch (this) {
    LogFilter.all => t.logs.all,
    LogFilter.studio => 'Studio',
    LogFilter.jianying => t.app.jianying,
    LogFilter.engines => t.logs.engines,
  };

  bool accepts(LogLine line) => switch (this) {
    LogFilter.all => true,
    LogFilter.studio => line.source == 'studio',
    LogFilter.jianying => line.source == 'jianying',
    LogFilter.engines => line.source != 'studio' && line.source != 'jianying',
  };
}

/// Sequence of the newest line the log panel has shown; error lines after it
/// count toward the log button's badge.
class LogsSeen extends Notifier<BigInt> {
  @override
  BigInt build() => BigInt.from(-1);

  void markSeen(List<LogLine> lines) {
    if (lines.isNotEmpty && lines.last.sequence > state) {
      state = lines.last.sequence;
    }
  }
}

final logsSeenProvider = NotifierProvider<LogsSeen, BigInt>(LogsSeen.new);

/// Error lines the log panel has not shown yet.
final unseenLogErrorsProvider = Provider<int>((ref) {
  final seen = ref.watch(logsSeenProvider);
  final lines = ref.watch(logsProvider);
  var count = 0;
  for (var i = lines.length - 1; i >= 0 && lines[i].sequence > seen; i--) {
    if (lines[i].level == LogLevel.error) count++;
  }
  return count;
});

/// Copies [lines] as plain text, one `[source] text` per line.
Future<void> copyLogLines(List<LogLine> lines) async {
  await Clipboard.setData(
    ClipboardData(text: lines.map((l) => '[${l.source}] ${l.text}').join('\n')),
  );
  FrostToast.copied(t.logs.copied);
}

/// The log panel the sidebar's log button opens: a source filter, copy, and
/// the journal tail. Lines shown while it is open no longer count as unseen.
class LogPanel extends ConsumerStatefulWidget {
  const LogPanel({super.key});

  @override
  ConsumerState<LogPanel> createState() => _LogPanelState();
}

class _LogPanelState extends ConsumerState<LogPanel> {
  var _filter = LogFilter.all;

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(logsProvider);
    // Marking happens after the frame: providers cannot change during build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(logsSeenProvider.notifier).markSeen(all);
    });
    final lines = _filter == LogFilter.all
        ? all
        : all.where(_filter.accepts).toList();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: FrostPicker<LogFilter>.segmented(
                label: t.logs.source,
                value: _filter,
                options: [
                  for (final filter in LogFilter.values)
                    FrostPickerOption(value: filter, label: filter.label),
                ],
                onChanged: (filter) => setState(() => _filter = filter),
              ),
            ),
            const SizedBox(width: FrostGap.related),
            FrostButton.icon(
              icon: FrostIconSet.of(context).copy,
              label: t.common.copyAll,
              onPressed: lines.isEmpty ? null : () => copyLogLines(lines),
            ),
          ],
        ),
        const SizedBox(height: FrostGap.related),
        LogBox(
          height: LogBox.panelHeight,
          width: LogBox.panelWidth,
          child: lines.isEmpty
              ? Center(
                  child: FrostText(
                    t.common.noLogs,
                    role: FrostTextRole.footnote,
                    tone: FrostTextTone.tertiary,
                  ),
                )
              : LogLines(
                  lines: lines,
                  showSource:
                      _filter == LogFilter.all || _filter == LogFilter.engines,
                ),
        ),
      ],
    );
  }
}
