import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:path/path.dart' as p;
import 'package:tts_studio/app/explorer.dart';
import 'package:tts_studio/app/frost_config.dart';
import 'package:tts_studio/app/navigation.dart';
import 'package:tts_studio/history/logic.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/library/drop.dart';
import 'package:tts_studio/library/import_dialog.dart';
import 'package:tts_studio/library/logic.dart';
import 'package:tts_studio/params/param_form.dart' show AudioPreviewButton;
import 'package:tts_studio/shared/problem.dart' show errorText;
import 'package:tts_studio/src/rust/api/assets.dart';
import 'package:tts_studio/training/import_dialog.dart';

/// The family filter's value for assets every engine accepts.
const _shared = '';

/// The asset library: what engines can be given as a voice, with import,
/// preview and delete.
class LibraryPage extends ConsumerStatefulWidget {
  const LibraryPage({super.key});

  @override
  ConsumerState<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends ConsumerState<LibraryPage> {
  String? _kind;
  String? _family;

  Future<void> _reload() async {
    try {
      await ref.read(assetLibraryContentProvider.notifier).reload();
    } catch (error) {
      FrostToast.error(t.common.refreshFailed(error: errorText(error)));
    }
  }

  Future<void> _import(Future<bool> Function() choose) async {
    if (await choose() && mounted) _showAll();
  }

  /// A new asset must not be hidden by the filters.
  void _showAll() => setState(() {
    _kind = null;
    _family = null;
  });

  @override
  Widget build(BuildContext context) {
    final library = ref.watch(assetLibraryContentProvider);
    final content = library.value;
    final all = content?.assets ?? const <AssetEntry>[];
    final entries = all
        .where((a) => _kind == null || a.kind == _kind)
        .where((a) => _family == null || (a.family ?? _shared) == _family)
        .toList();
    final families = {_shared: t.common.shared, ...assetFamilies};
    final imports = [
      FrostMenuAction(
        t.training.fromProject,
        onSelected: () =>
            _import(() async => (await chooseTraining(context)).isNotEmpty),
      ),
      FrostMenuAction(
        t.training.fromFile,
        onSelected: () => _import(
          () async => (await chooseTraining(context, file: true)).isNotEmpty,
        ),
      ),
      FrostMenuAction(
        t.library.importReference,
        onSelected: () =>
            _import(() async => await chooseReference(context, ref) != null),
      ),
    ];

    final header = FrostPageHeader(
      title: FrostText(t.app.library),
      controls: [
        FrostToolbarItem.menu(
          label: t.library.type,
          valueLabel: _kind == null ? t.library.allTypes : assetKinds[_kind],
          entries: [
            FrostMenuAction(
              t.library.allTypes,
              checked: _kind == null,
              onSelected: () => setState(() => _kind = null),
            ),
            for (final MapEntry(:key, :value) in assetKinds.entries)
              FrostMenuAction(
                value,
                checked: _kind == key,
                onSelected: () => setState(() => _kind = key),
              ),
          ],
        ),
        FrostToolbarItem.menu(
          label: t.common.engine,
          valueLabel: _family == null
              ? t.library.allEngines
              : families[_family],
          entries: [
            FrostMenuAction(
              t.library.allEngines,
              checked: _family == null,
              onSelected: () => setState(() => _family = null),
            ),
            for (final MapEntry(:key, :value) in families.entries)
              FrostMenuAction(
                value,
                checked: _family == key,
                onSelected: () => setState(() => _family = key),
              ),
          ],
        ),
        FrostToolbarItem.action(
          icon: AppIcons.openFolder,
          label: t.library.openFolder,
          onPressed: content == null
              ? null
              : () {
                  Directory(content.root).createSync(recursive: true);
                  openInExplorer(content.root);
                },
        ),
        FrostToolbarItem.menu(
          label: t.library.import,
          icon: FrostIconSet.of(context).add,
          showsLabel: true,
          entries: imports,
        ),
      ],
    );

    final Widget body = switch (library) {
      AsyncError(:final error) when content == null => FrostErrorContent(
        message: t.library.readFailed(error: errorText(error)),
        onRetry: _reload,
      ),
      _ when content == null => Center(
        child: FrostActivityIndicator(semanticLabel: t.library.reading),
      ),
      _ when all.isEmpty && content.problems.isEmpty => FrostEmptyState(
        icon: AppIcons.library,
        title: t.library.empty,
        message: t.library.emptyHint,
      ),
      // A capped column from the content edge keeps each row's actions near
      // its name in a wide window.
      _ => FrostColumnPlacement(
        alignment: FrostColumnAlignment.start,
        child: CustomScrollView(
          slivers: [
            const FrostChromeSpacer(),
            FrostSliverContentColumn(
              sliver: SliverPadding(
                padding: const EdgeInsets.only(bottom: FrostGap.section),
                sliver: SliverList.list(
                  children: [
                    if (content.problems.isNotEmpty) ...[
                      FrostInlineBanner(
                        tone: FrostBannerTone.caution,
                        title: t.library.unreadable(n: content.problems.length),
                        message: t.library.unreadableHint,
                      ),
                      const SizedBox(height: FrostGap.group),
                    ],
                    if (entries.isEmpty && all.isNotEmpty)
                      FrostEmptyState(
                        icon: AppIcons.library,
                        title: t.library.noMatches,
                      )
                    else
                      // One section per type, in the type filter's order.
                      for (final (index, kind)
                          in [
                                ...assetKinds.keys,
                                ...{for (final a in entries) a.kind}
                                    .difference(assetKinds.keys.toSet()),
                              ]
                              .where((k) => entries.any((a) => a.kind == k))
                              .indexed) ...[
                        if (index > 0) const SizedBox(height: FrostGap.section),
                        FrostGroupedSection(
                          header: assetKinds[kind] ?? kind,
                          children: [
                            for (final asset in entries)
                              if (asset.kind == kind)
                                _AssetRow(
                                  key: ValueKey(asset.id),
                                  asset: asset,
                                ),
                          ],
                        ),
                      ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    };

    return FrostPinnedChrome(
      chrome: header,
      body: RecordingDrop(
        destination: Destination.library,
        onImported: (_) => _showAll(),
        child: body.frostContextMenu([
          FrostMenuAction(
            t.common.refresh,
            leading: FrostGlyph.icon(FrostIconSet.of(context).refresh),
            shortcut: const FrostShortcut(LogicalKeyboardKey.f5),
            onSelected: _reload,
          ),
        ]),
      ),
    );
  }
}

class _AssetRow extends ConsumerWidget {
  const _AssetRow({required this.asset, super.key});

  final AssetEntry asset;

  String get _deleteLabel => asset.kind == 'reference'
      ? t.library.deleteRecording
      : t.library.deleteVoice;

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showFrostConfirm(
      context: context,
      title: _deleteLabel,
      message: asset.kind == 'reference'
          ? t.library.deleteRecordingMessage(name: asset.name)
          : t.library.deleteVoiceMessage(name: asset.name),
      confirmLabel: t.common.delete,
    );
    if (!confirmed) return;
    try {
      // The player keeps its file open, which would block the removal.
      final playing = ref.read(playbackProvider).path;
      if (playing != null && p.isWithin(asset.directory, playing)) {
        await ref.read(playbackProvider.notifier).stop();
      }
      await ref.read(assetLibraryContentProvider.notifier).delete(asset.id);
      FrostToast.success(t.library.deleted(name: asset.name));
    } catch (error) {
      FrostToast.error(errorText(error));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final icons = FrostIconSet.of(context);
    final preview = asset.previewPath;
    return FrostListRow(
      title: asset.name,
      contentTitle: true,
      subtitle: FrostRowSubtitle(assetSummary(asset, kind: false), maxLines: 2),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (preview != null) AudioPreviewButton(path: preview),
          FrostButton.icon(
            icon: AppIcons.openFolder,
            label: t.library.openInExplorer,
            onPressed: () => openInExplorer(asset.directory),
          ),
          FrostButton.icon(
            icon: icons.delete,
            label: _deleteLabel,
            role: FrostButtonRole.destructive,
            onPressed: () => _delete(context, ref),
          ),
        ],
      ),
    );
  }
}
