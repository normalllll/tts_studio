part of 'window_layout_test.dart';

ModelEntry _speechModel(ModelPhase phase, {int done = 0, Problem? problem}) =>
    ModelEntry(
      id: 'speech-check',
      name: 'Speech recognition and alignment',
      descriptionJson: jsonEncode(
        jsonDecode(
          File('rust/src/models/catalog.json').readAsStringSync(),
        )['speech']['description'],
      ),
      engineId: '',
      baseModel: '',
      languages: const [],
      downloadBytes: BigInt.from(3615639968),
      installedBytes: BigInt.from(3615639968),
      diskBytes: BigInt.from(3884075424),
      converts: false,
      path: 'C:/Studio/models',
      phase: phase,
      done: BigInt.from(phase == ModelPhase.installed ? 3615639968 : done),
      total: BigInt.from(3615639968),
      bytesPerSecond: BigInt.from(done == 0 ? 0 : 10 << 20),
      source: 'modelscope',
      problem: problem,
    );

final _speechStates = [
  _speechModel(ModelPhase.notInstalled),
  _speechModel(ModelPhase.queued),
  _speechModel(ModelPhase.downloading),
  _speechModel(ModelPhase.downloading, done: 1 << 30),
  _speechModel(ModelPhase.paused, done: 1 << 30),
  _speechModel(
    ModelPhase.paused,
    done: 1 << 30,
    problem: const Problem(code: ProblemCode.network, detail: ''),
  ),
  _speechModel(ModelPhase.verifying, done: 2 << 30),
  _speechModel(ModelPhase.checking),
  _speechModel(ModelPhase.damaged, done: 1 << 30),
  _speechModel(ModelPhase.installed),
];

Translations$production$en get _l => t.production;

/// What a check finds in a recording without problems.
Json _checked(Json row, bool speech) => {
  ...row,
  'seconds': 4.0,
  'db': -20.0,
  'f0': 200.0,
  'issues': <Object?>[],
  'findings': <Object?>[],
  'checks': ['sound', if (speech) 'words'],
  if (speech) 'heard': row['text'],
};

