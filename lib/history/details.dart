import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:tts_studio/engines/logic.dart';
import 'package:tts_studio/engines/models.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/library/logic.dart';
import 'package:tts_studio/src/rust/api/assets.dart';
import 'package:tts_studio/src/rust/api/studio.dart';

/// A stored JSON object, empty when it cannot be read.
Json decodeJson(String text) {
  try {
    return jsonObject(jsonDecode(text));
  } on FormatException {
    return {};
  }
}

/// How [value] of the parameter [spec] reads, or null when it says nothing.
String? parameterText(ParamSpec spec, Object? value, List<AssetEntry> assets) =>
    switch ((spec, value)) {
      (_, '') => null,
      (EnumParam(:final options), _) =>
        options.where((option) => option.value == value).firstOrNull?.title ??
            value?.toString(),
      (_, null) => t.history.auto,
      (_, final bool on) => on ? t.history.yes : t.history.no,
      (AssetParam() || PathParam(), final String path) =>
        assets.where((asset) => asset.directory == path).firstOrNull?.name ??
            pathLabel(path),
      _ => '$value',
    };

/// What a result was made with, named as in the engine's form. The complete
/// record can be copied as JSON.
class ResultDetails extends ConsumerWidget {
  const ResultDetails({required this.entry, super.key});

  final HistoryEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final form = ref.watch(engineFormProvider(entry.engineId));
    final assets =
        ref.watch(assetLibraryContentProvider).value?.assets ?? const [];
    final params = decodeJson(entry.paramsJson);
    final metadata = decodeJson(entry.metadataJson);
    final specs = form?.params ?? const <ParamSpec>[];
    final values = withDefaults(specs, params);
    String meta(String key) {
      final spec = specs.where((spec) => spec.key == key).firstOrNull;
      final value = metadata[key];
      return (spec == null ? null : parameterText(spec, value, assets)) ??
          '$value';
    }

    final rows = [
      FrostKeyValue(label: t.common.engine, value: entry.engineName),
      for (final (key, label) in [
        ('language', t.history.fields.language),
        ('seed', t.history.fields.seed),
        ('chunks', t.history.fields.chunks),
        ('warning', t.history.fields.warning),
      ])
        if (metadata[key] != null && metadata[key] != '')
          FrostKeyValue(label: label, value: meta(key)),
      for (final spec in specs)
        if (params.containsKey(spec.key) &&
            spec.isVisible(values) &&
            (metadata[spec.key] == null ||
                !const {'language', 'seed'}.contains(spec.key)))
          if (parameterText(spec, params[spec.key], assets) case final text?)
            FrostKeyValue(label: spec.title, value: text),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FrostSelectionArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FrostText(entry.text, content: true),
              const SizedBox(height: FrostGap.related),
              FrostKeyValueList(entries: rows),
            ],
          ),
        ),
        const SizedBox(height: FrostGap.related),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FrostButton.plain(
            icon: FrostIconSet.of(context).copy,
            label: t.history.copyJson,
            size: FrostControlSize.compact,
            onPressed: () async {
              await Clipboard.setData(
                ClipboardData(
                  text: const JsonEncoder.withIndent('  ').convert({
                    'engine': entry.engineId,
                    'text': entry.text,
                    'params': params,
                    'metadata': metadata..remove('_codec'),
                  }),
                ),
              );
              FrostToast.copied(t.history.jsonCopied);
            },
          ),
        ),
      ],
    );
  }
}
