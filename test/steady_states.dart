part of 'window_layout_test.dart';

/// Where every control and text on screen is, by what it says. Floating
/// notices are left out; what appears several times counts only while there
/// are as many of it.
Map<String, List<Rect>> _places(WidgetTester tester, {double? above}) {
  final places = <String, List<Rect>>{};
  void visit(Element element) {
    final widget = element.widget;
    if (widget.key == const ValueKey('notice')) return;
    final name = switch (widget) {
      FrostButton(:final label) => 'button $label',
      FrostCheckbox(:final semanticLabel) => 'check $semanticLabel',
      FrostSwitch(:final semanticLabel) => 'switch $semanticLabel',
      EditableText() => 'field',
      SegmentRow(:final index) => 'row $index',
      RichText(:final text) => 'text ${text.toPlainText()}',
      _ => null,
    };
    // Icons are texts of one character that means nothing by itself.
    if (name != null &&
        !RegExp('^text [\u{E000}-\u{F8FF}]?\$', unicode: true).hasMatch(name)) {
      final box = element.renderObject! as RenderBox;
      if (box.attached && box.hasSize) {
        // The words themselves count, not the room left beside them.
        final words = box is RenderParagraph
            ? box.getBoxesForSelection(
                TextSelection(
                  baseOffset: 0,
                  extentOffset: box.text.toPlainText().length,
                ),
              )
            : const <TextBox>[];
        final area = words.isEmpty
            ? Offset.zero & box.size
            : words
                  .map((box) => box.toRect())
                  .reduce((a, b) => a.expandToInclude(b));
        final rect = area.shift(box.localToGlobal(Offset.zero));
        if (above == null || rect.top < above) {
          (places[name] ??= []).add(rect);
        }
      }
    }
    element.debugVisitOnstageChildren(visit);
  }

  visit(tester.element(find.byType(StudioShell)));
  return places;
}

/// Expects that nothing shown both [before] and now has moved or changed its
/// size. What is new now counts in the next comparisons with [before].
void _expectSteady(
  WidgetTester tester,
  Map<String, List<Rect>> before,
  String reason, {
  double? above,
}) {
  final now = _places(tester, above: above);
  final moved = [
    for (final MapEntry(key: name, value: rects) in before.entries)
      if (now[name] case final other? when other.length == rects.length)
        for (final (i, rect) in rects.indexed)
          if ((rect.topLeft - other[i].topLeft).distance > .01 ||
              (rect.bottomRight - other[i].bottomRight).distance > .01)
            '$name: ${[
              for (final (a, b) in [(rect.left, other[i].left), (rect.top, other[i].top), (rect.right, other[i].right), (rect.bottom, other[i].bottom)]) (b - a).toStringAsFixed(1),
            ].join(' ')}',
  ];
  now.forEach((name, rects) => before.putIfAbsent(name, () => rects));
  expect(moved, isEmpty, reason: reason);
  expect(tester.takeException(), isNull, reason: reason);
}