/// Checking dubbing recordings with and without the optional model.
void _reviews(_StudioApi Function() current) {
  group('a review', () {
    late Directory dir;
    late _StudioApi api;
    setUp(() {
      api = current()..speech = _speechModel(ModelPhase.notInstalled);
      dir = Directory.systemTemp.createTempSync('studio-review');
    });
    tearDown(() => dir.deleteSync(recursive: true));

    Script script(String name, {int lines = 3, Json? meta}) {
      final script = Script(Directory('${dir.path}/$name')..createSync());
      for (var i = 0; i < lines; i++) {
        final line = Line(['Line $i.'], 'test', 'Ann', {'seed': 1});
        line.takes.add(Take('$i.wav', line.text, 4, const {}, {...?meta}));
        script.lines.add(line..choose(0));
      }
      return script..save();
    }

    Future<Dubbing> start(WidgetTester tester, Script script) async {
      await _openStudio(tester, const Size(1280, 860));
      await _navigate(tester, Destination.production);
      final dubbing = _dubbing(tester);
      await dubbing.open(script);
      await _frames(tester);
      return dubbing;
    }

    Future<void> tap(WidgetTester tester, String text) async {
      await tester.tap(find.text(text).last);
      await _frames(tester);
    }

    testWidgets('offers the model once and does the basic check instead', (
      tester,
    ) async {
      final dubbing = await start(tester, script('a'));
      await tap(tester, _l.inspect);
      expect(find.text(_l.qcPromptTitle), findsOneWidget);
      expect(
        find.text(_l.qcPromptSize(download: '3.4 GB', disk: '3.6 GB')),
        findsOneWidget,
      );
      expect(api.checks, isEmpty);
      await tap(tester, _l.qcPromptLater);
      expect(api.checks.single.speech, isFalse);
      expect(api.checks.single.$1, hasLength(3));
      expect(find.text(_l.qcNotSpeech), findsOneWidget);
      expect(find.text(_l.qcDownload(size: '3.4 GB')), findsOneWidget);
      expect(find.text(_l.qcNoDoubtsBasic), findsOneWidget);
      expect(find.text(_l.qcNoDoubts), findsNothing);
      expect(_figures(_l.qcSummaryBasic(n: 3, bad: 0)), findsOneWidget);

      await tap(tester, _l.checkAgain);
      expect(find.text(_l.qcPromptTitle), findsNothing);
      expect(api.checks, hasLength(2));
      // Nor in another project, and an open page is no reason to check.
      await dubbing.open(script('b'));
      await _frames(tester);
      await tap(tester, _l.inspect);
      expect(find.text(_l.qcPromptTitle), findsNothing);
      expect(api.checks, hasLength(2));
      expect(find.text(_l.qcOnlyBasic), findsOneWidget);
      expect(api.modelActions, isEmpty);
      // The report is part of the project.
      final saved = Script.open(File('${dir.path}/a/script.json'));
      expect(reviewRows(saved).every(wordsChecked), isFalse);
      expect(withoutWords(reviewRows(saved)), hasLength(3));
    });

    testWidgets('goes on by itself once the model is installed', (
      tester,
    ) async {
      final dubbing = await start(tester, script('a'));
      await tap(tester, _l.inspect);
      await tap(tester, _l.qcPromptDownload);
      expect(api.modelActions, ['install speech-check']);
      expect(api.checks, isEmpty);
      api.enterSpeech(_speechModel(ModelPhase.downloading, done: 1 << 30));
      await _frames(tester);
      expect(find.text(_l.qcDownloading), findsOneWidget);
      expect(_figures('1.00 / 3.37 GB · ${_l.qcThenCheck}'), findsOneWidget);
      await tap(tester, t.models.pause);
      expect(api.modelActions.last, 'pause speech-check');
      // Paused and failed downloads keep the check that waits for them.
      api.enterSpeech(
        _speechModel(
          ModelPhase.paused,
          done: 1 << 30,
          problem: const Problem(code: ProblemCode.network, detail: ''),
        ),
      );
      await _frames(tester);
      expect(find.text(t.problem.network), findsOneWidget);
      await tap(tester, _l.check);
      expect(api.checks.single.speech, isFalse);
      await tap(tester, t.models.resume);
      expect(api.modelActions.last, 'install speech-check');
      // It waits for what is being generated.
      dubbing.update(() => dubbing.working = true);
      api.enterSpeech(_speechModel(ModelPhase.installed));
      await _frames(tester);
      expect(find.text(t.models.speechInstalled), findsOneWidget);
      expect(api.checks, hasLength(1));
      dubbing.update(() => dubbing.working = false);
      await _frames(tester);
      expect(api.checks, hasLength(2));
      expect(api.checks.last.speech, isTrue);
      expect(find.text(_l.qcFull), findsOneWidget);
      expect(find.text(_l.qcNoDoubts), findsOneWidget);
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets('does not check a project opened meanwhile', (tester) async {
      final dubbing = await start(tester, script('a'));
      await tap(tester, _l.inspect);
      await tap(tester, _l.qcPromptDownload);
      await dubbing.open(script('b'));
      api.enterSpeech(_speechModel(ModelPhase.installed));
      await _frames(tester);
      expect(find.text(t.models.speechInstalled), findsOneWidget);
      await dubbing.open(Script.open(File('${dir.path}/a/script.json')));
      await _frames(tester);
      expect(api.checks, isEmpty);
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets('goes on after a restart', (tester) async {
      final project = script('a');
      SharedPreferences.setMockInitialValues({
        'studio.qc.asked': true,
        'studio.qc.pending': jsonEncode({'project': project.file.path}),
        // Of versions that ran a Python environment.
        'studio.lab.python': 'C:/python.exe',
        'studio.lab.speaker': 'true',
        'studio.lab.aliases': '{"TTS": "tee tee ess"}',
      });
      api.speech = _speechModel(ModelPhase.paused, done: 1 << 30);
      final dubbing = await start(tester, project);
      expect(dubbing.inspection.aliases, contains('tee'));
      expect(api.checks, isEmpty);
      api.enterSpeech(_speechModel(ModelPhase.installed));
      await _frames(tester);
      expect(api.checks.single.speech, isTrue);
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets('finds a model that was put in place by hand', (tester) async {
      await start(tester, script('a'));
      api.speech = _speechModel(ModelPhase.installed);
      await tap(tester, _l.inspect);
      expect(find.text(_l.qcPromptTitle), findsNothing);
      expect(find.text(_l.qcReady), findsOneWidget);
      await tap(tester, _l.check);
      expect(api.checks.single.speech, isTrue);
      // Every recording can be heard, also those without doubts.
      await tap(tester, '${_l.all} 3');
      expect(find.byType(ClipButton).hitTestable(), findsNWidgets(3));
    });

    testWidgets('pronunciations are edited as a table', (tester) async {
      SharedPreferences.setMockInitialValues({
        'studio.lab.aliases': '{"TTS": "tee tee ess", "GPU": "gee pee you"}',
      });
      api.speech = _speechModel(ModelPhase.installed);
      final dubbing = await start(tester, script('a'));
      await tap(tester, _l.inspect);
      await tester.tap(find.widgetWithText(FrostButton, _l.qcSettings));
      await _frames(tester);
      final fields = find.descendant(
        of: find.byType(ReadingsTable),
        matching: find.byType(EditableText),
      );
      String text(int i) =>
          tester.widgetList<EditableText>(fields).elementAt(i).controller.text;
      expect(
        [for (var i = 0; i < 4; i++) text(i)],
        ['TTS', 'tee tee ess', 'GPU', 'gee pee you'],
      );
      final add = find.text(_l.aliasAdd);
      final place = tester.getRect(add);

      await tester.tap(find.bySemanticsLabel(_l.aliasRemove).last);
      await _frames(tester);
      for (var i = 0; i < 6; i++) {
        await tester.tap(add);
        await _frames(tester);
      }
      expect(fields, findsNWidgets(14));
      expect(tester.getRect(add), place);
      // The new row is in view and ready to type in.
      expect(fields.at(12).hitTestable(), findsOneWidget);
      expect(
        tester.widget<EditableText>(fields.at(12)).focusNode.hasFocus,
        isTrue,
      );

      await tester.enterText(fields.at(13), 'see pee you');
      await tap(tester, t.common.save);
      expect(find.text(_l.aliasNoWord), findsOneWidget);
      await tester.enterText(fields.at(12), 'TTS');
      await tap(tester, t.common.save);
      expect(find.text(_l.aliasTwice(word: 'TTS')), findsOneWidget);
      expect(tester.getRect(add), place);
      await tester.enterText(fields.at(12), 'CPU');
      await tap(tester, t.common.save);
      expect(find.byType(ReadingsTable), findsNothing);

      const saved = {'TTS': 'tee tee ess', 'CPU': 'see pee you'};
      expect(jsonDecode(dubbing.inspection.aliases), saved);
      await tap(tester, _l.check);
      expect(jsonDecode(api.aliases!), saved);
    });

    testWidgets('unreadable pronunciations can be entered again', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({'studio.lab.aliases': '{"TTS'});
      api.speech = _speechModel(ModelPhase.installed);
      final dubbing = await start(tester, script('a'));
      await tap(tester, _l.inspect);
      await tester.tap(find.widgetWithText(FrostButton, _l.qcSettings));
      await _frames(tester);
      expect(find.text(_l.badAliases), findsOneWidget);
      await tap(tester, t.common.save);
      expect(dubbing.inspection.aliases, '');
    });

    testWidgets('says how much space the model lacks', (tester) async {
      api.speechShortfall = BigInt.from(500 << 20);
      await start(tester, script('a'));
      await tap(tester, _l.inspect);
      expect(find.text(_l.qcPromptShort(size: '500 MB')), findsOneWidget);
      await tap(tester, _l.qcPromptDownload);
      expect(api.modelActions, isEmpty);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await _frames(tester);
      expect(find.text(_l.qcPromptTitle), findsNothing);
      expect(api.checks.single.speech, isFalse);
    });

    testWidgets('keeps an older report until asked for a new one', (
      tester,
    ) async {
      await start(
        tester,
        script('a', meta: {'review': <Object?>[], 'heard': 'Line.'}),
      );
      await tap(tester, _l.inspect);
      await tap(tester, _l.qcPromptLater);
      expect(api.checks, isEmpty);
      expect(find.text(_l.qcNoDoubts), findsOneWidget);
      await tap(tester, _l.checkAgain);
      expect(api.checks, hasLength(1));
      expect(find.text(_l.qcNoDoubtsBasic), findsOneWidget);
    });

    testWidgets('without memory goes on with the CPU or without engines', (
      tester,
    ) async {
      api.speech = _speechModel(ModelPhase.installed);
      final right = api.report;
      api.report = (_, _) async =>
          throw const Problem(code: ProblemCode.outOfMemory, detail: 'CUDA');
      await start(tester, script('a'));
      await tap(tester, _l.inspect);
      expect(find.text(_l.qcPromptTitle), findsNothing);
      expect(find.text(_l.qcReady), findsOneWidget);
      await tap(tester, _l.check);
      expect(find.text(_l.qcOutOfMemory), findsOneWidget);
      await tap(tester, _l.qcStopEngines);
      expect(api.stopped, ['test']);
      expect(api.checks, hasLength(2));
      expect(find.text(_l.qcStopEngines), findsNothing);
      expect(find.text(t.models.retry), findsOneWidget);
      api.report = (rows, speech) async => CheckReport(
        rowsJson: (await right(rows, speech)).rowsJson,
        fallback: const Problem(
          code: ProblemCode.cudaLibraryMissing,
          detail: 'ggml-cuda.dll',
        ),
      );
      await tap(tester, _l.qcUseCpu);
      expect(api.checks.last.device, 'cpu');
      expect(
        find.text(_l.qcFellBackLibrary(name: 'ggml-cuda.dll')),
        findsOneWidget,
      );
    });

    testWidgets('keeps a recording too long for the model in view', (
      tester,
    ) async {
      api.speech = _speechModel(ModelPhase.installed);
      api.report = (rows, speech) async => CheckReport(
        rowsJson: jsonEncode([
          for (final row in rows)
            row['number'] == 2
                ? {..._checked(row, false), 'unread': 'long'}
                : _checked(row, true),
        ]),
      );
      final project = script('a');
      await start(tester, project);
      await tap(tester, _l.inspect);
      await tap(tester, _l.check);
      expect(find.text(_l.qcPart(n: 1)), findsOneWidget);
      expect(find.text(_l.qcPartLong(n: 1)), findsOneWidget);
      expect(find.text(_l.qcTooLong), findsOneWidget);
      expect(find.text(_l.qcNoDoubts), findsNothing);
      expect(find.text(_l.qcNoDoubtsPart(n: 1)), findsOneWidget);
      final saved = Script.open(File('${project.folder.path}/script.json'));
      expect(reviewRows(saved)[1]['unread'], 'long');
    });

    testWidgets('shows how far it is and can be stopped', (tester) async {
      api.speech = _speechModel(ModelPhase.installed);
      final done = Completer<CheckReport>();
      api.report = (_, _) => done.future;
      await start(tester, script('a'));
      await tap(tester, _l.inspect);
      await tap(tester, _l.check);
      expect(_strip(_l.qcMeasuring(done: 0, n: 0)), findsOneWidget);
      api.checkEvents.add(
        const CheckProgress(stage: CheckStage.recognizing, done: 2, total: 3),
      );
      await _frames(tester);
      expect(_strip(_l.qcRecognizing(done: 2, n: 3)), findsOneWidget);
      await tap(tester, _l.qcStop);
      expect(api.modelActions, ['stop check']);
      done.completeError(
        const Problem(code: ProblemCode.cancelled, detail: ''),
      );
      await _frames(tester);
      expect(find.text(_l.qcReady), findsOneWidget);
      expect(find.text(_l.qcFailed), findsNothing);
    });

    testWidgets('says that a missing library stopped it', (tester) async {
      api.speech = _speechModel(ModelPhase.installed);
      api.report = (_, _) async => throw const Problem(
        code: ProblemCode.engineLibraryMissing,
        detail: 'ggml.dll',
      );
      await start(tester, script('a'));
      await tap(tester, _l.inspect);
      await tap(tester, _l.check);
      expect(find.text(_l.qcLibraryMissing(name: 'ggml.dll')), findsOneWidget);
      expect(find.text(t.models.retry), findsOneWidget);
    });

    testWidgets('keeps the boundary an earlier full check suggested', (
      tester,
    ) async {
      api.speech = _speechModel(ModelPhase.installed);
      final project = script('a', lines: 1);
      project.lines.single
        ..captions = ['Line ', '0.']
        ..take!.meta['alignment'] = {
          'captions': ['Line ', '0.'],
          'cuts': [1.92],
          'safe': true,
        };
      final dubbing = await start(tester, project..save());
      await tap(tester, _l.inspect);
      await tap(tester, _l.checkAgain);
      await tap(tester, '${_l.all} 1');
      expect(find.text(_l.suggestAt), findsOneWidget);
      await dubbing.inspection.check(basic: true);
      await _frames(tester);
      expect(find.text(_l.suggestAt), findsNothing);
      expect(find.text(_l.suggestBefore), findsOneWidget);

      // The main button keeps its size when it can be used.
      Rect redo() => tester.getRect(
        find.byWidgetPredicate(
          (w) =>
              w is FrostButton &&
              w.label.startsWith(_l.redoChosen(n: 1).split('1').first),
        ),
      );
      final before = redo();
      dubbing.update(() => dubbing.lines.single.selected = true);
      await _frames(tester);
      expect(redo(), before);
    });

    testWidgets('a damaged model is repaired and not used', (tester) async {
      SharedPreferences.setMockInitialValues({'studio.qc.asked': true});
      api.speech = _speechModel(ModelPhase.damaged, done: 1 << 30);
      await start(tester, script('a'));
      await tap(tester, _l.inspect);
      expect(find.text(_l.qcDamaged), findsOneWidget);
      await tap(tester, _l.check);
      expect(api.checks.single.speech, isFalse);
      await tap(tester, t.models.repair);
      expect(api.modelActions, ['install speech-check']);
    });
  });

  testWidgets('the optional model is last on its page and can be deleted', (
    tester,
  ) async {
    final api = current();
    await _openStudio(tester, const Size(1360, 1000));
    await _navigate(tester, Destination.models);
    final name = find.text(t.models.speechName);
    await tester.ensureVisible(name);
    await _frames(tester);
    final last = find.byType(ModelTile).evaluate().last.widget as ModelTile;
    expect(last.model.id, 'speech-check');
    expect(find.text(t.models.speechGroup), findsOneWidget);
    await tester.tap(find.text(t.common.delete).last);
    await _frames(tester);
    expect(
      find.text(t.models.deleteSpeechMessage(size: '3.4 GB')),
      findsOneWidget,
    );
    await tester.tap(find.text(t.common.delete).last);
    await _frames(tester);
    expect(api.modelActions, ['delete speech-check']);
    expect(find.text(t.models.install), findsOneWidget);
    // Without it, a review only does the basic check and offers nothing.
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('studio.qc.asked'), isTrue);
  });

  testWidgets('the optional model is no model to speak with', (tester) async {
    final api = current()
      ..engineModels = const [
        EngineModel(
          engineId: 'test',
          setting: 'model',
          path: 'C:/none.gguf',
          problem: Problem(code: ProblemCode.modelNotInstalled, detail: ''),
        ),
      ];
    await _openStudio(tester, const Size(1360, 1000));
    final ref = ProviderScope.containerOf(
      tester.element(find.byType(StudioShell)),
    );
    expect(ref.read(needsModelProvider), isTrue);
    api.enterSpeech(_speechModel(ModelPhase.installed));
    await _frames(tester);
    expect(ref.read(needsModelProvider), isTrue);
    expect(
      ref.read(modelsProvider).value!.map((model) => model.id),
      isNot(contains('speech-check')),
    );
  });
}

Dubbing _dubbing(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(StudioShell)))
        .read(dubbingProvider);

Finder _strip(String title) => find.byWidgetPredicate(
  (widget) => widget is StatusStrip && plainFigures(widget.title) == title,
);
