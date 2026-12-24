import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:tts_studio/app/explorer.dart';
import 'package:tts_studio/app/frost_config.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/production/actions.dart';
import 'package:tts_studio/production/audio.dart';
import 'package:tts_studio/production/logic.dart';
import 'package:tts_studio/production/widgets.dart';
import 'package:tts_studio/shared/problem.dart';

/// Says which files an export writes and what to check in them, then writes
/// them.
Future<void> showExport(BuildContext context, Dubbing dubbing) async {
  var folder = await dubbing.exportFolder();
  if (!context.mounted) return;
  final l = t.production;
  final offsets = timeline(dubbing.lines);
  final estimated = dubbing.estimated;
  await showFrostDialog<void>(
    context: context,
    builder: (context) {
      var running = false, cancelled = false;
      return StatefulBuilder(
        builder: (context, update) => FrostDialog(
          title: l.exportTitle,
          actions: [
            FrostDialogAction<Object?>(
              label: t.common.cancel,
              role: FrostButtonRole.cancel,
              onPressed: () => cancelled = true,
            ),
            FrostDialogAction<Object?>(
              label: l.export,
              isDefault: true,
              onPressed: () async {
                update(() => running = true);
                try {
                  final track = await dubbing.export(
                    folder,
                    cancelled: () => cancelled,
                  );
                  FrostToast.success(
                    l.exported,
                    description: track,
                    actionLabel: l.openFolder,
                    onAction: () => revealInExplorer(track),
                  );
                  return true;
                } on ExportCancelled {
                  return true;
                } catch (error) {
                  FrostToast.error(errorText(error));
                  return false;
                } finally {
                  if (context.mounted) update(() => running = false);
                }
              },
            ),
          ],
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Note(
                l.exportSummary(
                  n: dubbing.lines.length,
                  time: clock(offsets.last / rate),
                ),
              ),
              const SizedBox(height: FrostGap.panelInset),
              for (final (icon, title, note) in [
                (
                  FrostIconSet.of(context).volumeOn,
                  l.exportTrack,
                  l.exportTrackNote,
                ),
                (
                  FrostIconSet.of(context).textFormat,
                  l.exportCaptions,
                  l.exportCaptionsNote,
                ),
                (AppIcons.production, l.exportParts, l.exportPartsNote),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: FrostGap.group),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FrostIcon(icon, size: 18),
                      const SizedBox(width: FrostGap.group),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            FrostText(title, weight: FrostTextWeight.semibold),
                            Note(note),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              if (estimated.isNotEmpty) ...[
                FrostInlineBanner(
                  tone: FrostBannerTone.caution,
                  message: _estimated(estimated),
                  actionLabel: l.goSee,
                  onAction: running
                      ? null
                      : () {
                          Navigator.of(context).pop();
                          dubbing.select(estimated.first, open: true);
                        },
                ),
                const SizedBox(height: FrostGap.panelInset),
              ],
              PartTitle(l.saveTo),
              const SizedBox(height: FrostGap.inline),
              Row(
                children: [
                  Expanded(child: Note(folder)),
                  const SizedBox(width: FrostGap.related),
                  FrostButton(
                    icon: FrostIconSet.of(context).folder,
                    label: l.changeLocation,
                    size: FrostControlSize.compact,
                    onPressed: running
                        ? null
                        : () => attempt(() async {
                            final chosen = await FilePicker.pickDirectory(
                              dialogTitle: l.saveTo,
                            );
                            if (chosen == null) return;
                            final next = await dubbing.chooseExportFolder(
                              chosen.toFilePath(),
                            );
                            update(() => folder = next);
                          }),
                  ),
                ],
              ),
              Note(l.exportNewFolder),
            ],
          ),
        ),
      );
    },
  );
}

String _estimated(List<int> segments) {
  const shown = 6;
  final numbers = segments
      .take(shown)
      .map((i) => i + 1)
      .join(t.common.listSeparator);
  return segments.length <= shown
      ? t.production.exportEstimated(list: numbers)
      : t.production.exportEstimatedMore(list: numbers, n: segments.length);
}
