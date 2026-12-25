import 'dart:io';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:path/path.dart' as p;
import 'package:tts_studio/app/navigation.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/library/import_dialog.dart';
import 'package:tts_studio/src/rust/api/assets.dart';
import 'package:tts_studio/training/import_dialog.dart';

/// Takes what is dropped on the window while [destination] shows and opens its
/// import. A recording goes to [onRecording]; of the results in a folder or file
/// from a training, [onTrained] gets the first that was imported.
class ImportDrop extends ConsumerStatefulWidget {
  const ImportDrop({
    required this.destination,
    required this.onRecording,
    required this.onTrained,
    required this.child,
    super.key,
  });

  final Destination destination;
  final ValueChanged<AssetEntry> onRecording;
  final ValueChanged<AssetEntry> onTrained;
  final Widget child;

  @override
  ConsumerState<ImportDrop> createState() => _ImportDropState();
}

class _ImportDropState extends ConsumerState<ImportDrop> {
  var _over = false;

  Future<void> _dropped(List<String> paths) async {
    setState(() => _over = false);
    final recordings = recordingExtensions();
    for (final path in paths) {
      final extension = p.extension(path).replaceFirst('.', '').toLowerCase();
      if (recordings.contains(extension)) {
        final entry = await showReferenceImport(context, ref, path);
        if (entry != null && mounted) widget.onRecording(entry);
        return;
      }
      if (trainingExtensions.contains(extension) ||
          FileSystemEntity.isDirectorySync(path)) {
        final imported = await showTrainingImport(context, path);
        if (imported.isNotEmpty && mounted) widget.onTrained(imported.first);
        return;
      }
    }
    FrostToast.warning(
      t.library.dropUnsupported(
        weights: trainingExtensions.join(', '),
        formats: recordings.join(', '),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Pages stay alive while hidden, and a dialog covers the one that shows.
    final enabled =
        ref.watch(destinationProvider) == widget.destination &&
        (ModalRoute.of(context)?.isCurrent ?? true);
    return DropTarget(
      enable: enabled,
      onDragEntered: (_) => setState(() => _over = true),
      onDragExited: (_) => setState(() => _over = false),
      onDragDone: (details) =>
          _dropped([for (final file in details.files) file.path]),
      child: Stack(
        children: [
          widget.child,
          if (_over && enabled)
            Positioned.fill(
              child: IgnorePointer(
                child: ColoredBox(
                  color: FrostThemeTokens.of(context).selectionFill,
                  child: Center(
                    child: FrostSurface(
                      role: FrostSurfaceRole.overlay,
                      borderRadius: FrostRadius.borderRadius(FrostRadius.xl),
                      child: Padding(
                        padding: const EdgeInsets.all(FrostGap.section),
                        child: FrostText(
                          t.library.dropRelease,
                          role: FrostTextRole.title2,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
