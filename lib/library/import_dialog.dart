import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/library/logic.dart';
import 'package:tts_studio/src/rust/api/assets.dart';
import 'package:tts_studio/synthesis/logic.dart' show errorText;

/// Kinds imported from a folder; the others are single files.
const _folderKinds = {'qwen3_voice', 'lora'};

Future<String?> _pickSource(String kind) async {
  final title = t.library.chooseKind(kind: assetKinds[kind]!);
  if (_folderKinds.contains(kind)) {
    return (await FilePicker.pickDirectory(dialogTitle: title))?.toFilePath();
  }
  final file = await FilePicker.pickFile(
    dialogTitle: title,
    type: FileType.custom,
    allowedExtensions: [kind == 'reference' ? 'wav' : 'safetensors'],
  );
  return file?.path;
}

/// Asks for a source of [kind] and its details, then imports it. Null when
/// cancelled or when the source is not usable.
Future<AssetEntry?> chooseAndImport(
  BuildContext context,
  WidgetRef ref,
  String kind,
) async {
  final String? path;
  final AssetSource source;
  try {
    path = await _pickSource(kind);
    if (path == null) return null;
    source = await inspectAssetSource(kind: kind, source: path);
  } catch (error) {
    FrostToast.error(errorText(error));
    return null;
  }
  if (!context.mounted) return null;
  return showImportDialog(context, ref, kind: kind, path: path, source: source);
}

/// The details of an import whose [source] has been read.
Future<AssetEntry?> showImportDialog(
  BuildContext context,
  WidgetRef ref, {
  required String kind,
  required String path,
  required AssetSource source,
}) async {
  final draft = _Draft(source);
  AssetEntry? imported;
  try {
    await showFrostFormDialog(
      context: context,
      title: t.library.importTitle(kind: assetKinds[kind]!),
      submitLabel: t.library.import,
      sections: [
        FrostFormSection(
          children: [_Fields(kind: kind, source: source, draft: draft)],
        ),
      ],
      onSubmit: () async {
        if (draft.name.text.trim().isEmpty) return false;
        try {
          imported = await ref
              .read(assetLibraryContentProvider.notifier)
              .importAsset(
                AssetImport(
                  kind: kind,
                  source: path,
                  name: draft.name.text,
                  text: draft.text.text,
                  language: draft.language,
                  model: draft.model,
                ),
              );
          FrostToast.success(t.library.imported(name: draft.name.text.trim()));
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
  _Draft(AssetSource source)
    : name = TextEditingController(text: source.name),
      model = source.model ?? '';

  final TextEditingController name;
  final text = TextEditingController();
  String language = '';
  String model;

  void dispose() {
    name.dispose();
    text.dispose();
  }
}

class _Fields extends StatefulWidget {
  const _Fields({
    required this.kind,
    required this.source,
    required this.draft,
  });

  final String kind;
  final AssetSource source;
  final _Draft draft;

  @override
  State<_Fields> createState() => _FieldsState();
}

class _FieldsState extends State<_Fields> {
  @override
  Widget build(BuildContext context) {
    final draft = widget.draft;
    final reference = widget.kind == 'reference';
    // A voice folder already records everything but the name.
    final choosesModel =
        widget.source.models.isNotEmpty && widget.kind != 'qwen3_voice';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FrostTextField(
          controller: draft.name,
          label: t.library.name,
          autofocus: true,
        ),
        if (reference) ...[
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
        if (choosesModel) ...[
          const SizedBox(height: FrostGap.group),
          FrostPicker<String>.menu(
            label: t.library.baseModel,
            value: draft.model,
            options: [
              FrostPickerOption(
                value: '',
                label: t.library.unknownModel,
                subtitle: t.library.unknownModelHint,
              ),
              for (final model in widget.source.models)
                FrostPickerOption(value: model, label: model),
            ],
            onChanged: (value) => setState(() => draft.model = value),
          ),
        ],
      ],
    );
  }
}