/// Frames for menus and animations, beside activity that never settles.
Future<void> _frames(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

const _failure = Problem(code: ProblemCode.outOfMemory, detail: 'CUDA');

/// The choices of the guide with every base model: nothing moves and every
/// name can be read in full.
void _guideModels(
  _StudioApi Function() current,
  Future<void> Function(WidgetTester tester) start,
) {
  testWidgets('any base model in the guide', (tester) async {
    final api = current();
    const ids = ['qwen3tts', 'indextts', 'irodori'];
    final catalog = jsonDecode(
      File('rust/src/models/catalog.json').readAsStringSync(),
    );
    final models = [
      for (final entry in catalog['models'] as List)
        if (entry['base_model'] != 'irodori-v4-large')
          ModelEntry(
            id: entry['id'] as String,
            name: entry['name'] as String,
            descriptionJson: jsonEncode(entry['description']),
            engineId: ids.firstWhere(
              (id) => (entry['id'] as String).startsWith(id.substring(0, 5)),
            ),
            baseModel: entry['base_model'] as String,
            languages: (entry['languages'] as List).cast(),
            downloadBytes: BigInt.from(2 << 30),
            installedBytes: BigInt.from(3 << 30),
            diskBytes: BigInt.from(5 << 30),
            converts: true,
            path: 'C:/Studio/models/${entry['id']}.gguf',
            phase: ModelPhase.notInstalled,
            done: BigInt.zero,
            total: BigInt.zero,
            bytesPerSecond: BigInt.zero,
          ),
    ];
    // The forms of the real engines decide what the second step needs.
    api
      ..engines = jsonEncode([
        for (final id in ids)
          {
            'directory': 'engines/$id',
            'manifest': {
              'id': id,
              'name': id,
              'version': '1',
              'launch': <String, Object?>{},
            },
          },
      ])
      ..models = models
      ..engineModels = const [
        EngineModel(
          engineId: 'qwen3tts',
          setting: 'model',
          path: 'C:/mine/a-file-of-my-own.gguf',
          baseModel: 'qwen3-tts-12hz-1.7b-base',
        ),
        EngineModel(
          engineId: 'indextts',
          setting: 'model',
          path: '',
          problem: _failure,
        ),
        EngineModel(
          engineId: 'irodori',
          setting: 'model',
          path: '',
          problem: _failure,
        ),
      ];
    await start(tester);
    final ref = ProviderScope.containerOf(
      tester.element(find.byType(StudioShell)),
    );
    final guide = ref.read(guideProvider.notifier);
    guide.open();
    await _frames(tester);
    final existing = find.widgetWithText(FrostButton, t.models.chooseExisting);
    guide.chooseBase(baseModels().first.id);
    await _frames(tester);
    final names = {
      t.guide.stepModel,
      t.guide.stepVoice,
      t.guide.stepListen,
      t.guide.trained,
      t.guide.trainedOrCondition,
      t.guide.recording,
      for (final base in baseModels()) base.name,
      for (final model in models) model.name,
    };
    // Every state is compared with the first one, so any two agree.
    final card = tester.getRect(find.byType(FrostGroupedSection));
    // Texts in the card follow the name and description of its model.
    Map<String, List<Rect>> common() => {
      for (final MapEntry(:key, :value) in _places(tester).entries)
        if (!key.startsWith('text ') || !value.any(card.overlaps)) key: value,
    };
    final before = common();
    final button = tester.getRect(existing);
    Future<void> check(String reason) async {
      await _frames(tester);
      expect(
        tester.getRect(find.byType(FrostGroupedSection)),
        card,
        reason: reason,
      );
      expect(tester.getRect(existing), button, reason: reason);
      _expectSteady(tester, before, reason);
      _expectWhole(tester, names, reason);
      before.removeWhere((key, _) => key.startsWith('text '));
      common().forEach((key, rects) => before[key] ??= rects);
    }

    for (final base in [...baseModels(), ...baseModels().reversed]) {
      guide.chooseBase(base.id);
      await check(base.name);
    }
    for (final model in models) {
      // The 1.7B model shows its download only without a file in use.
      if (model.id == 'qwen3-tts-1.7b') continue;
      guide.chooseBase(model.baseModel);
      Map<String, List<Rect>>? own;
      for (final (phase, problem) in [
        (ModelPhase.queued, null),
        (ModelPhase.downloading, null),
        (ModelPhase.paused, null),
        (ModelPhase.paused, _failure),
        (ModelPhase.verifying, null),
        (ModelPhase.converting, null),
        (ModelPhase.checking, null),
        (ModelPhase.damaged, null),
        (ModelPhase.installed, null),
        (ModelPhase.notInstalled, _failure),
      ]) {
        api.modelEvents.add(
          ModelEntry(
            id: model.id,
            name: model.name,
            descriptionJson: model.descriptionJson,
            engineId: model.engineId,
            baseModel: model.baseModel,
            languages: model.languages,
            downloadBytes: model.downloadBytes,
            installedBytes: model.installedBytes,
            diskBytes: model.diskBytes,
            converts: model.converts,
            path: model.path,
            phase: phase,
            done: BigInt.from(1 << 30),
            total: BigInt.from(2 << 30),
            bytesPerSecond: BigInt.from(10 << 20),
            source: 'modelscope',
            problem: problem,
          ),
        );
        final reason = '${model.id} ${phase.name}';
        await check(reason);
        _expectSteady(tester, own ??= _places(tester), reason);
      }
    }
    final engines = api.engineModels;
    api.engineModels = const [];
    ref.invalidate(engineModelsProvider);
    await check('no engine');
    api.engineModels = engines;
    ref.invalidate(engineModelsProvider);

    // The second step: a LoRA model of another base chooses that base.
    guide.chooseBase(baseModels().first.id);
    await _frames(tester);
    await tester.tap(find.byKey(const ValueKey('guide-next')));
    await _frames(tester);
    final picker = find.byWidgetPredicate(
      (widget) => widget is FrostPicker<String>,
    );
    // What both purposes share: the tabs, the frame around the step, and
    // where the first choice and the first button are.
    List<Rect> shared() {
      final under = tester.getRect(picker.first).bottom;
      final button = tester
          .widgetList<FrostButton>(find.byType(FrostButton))
          .map((button) => tester.getRect(find.byWidget(button)))
          .firstWhere((rect) => rect.top >= under);
      return [
        tester.getRect(find.byType(SetupSteps)),
        tester.getRect(find.textContaining(RegExp(r'^2\. '))),
        tester.getRect(find.byType(ChoiceCards<GuidePurpose>)),
        tester.getTopLeft(picker.first) & Size.zero,
        // The width follows the words on it.
        Rect.fromLTWH(button.left, button.top, 0, button.height),
        tester.getRect(find.byKey(const ValueKey('guide-next'))),
      ];
    }

    final frame = shared();
    final assets = api.assets;
    for (final base in [...baseModels(), ...baseModels().reversed]) {
      guide.chooseBase(base.id);
      // One without a download has no engine that says what it takes.
      final both = base.id != 'irodori-v4-large';
      for (final purpose in [
        GuidePurpose.trained,
        if (both) GuidePurpose.recording,
      ]) {
        final reason = '${base.name} ${purpose.name}';
        guide.choosePurpose(purpose);
        await _frames(tester);
        expect(shared(), frame, reason: reason);
        expect(
          find.text(t.guide.recording),
          both ? findsOneWidget : findsNothing,
        );
        final index = base.id.startsWith('index-tts');
        final needsBoth = index && purpose == GuidePurpose.trained;
        expect(
          picker,
          needsBoth ? findsNWidgets(2) : findsOneWidget,
          reason: reason,
        );

        final places = _places(tester);
        Future<void> check(String state) async {
          await _frames(tester);
          _expectSteady(tester, places, '$reason: $state');
          expect(shared(), frame, reason: '$reason: $state');
          _expectWhole(tester, names, '$reason: $state');
        }

        final voice = AssetEntry(
          id: 'voice',
          kind: 'lora',
          name: 'A LoRA model',
          directory: _assetPath,
          model: base.id,
        );
        api.assets = [...assets, voice];
        ref.invalidate(assetLibraryContentProvider);
        await check('something to choose');
        if (purpose == GuidePurpose.trained) guide.chooseVoice(voice);
        await check('LoRA model chosen');
        guide.chooseReference('reference');
        await check('reference audio chosen');
        for (final phase in [
          EnginePhase.starting,
          EnginePhase.ready,
          EnginePhase.stopped,
        ]) {
          api.enter(phase);
          await check(phase.name);
        }
        api.assets = const [];
        ref.invalidate(assetLibraryContentProvider);
        await check('nothing left');
        api.assets = assets;
        ref.invalidate(assetLibraryContentProvider);
        await check('back');
      }
    }
    await tester.pump(const Duration(seconds: 10));
  });
}

/// Expects that [names], alone or after the number of a step, and the words on
/// buttons are neither shortened nor cut off in the guide.
void _expectWhole(WidgetTester tester, Set<String> names, String reason) {
  final cut = <String>[];
  void visit(Element element, {required bool button}) {
    final inButton = button || element.widget is FrostButton;
    if (element.renderObject case final RenderParagraph paragraph
        when element.widget is RichText) {
      final text = paragraph.text.toPlainText();
      final name = text.replaceFirst(RegExp(r'^\d\. '), '');
      if (inButton || names.contains(name)) {
        final left = paragraph.localToGlobal(Offset.zero).dx;
        final window = tester.view.physicalSize.width;
        if (paragraph.didExceedMaxLines ||
            paragraph.textSize.width > paragraph.size.width + .01 ||
            paragraph.textSize.height > paragraph.size.height + .01 ||
            left < 0 ||
            left + paragraph.size.width > window) {
          cut.add(text);
        }
      }
    }
    element.debugVisitOnstageChildren(
      (child) => visit(child, button: inButton),
    );
  }

  visit(tester.element(find.byType(GuideView)), button: false);
  expect(cut, isEmpty, reason: reason);
}

/// No change of state moves or resizes anything that is on screen.
void _steadyStates(_StudioApi Function() current) {
  late _StudioApi api;
  setUp(() => api = current());
  // The heavier weights of the real fonts are wider, unlike those of the
  // test font.
  setUpAll(() async {
    final fonts = jsonDecode(await rootBundle.loadString('FontManifest.json'));
    for (final family in fonts as List) {
      final loader = FontLoader(family['family'] as String);
      for (final font in family['fonts'] as List) {
        loader.addFont(rootBundle.load(font['asset'] as String));
      }
      await loader.load();
    }
  });

  for (final locale in [AppLocale.en, AppLocale.zhCn]) {
    for (final size in const [Size(900, 600), Size(1280, 860)]) {
      group('nothing moves in ${locale.name} at ${size.width.round()} '
          'and 2.0:', () {
        setUp(() => LocaleSettings.setLocaleSync(locale));
        tearDown(() => LocaleSettings.setLocaleSync(AppLocale.en));
        _guideModels(
          () => api,
          (tester) => _openStudio(tester, size, textScale: 2),
        );
      });
    }
    for (final (size, scale) in [
      (const Size(900, 600), 1.0),
      (const Size(1280, 860), 1.0),
      (const Size(1280, 860), 1.5),
      (const Size(900, 600), 1.5),
    ]) {
      group('nothing moves in ${locale.name} at ${size.width.round()} '
          'and $scale:', () {
        setUp(() => LocaleSettings.setLocaleSync(locale));
        tearDown(() => LocaleSettings.setLocaleSync(AppLocale.en));
        Future<void> start(WidgetTester tester) =>
            _openStudio(tester, size, textScale: scale);

        testWidgets('synthesis', (tester) async {
          api.snapshots = [_snapshot(EnginePhase.stopped)];
          await start(tester);
          var before = _places(tester);
          api.enter(EnginePhase.starting);
          await _frames(tester);
          _expectSteady(tester, before, 'engine starting');
          api.enter(EnginePhase.ready);
          await _frames(tester);
          _expectSteady(tester, before, 'engine ready');
          before = _places(tester);
          await tester.enterText(find.byType(EditableText).first, 'Hello.');
          await _frames(tester);
          _expectSteady(tester, before, 'text entered');

          await tester.tap(find.byKey(const ValueKey('generate')));
          await _frames(tester);
          final recent = tester
              .getRect(find.text(t.synthesis.recent).first)
              .bottom;
          _expectSteady(tester, before, 'generating', above: recent);
          before = _places(tester);
          await tester.pump(const Duration(seconds: 11));
          _expectSteady(tester, before, 'time passed');
          api.response.completeError('failed');
          await _frames(tester);
          _expectSteady(tester, before, 'generation failed');
          await tester.tap(find.byKey(const ValueKey('dismiss-notice')));
          await _frames(tester);
          _expectSteady(tester, before, 'notice put away');
          await tester.tap(find.byKey(const ValueKey('generate')));
          await _frames(tester);
          _expectSteady(tester, before, 'generating again');
          api.response.complete(const SynthesisOutcome(entry: _spoken));
          await _frames(tester);
          _expectSteady(tester, before, 'generated');
          await tester.pump(const Duration(seconds: 10));
        });

        testWidgets('models', (tester) async {
          api.models = [_model(), _model(id: 'other')];
          await start(tester);
          await _navigate(tester, Destination.models);
          final before = _places(tester);
          for (final (phase, done, problem) in [
            (ModelPhase.queued, 0, null),
            (ModelPhase.downloading, 0, null),
            (ModelPhase.downloading, 1 << 30, null),
            (ModelPhase.paused, 1 << 30, null),
            (ModelPhase.paused, 1 << 30, _failure),
            (ModelPhase.verifying, 2 << 30, null),
            (ModelPhase.converting, 1 << 20, null),
            (ModelPhase.checking, 0, null),
            (ModelPhase.notInstalled, 0, _failure),
            (ModelPhase.damaged, 0, null),
            (ModelPhase.installed, 0, null),
          ]) {
            api.modelEvents.add(
              _model(phase: phase, done: done, problem: problem),
            );
            await _frames(tester);
            _expectSteady(tester, before, phase.name);
          }
          await tester.pump(const Duration(seconds: 10));
        });

        testWidgets('the optional model', (tester) async {
          api.models = const [];
          await start(tester);
          await _navigate(tester, Destination.models);
          final before = _places(tester);
          for (final state in _speechStates) {
            api.enterSpeech(state);
            await _frames(tester);
            _expectSteady(tester, before, state.phase.name);
          }
          await tester.pump(const Duration(seconds: 10));
        });

        testWidgets('engines', (tester) async {
          api
            ..engines = _precisionEngine
            ..snapshots = [_snapshot(EnginePhase.stopped)];
          await start(tester);
          await _showEngine(tester, 'test');
          final before = _places(tester);
          for (final snapshot in [
            _snapshot(EnginePhase.starting),
            _snapshot(EnginePhase.ready),
            _snapshot(EnginePhase.stopping),
            _failedSnapshot(ProblemCode.outOfMemory, 'CUDA'),
            _snapshot(EnginePhase.stopped),
          ]) {
            api
              ..snapshots = [snapshot]
              ..engineEvents.add(snapshot);
            await _frames(tester);
            _expectSteady(tester, before, snapshot.phase.name);
          }
        });

        testWidgets('Jianying and Settings', (tester) async {
          await start(tester);
          for (final page in [Destination.jianying, Destination.settings]) {
            await _navigate(tester, page);
            final before = _places(tester);
            for (final status in const [
              GatewayStatus(phase: GatewayPhase.stopped),
              GatewayStatus(
                phase: GatewayPhase.running,
                url: 'http://127.0.0.1:9880',
              ),
              GatewayStatus(
                phase: GatewayPhase.failed,
                problem: Problem(
                  code: ProblemCode.portInUse,
                  detail: '127.0.0.1:9880',
                ),
              ),
            ]) {
              api.gatewayEvents.add(status);
              await _frames(tester);
              _expectSteady(tester, before, '$page ${status.phase.name}');
            }
            for (final phase in [
              EnginePhase.stopped,
              EnginePhase.starting,
              EnginePhase.ready,
            ]) {
              api.enter(phase);
              await _frames(tester);
              _expectSteady(tester, before, '$page ${phase.name}');
            }
          }
        });

        testWidgets('the guide', (tester) async {
          api
            ..models = [_model()]
            ..engineModels = const [
              EngineModel(
                engineId: 'test',
                setting: 'model',
                path: 'C:/other.gguf',
                problem: _failure,
              ),
            ];
          await start(tester);
          final next = find.byKey(const ValueKey('guide-next'));
          // The frame around the steps: their row, the title and the button.
          List<Offset> frame() => [
            tester.getTopLeft(find.text(t.guide.stepModel).first),
            tester.getTopLeft(find.text(t.guide.stepListen).first),
            tester.getTopLeft(find.textContaining(RegExp(r'^\d\. ')).first),
            tester.getTopLeft(next),
            tester.getBottomRight(next),
          ];
          final outer = frame();
          // The cards themselves; the installation shown below them changes.
          final cards = tester.getBottomLeft(find.text(t.guide.identify)).dy;
          final unchosen = _places(tester, above: cards);
          for (final base in baseModels()) {
            await tester.ensureVisible(find.text(base.name).first);
            await tester.tap(find.text(base.name).first);
            await _frames(tester);
            Scrollable.of(tester.element(find.text(t.guide.identify))).position
                .jumpTo(0);
            await _frames(tester);
            _expectSteady(tester, unchosen, base.name, above: cards);
          }
          await tester.tap(find.text('Irodori-TTS v5 Small').first);
          await _frames(tester);
          expect(frame(), outer);
          final before = _places(tester);
          for (final phase in [
            ModelPhase.queued,
            ModelPhase.downloading,
            ModelPhase.converting,
            ModelPhase.installed,
          ]) {
            api.modelEvents.add(_model(phase: phase, done: 1 << 30));
            await _frames(tester);
            _expectSteady(tester, before, phase.name);
          }
          api.engineModels = const [
            EngineModel(
              engineId: 'test',
              setting: 'model',
              path: 'C:/Studio/models/irodori-tts-v5-small.gguf',
              baseModel: 'irodori-v5-small',
            ),
          ];
          await tester.tap(next);
          await _frames(tester);
          expect(frame(), outer);
          await tester.tap(find.text(t.guide.recording));
          await _frames(tester);
          await tester.tap(next);
          await _frames(tester);
          expect(frame(), outer);
        });

        _guideModels(() => api, start);

        testWidgets('speaking in the guide', (tester) async {
          SharedPreferences.setMockInitialValues({
            'guide': jsonEncode({
              'active': true,
              'purpose': 'recording',
              'base': 'irodori-v5-small',
              'reference': 'reference',
            }),
          });
          api
            ..models = [_model(phase: ModelPhase.installed)]
            ..engineModels = const [
              EngineModel(
                engineId: 'test',
                setting: 'model',
                path: 'C:/Studio/models/irodori-tts-v5-small.gguf',
                baseModel: 'irodori-v5-small',
              ),
            ];
          await start(tester);
          final next = find.byKey(const ValueKey('guide-next'));
          final before = _places(tester), button = tester.getRect(next);
          await tester.tap(next);
          await _frames(tester);
          _expectSteady(tester, before, 'speaking');
          api.response.completeError('failed');
          await _frames(tester);
          _expectSteady(tester, before, 'failed');
          expect(tester.getRect(next), button);
          await tester.tap(next);
          await _frames(tester);
          api.response.complete(const SynthesisOutcome(entry: _spoken));
          await _frames(tester);
          _expectSteady(tester, before, 'spoken');
          expect(tester.getRect(next), button);
          await tester.pump(const Duration(seconds: 10));
        });

        testWidgets('importing LoRA models', (tester) async {
          await start(tester);
          await _navigate(tester, Destination.library);
          unawaited(
            showTrainingImport(
              tester.element(find.byType(LibraryPage)),
              'C:/runs',
            ),
          );
          await _frames(tester);
          final none = find.text(t.training.selectNone);
          List<Rect> dialog() => [
            for (final text in [
              t.training.selectAll,
              t.training.selectNone,
              t.library.import,
              t.common.cancel,
            ])
              tester.getRect(find.text(text).last),
          ];

          final before = dialog();
          await tester.tap(none);
          await _frames(tester);
          expect(dialog(), before);
        });

        group('dubbing', () {
          late Directory dir;
          setUp(
            () => dir = Directory.systemTemp.createTempSync('studio-steady'),
          );
          tearDown(() => dir.deleteSync(recursive: true));

          Line line(int i, {bool recorded = false, Json? meta}) {
            final captions = ['Line $i, first.', 'Line $i, second.'];
            final line = Line(captions, 'test', 'Role ${i % 7}', {'seed': 1});
            if (recorded) {
              line.takes.add(
                Take('one.wav', line.text, 4, const {'seed': 1}, {...?meta}),
              );
              line.choose(0);
            }
            return line;
          }

          Future<Dubbing> project(WidgetTester tester, List<Line> lines) async {
            final script = Script(dir)..lines.addAll(lines);
            await start(tester);
            await _navigate(tester, Destination.production);
            final dubbing = ProviderScope.containerOf(
              tester.element(find.byType(StudioShell)),
            ).read(dubbingProvider);
            await dubbing.open(script);
            await _frames(tester);
            return dubbing;
          }

          /// Everything but what the segment in view says about itself.
          for (final view in [0, 10]) {
            testWidgets('a batch beside segment $view', (tester) async {
              final dubbing = await project(tester, [
                for (var i = 0; i < 12; i++) line(i, recorded: i < 9),
              ]);
              dubbing.select(view, open: true);
              await _frames(tester);
              final before = _places(tester);
              Future<void> check(String reason, VoidCallback change) async {
                dubbing.update(change);
                await _frames(tester);
                _expectSteady(tester, before, reason);
              }

              final lines = dubbing.lines;
              final batch = Batch(lines.sublist(9))..loading = 'Test engine';
              await check('loading', () {
                dubbing.batch = batch
                  ..step = 1
                  ..line = lines[9];
                for (final line in lines.skip(9)) {
                  line.pending = true;
                }
              });
              await check('generating', () => batch.loading = null);
              // The words go on to the row of the next segment.
              before.remove('text ${t.production.stateRunning}');
              await check('next segment', () {
                final take = Take('two.wav', lines[9].text, 14, const {}, {});
                lines[9]
                  ..takes.add(take)
                  ..choose(0)
                  ..pending = false;
                batch
                  ..settle(lines[9])
                  ..step = 2
                  ..line = lines[10];
              });
              await check('pausing', () => batch.pausing = true);
              await check('cancelling', () => batch.cancelled = true);
              await check('paused', () => dubbing.batch = null);
              await check('failed', () {
                for (final line in lines.skip(10)) {
                  line
                    ..pending = false
                    ..failure = 'No memory left on the device. ' * 8;
                }
              });
              await check('finished', () {
                for (final line in lines.skip(10)) {
                  line
                    ..failure = null
                    ..takes.add(Take('t.wav', line.text, 3, const {}, {}))
                    ..choose(0);
                }
                dubbing.finished = true;
              });
              await check('to review', () {
                lines[3].take!.meta['warning'] = 'Too quiet.';
              });
            });
          }

          testWidgets('the selection and the filter', (tester) async {
            final dubbing = await project(tester, [
              for (var i = 0; i < 40; i++) line(i, recorded: i.isEven),
            ]);
            var before = _places(tester);
            dubbing.setSelected(dubbing.lines.take(2));
            await _frames(tester);
            _expectSteady(tester, before, 'selected');
            dubbing.setSelected(const []);
            await _frames(tester);
            _expectSteady(tester, before, 'cleared');

            dubbing.showOnly(SegmentFilter.unfinished);
            await _frames(tester);
            before = _places(tester);
            dubbing.update(() {
              for (final line in dubbing.lines.skip(1).take(9)) {
                if (line.take == null) {
                  line
                    ..takes.add(Take('t.wav', line.text, 3, const {}, {}))
                    ..choose(0);
                }
              }
            });
            await _frames(tester);
            _expectSteady(tester, before, 'rows done stay');
            expect(dubbing.shown.first, 1);
            dubbing.showOnly(SegmentFilter.unfinished);
            expect(dubbing.shown.first, 11);
          });

          testWidgets('the details of a segment', (tester) async {
            final dubbing = await project(tester, [line(0), line(1)]);
            dubbing.select(0, open: true);
            await _frames(tester);
            final before = _places(tester);
            Future<void> check(String reason, VoidCallback change) async {
              dubbing.update(change);
              await _frames(tester);
              _expectSteady(tester, before, reason);
            }

            final first = dubbing.lines.first;
            await check('failed', () => first.failure = 'It failed. ' * 20);
            await check('recorded', () {
              first
                ..failure = null
                ..takes.add(
                  Take(
                    't.wav',
                    first.text,
                    3,
                    const {'seed': 1},
                    {
                      'alignment': {
                        'captions': first.captions,
                        'cuts': [1.2],
                        'safe': true,
                      },
                    },
                  ),
                )
                ..choose(0);
            });
            await check('boundary set', () {
              dubbing.draft!.setCut(dubbing.draft!.fields.first, 1.25);
            });
            await check('locked', () => first.locked = true);
            await check('to review', () {
              first
                ..locked = false
                ..take!.meta['warning'] = 'Too quiet.';
            });
            // Opening a section leaves its heading where it was clicked.
            final heading = find.text(t.production.timing);
            await tester.ensureVisible(heading);
            await _frames(tester);
            final closed = tester.getRect(heading);
            await tester.tap(heading);
            await _frames(tester);
            expect(dubbing.timingOpen, isTrue);
            expect(tester.getRect(heading), closed);
          });

          testWidgets('the results of a check', (tester) async {
            Json doubt(int i) => {
              'review': ['clip'],
              'heard': 'Line $i',
              'alignment': {
                'captions': ['Line $i, first.', 'Line $i, second.'],
                'cuts': [1.2],
                'safe': true,
              },
            };
            final dubbing = await project(tester, [
              for (var i = 0; i < 12; i++)
                line(i, recorded: true, meta: doubt(i)),
            ]);
            dubbing.show(DubbingView.review);
            await _frames(tester);
            final before = _places(tester);
            Future<void> check(String reason, VoidCallback change) async {
              change();
              await _frames(tester);
              _expectSteady(tester, before, reason);
            }

            final inspection = dubbing.inspection;
            final row = inspection.rows.first;
            await check('checking', () {
              inspection.running = true;
              dubbing.update(() {});
            });
            for (final stage in CheckStage.values) {
              for (final done in [0, 9, 12]) {
                await check('$stage $done', () {
                  inspection.progress = CheckProgress(
                    stage: stage,
                    done: done,
                    total: 12,
                  );
                  dubbing.update(() {});
                });
              }
            }
            await check('checked', () {
              inspection.running = false;
              inspection.settle();
              dubbing.update(() {});
            });
            for (final code in [
              ProblemCode.outOfMemory,
              ProblemCode.engineExited,
              ProblemCode.engineMissing,
            ]) {
              await check('failed $code', () {
                inspection.failure = Problem(code: code, detail: _longPath);
                dubbing.update(() {});
              });
            }
            inspection.failure = null;
            for (final state in _speechStates) {
              await check(
                'model ${state.phase.name} ${state.problem?.code}',
                () => api.enterSpeech(state),
              );
            }
            await check('marked', () => inspection.mark(row, bad: false));
            await check(
              'ignored',
              () => inspection.ignore(dubbing.lines.first),
            );
            await check(
              'chosen',
              () => dubbing.setSelected(dubbing.lines.take(2)),
            );
            await check(
              'boundary used',
              () => dubbing.change(dubbing.lines[1].acceptAlignment),
            );
          });

          testWidgets('the script', (tester) async {
            await start(tester);
            await _navigate(tester, Destination.production);
            final dubbing = ProviderScope.containerOf(
              tester.element(find.byType(StudioShell)),
            ).read(dubbingProvider);
            dubbing.plan.input.text = 'Ann: Hello.\nBen: Hi.';
            dubbing.openScript(append: false);
            await _frames(tester);
            final before = _places(tester);
            for (final phase in [
              EnginePhase.stopped,
              EnginePhase.starting,
              EnginePhase.ready,
            ]) {
              api.enter(phase);
              await _frames(tester);
              _expectSteady(tester, before, phase.name);
            }
            dubbing.plan.input.text = 'Ann: Hello.\nBen: Hi.\nCid: Bye.';
            await _frames(tester);
            _expectSteady(tester, before, 'another line');
          });
        });
      });
    }
  }

  group('progress figures', () {
    /// Where [part] of a progress text is drawn.
    double left(WidgetTester tester, Finder text, String part) {
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: text, matching: find.byType(RichText)),
      );
      final at = paragraph.text.toPlainText().indexOf(part);
      expect(at, isNonNegative, reason: part);
      return paragraph.localToGlobal(Offset.zero).dx +
          paragraph
              .getBoxesForSelection(
                TextSelection(baseOffset: at, extentOffset: at + part.length),
              )
              .first
              .left;
    }

    for (final locale in [AppLocale.en, AppLocale.zhCn]) {
      testWidgets('of a download only change themselves in ${locale.name}', (
        tester,
      ) async {
        LocaleSettings.setLocaleSync(locale);
        addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.en));
        api.models = [_model()];
        // The test font is twice as wide as the real one.
        await _openStudio(tester, const Size(1280, 860), textScale: .5);
        await _navigate(tester, Destination.models);
        ModelEntry entry(int mega, {int? speed, String? source}) {
          final model = _model(phase: ModelPhase.downloading, done: mega << 20);
          return ModelEntry(
            id: model.id,
            name: model.name,
            descriptionJson: model.descriptionJson,
            engineId: model.engineId,
            baseModel: model.baseModel,
            languages: model.languages,
            downloadBytes: model.downloadBytes,
            installedBytes: model.installedBytes,
            diskBytes: model.diskBytes,
            converts: model.converts,
            path: model.path,
            phase: model.phase,
            done: model.done,
            total: model.total,
            bytesPerSecond: BigInt.from((speed ?? 0) << 20),
            source: source,
          );
        }

        String? words;
        final lefts = <double>{}, rights = <double>{};
        final texts = find.descendant(
          of: find.byType(DestinationPages),
          matching: find.byType(FigureText),
        );
        Future<void> show(ModelEntry entry) async {
          api.modelEvents.add(entry);
          await tester.pump();
          await tester.pump();
          // One frame replaces the text: none is empty and none fades.
          final shown = [
            for (final text in tester.widgetList<FigureText>(texts))
              plainFigures(text.text),
          ];
          expect(shown.where((text) => text.trim().isEmpty), isEmpty);
          expect(
            find.ancestor(of: texts, matching: find.byType(AnimatedSwitcher)),
            findsNothing,
          );
          words = shown.join('|');
          final amount = find.byWidgetPredicate(
            (w) => w is FigureText && w.text.endsWith('2.00 GB'),
          );
          lefts.add(left(tester, amount, '/ 2.00'));
          final speed = find.byWidgetPredicate(
            (w) => w is FigureText && w.text.contains('MB'),
          );
          if (speed.evaluate().isNotEmpty) {
            rights.add(left(tester, speed.first, 'MB'));
          }
        }

        await show(entry(1, speed: 9, source: 'modelscope'));
        final first = words;
        await show(entry(120, speed: 10, source: 'modelscope'));
        await show(entry(1023, speed: 100, source: 'modelscope'));
        final last = words!;
        expect(last, isNot(first));
        // A report without a speed or source keeps what was known.
        await show(entry(1030));
        expect(words!.split('|').first, last.split('|').first);
        expect(words, contains('100.0'));
        expect(lefts, hasLength(1));
        expect(rights, hasLength(1));
        // Pausing and finishing show at once.
        for (final (phase, text) in [
          (ModelPhase.paused, t.models.paused),
          (ModelPhase.verifying, t.models.verifying),
        ]) {
          api.modelEvents.add(_model(phase: phase, done: 1 << 30));
          await tester.pump();
          await tester.pump();
          expect(_figures(text), findsOneWidget);
        }
        expect(find.byType(FrostProgressBar), findsOneWidget);
      });
    }
  });
}
