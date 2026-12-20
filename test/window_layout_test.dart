import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart' hide EnginePhase;
import 'package:frost_ui/frost_ui.dart'
    show FrostEmptyState, FrostErrorContent, FrostShellTaskButton;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tts_studio/app/app.dart';
import 'package:tts_studio/app/logic.dart';
import 'package:tts_studio/app/navigation.dart';
import 'package:tts_studio/app/shell.dart';
import 'package:tts_studio/engines/selection.dart';
import 'package:tts_studio/history/logic.dart';
import 'package:tts_studio/intl/locale_preferences.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/library/import_dialog.dart';
import 'package:tts_studio/library/page.dart';
import 'package:tts_studio/production/script.dart';
import 'package:tts_studio/settings/models.dart';
import 'package:tts_studio/src/rust/api/assets.dart';
import 'package:tts_studio/src/rust/api/engines.dart';
import 'package:tts_studio/src/rust/api/jianying.dart';
import 'package:tts_studio/src/rust/api/studio.dart';
import 'package:tts_studio/src/rust/frb_generated.dart';
import 'package:tts_studio/synthesis/styles.dart';

const _longEngineName = '带有较长名称的测试语音合成引擎（多说话人、多语种、支持 LoRA 音色的版本）';
const _longPath =
    'C:/Users/someone/AppData/Local/TTS Studio/engines/a-very-long-engine-folder-name/with/nested/directories/model.safetensors';
const _longAssetName = '带有较长名称的参考音色资产（清晨朗读、近距离收音、第二版）';
const _assetPath =
    'C:/Users/someone/AppData/Local/TTS Studio/library/reference';

