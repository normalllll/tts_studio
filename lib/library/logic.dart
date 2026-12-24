import 'package:path/path.dart' as p;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/src/rust/api/assets.dart' as core;
import 'package:tts_studio/training/voice.dart' show baseModelName;

part 'logic.g.dart';

/// The asset library on disk. Reload after the folder changes outside Studio.
@Riverpod(keepAlive: true)
class AssetLibraryContent extends _$AssetLibraryContent {
  @override
  Future<core.AssetLibrary> build() => core.listAssets();

  Future<void> reload() async {
    final library = await core.listAssets();
    if (ref.mounted) state = AsyncData(library);
  }

  /// Adds a recording, or its part from [start] to [end] seconds, and what is
  /// said in it.
  Future<core.AssetEntry> importReference({
    required String source,
    required String name,
    String text = '',
    String language = '',
    double? start,
    double? end,
  }) async {
    final entry = await core.importReference(
      source: source,
      name: name,
      text: text,
      language: language,
      start: start,
      end: end,
    );
    if (ref.mounted) await reload();
    return entry;
  }

  Future<void> delete(String id) async {
    await core.deleteAsset(id: id);
    if (ref.mounted) await reload();
  }
}

/// Kinds in the order the type filter lists them.
Map<String, String> get assetKinds => {
  'reference': t.library.kindReference,
  'qwen3_voice': t.library.kindQwen3Voice,
  'lora': t.library.kindIrodoriLora,
  'speaker_embedding': t.library.kindSpeakerEmbedding,
  'gpt_condition': t.library.kindGptCondition,
  's2mel_lora': t.library.kindS2melLora,
};

const assetFamilies = {
  'qwen3_tts': 'Qwen3-TTS',
  'irodori_tts': 'Irodori-TTS',
  'index_tts2': 'IndexTTS 2.5',
};

Map<String, String> get assetLanguages => {
  '': t.library.unspecified,
  'zh': t.library.chinese,
  'ja': t.library.japanese,
  'en': t.library.english,
  'ko': t.library.korean,
  'de': t.library.german,
  'fr': t.library.french,
  'ru': t.library.russian,
  'pt': t.library.portuguese,
  'es': t.library.spanish,
  'it': t.library.italian,
};

/// The assets a parameter accepting [kinds] of [family] offers.
List<core.AssetEntry> assetsFor(
  List<core.AssetEntry> assets,
  List<String> kinds,
  String? family,
) => [
  for (final asset in assets)
    if (kinds.contains(asset.kind) &&
        (family == null || asset.family == null || asset.family == family))
      asset,
];

/// Type, engine family, base model and language, for the line under a name;
/// without the type where a heading already names it.
String assetSummary(core.AssetEntry asset, {bool kind = true}) => [
  if (kind) assetKinds[asset.kind] ?? asset.kind,
  if (asset.family case final family?)
    assetFamilies[family] ?? family
  else
    t.common.shared,
  if (asset.model case final model?) baseModelName(model),
  if (asset.language case final language?) assetLanguages[language] ?? language,
].join(' · ');

/// A short name for a parameter value that is not a listed asset.
String pathLabel(String path) => p.basename(path);
