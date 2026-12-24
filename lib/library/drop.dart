import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:path/path.dart' as p;
import 'package:tts_studio/app/navigation.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/library/import_dialog.dart';
import 'package:tts_studio/src/rust/api/assets.dart';

/// Takes a recording dropped on the window while [destination] shows: opens
/// its import and hands the imported recording to [onImported].
class RecordingDrop extends ConsumerStatefulWidget {
  const RecordingDrop({
    required this.destination,
    required this.onImported,
    required this.child,
    super.key,
  });

  final Destination destination;
  final ValueChanged<AssetEntry> onImported;
  final Widget child;

  @override
  ConsumerState<RecordingDrop> createState() => _RecordingDropState();
}

class _RecordingDropState extends ConsumerState<RecordingDrop> {
  var _over = false;

  Future<void> _dropped(List<String> paths) async {
    setState(() => _over = false);
    final formats = recordingExtensions();
    final path = paths
        .where(
          (path) => formats.contains(
            p.extension(path).replaceFirst('.', '').toLowerCase(),
          ),
        )
        .firstOrNull;
    if (path == null) {
      FrostToast.warning(
        t.library.dropUnsupported(formats: formats.join(', ')),
      );
      return;
    }
    final entry = await showReferenceImport(context, ref, path);
    if (entry != null && mounted) widget.onImported(entry);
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
                          t.library.dropRecording,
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