void main() {
  late _StudioApi api;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    configurePluralRules();
    LocaleSettings.setLocaleSync(AppLocale.en);
    api = _StudioApi();
    RustLib.initMock(api: api);
  });
  tearDown(RustLib.dispose);

  testWidgets(
    'a missing preset clip can be relinked without replacing its mix',
    (tester) async {
      final dir = Directory.systemTemp.createTempSync('studio-relink');
      addTearDown(() => dir.deleteSync(recursive: true));
      final clip = File('${dir.path}/preview.wav')..createSync();
      api.assets = [
        AssetEntry(
          id: 'moved',
          kind: 'reference',
          name: 'Correct clip',
          directory: dir.path,
          previewPath: clip.path,
        ),
      ];
      await _openStudio(tester, const Size(1360, 1000));
      await _navigate(tester, Destination.library);
      final future = openStyle(
        _ref(tester),
        'test',
        const Preset(
          name: 'Calm',
          params: {
            'clip': 'missing.wav',
            '_role': 'C',
            '_mix': {'speed': 1.1},
          },
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining(t.production.missingStyle), findsOneWidget);
      await tester.tap(find.text('missing.wav').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Correct clip').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.common.save).last);
      await tester.pumpAndSettle();
      final saved = await future;
      expect(saved!.params['clip'], dir.path);
      expect(saved.params['_role'], 'C');
      expect(saved.params['_mix'], {'speed': 1.1});
      expect(
        jsonDecode(
          api.savedSettings.single,
        )['presets']['test'][0]['params']['clip'],
        dir.path,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'review flags can be auditioned, selected and dismissed without generating',
    (tester) async {
      final dir = Directory.systemTemp.createTempSync('studio-review');
      addTearDown(() => dir.deleteSync(recursive: true));
      final project = Script(dir);
      final line = Line(['Hello.'], 'test', 'Narrator', {});
      line.takes.add(
        Take('one.wav', line.text, 4, {}, {
          'review': ['clip 2.00s'],
          'report': {
            'f0': 201,
            'findings': [
              {'kind': 'clip', 'start': 2.0, 'end': 2.1},
            ],
          },
        }),
      );
      line.choose(0);
      project.lines.add(line);
      project.save();
      SharedPreferences.setMockInitialValues({
        'production.last': project.file.path,
      });
      await _openStudio(tester, const Size(1320, 1120));
      await _navigate(tester, Destination.production);
      final l = t.production;
      Future<void> tap(String label) async {
        final f = find.text(label).first;
        await tester.ensureVisible(f);
        await tester.pumpAndSettle();
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      await tap(l.recent);
      await tap(l.laboratory);
      expect(find.text(l.clip), findsOneWidget);
      await tap('▶ 2.0 s');
      expect(
        _SilentPlayback.last.single.start,
        const Duration(milliseconds: 1150),
      );
      await tap(l.playBatch);
      expect(_SilentPlayback.last.single.start, isNull);
      await tap(l.redoFlags);
      expect(find.textContaining('${l.selected} 1'), findsWidgets);
      await tap(l.ignore);
      expect(Script.open(project.file).lines.single.ignored, true);
      await tap(l.ok);
      final saved = Script.open(project.file).lines.single;
      expect(saved.take!.meta['bad'], false);
      expect(saved.ignored, false);
      expect(saved.takes, hasLength(1));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('dubbing restores the active take, locks and timing editor', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('studio-script');
    addTearDown(() => dir.deleteSync(recursive: true));
    final project = Script(dir);
    final line = Line(['Hello.', ' Again!'], 'test', 'Narrator', {'seed': 42});
    line.takes.add(
      Take('one.wav', line.text, 3, {}, {
        'alignment': {
          'safe': true,
          'captions': [...line.captions],
          'cuts': [1.75],
        },
      }),
    );
    line.choose(0);
    project.lines.add(line);
    project.save();
    SharedPreferences.setMockInitialValues({
      'production.last': project.file.path,
    });
    await _openStudio(tester, const Size(1360, 1000));
    await _navigate(tester, Destination.production);
    await tester.tap(find.text(t.production.recent));
    await tester.pumpAndSettle();
    expect(find.text('Hello. Again!'), findsOneWidget);
    await tester.tap(find.text(t.production.acceptBatch));
    await tester.pumpAndSettle();
    expect(Script.open(project.file).lines.first.cuts, [1.75]);
    await tester.tap(find.text(t.common.undo));
    await tester.pumpAndSettle();
    expect(Script.open(project.file).lines.first.cuts, isEmpty);
    await tester.tap(find.text(t.production.lock));
    await tester.pumpAndSettle();
    expect(Script.open(project.file).lines.first.locked, isTrue);
    expect(find.text(t.production.edit), findsNothing);
    expect(find.text(t.production.acceptBatch), findsNothing);
    await tester.tap(find.text(t.production.locked));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.production.edit));
    await tester.pumpAndSettle();
    expect(find.text(t.production.post), findsOneWidget);
    await tester.tap(find.text(t.common.cancel));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'dubbing pauses between requests and cancels just the resumed batch',
    (tester) async {
      final dir = Directory.systemTemp.createTempSync('studio-queue');
      addTearDown(() => dir.deleteSync(recursive: true));
      final project = Script(dir);
      for (final word in ['first', 'locked', 'second', 'third']) {
        project.lines.add(
          Line([word], 'test', 'actor', {})..locked = word == 'locked',
        );
      }
      project.save();
      SharedPreferences.setMockInitialValues({
        'production.last': project.file.path,
      });
      await _openStudio(tester, const Size(1440, 1100));
      await _navigate(tester, Destination.production);
      Future<void> tap(String text) async {
        final finder = find.text(text);
        expect(finder.hitTestable(), findsOneWidget);
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await tap(t.production.recent);
      await tap(t.production.queue);
      expect(api.words, ['first']);
      await tap(t.production.pauseAfter);
      api.response.completeError(StateError('test failure'));
      await tester.pumpAndSettle();
      final paused = Script.open(project.file);
      expect(paused.remaining.map((l) => l.text), ['second', 'third']);
      expect(paused.lines.first.failure, contains('test failure'));
      await tap(t.production.recent);
      await tap('${t.production.resumeQueue} (2)');
      expect(api.words, ['first', 'second']);
      await tap(t.common.cancel);
      expect(Script.open(project.file).remaining, isEmpty);
      await tap(t.frost.retry);
      expect(api.words, ['first', 'second', 'first']);
      await tap(t.common.cancel);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Jianying opens with gateway and injector errors', (
    tester,
  ) async {
    await _openStudio(tester, const Size(1360, 900));
    await _navigate(tester, Destination.jianying);

    expect(tester.takeException(), isNull);
    expect(find.text(t.app.gateway), findsOneWidget);
    expect(find.text(t.jianying.injection), findsOneWidget);
    expect(find.text('测试网关错误'), findsOneWidget);
    expect(find.text('测试注入错误'), findsOneWidget);
    expect(find.text(t.jianying.useDraft), findsOneWidget);
  });

  testWidgets('leaving Jianying saves the pending parameter edit', (
    tester,
  ) async {
    await _openStudio(tester, const Size(1360, 900));
    await _navigate(tester, Destination.jianying);
    await tester.tap(find.text(t.common.restoreDefault));
    expect(api.savedSettings, isEmpty);
    await _navigate(tester, Destination.synthesis);

    expect(tester.takeException(), isNull);
    expect(api.savedSettings, hasLength(1));
    expect(jsonDecode(api.savedSettings.single)['jianying']['params'], isEmpty);
  });

  testWidgets('the Jianying parameter menu opens and accepts a choice', (
    tester,
  ) async {
    await _openStudio(tester, const Size(1360, 900));
    await _navigate(tester, Destination.jianying);
    await tester.tap(find.text('默认参考音色用于合成'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    await tester.tap(find.text('另一种参考音色'));
    await tester.pumpAndSettle();
    expect(find.text('另一种参考音色'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 600));
    expect(
      jsonDecode(api.savedSettings.single)['jianying']['params']['voice'],
      'b',
    );
  });

  testWidgets('the shell renders in Chinese', (tester) async {
    LocaleSettings.setLocaleSync(AppLocale.zhCn);
    await _openStudio(tester, const Size(1360, 900));

    expect(tester.takeException(), isNull);
    expect(find.text('最近生成'), findsOneWidget);
  });

  testWidgets('choosing a language retranslates the open pages', (
    tester,
  ) async {
    await _openStudio(tester, const Size(1360, 900));
    await _navigate(tester, Destination.jianying);
    await _navigate(tester, Destination.settings);
    expect(find.text('Display mode'), findsOneWidget);
    await tester.tap(find.text('简体中文'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Display mode'), findsNothing);
    expect(find.text('显示模式'), findsOneWidget);
    // A page built before the change is retranslated too.
    await _navigate(tester, Destination.synthesis);
    expect(find.text('最近生成'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(readLanguage(prefs), AppLanguage.simplifiedChinese);
  });

  testWidgets('closing the window shuts the engines down first', (
    tester,
  ) async {
    await _openStudio(tester, const Size(1360, 900));
    final response = await tester.binding.handleRequestAppExit();

    expect(response, AppExitResponse.exit);
    expect(api.shutdowns, 1);
  });

  for (final textScale in [1.0, 2.0]) {
    testWidgets('every page fits the minimum window at text scale $textScale', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({'enginesSelected': 'test'});
      await _openStudio(tester, const Size(960, 640), textScale: textScale);
      expect(tester.takeException(), isNull, reason: 'synthesis');

      for (final destination in Destination.values) {
        await _navigate(tester, destination);
        expect(tester.takeException(), isNull, reason: destination.label);
      }

      await _navigate(tester, Destination.engines);
      expect(find.text(t.engines.runMode), findsOneWidget);

      await _navigate(tester, Destination.library);
      expect(find.text(_longAssetName), findsOneWidget);
      expect(find.text(t.library.unreadable(n: 1)), findsOneWidget);
      await tester.tap(find.bySemanticsLabel(t.library.deleteAsset).first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'delete confirmation');
      await tester.tap(find.text(t.common.cancel));
      await tester.pumpAndSettle();
      expect(api.deletedAssets, isEmpty);

      final page = tester.element(find.byType(LibraryPage));
      for (final kind in ['reference', 'lora']) {
        final dialog = showImportDialog(
          page,
          _ref(tester),
          kind: kind,
          path: _longPath,
          source: const AssetSource(
            name: _longAssetName,
            models: ['irodori-v4.1-small', 'irodori-v4-large'],
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'import $kind');
        await tester.tap(find.text(t.common.cancel));
        await tester.pumpAndSettle();
        expect(await dialog, isNull);
      }

      await _navigate(tester, Destination.history);
      await tester.tap(find.bySemanticsLabel(t.history.showParams).first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'history parameters');

      await _navigate(tester, Destination.settings);
      for (final category in [
        t.settings.gateway,
        t.settings.engines,
        t.settings.directories,
      ]) {
        await tester.tap(find.text(category).first);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'settings $category');
      }

      await tester.tap(find.byType(FrostShellTaskButton));
      await tester.pumpAndSettle();
      expect(find.textContaining('测试日志', findRichText: true), findsNWidgets(2));
      expect(tester.takeException(), isNull, reason: 'log panel');
    });
  }

  testWidgets('an asset parameter lists matching assets and saves the path', (
    tester,
  ) async {
    await _openStudio(tester, const Size(1360, 900));
    await _navigate(tester, Destination.jianying);
    await tester.ensureVisible(find.text(t.params.noAsset));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.params.noAsset));
    await tester.pumpAndSettle();
    // The embedding belongs to another family and is not offered.
    expect(find.text('另一个引擎的嵌入'), findsNothing);
    await tester.tap(find.text(_longAssetName).last);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 600));

    expect(tester.takeException(), isNull);
    expect(
      jsonDecode(api.savedSettings.single)['jianying']['params']['clip'],
      _assetPath,
    );
  });

  testWidgets('importing from the library page adds the asset', (tester) async {
    await _openStudio(tester, const Size(1360, 900));
    await _navigate(tester, Destination.library);
    final dialog = showImportDialog(
      tester.element(find.byType(LibraryPage)),
      _ref(tester),
      kind: 'reference',
      path: _longPath,
      source: const AssetSource(name: '清晨', models: []),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.library.import).last);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect((await dialog)?.name, '清晨');
    expect(api.imports.single.kind, 'reference');
    expect(api.imports.single.source, _longPath);
    expect(find.text('清晨'), findsOneWidget);
  });

  testWidgets('an empty library says how to add assets', (tester) async {
    api.assets = const [];
    api.assetProblems = const [];
    await _openStudio(tester, const Size(1360, 900));
    await _navigate(tester, Destination.library);

    expect(
      find.widgetWithText(FrostEmptyState, t.library.empty),
      findsOneWidget,
    );
  });

  testWidgets('history without records shows its empty state', (tester) async {
    api.history = const [];
    await _openStudio(tester, const Size(1360, 900));
    await _navigate(tester, Destination.history);

    expect(
      find.widgetWithText(FrostEmptyState, t.history.empty),
      findsOneWidget,
    );
  });

  testWidgets('history that fails to load offers a retry', (tester) async {
    api.historyError = true;
    await _openStudio(tester, const Size(1360, 900));
    await _navigate(tester, Destination.history);

    expect(find.byType(FrostErrorContent), findsOneWidget);
    expect(find.textContaining('测试历史错误'), findsOneWidget);
  });

  testWidgets('history search without matches shows the search state', (
    tester,
  ) async {
    await _openStudio(tester, const Size(1360, 900));
    await _navigate(tester, Destination.history);
    await tester.enterText(find.byType(EditableText).first, '不存在的内容');
    await tester.pumpAndSettle();

    expect(find.byType(FrostEmptyState), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('engines without a selection ask for one', (tester) async {
    await _openStudio(tester, const Size(1360, 900));
    await _navigate(tester, Destination.engines);

    expect(
      find.widgetWithText(FrostEmptyState, t.engines.select),
      findsOneWidget,
    );
    await tester.tap(find.text(_longEngineName).first);
    await tester.pumpAndSettle();
    expect(find.text(t.engines.runMode), findsOneWidget);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(StudioShell)),
    );
    expect(container.read(engineSelectionProvider), 'test');
  });

  testWidgets('no installed engines shows the rescan state', (tester) async {
    api.engines = '[]';
    await _openStudio(tester, const Size(1360, 900));
    await _navigate(tester, Destination.engines);

    expect(
      find.widgetWithText(FrostEmptyState, t.engines.noneFound),
      findsOneWidget,
    );
    await _navigate(tester, Destination.synthesis);
    expect(
      find.widgetWithText(FrostEmptyState, t.synthesis.noEngines),
      findsOneWidget,
    );
  });
}

Future<void> _openStudio(
  WidgetTester tester,
  Size size, {
  double textScale = 1,
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    TranslationProvider(
      child: ProviderScope(
        overrides: [
          startupProvider.overrideWithValue(
            const AsyncData(_StudioApi.bootstrap),
          ),
          playbackProvider.overrideWith(_SilentPlayback.new),
        ],
        child: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: const StudioApp(),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// A ref for dialogs opened directly by a test.
WidgetRef _ref(WidgetTester tester) =>
    tester.state<ConsumerState>(find.byType(LibraryPage)).ref;

Future<void> _navigate(WidgetTester tester, Destination destination) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(StudioShell)),
  );
  container.read(destinationProvider.notifier).go(destination);
  await tester.pumpAndSettle();
}

class _SilentPlayback extends Playback {
  static List<ReviewClip> last = const [];
  @override
  Future<void> review(List<ReviewClip> clips) async {
    last = clips;
  }

  @override
  PlaybackState build() => const PlaybackState();

  @override
  Future<void> stop() async {}
}

class _StudioApi implements RustLibApi {
  static const _settings =
      '{"jianying":{"engine":"test","params":{"speed":1.2}},'
      '"output_dir":"$_longPath","engine_dirs":["$_longPath"]}';

  final words = <String>[];
  late Completer<SynthesisOutcome> response;
  @override
  Future<SynthesisOutcome> crateApiEnginesSynthesize({
    required String requestId,
    required String engineId,
    required String text,
    required String paramsJson,
  }) {
    words.add(text);
    response = Completer<SynthesisOutcome>();
    return response.future;
  }

  @override
  Future<void> crateApiEnginesCancelSynthesis({
    required String requestId,
  }) async {
    response.complete(const SynthesisOutcome());
  }

  final savedSettings = <String>[];
  final deletedAssets = <String>[];
  final imports = <AssetImport>[];
  var assetProblems = const ['$_longPath 无法解析'];
  var assets = const [
    AssetEntry(
      id: 'reference',
      directory: _assetPath,
      kind: 'reference',
      name: _longAssetName,
      language: 'ja',
      previewPath: _longPath,
    ),
    AssetEntry(
      id: 'embedding',
      directory: '$_assetPath-embedding',
      kind: 'speaker_embedding',
      name: '另一个引擎的嵌入',
      family: 'irodori_tts',
      model: 'irodori-v4.1-small',
    ),
  ];
  var shutdowns = 0;
  var historyError = false;
  String engines =
      '''
    [{"directory":"$_longPath","manifest":{
      "id":"test","name":"$_longEngineName","version":"1.2.3",
      "description":"一个用于测试布局的引擎描述，内容较长，需要在列表中折成两行并在详情中完整显示。",
      "homepage":"https://example.com","launch":{},
      "settings":[
        {"key":"model","type":"string","label":"模型"},
        {"key":"checkpoint","type":"file","label":"检查点文件","default":"$_longPath"}
      ]
    }}]
    ''';
  List<HistoryEntry> history = [
    for (final source in ['studio', 'jianying'])
      HistoryEntry(
        id: 'entry-$source',
        createdMs: 0,
        source: source,
        engineId: 'test',
        engineName: _longEngineName,
        text: '春天的早晨，阳光透过薄薄的晨雾洒在湖面上。' * 8,
        paramsJson: '{"speed":1.2,"voice":"b","reference":"$_longPath"}',
        metadataJson:
            '{"seed":1729,"summary":"识别一致","warning":"参考音频较短，音色可能不稳定"}',
        audioPath: _longPath,
        sampleRate: 24000,
        durationSecs: 6.8,
        elapsedSecs: 2.4,
      ),
  ];

  @override
  Future<void> crateApiStudioShutdown() async => shutdowns++;

  @override
  Future<AssetLibrary> crateApiAssetsListAssets() async =>
      AssetLibrary(root: _longPath, assets: assets, problems: assetProblems);

  @override
  Future<AssetEntry> crateApiAssetsImportAsset({
    required AssetImport request,
  }) async {
    imports.add(request);
    final entry = AssetEntry(
      id: 'imported',
      directory: '$_assetPath-imported',
      kind: request.kind,
      name: request.name,
    );
    assets = [...assets, entry];
    return entry;
  }

  @override
  Future<void> crateApiAssetsDeleteAsset({required String id}) async =>
      deletedAssets.add(id);

  static const bootstrap = Bootstrap(
    studioDir: _longPath,
    settingsPath: _longPath,
    settingsJson: _settings,
    engineProblems: [],
  );

  @override
  Future<String> crateApiStudioSettingsJson() async => _settings;

  @override
  Future<List<String>> crateApiStudioSaveSettings({
    required String json,
  }) async {
    savedSettings.add(json);
    return [];
  }

  @override
  Future<GatewayStatus> crateApiStudioGatewayStatus() async =>
      const GatewayStatus(phase: GatewayPhase.failed, error: '测试网关错误');

  @override
  Future<InjectorStatus> crateApiJianyingInjectorStatus() async =>
      const InjectorStatus(
        available: true,
        phase: InjectorPhase.failed,
        processId: 123,
        port: 9880,
        error: '测试注入错误',
      );

  @override
  Future<String> crateApiEnginesInstalledEnginesJson() async => engines;

  @override
  Future<List<EngineSnapshot>> crateApiEnginesEngineSnapshots() async => [
    const EngineSnapshot(
      id: 'test',
      phase: EnginePhase.ready,
      busy: false,
      waiting: 12,
      baseUrl: 'http://127.0.0.1:51234',
      processId: 4242,
      descriptionJson: '''
        {"params":[
          {"key":"speed","type":"float","label":"语速","min":0.5,"max":2,"default":1},
          {"key":"voice","type":"enum","label":"音色","default":"a","options":[
            {"value":"a","label":"默认参考音色用于合成"},
            {"value":"b","label":"另一种参考音色"}
          ]},
          {"key":"style","type":"string","label":"风格","suggestions":[
            {"value":"温柔"},{"value":"活泼"},{"value":"沉稳而缓慢的叙述语气"}
          ]},
          {"key":"seed","type":"int","label":"种子","nullable":true},
          {"key":"clip","type":"asset","label":"参考音频","default":"",
           "kinds":["reference","speaker_embedding"],"family":"qwen3_tts"}
        ]}
        ''',
    ),
  ];

  @override
  Future<List<HistoryEntry>> crateApiStudioListHistory({
    required int limit,
  }) async {
    if (historyError) throw Exception('测试历史错误');
    return history;
  }

  @override
  Future<List<LogLine>> crateApiStudioRecentLogs() async => [
    LogLine(
      sequence: BigInt.one,
      timeMs: 0,
      source: 'studio',
      level: LogLevel.error,
      text: '测试日志：一条很长的错误信息，包含路径 $_longPath',
    ),
    LogLine(
      sequence: BigInt.two,
      timeMs: 0,
      source: 'test',
      level: LogLevel.output,
      text: '测试日志：引擎输出',
    ),
  ];

  @override
  Stream<GatewayStatus> crateApiStudioWatchGateway() => const Stream.empty();

  @override
  Stream<EngineSnapshot> crateApiEnginesWatchEngines() => const Stream.empty();

  @override
  Stream<HistoryEntry> crateApiStudioWatchHistory() => const Stream.empty();

  @override
  Stream<LogLine> crateApiStudioWatchLogs() => const Stream.empty();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
