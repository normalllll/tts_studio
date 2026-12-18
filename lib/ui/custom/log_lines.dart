// app-owned: log journal tail with per-level tones in the monospace font
import 'package:flutter/widgets.dart';
import 'package:frost_ui/frost_ui.dart';

import 'package:tts_studio/src/rust/api/studio.dart';

/// Log lines in the monospace font, newest at the bottom. Sticks to the bottom
/// unless the user scrolled up. [showSource] prefixes each line with its
/// source when lines of several sources are mixed.
class LogLines extends StatefulWidget {
  const LogLines({required this.lines, this.showSource = true, super.key});

  final List<LogLine> lines;
  final bool showSource;

  @override
  State<LogLines> createState() => _LogLinesState();
}

class _LogLinesState extends State<LogLines> {
  final _scroll = ScrollController();
  bool _follow = true;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (!_scroll.hasClients) return;
      final position = _scroll.position;
      _follow = position.pixels >= position.maxScrollExtent - _followSlack;
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  static const _followSlack = 24.0;

  static String _two(int value) => value.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    if (_follow) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.jumpTo(_scroll.position.maxScrollExtent);
        }
      });
    }
    final tokens = FrostThemeTokens.of(context);
    final style = FrostTypography.of(context)
        .style(FrostTextRole.footnote, monospace: true);
    final lines = widget.lines;
    return FrostSelectionArea(
      child: ListView.builder(
        controller: _scroll,
        primary: false,
        padding: const EdgeInsets.symmetric(vertical: FrostGap.related),
        itemCount: lines.length,
        itemBuilder: (context, index) {
          final line = lines[index];
          final time = DateTime.fromMillisecondsSinceEpoch(line.timeMs);
          final ink = switch (line.level) {
            LogLevel.error => tokens.negativeInk,
            LogLevel.warning => tokens.cautionInk,
            LogLevel.info => tokens.textPrimary,
            LogLevel.output => tokens.textSecondary,
          };
          return Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text:
                      '${_two(time.hour)}:${_two(time.minute)}:${_two(time.second)}  ',
                  style: TextStyle(color: tokens.textTertiary),
                ),
                if (widget.showSource)
                  TextSpan(
                    text: '${line.source}  ',
                    style: TextStyle(color: tokens.textSecondary),
                  ),
                TextSpan(
                  text: line.text,
                  style: TextStyle(color: ink),
                ),
              ],
            ),
            style: style,
          );
        },
      ),
    );
  }
}

/// A fixed-size well for [LogLines], so the list scrolls inside panels and
/// sections that size to their content. A popover measures its content's
/// intrinsic width, which a scrolling list cannot report, so a box inside one
/// takes a fixed [width] as well.
class LogBox extends StatelessWidget {
  const LogBox({
    required this.height,
    required this.child,
    this.width,
    super.key,
  });

  /// The log panel the sidebar's log button opens.
  static const panelHeight = 420.0;
  static const panelWidth = 360.0;

  /// The log section of an engine's detail.
  static const sectionHeight = 240.0;

  final double height;
  final double? width;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      SizedBox(width: width, height: height, child: child);
}
