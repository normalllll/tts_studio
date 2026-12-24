import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:tts_studio/app/frost_config.dart';
import 'package:tts_studio/app/navigation.dart';
import 'package:tts_studio/history/logic.dart';
import 'package:tts_studio/history/result_card.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/shared/problem.dart' show errorText;
import 'package:tts_studio/shared/steady.dart';
import 'package:tts_studio/src/rust/api/studio.dart';
import 'package:tts_studio/synthesis/page.dart' show reuse;

/// Past audio of every source, newest first, searchable by text or engine.
class HistoryPage extends ConsumerStatefulWidget {
  const HistoryPage({required this.onReused, super.key});

  /// Called after a result was loaded back into the synthesis form.
  final VoidCallback onReused;

  @override
  ConsumerState<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends ConsumerState<HistoryPage> {
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  String? _source;

  /// The newest result in the list. Later ones wait for the user while the
  /// page shows, so that what is being read stays in place.
  int? _newest;

  void _showNew() => setState(() => _newest = null);

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    try {
      await ref.read(historyProvider.notifier).reload();
      _showNew();
    } catch (error) {
      FrostToast.error(t.common.refreshFailed(error: errorText(error)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final history = ref.watch(historyProvider);
    ref.listen(destinationProvider, (_, to) {
      if (to == Destination.history) _showNew();
    });
    final known = history.value ?? const <HistoryEntry>[];
    if (known.isNotEmpty) _newest ??= known.first.createdMs;
    final all = [
      for (final entry in known)
        if (entry.createdMs <= _newest!) entry,
    ];
    final fresh = known.length - all.length;
    final query = _search.text.trim().toLowerCase();
    final entries = all
        .where((e) => _source == null || e.source == _source)
        .where(
          (e) =>
              query.isEmpty ||
              e.text.toLowerCase().contains(query) ||
              e.engineName.toLowerCase().contains(query),
        )
        .toList();
    final totalSeconds = entries.fold<double>(
      0,
      (sum, e) => sum + e.durationSecs,
    );

    final header = FrostPageHeader(
      title: FrostText(t.app.history),
      middle: FrostSearchInput(
        controller: _search,
        focusNode: _searchFocus,
        placeholder: t.history.searchPlaceholder,
        leadingIcon: true,
        onSubmitted: (_) {},
        onClear: _search.clear,
      ),
      controls: [
        FrostToolbarItem.menu(
          label: t.history.source,
          valueLabel: _source == null ? t.history.all : historySources[_source],
          entries: [
            FrostMenuAction(
              t.history.all,
              checked: _source == null,
              onSelected: () => setState(() => _source = null),
            ),
            for (final MapEntry(:key, :value) in historySources.entries)
              FrostMenuAction(
                value,
                checked: _source == key,
                onSelected: () => setState(() => _source = key),
              ),
          ],
        ),
      ],
    );

    final Widget body = switch (history) {
      AsyncError(:final error) when all.isEmpty => FrostErrorContent(
        message: t.history.readFailed(error: errorText(error)),
        onRetry: _reload,
      ),
      AsyncLoading() when all.isEmpty => Center(
        child: FrostActivityIndicator(semanticLabel: t.history.reading),
      ),
      _ when all.isEmpty => FrostEmptyState(
        icon: AppIcons.history,
        title: t.history.empty,
        message: t.history.emptyHint,
      ),
      _ when entries.isEmpty => FrostEmptyState.search(
        query: _search.text.trim().isEmpty
            ? historySources[_source] ?? ''
            : _search.text.trim(),
        onClear: () {
          _search.clear();
          setState(() => _source = null);
        },
      ),
      _ => CustomScrollView(
        slivers: [
          const FrostChromeSpacer(),
          // Uncapped so the cards share the header's edges.
          FrostSliverContentColumn(
            maxWidth: double.infinity,
            sliver: SliverPadding(
              padding: const EdgeInsets.only(bottom: FrostGap.section),
              sliver: SliverList.separated(
                itemCount: entries.length + 1,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: FrostGap.group),
                itemBuilder: (context, index) {
                  if (index == 0) {
                    FrostButton button(int count) => FrostButton.tinted(
                      label: t.history.newResults(n: count),
                      size: FrostControlSize.compact,
                      onPressed: _showNew,
                    );
                    return Row(
                      children: [
                        Expanded(
                          child: FigureText(
                            t.history.summary(
                              n: entries.length,
                              duration: formatDuration(totalSeconds),
                            ),
                          ),
                        ),
                        Steady(
                          alignment: AlignmentDirectional.centerEnd,
                          reserve: [button(1)],
                          child: fresh == 0 ? null : button(fresh),
                        ),
                      ],
                    );
                  }
                  final entry = entries[index - 1];
                  return ResultCard(
                    key: ValueKey(entry.id),
                    entry: entry,
                    onReuse: () {
                      reuse(ref, entry);
                      widget.onReused();
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    };

    return FrostPinnedChrome(
      chrome: header,
      body: body.frostContextMenu([
        FrostMenuAction(
          t.common.refresh,
          leading: FrostGlyph.icon(FrostIconSet.of(context).refresh),
          shortcut: const FrostShortcut(LogicalKeyboardKey.f5),
          onSelected: _reload,
        ),
      ]),
    );
  }
}
