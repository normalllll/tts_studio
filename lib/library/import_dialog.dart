import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:path/path.dart' as p;
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/library/logic.dart';
import 'package:tts_studio/src/rust/api/assets.dart';
import 'package:tts_studio/synthesis/logic.dart' show errorText;

/// Asks for a recording and its details, then imports it. Null when
/// cancelled.
Future<AssetEntry?> chooseReference(BuildContext context, WidgetRef ref) async {
  final String? path;
  try {
    final file = await FilePicker.pickFile(
      dialogTitle: t.library.importTitle(kind: t.library.kindReference),
      type: FileType.custom,
      allowedExtensions: const ['wav'],
    );
    path = file?.path;
  } catch (error) {
    FrostToast.error(errorText(error));
    return null;
  }
  if (path == null || !context.mounted) return null;
  return showReferenceImport(context, ref, path);
}

/// The details of the recording at [path].
Future<AssetEntry?> showReferenceImport(
  BuildContext context,
  WidgetRef ref,
  String path,
) async {
  final draft = _Draft(p.basenameWithoutExtension(path));
  AssetEntry? imported;
  try {
    await showFrostFormDialog(
      context: context,
      title: t.library.importTitle(kind: t.library.kindReference),
      submitLabel: t.library.import,
      sections: [
        FrostFormSection(children: [_Fields(draft: draft)]),
      ],
      onSubmit: () async {
        final name = draft.name.text.trim();
        if (name.isEmpty) return false;
        try {
          imported = await ref
              .read(assetLibraryContentProvider.notifier)
              .importReference(
                source: path,
                name: name,
                text: draft.text.text,
                language: draft.language,
              );
          FrostToast.success(t.library.imported(name: name));
          return true;
        } catch (error) {
          FrostToast.error(errorText(error));
          return false;
        }
      },
    );
    return imported;
  } finally {
    // The closing dialog still builds its fields for a few frames.
    WidgetsBinding.instance.addPostFrameCallback((_) => draft.dispose());
  }
}

class _Draft {
  _Draft(String name) : name = TextEditingController(text: name);

  final TextEditingController name;
  final text = TextEditingController();
  String language = '';

  void dispose() {
    name.dispose();
    text.dispose();
  }
}

class _Fields extends StatefulWidget {
  const _Fields({required this.draft});

  final _Draft draft;

  @override
  State<_Fields> createState() => _FieldsState();
}

class _FieldsState extends State<_Fields> {
  @override
  Widget build(BuildContext context) {
    final draft = widget.draft;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FrostTextField(
          controller: draft.name,
          label: t.library.name,
          autofocus: true,
        ),
        const SizedBox(height: FrostGap.group),
        FrostTextField(
          controller: draft.text,
          label: t.library.referenceText,
          help: t.library.referenceTextHelp,
          minLines: 2,
          maxLines: 5,
        ),
        const SizedBox(height: FrostGap.group),
        FrostPicker<String>.menu(
          label: t.library.language,
          value: draft.language,
          options: [
            for (final MapEntry(:key, :value) in assetLanguages.entries)
              FrostPickerOption(value: key, label: value),
          ],
          onChanged: (value) => setState(() => draft.language = value),
        ),
      ],
    );
  }
}
