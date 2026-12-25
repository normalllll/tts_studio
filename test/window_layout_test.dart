import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show AppExitResponse;

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart' hide EnginePhase;
import 'package:frost_ui/frost_ui.dart'
    show
        FrostButton,
        FrostCheckbox,
        FrostDialog,
        FrostEmptyState,
        FrostErrorContent,
        FrostGroupedSection,
        FrostNumberField,
        FrostPicker,
        FrostProgressBar,
        FrostShellTaskButton,
        FrostSlider,
        FrostSwitch,
        FrostTooltip,
        showFrostDialog;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tts_studio/app/app.dart';
import 'package:tts_studio/app/links.dart';
import 'package:tts_studio/app/logic.dart';
import 'package:tts_studio/app/navigation.dart';
import 'package:tts_studio/app/shell.dart';
import 'package:tts_studio/engines/models.dart';
import 'package:tts_studio/engines/selection.dart';
import 'package:tts_studio/guide/cards.dart';
import 'package:tts_studio/guide/logic.dart';
import 'package:tts_studio/guide/view.dart';
import 'package:tts_studio/history/logic.dart';
import 'package:tts_studio/intl/locale_preferences.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/library/import_dialog.dart';
import 'package:tts_studio/library/logic.dart';
import 'package:tts_studio/library/page.dart';
import 'package:tts_studio/models/logic.dart';
import 'package:tts_studio/models/tile.dart';
import 'package:tts_studio/params/param_form.dart';
import 'package:tts_studio/production/lab.dart';
import 'package:tts_studio/production/logic.dart';
import 'package:tts_studio/production/readings.dart';
import 'package:tts_studio/production/script.dart';
import 'package:tts_studio/production/segment_details.dart';
import 'package:tts_studio/production/segment_list.dart';
import 'package:tts_studio/production/voice_menu.dart';
import 'package:tts_studio/production/voices.dart';
import 'package:tts_studio/production/widgets.dart';
import 'package:tts_studio/settings/logic.dart';
import 'package:tts_studio/settings/models.dart';
import 'package:tts_studio/shared/problem.dart';
import 'package:tts_studio/shared/steady.dart';
import 'package:tts_studio/src/rust/api/assets.dart';
import 'package:tts_studio/src/rust/api/engines.dart';
import 'package:tts_studio/src/rust/api/jianying.dart';
import 'package:tts_studio/src/rust/api/models.dart';
import 'package:tts_studio/src/rust/api/problem.dart';
import 'package:tts_studio/src/rust/api/quality.dart';
import 'package:tts_studio/src/rust/api/studio.dart';
import 'package:tts_studio/src/rust/api/training.dart';
import 'package:tts_studio/src/rust/frb_generated.dart';
import 'package:tts_studio/synthesis/logic.dart';
import 'package:tts_studio/synthesis/styles.dart';
import 'package:tts_studio/training/import_dialog.dart';
import 'package:tts_studio/training/voice.dart';
import 'package:tts_studio/ui/custom/setup_steps.dart';

part 'reviews.dart';
part 'steady_states.dart';

const _longEngineName = '带有较长名称的测试语音合成引擎（多说话人、多语种、支持 LoRA 模型的版本）';
const _longPath =
    'C:/Users/someone/AppData/Local/TTS Studio/engines/a-very-long-engine-folder-name/with/nested/directories/model.safetensors';
const _longAssetName = '带有较长名称的参考音频资产（清晨朗读、近距离收音、第二版）';
const _assetPath =
    'C:/Users/someone/AppData/Local/TTS Studio/library/reference';

void main() {
  late _StudioApi api;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    configurePluralRules();
    forgetFailures();
    LocaleSettings.setLocaleSync(AppLocale.en);
    api = _StudioApi();
    RustLib.initMock(api: api);
  });
  tearDown(RustLib.dispose);

  _steadyStates(() => api);
  _reviews(() => api);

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

  group('dubbing', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('studio-dubbing'));
    tearDown(() => dir.deleteSync(recursive: true));

    Line recorded(List<String> captions, {String role = 'Ann', Json? meta}) {
      final line = Line(captions, 'test', role, {'seed': 42});
      line.takes.add(Take('one.wav', line.text, 4, {'seed': 42}, {...?meta}));
      return line..choose(0);
    }

    Dubbing state(WidgetTester tester) =>
        ProviderScope.containerOf(tester.element(find.byType(StudioShell)))
            .read(dubbingProvider);

    /// Opens a project of [lines] from the start page, as after a restart.
    Future<File> open(
      WidgetTester tester,
      List<Line> lines, {
      Size size = const Size(1280, 800),
      double textScale = 1,
      String continuation = 'off',
    }) async {
      final project = Script(dir)
        ..continuation = continuation
        ..lines.addAll(lines);
      project.save();
      SharedPreferences.setMockInitialValues({
        'production.last': project.file.path,
      });
      await _openStudio(tester, size, textScale: textScale);
      await _navigate(tester, Destination.production);
      final resume = find.text(t.production.continueProject);
      await tester.ensureVisible(resume);
      await tester.pumpAndSettle();
      await tester.tap(resume);
      await tester.pumpAndSettle();
      return project.file;
    }

    /// Lets routes and taps finish beside a running batch, whose progress
    /// never settles.
    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 150));
      }
    }

    Future<void> tap(WidgetTester tester, Finder finder) async {
      await tester.ensureVisible(finder.first);
      await settle(tester);
      await tester.tap(finder.first);
      await settle(tester);
    }

    Future<void> press(
      WidgetTester tester,
      LogicalKeyboardKey key, {
      LogicalKeyboardKey? hold,
    }) async {
      if (hold != null) await tester.sendKeyDownEvent(hold);
      await tester.sendKeyEvent(key);
      if (hold != null) await tester.sendKeyUpEvent(hold);
      await settle(tester);
    }

    for (final (clip, shown) in [
      ('', () => t.production.chooseVoice),
      (_assetPath, () => _longAssetName),
    ]) {
      testWidgets('a new role shows what synthesis speaks with: "$clip"', (
        tester,
      ) async {
        await _openStudio(tester, const Size(1280, 800));
        await _navigate(tester, Destination.production);
        state(tester).plan.folder = dir.path;
        ProviderScope.containerOf(tester.element(find.byType(StudioShell)))
            .read(draftProvider.notifier)
            .setParam('test', 'clip', clip);
        await tester.enterText(
          find.byType(EditableText).first,
          'Ann: Is anyone there? Here is a letter.',
        );
        await tester.pumpAndSettle();
        await tap(tester, find.text(t.production.toPreview));
        expect(find.text(shown()), findsOneWidget);
        expect(find.text('Test engine'), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('a project names what its roles speak with', (tester) async {
      await open(tester, [
        Line(['One.'], 'test', 'Ann', {}),
        Line(['Two.'], 'test', 'Ben', {'clip': _assetPath}),
      ]);
      expect(find.text(t.production.chooseVoice), findsWidgets);
      expect(find.text(_longAssetName), findsOneWidget);
      expect(find.text('Test engine'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('missing and changed segments are counted apart', (
      tester,
    ) async {
      final l = t.production;
      Line changed() => recorded(['Old.'])..captions = ['New.'];
      await open(tester, [
        recorded(['Done.']),
        changed(),
        Line(['Two.'], 'test', 'Ann', {}),
      ]);
      expect(
        find.text(l.restBoth(rest: l.rest(n: 1), changed: l.restChanged(n: 1))),
        findsOneWidget,
      );
      final dubbing = state(tester);
      dubbing.update(() => dubbing.lines.removeLast());
      await settle(tester);
      expect(find.text(l.restChanged(n: 1)), findsOneWidget);
      expect(find.text(l.rest(n: 1)), findsNothing);
      dubbing.update(() => dubbing.lines.last.captions = ['Old.']);
      await settle(tester);
      expect(find.text(l.finished), findsOneWidget);
    });

    testWidgets('a row gives its text the place of a note it lacks', (
      tester,
    ) async {
      const role = 'Coco-JA-to-ZH-LoRA and a longer name';
      final text =
          'A line longer than the list is wide, and then some, ' * 4 + 'x';
      await open(tester, [
        recorded([text]),
        Line([text], 'test', 'Ann', {}),
        recorded(['Short.'], role: role),
      ]);
      final texts = find.descendant(
        of: find.byType(SegmentRow),
        matching: find.text(text),
      );
      final done = tester.getRect(texts.first);
      final missing = tester.getRect(texts.last);
      expect(done.left, missing.left);
      expect(done.right, greaterThan(missing.right));
      // The longest role sets the column, and its tooltip has all of it.
      final name = find.descendant(
        of: find.byType(SegmentRow),
        matching: find.text(role),
      );
      expect(tester.getSize(name).width, greaterThan(100));
      expect(
        tester
            .widgetList<FrostTooltip>(
              find.ancestor(of: name, matching: find.byType(FrostTooltip)),
            )
            .map((tooltip) => tooltip.message),
        contains(role),
      );
    });

    for (final size in const [Size(1280, 800), Size(960, 640)]) {
      testWidgets('voice menus open downwards and scroll at $size', (
        tester,
      ) async {
        final l = t.production;
        api.assets = [
          for (var i = 0; i < 40; i++)
            AssetEntry(
              id: 'clip$i',
              directory: 'C:/clips/$i',
              kind: 'reference',
              name: 'Clip $i',
            ),
        ];
        await _openStudio(tester, size);
        await _navigate(tester, Destination.production);
        final dubbing = state(tester);
        dubbing.plan.folder = dir.path;
        await tester.enterText(
          find.byType(EditableText).first,
          'Ann: Is anyone there?\nBen: Up here.',
        );
        await tester.pumpAndSettle();
        await tap(tester, find.text(l.toPreview));

        Future<void> opens(Finder menu, String clip) async {
          final button = tester.getRect(menu);
          await tester.tap(menu);
          await tester.pumpAndSettle();
          final first = find.text(l.synthesisVoice);
          expect(tester.getRect(first).top, greaterThan(button.bottom));
          final last = find.text(clip);
          expect(last.hitTestable(), findsNothing);
          await tester.ensureVisible(last);
          await tester.pumpAndSettle();
          expect(last.hitTestable(), findsOneWidget);
          expect(tester.getRect(last).bottom, lessThan(size.height));
          await tester.tap(last);
          await tester.pumpAndSettle();
        }

        // The hint is true until every role has a voice of its own, and
        // leaves without moving anything.
        final menus = find.byType(VoiceMenu);
        final places = [
          tester.getRect(menus.first),
          tester.getRect(menus.last),
        ];
        await opens(menus.first, 'Clip 38');
        expect(find.text(l.rolesHint).hitTestable(), findsOneWidget);
        await opens(menus.last, 'Clip 39');
        expect(find.text(l.rolesHint).hitTestable(), findsNothing);
        expect([
          tester.getRect(menus.first),
          tester.getRect(menus.last),
        ], places);
        expect(dubbing.plan.voices.keys, ['Ann', 'Ben']);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('a pasted script becomes a project, then takes more lines', (
      tester,
    ) async {
      final l = t.production;
      await _openStudio(tester, const Size(1280, 800));
      await _navigate(tester, Destination.production);
      final dubbing = state(tester);
      dubbing.plan.folder = dir.path;
      await tester.enterText(
        find.byType(EditableText).first,
        'Ann: Is anyone there?\nBen: Up here.\nAnn: Coming.',
      );
      await tester.pumpAndSettle();
      await tap(tester, find.text(l.toPreview));
      expect(find.text(l.splitInto(n: 3)), findsWidgets);
      await tap(tester, find.text(l.create(n: 3)));

      final file = dubbing.project!.file;
      expect(file.parent.parent.path, dir.path);
      expect(Script.open(file).lines.map((line) => line.role), [
        'Ann',
        'Ben',
        'Ann',
      ]);
      expect(find.text(l.generateRest(n: 3)), findsOneWidget);

      await tap(tester, find.text(l.append));
      // The first field names the narrator.
      await tester.enterText(find.byType(EditableText).at(1), 'Ben: Hello.');
      await tester.pumpAndSettle();
      await tap(tester, find.text(l.appendCount(n: 1)));
      expect(Script.open(file).lines, hasLength(4));
      expect(tester.takeException(), isNull);
    });

    testWidgets('edits wait to be applied and are asked about once', (
      tester,
    ) async {
      final l = t.production;
      final file = await open(tester, [
        recorded(['Hello.']),
        recorded(['Good night.']),
      ]);
      final field = find.descendant(
        of: find.byType(SegmentDetails),
        matching: find.byType(EditableText),
      );
      await tester.enterText(field.first, 'Hello again.');
      await tester.pumpAndSettle();
      expect(Script.open(file).lines.first.text, 'Hello.');

      // Leaving asks; staying keeps the edit.
      await tap(tester, find.text('Good night.'));
      expect(find.text(l.leaveTitle(n: 1)), findsOneWidget);
      await tap(tester, find.text(l.keepEditing));
      expect(state(tester).activeIndex, 0);
      await tap(tester, find.text('Good night.'));
      await tap(tester, find.text(l.apply).last);
      expect(state(tester).activeIndex, 1);
      expect(Script.open(file).lines.first.text, 'Hello again.');
      // The recording stays, but no longer counts as done.
      expect(Script.open(file).lines.first.takes, hasLength(1));
      expect(find.text(l.generateRest(n: 1)), findsOneWidget);

      await tap(tester, find.text(t.common.undo));
      expect(Script.open(file).lines.first.text, 'Hello.');
      expect(tester.takeException(), isNull);
    });

    testWidgets('locks, versions and reliable caption boundaries', (
      tester,
    ) async {
      final l = t.production;
      const captions = ['Hello.', ' Again!'];
      final line = recorded(
        captions,
        meta: {
          'alignment': {
            'safe': true,
            'captions': captions,
            'cuts': [1.75],
          },
        },
      );
      line.takes.add(Take('two.wav', line.text, 3, {}, {}));
      final file = await open(tester, [line], size: const Size(1360, 1000));
      expect(find.text('Hello. Again!'), findsOneWidget);

      await tap(tester, find.text(l.useCuts));
      expect(Script.open(file).lines.single.cuts, isEmpty);
      await tap(tester, find.text(l.apply));
      expect(Script.open(file).lines.single.cuts, [1.75]);
      await tap(tester, find.text(t.common.undo));
      expect(Script.open(file).lines.single.cuts, isEmpty);

      await tap(tester, find.bySemanticsLabel(l.useVersion));
      expect(Script.open(file).lines.single.chosen, 1);

      await tap(tester, find.bySemanticsLabel(l.lock));
      expect(Script.open(file).lines.single.locked, isTrue);
      expect(find.text(l.lockedNote), findsOneWidget);
      await tap(tester, find.bySemanticsLabel(l.unlock));
      expect(Script.open(file).lines.single.locked, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a batch pauses, survives a restart, resumes and retries', (
      tester,
    ) async {
      final l = t.production;
      final file = await open(tester, [
        for (final word in ['first', 'locked', 'second', 'third'])
          Line([word], 'test', 'actor', {})..locked = word == 'locked',
      ]);
      await tap(tester, find.text(l.generateRest(n: 3)));
      expect(api.words, ['first']);
      await tap(tester, find.text(l.pauseAfter));
      api.response.completeError(StateError('test failure'));
      await settle(tester);
      final paused = Script.open(file);
      expect(paused.remaining.map((line) => line.text), ['second', 'third']);
      expect(paused.lines.first.failure, t.problem.other);
      expect(api.errors.single, contains('test failure'));

      // Only the unfinished part continues.
      await tap(tester, find.text(l.continueQueue(n: 2)));
      expect(api.words, ['first', 'second']);
      await tap(tester, find.text(t.common.cancel));
      expect(Script.open(file).remaining, isEmpty);

      expect(find.text(l.someFailed(n: 1)), findsOneWidget);
      expect(find.text(l.stateFailed), findsOneWidget);
      await tap(tester, find.bySemanticsLabel(l.generateOptions));
      await tap(tester, find.text(l.retryFailed));
      expect(api.words, ['first', 'second', 'first']);
      await tap(tester, find.text(t.common.cancel));
      expect(tester.takeException(), isNull);
    });

    /// Lets work with real files go on, one step after another.
    Future<void> files(WidgetTester tester) async {
      for (var i = 0; i < 12; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 15)),
        );
        await tester.pump(const Duration(milliseconds: 20));
      }
      await settle(tester);
    }

    /// Lets the running request end with a recording, whose files are real.
    Future<void> answer(WidgetTester tester, {Json meta = const {}}) async {
      final audio = File('${dir.path}/answer.wav')..writeAsBytesSync([1, 2]);
      api.response.complete(
        SynthesisOutcome(
          entry: HistoryEntry(
            id: 'answer',
            createdMs: 0,
            source: 'studio',
            engineId: 'test',
            engineName: 'Test',
            text: api.words.last,
            paramsJson: '{"seed":7}',
            metadataJson: jsonEncode(meta),
            audioPath: audio.path,
            sampleRate: 24000,
            durationSecs: 2,
            elapsedSecs: 1,
          ),
        ),
      );
      await files(tester);
    }

    testWidgets('segments outside the batch are edited while it runs', (
      tester,
    ) async {
      final l = t.production;
      final first = recorded(['Alpha.']);
      first.takes.add(Take('two.wav', 'Alpha.', 3, {'seed': 43}, {}));
      final file = await open(tester, [
        first,
        Line(['One.'], 'test', 'Ben', {'seed': 1}),
        Line(['Two.'], 'test', 'Ben', {'seed': 2}),
        recorded(['Omega.']),
      ], size: const Size(1360, 1000));
      final dubbing = state(tester);
      List<Line> saved() => Script.open(file).lines;
      Finder field() => find.descendant(
        of: find.byType(SegmentDetails),
        matching: find.byType(EditableText),
      );
      TextEditingValue typed() =>
          tester.widget<EditableText>(field().first).controller.value;
      const half = TextEditingValue(
        text: 'Alpha and beta',
        selection: TextSelection.collapsed(offset: 5),
      );
      Future<void> type() async {
        await tester.showKeyboard(field().first);
        tester.testTextInput.updateEditingValue(half);
        await settle(tester);
      }

      // Starting asks nothing about a segment it leaves alone.
      await type();
      final places = _places(tester);
      await tap(tester, find.text(l.generateRest(n: 2)));
      expect(api.words, ['One.']);
      expect(typed(), half);
      _expectSteady(tester, places, 'started');

      await tap(tester, find.text(l.apply));
      expect(saved().first.text, 'Alpha and beta');
      expect(saved().map((line) => line.pending), [false, true, true, false]);
      expect(find.text(l.stateStale), findsOneWidget);
      expect(dubbing.batch!.queue.map((line) => line.text), ['One.', 'Two.']);
      await tap(tester, find.text(t.common.undo));
      expect(saved().first.text, 'Alpha.');
      expect(dubbing.canUndo, isFalse);
      await tap(tester, find.bySemanticsLabel(l.useVersion));
      expect(saved().first.chosen, 1);
      await tap(tester, find.bySemanticsLabel(l.lock));
      expect(saved().first.locked, isTrue);
      await tap(tester, find.bySemanticsLabel(l.unlock));

      // What the batch works through says why it stays as it is.
      for (final (text, reason) in [
        ('One.', l.heldRunning),
        ('Two.', l.heldQueued),
      ]) {
        await tap(tester, find.text(text));
        expect(find.text(reason), findsOneWidget);
        expect(tester.widget<EditableText>(field().first).readOnly, isTrue);
        dubbing.change(() => fail('changed'), of: [dubbing.active!]);
        dubbing.change(() => fail('reordered'));
      }

      await tap(tester, find.text('Alpha.'));
      await type();
      final before = _places(tester);
      await answer(tester);
      expect(api.words, ['One.', 'Two.']);
      expect(api.requestParams.last['seed'], 2);
      expect(typed(), half);
      // The words go on to the row of the next segment.
      before.remove('text ${l.stateRunning}');
      _expectSteady(tester, before, 'one done');
      await answer(tester);
      expect(dubbing.batch, isNull);
      expect(typed(), half);
      _expectSteady(tester, before, 'finished');

      // Undoing the edit keeps what was recorded since.
      await tap(tester, find.text(l.apply));
      expect(saved().first.text, 'Alpha and beta');
      await tap(tester, find.text(t.common.undo));
      while (dubbing.lines.first.chosen == 1) {
        dubbing.undo();
      }
      expect(saved().map((line) => line.takes.length), [2, 1, 1, 1]);
      expect(saved().map((line) => line.pending), everyElement(isFalse));
      expect(tester.takeException(), isNull);
    });

    testWidgets('edits beside a batch outlast failure, closing and cancel', (
      tester,
    ) async {
      final l = t.production;
      final file = await open(tester, [
        recorded(['Alpha.']),
        for (final text in ['One.', 'Two.', 'Three.'])
          Line([text], 'test', 'Ben', {'seed': 1}),
      ]);
      final dubbing = state(tester);
      await tap(tester, find.text(l.generateRest(n: 3)));
      Future<void> edit(String text) async {
        dubbing.draft!.fields.first.controller.text = text;
        await press(
          tester,
          LogicalKeyboardKey.enter,
          hold: LogicalKeyboardKey.controlLeft,
        );
      }

      await edit('Beta.');
      final closed = Script.open(file);
      expect(closed.lines.first.text, 'Beta.');
      expect(closed.remaining, hasLength(3));

      api.response.completeError(StateError('test failure'));
      await settle(tester);
      await edit('Gamma.');
      expect(api.words, ['One.', 'Two.']);
      expect(Script.open(file).lines.first.text, 'Gamma.');
      expect(Script.open(file).lines[1].failure, isNotNull);

      // A voice changes only where the batch needs none of the segments.
      const voice = VoiceChoice(
        engine: 'test',
        label: 'Other',
        params: {'seed': 9},
      );
      expect(
        () => dubbing.assign(dubbing.lines, voice),
        throwsA(isA<UserMessage>()),
      );
      dubbing.assign([dubbing.lines.first], voice);
      await tap(tester, find.text(t.common.cancel));
      final after = Script.open(file);
      expect(after.lines.first.text, 'Gamma.');
      expect(after.lines.first.params['seed'], 9);
      expect(after.lines.first.takes, hasLength(1));
      expect(after.lines.map((line) => line.params['seed']), [9, 1, 1, 1]);
      expect(after.remaining, isEmpty);
      expect(api.words, ['One.', 'Two.']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('what a queued segment goes on from stays as it was', (
      tester,
    ) async {
      final l = t.production;
      api
        ..engines = api.engines.replaceFirst('"test"', '"qwen3tts"')
        ..snapshots = [_snapshot(EnginePhase.ready, id: 'qwen3tts')];
      final script = Script(dir)..continuation = 'codes';
      for (final text in ['Zero.', 'One.', 'Two.', 'Three.', 'Four.']) {
        script.lines.add(Line([text], 'qwen3tts', 'Ann', {'seed': 1}));
      }
      await tester.runAsync(() async {
        for (final i in [0, 1, 2]) {
          final audio = File('${dir.path}/$i.wav')..writeAsBytesSync([i]);
          await script.record(
            i,
            Take(audio.path, script.lines[i].text, 2, {}, {
              'context_scope': 'A',
              '_codec': 'frames $i',
              'context_used': i == 2 ? 'codes' : 'none',
            }),
          );
        }
      });
      final file = await open(tester, script.lines, continuation: 'codes');
      final dubbing = state(tester);
      expect(
        dubbing.lines.map((line) => dubbing.needs(dubbing.missing, line)),
        [false, true, true, true, true],
      );
      await tap(tester, find.text(l.generateRest(n: 2)));
      await files(tester);
      expect(api.words, ['Three.']);
      final context = api.requestParams.last['_project_context']! as Map;
      expect((context['previous'] as Map)['text'], 'Two.');

      expect(dubbing.lines.map(dubbing.hold), [
        null,
        // The recording before was itself continued from this one.
        Hold.context,
        Hold.context,
        Hold.running,
        Hold.queued,
      ]);
      await tap(tester, find.text('Two.'));
      expect(find.text(l.heldContext), findsOneWidget);
      dubbing.change(() => fail('changed'), of: [dubbing.lines[2]]);

      await answer(
        tester,
        meta: {
          'context_scope': 'A',
          '_codec': 'frames 3',
          'context_used': 'codes',
        },
      );
      expect(dubbing.lines.map(dubbing.hold), [
        null,
        null,
        Hold.context,
        Hold.context,
        Hold.running,
      ]);
      final next = api.requestParams.last['_project_context']! as Map;
      expect((next['previous'] as Map)['codes'], 'frames 3');
      await tap(tester, find.text(t.common.cancel));
      expect(dubbing.lines.map(dubbing.hold), everyElement(isNull));
      expect(Script.open(file).lines[3].take!.parent, '2.wav');
      expect(tester.takeException(), isNull);
    });

    testWidgets('doubts are listened to, judged and dismissed', (tester) async {
      final l = t.production;
      final file = await open(tester, [
        recorded(
          ['Hello.'],
          meta: {
            'review': ['clip 2.00s'],
            'report': {
              'f0': 201,
              'findings': [
                {'kind': 'clip', 'start': 2.0, 'end': 2.1},
              ],
            },
          },
        ),
        // An estimated boundary alone is nothing to review.
        recorded(['One.', ' Two.']),
      ]);
      expect(find.text('${l.review} 1'), findsOneWidget);
      await tap(tester, find.text(l.inspect));
      expect(find.text(l.clip), findsOneWidget);
      await tap(tester, find.text(l.seconds(n: '2.0')));
      expect(
        _SilentPlayback.last.single.start,
        const Duration(milliseconds: 1150),
      );
      await tap(tester, find.text(l.playAll));
      expect(_SilentPlayback.last.single.start, isNull);
      await tap(tester, find.text(l.good));
      expect(Script.open(file).lines.first.take!.meta['bad'], false);
      await tap(tester, find.text('${l.all} 1'));
      await tap(tester, find.text(l.ignoreShort));
      expect(Script.open(file).lines.first.ignored, isTrue);
      expect(Script.open(file).lines.first.takes, hasLength(1));
      expect(api.words, isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the keyboard listens, moves, edits, applies and redoes', (
      tester,
    ) async {
      final file = await open(tester, [
        recorded(['One.']),
        recorded(['Two.']),
        recorded(['Three.']),
      ]);
      final dubbing = state(tester);
      const alt = LogicalKeyboardKey.altLeft;
      const control = LogicalKeyboardKey.controlLeft;
      _SilentPlayback.last = const [];
      await press(tester, LogicalKeyboardKey.arrowDown, hold: alt);
      expect(dubbing.activeIndex, 1);
      await press(tester, LogicalKeyboardKey.keyP, hold: control);
      expect(_SilentPlayback.last, hasLength(1));
      await press(tester, LogicalKeyboardKey.enter);
      expect(
        FocusManager.instance.primaryFocus!.context!
            .findAncestorWidgetOfExactType<SegmentDetails>(),
        isNotNull,
      );
      dubbing.draft!.fields.first.controller.text = 'Two more.';
      await press(tester, LogicalKeyboardKey.enter, hold: control);
      expect(Script.open(file).lines[1].text, 'Two more.');
      await press(tester, LogicalKeyboardKey.arrowUp, hold: alt);
      expect(dubbing.activeIndex, 0);
      await tester.sendKeyDownEvent(control);
      await press(
        tester,
        LogicalKeyboardKey.enter,
        hold: LogicalKeyboardKey.shiftLeft,
      );
      await tester.sendKeyUpEvent(control);
      expect(api.words, ['One.']);
      dubbing.cancel();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('exporting first says what is written and what is estimated', (
      tester,
    ) async {
      final l = t.production;
      await open(tester, [
        recorded(['Hello.']),
        recorded(['One.', ' Two.']),
      ]);
      await tap(tester, find.text(l.export));
      expect(find.text(l.exportTitle), findsOneWidget);
      expect(find.text(l.exportEstimated(list: '2')), findsOneWidget);
      await tap(tester, find.text(l.goSee));
      expect(state(tester).activeIndex, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('hundreds of segments build only the rows in view', (
      tester,
    ) async {
      await open(tester, [
        for (var i = 0; i < 400; i++)
          recorded(['Line $i.'], role: 'Role ${i % 9}'),
      ]);
      expect(find.textContaining('Line '), findsAtLeast(8));
      expect(
        tester.widgetList(find.byType(SegmentRow, skipOffstage: false)).length,
        lessThan(40),
      );
      expect(find.text(t.production.allRoles(n: 9)), findsOneWidget);
      state(tester).select(300);
      await tester.pumpAndSettle();
      expect(find.text('Line 300.').hitTestable(), findsWidgets);
    });

    for (final (size, scale) in [
      (const Size(900, 600), 1.0),
      (const Size(900, 600), 2.0),
      (const Size(1280, 800), 2.0),
    ]) {
      testWidgets('long scripts fit $size at text scale $scale', (
        tester,
      ) async {
        final l = t.production;
        await open(
          tester,
          [
            for (var i = 0; i < 12; i++)
              recorded(
                i == 1
                    ? ['A very long line that goes on and on. ' * 40]
                    : [for (var c = 0; c < 9; c++) ' Caption $c of it.'],
                role: 'A role with quite a long name $i',
              ),
          ],
          size: size,
          textScale: scale,
        );
        expect(tester.takeException(), isNull, reason: 'list');
        final dubbing = state(tester);
        for (final i in [1, 2]) {
          dubbing.select(i, open: true);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'details $i');
        }
        dubbing.setSelected(dubbing.lines.take(3));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'selection');
        dubbing.show(DubbingView.review);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'review');
        dubbing.plan.input.text = 'Ann: Hello.\nBen: Hi.';
        dubbing.openScript(append: false);
        await tester.pumpAndSettle();
        expect(find.text(l.create(n: 2)), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'script');
      });
    }
  });

  /// The buttons under each engine problem, in both languages.
  for (final locale in AppLocale.values) {
    for (final (code, detail, labels) in [
      (
        ProblemCode.modelNotInstalled,
        'C:/models/absent.gguf',
        () => [t.engines.problem.download, t.engines.problem.chooseFile],
      ),
      (
        ProblemCode.outOfMemory,
        'CUDA error: out of memory',
        () => [
          t.engines.problem.smallerPrecision,
          t.engines.problem.startAgain,
        ],
      ),
      (
        ProblemCode.driverOutdated,
        'CUDA driver version is insufficient for CUDA runtime version',
        () => [t.engines.problem.openDrivers, t.engines.problem.startAgain],
      ),
      (
        ProblemCode.driverMissing,
        'the NVIDIA driver is not installed',
        () => [t.engines.problem.openDrivers, t.engines.problem.startAgain],
      ),
      (
        ProblemCode.gpuUnusable,
        'the NVIDIA driver offers no usable GPU',
        () => [t.engines.problem.openDrivers, t.engines.problem.startAgain],
      ),
      (
        ProblemCode.engineLibraryMissing,
        'ggml.dll',
        () => [t.engines.problem.startAgain, t.engines.problem.openFolder],
      ),
      (
        ProblemCode.cudaLibraryMismatch,
        'ggml-cuda.dll',
        () => [t.engines.problem.startAgain, t.engines.problem.openFolder],
      ),
      (
        ProblemCode.gpuUnavailable,
        'cannot read CUDA device information',
        () => [t.engines.problem.autoDevice, t.engines.problem.startAgain],
      ),
      (
        ProblemCode.precisionUnsupported,
        'This GPU does not support BF16',
        () => [t.engines.problem.defaultPrecision],
      ),
      (
        ProblemCode.baseModelMismatch,
        'Qwen3-TTS 0.6B',
        () => [t.engines.problem.openModels],
      ),
      (
        ProblemCode.portInUse,
        '127.0.0.1:50000',
        () => [t.engines.problem.startAgain],
      ),
    ]) {
      testWidgets('${code.name} offers a next step in ${locale.name}', (
        tester,
      ) async {
        LocaleSettings.setLocaleSync(locale);
        api
          ..engines = _precisionEngine
          ..engineModels = const [
            EngineModel(
              engineId: 'test',
              setting: 'model',
              path: 'C:/models/absent.gguf',
              problem: Problem(
                code: ProblemCode.notFound,
                detail: 'C:/models/absent.gguf',
              ),
            ),
          ]
          ..snapshots = [_failedSnapshot(code, detail)];
        await _openStudio(tester, const Size(1360, 900));
        await _showEngine(tester, 'test');
        for (final label in labels()) {
          expect(find.text(label), findsOneWidget, reason: label);
        }
        expect(
          find.text(problemText(Problem(code: code, detail: detail))),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final locale in AppLocale.values) {
    testWidgets('an engine that runs without the graphics card says why in '
        '${locale.name}', (tester) async {
      LocaleSettings.setLocaleSync(locale);
      const problem = Problem(
        code: ProblemCode.cudaLibraryMissing,
        detail: 'ggml-cuda.dll',
      );
      api
        ..engines = _precisionEngine
        ..gateway = const GatewayStatus(phase: GatewayPhase.running)
        ..snapshots = [_snapshot(EnginePhase.starting)];
      await _openStudio(tester, const Size(1360, 900));
      final before = _places(tester);
      api.enter(EnginePhase.ready, problem: problem);
      await _frames(tester);
      final status = find.text(t.app.engineOnCpu(name: 'Test engine'));
      expect(find.text(problemText(problem)), findsOneWidget);
      expect(status, findsOneWidget);
      _expectSteady(tester, before, 'the notice appeared');

      await _navigate(tester, Destination.production);
      await _frames(tester);
      expect(status, findsOneWidget);
      await tester.tap(status);
      await _frames(tester);
      expect(find.text(problemText(problem)), findsOneWidget);

      api.enter(EnginePhase.stopped);
      await _frames(tester);
      expect(status, findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a way out changes the settings and starts the engine', (
    tester,
  ) async {
    api
      ..engines = _precisionEngine
      ..snapshots = [
        _failedSnapshot(
          ProblemCode.precisionUnsupported,
          'This GPU does not support BF16',
        ),
      ];
    await _openStudio(tester, const Size(1360, 900));
    await _showEngine(tester, 'test');
    final container = ProviderScope.containerOf(
      tester.element(find.byType(StudioShell)),
    );
    await container
        .read(settingsProvider.notifier)
        .update(
          (settings) => settings.withEngine(
            'test',
            settings
                .engine('test')
                .copyWith(
                  settings: {'device': 'cuda:0', 'weight_precision': 'bf16'},
                ),
          ),
        );
    await tester.tap(find.text(t.engines.problem.defaultPrecision));
    await tester.pumpAndSettle();
    Object? launchSettings() =>
        jsonDecode(api.savedSettings.last)['engines']['test']['settings'];
    expect(launchSettings(), {'device': 'cuda:0'});
    expect(api.started, ['test']);
  });

  testWidgets('a missing model is downloaded from the engine', (tester) async {
    final model = _models.firstWhere(
      (model) => model.phase == ModelPhase.paused,
    );
    api
      ..engines = _precisionEngine.replaceFirst('"test"', '"${model.engineId}"')
      ..engineModels = [
        EngineModel(
          engineId: model.engineId,
          setting: 'model',
          path: model.path,
          problem: Problem(code: ProblemCode.notFound, detail: model.path),
        ),
      ]
      ..snapshots = [
        _failedSnapshot(
          ProblemCode.modelNotInstalled,
          model.path,
          id: model.engineId,
        ),
      ];
    await _openStudio(tester, const Size(1360, 900));
    await _showEngine(tester, model.engineId);
    await tester.tap(find.text(t.engines.problem.download));
    await tester.pumpAndSettle();
    expect(api.modelActions, ['install ${model.id}']);
    expect(find.text(t.models.title), findsWidgets);
  });

  testWidgets('a taken gateway port can be changed on the spot', (
    tester,
  ) async {
    api.gateway = const GatewayStatus(
      phase: GatewayPhase.failed,
      error: 'cannot listen on 127.0.0.1:9880',
      problem: Problem(code: ProblemCode.portInUse, detail: '127.0.0.1:9880'),
    );
    await _openStudio(tester, const Size(1360, 900));
    await _navigate(tester, Destination.jianying);
    expect(
      find.text(t.problem.portInUse(detail: '127.0.0.1:9880')),
      findsOneWidget,
    );
    await tester.tap(find.text(t.settings.otherPort));
    // Looking for a free port needs real time, and the frames its results.
    for (var i = 0; i < 100 && api.gatewayStarts == 0; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(
      jsonDecode(api.savedSettings.last)['gateway']['port'],
      greaterThan(9880),
    );
  });

  testWidgets('Jianying opens with gateway and injector errors', (
    tester,
  ) async {
    await _openStudio(tester, const Size(1360, 900));
    await _navigate(tester, Destination.jianying);

    expect(tester.takeException(), isNull);
    expect(find.text(t.app.gateway), findsOneWidget);
    expect(find.text(t.jianying.injection), findsOneWidget);
    // Unknown failures read as advice; their raw text goes to the log.
    expect(find.text('测试网关错误'), findsNothing);
    expect(find.text('测试注入错误'), findsNothing);
    expect(find.text(t.problem.other), findsOneWidget);
    expect(find.text(t.jianying.failed), findsOneWidget);
    expect(api.errors, containsAll(['测试网关错误', '测试注入错误']));
    expect(find.text(t.jianying.useDraft), findsOneWidget);
  });

  testWidgets('leaving Jianying saves the pending parameter edit', (
    tester,
  ) async {
    await _openStudio(tester, const Size(1360, 900));
    await _navigate(tester, Destination.jianying);
    await tester.tap(find.text(t.common.restoreDefault).first);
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
    await tester.tap(find.byKey(const ValueKey('dismiss-notice')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('默认参考音频用于合成'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    await tester.tap(find.text('另一种参考音频'));
    await tester.pumpAndSettle();
    expect(find.text('另一种参考音频'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 600));
    expect(
      jsonDecode(api.savedSettings.single)['jianying']['params']['speaker'],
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
    expect(find.text('Language'), findsOneWidget);
    await tester.tap(find.text('简体中文'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Language'), findsNothing);
    expect(find.text('语言'), findsOneWidget);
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
      expect(find.text(t.engines.runMode), findsNothing);
      await tester.ensureVisible(find.text(t.common.advanced));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.common.advanced));
      await tester.pumpAndSettle();
      expect(find.text(t.engines.runMode), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'engine details');

      await _navigate(tester, Destination.library);
      expect(find.text(_longAssetName), findsOneWidget);
      expect(find.text(t.library.unreadable(n: 1)), findsOneWidget);
      await tester.tap(find.bySemanticsLabel(t.common.delete).first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'delete confirmation');
      await tester.tap(find.text(t.common.cancel));
      await tester.pumpAndSettle();
      expect(api.deletedAssets, isEmpty);

      final page = tester.element(find.byType(LibraryPage));
      final reference = showReferenceImport(page, _ref(tester), _longPath);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'reference import');
      await tester.tap(find.text(t.common.cancel));
      await tester.pumpAndSettle();
      expect(await reference, isNull);

      final training = showTrainingImport(page, _longPath);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'training import');
      await tester.tap(find.text(t.common.cancel));
      await tester.pumpAndSettle();
      expect(await training, isEmpty);

      await _navigate(tester, Destination.history);
      await tester.tap(find.bySemanticsLabel(t.common.more).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.history.details));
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
    await tester.tap(find.byKey(const ValueKey('dismiss-notice')));
    await tester.pumpAndSettle();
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
    final dialog = showReferenceImport(
      tester.element(find.byType(LibraryPage)),
      _ref(tester),
      'C:/clips/清晨.wav',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.library.import).last);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect((await dialog)?.name, '清晨');
    expect(api.references.single, 'C:/clips/清晨.wav');
    expect(find.text('清晨'), findsOneWidget);
  });

  test('the best checkpoints of a run are told apart by their steps', () {
    TrainingItem best(int step) => TrainingItem(
      path: 'C:/runs/best-$step',
      kind: 'lora',
      group: 'run',
      groupName: 'run',
      name: 'run',
      stage: TrainingStage.best,
      number: BigInt.from(step),
      evidence: BaseEvidence.config,
      baseModel: 'irodori-v5-small',
      state: TrainingState.ready,
      recommended: false,
    );
    final names = voicesOf([best(10), best(20)]).map((voice) => voice.name);

    expect(names.toSet(), hasLength(2));
  });

  testWidgets('an empty scan names the folders it could not read', (
    tester,
  ) async {
    api.training = const TrainingScan(
      root: 'C:/runs',
      unreadable: ['C:/runs/locked'],
      items: [],
    );
    await _openStudio(tester, const Size(960, 640));
    await _navigate(tester, Destination.library);
    unawaited(
      showTrainingImport(tester.element(find.byType(LibraryPage)), 'C:/runs'),
    );
    await tester.pumpAndSettle();

    expect(find.text(t.training.empty), findsOneWidget);
    expect(find.textContaining('C:/runs/locked'), findsOneWidget);
  });

  testWidgets('training results import once their base model is known', (
    tester,
  ) async {
    api
      ..models = [_model(id: 'v5')]
      ..engineModels = const [];
    await _openStudio(tester, const Size(1360, 1000));
    await _navigate(tester, Destination.library);
    final dialog = showTrainingImport(
      tester.element(find.byType(LibraryPage)),
      'C:/runs',
    );
    await tester.pumpAndSettle();
    Finder count(int n) => _figures(t.training.selected(n: n));
    // The recommended result is ticked; nothing else is until it can be used.
    expect(count(1), findsOneWidget);
    expect(
      tester
          .widgetList<FrostCheckbox>(find.byType(FrostCheckbox))
          .map((box) => box.onChanged != null),
      [true, false, false, false],
    );

    // A base model the files contradict is refused with the reason.
    Future<void> choose(String base) async {
      await tester.tap(find.text(t.training.chooseBase));
      await tester.pumpAndSettle();
      await tester.tap(find.text(base).last);
      await tester.pumpAndSettle();
    }

    await choose('Irodori-TTS v4 Large');
    expect(
      find.text(t.problem.structureMismatch(detail: 'Irodori-TTS v4 Large')),
      findsOneWidget,
    );
    expect(count(1), findsOneWidget);
    await choose('Irodori-TTS v5 Small');
    expect(count(2), findsOneWidget);

    // A result without its speaker embedding is importable once that is
    // computed, which takes its base model.
    await tester.ensureVisible(find.text(t.training.extract));
    await tester.pumpAndSettle();
    final extractPlace = tester.getRect(find.text(t.training.extract));
    final adjustPlace = tester.getRect(find.text(t.training.adjust).last);
    await tester.tap(find.text(t.training.extract));
    await tester.pumpAndSettle();
    expect(find.text(t.training.confirmAudio), findsOneWidget);
    // The audio can be heard before it is used.
    expect(
      tester
          .widget<FrostButton>(
            find
                .descendant(
                  of: find.byType(AudioPreviewButton),
                  matching: find.byType(FrostButton),
                )
                .first,
          )
          .onPressed,
      isNotNull,
    );
    expect(find.text(t.training.extracted), findsNothing);
    final start = find.text(t.training.startExtract);
    final places = [
      tester.getRect(start),
      tester.getRect(find.byType(ModelTile)),
    ];
    await tester.tap(start);
    await tester.pumpAndSettle();
    expect(api.speakerAudio, isEmpty);
    api.modelEvents.add(_model(id: 'v5', phase: ModelPhase.installed));
    await tester.pumpAndSettle();
    await tester.tap(start);
    await tester.pumpAndSettle();
    expect(find.text(t.problem.audioTooShort), findsOneWidget);
    expect([
      tester.getRect(start),
      tester.getRect(find.byType(ModelTile)),
    ], places);
    await tester.tap(start);
    await tester.pumpAndSettle();
    expect(api.speakerAudio, [
      'C:/runs/reference.wav',
      'C:/runs/reference.wav',
    ]);
    expect(count(3), findsOneWidget);
    // The button gives its place to what it did.
    expect(find.text(t.training.extract), findsNothing);
    expect(
      tester.getCenter(find.text(t.training.extracted)).dy,
      extractPlace.center.dy,
    );
    expect(tester.getRect(find.text(t.training.adjust).last), adjustPlace);
    await tester.tap(find.text(t.library.import).last);
    await tester.pumpAndSettle();

    expect(await dialog, hasLength(3));
    expect(api.trainingImports.map((r) => (r.path, r.baseModel)), [
      ('C:/runs/voice', 'irodori-v5-small'),
      ('C:/runs/unknown', 'irodori-v5-small'),
      ('C:/temp/completed', 'irodori-v5-small'),
    ]);
    expect(
      api.trainingImports.first.name,
      'voice · ${t.training.step(n: 200)}',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('cancel stops an import and keeps the choices', (tester) async {
    api.training = TrainingScan(
      root: 'C:/runs',
      unreadable: const [],
      items: [_item('voice', recommended: true)],
    );
    await _openStudio(tester, const Size(1360, 1000));
    await _navigate(tester, Destination.library);
    final dialog = showTrainingImport(
      tester.element(find.byType(LibraryPage)),
      'C:/runs',
    );
    await tester.pumpAndSettle();
    api.heldImport = Completer<void>();
    await tester.tap(find.text(t.library.import).last);
    await tester.pump();
    await tester.tap(find.text(t.common.cancel));
    await tester.pumpAndSettle();
    expect(api.trainingImports, hasLength(1));
    expect(find.text(t.training.titleVoice), findsOneWidget);
    expect(find.text(t.problem.cancelled), findsNothing);

    api.heldImport = null;
    await tester.tap(find.text(t.library.import).last);
    await tester.pumpAndSettle();
    expect(await dialog, hasLength(1));
  });

  testWidgets('the import is titled after what was found', (tester) async {
    await _openStudio(tester, const Size(1360, 900));
    await _navigate(tester, Destination.library);
    for (final (kinds, title) in [
      (['lora'], t.training.titleVoice),
      (['qwen3_lora', 'qwen3_lora'], t.training.titleVoice),
      (['gpt_condition'], t.training.titleCondition),
      (['speaker_embedding'], t.training.titleSpeaker),
      (['s2mel_lora', 'gpt_condition'], t.training.titleBoth),
    ]) {
      api.training = TrainingScan(
        root: 'C:/runs',
        unreadable: const [],
        items: [for (final kind in kinds) _item(kind, kind: kind)],
      );
      unawaited(
        showTrainingImport(tester.element(find.byType(LibraryPage)), 'C:/runs'),
      );
      await tester.pumpAndSettle();
      expect(find.text(title), findsOneWidget, reason: '$kinds');
      await tester.tap(find.text(t.common.cancel));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('automatic parameters show what the engine uses', (tester) async {
    api.assets = const [
      AssetEntry(
        id: 'own',
        directory: 'C:/own',
        kind: 'lora',
        name: 'Own scale',
        loraScale: .8,
      ),
      AssetEntry(
        id: 'plain',
        directory: 'C:/plain',
        kind: 'lora',
        name: 'No scale',
      ),
    ];
    final specs = parseParams([
      {
        'key': 'lora',
        'type': 'asset',
        'kinds': ['lora'],
        'default': '',
      },
      {
        'key': 'lora_scale',
        'type': 'float',
        'label': 'LoRA scale',
        'nullable': true,
        'min': 0,
        'max': 2,
        'step': .05,
      },
      {
        'key': 'seed',
        'type': 'int',
        'label': 'Seed',
        'nullable': true,
        'min': 0,
        'max': 2147483647,
      },
    ]);
    var values = <String, Object?>{
      'lora': 'C:/plain',
      'lora_scale': null,
      'seed': null,
    };
    await _openStudio(tester, const Size(1360, 900));
    await _navigate(tester, Destination.library);
    unawaited(
      showFrostDialog<void>(
        context: tester.element(find.byType(LibraryPage)),
        builder: (_) => FrostDialog(
          title: 'Parameters',
          content: StatefulBuilder(
            builder: (_, update) => ParamForm(
              specs: specs,
              groups: const [],
              values: values,
              onChanged: (key, value) =>
                  update(() => values = {...values, key: value}),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    FrostNumberField box() =>
        tester.widget<FrostNumberField>(find.byType(FrostNumberField).first);
    FrostSlider slider() =>
        tester.widget<FrostSlider>(find.byType(FrostSlider));
    expect(box().value, 1);
    expect(slider().value, 1);
    expect(slider().onChanged, isNull);
    // Without a seed each run takes another one, which no figure can say.
    expect(find.byType(FrostNumberField), findsOneWidget);
    expect(find.text(t.params.random), findsOneWidget);
    final before = [
      for (final auto in find.text(t.params.auto).evaluate())
        tester.getRect(find.byWidget(auto.widget)),
    ];

    await tester.tap(find.text('No scale').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Own scale').last);
    await tester.pumpAndSettle();
    expect(box().value, .8);
    expect(slider().value, .8);

    // Taking over starts from what was in use.
    await tester.tap(find.text(t.params.auto).first);
    await tester.pumpAndSettle();
    expect(values['lora_scale'], .8);
    expect(slider().onChanged, isNotNull);
    await tester.tap(find.text(t.params.auto).last);
    await tester.pumpAndSettle();
    expect(find.text(t.params.random), findsNothing);
    expect([
      for (final auto in find.text(t.params.auto).evaluate())
        tester.getRect(find.byWidget(auto.widget)),
    ], before);
  });

  testWidgets('dropped files open the import they belong to', (tester) async {
    await _openStudio(tester, const Size(1360, 900));
    await _navigate(tester, Destination.library);
    final target = tester.widget<DropTarget>(
      find.descendant(
        of: find.byType(LibraryPage),
        matching: find.byType(DropTarget),
      ),
    );
    Future<void> drop(String path) async {
      target.onDragDone!(
        DropDoneDetails(
          files: [DropItemFile(path)],
          localPosition: Offset.zero,
          globalPosition: Offset.zero,
        ),
      );
      await tester.pumpAndSettle();
    }

    for (final path in ['adapter_model.bin', '模型.PT', 'voice.zip']) {
      await drop('C:/runs/$path');
      expect(find.text(t.training.titleVoice), findsOneWidget, reason: path);
      await tester.tap(find.text(t.common.cancel));
      await tester.pumpAndSettle();
    }
    await drop('C:/clips/a.wav');
    expect(find.text(t.library.importReference), findsWidgets);
    await tester.tap(find.text(t.common.cancel));
    await tester.pumpAndSettle();
    await drop('C:/notes.txt');
    expect(find.textContaining('.txt'), findsNothing);
    expect(find.textContaining('pth'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  testWidgets('the models page finds a speech model put in place by hand', (
    tester,
  ) async {
    api.speech = _speechModel(ModelPhase.notInstalled);
    await _openStudio(tester, const Size(1360, 3000));
    await _navigate(tester, Destination.models);
    ModelPhase phase() =>
        tester.widgetList<ModelTile>(find.byType(ModelTile)).last.model.phase;
    expect(phase(), ModelPhase.notInstalled);
    api.speech = _speechModel(ModelPhase.installed);
    await _navigate(tester, Destination.synthesis);
    await _navigate(tester, Destination.models);
    expect(phase(), ModelPhase.installed);
  });

  testWidgets('the models page drives installations', (tester) async {
    await _openStudio(tester, const Size(1360, 1000));
    await _navigate(tester, Destination.models);
    expect(_figures('1.00 / 2.00 GB'), findsNWidgets(2));
    expect(find.text(t.problem.network), findsOneWidget);
    expect(find.textContaining(t.models.damaged), findsOneWidget);
    await tester.tap(find.text(t.models.pause));
    await tester.tap(find.text(t.models.resume));
    await tester.tap(find.text(t.models.cancel).last);
    await tester.pumpAndSettle();
    expect(api.modelActions, ['pause irodori-v5-small', 'install paused']);
    await tester.tap(find.text(t.models.cancel).last);
    await tester.pumpAndSettle();
    expect(api.modelActions.last, 'cancel paused');

    api.modelEvents.add(_model(phase: ModelPhase.converting, done: 1));
    await tester.pumpAndSettle();
    expect(find.text(t.models.converting), findsOneWidget);
  });

  testWidgets('without a usable model the guide leads to a voice', (
    tester,
  ) async {
    const missing = EngineModel(
      engineId: 'test',
      setting: 'model',
      path: 'C:/other.gguf',
      problem: Problem(code: ProblemCode.notFound, detail: 'C:/other.gguf'),
    );
    api
      ..models = [_model()]
      ..engineModels = [missing];
    await _openStudio(tester, const Size(1360, 1600));
    expect(find.text(t.guide.title), findsWidgets);
    await tester.tap(find.text('Irodori-TTS v5 Small'));
    await tester.pumpAndSettle();
    // The later steps cannot be opened yet.
    final next = find.byKey(const ValueKey('guide-next'));
    bool enabled() => tester.widget<FrostButton>(next).onPressed != null;
    expect(enabled(), isFalse);
    await tester.tap(find.text(t.guide.stepListen));
    await tester.pumpAndSettle();
    expect(find.text('1. ${t.guide.stepModel}'), findsOneWidget);
    await tester.tap(find.text(t.models.install));
    expect(api.modelActions, ['install irodori-v5-small']);

    // The engine without a usable model takes the installed one.
    api.modelEvents.add(_model(phase: ModelPhase.installed));
    await tester.pumpAndSettle();
    expect(jsonDecode(api.savedSettings.last)['engines']['test']['settings'], {
      'model': 'C:/Studio/models/irodori-tts-v5-small.gguf',
    });
    // The step stays on screen until the user goes on.
    expect(find.text('1. ${t.guide.stepModel}'), findsOneWidget);
    expect(enabled(), isTrue);
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(find.text(t.training.fromProject).hitTestable(), findsOneWidget);
    // The finished step names its choice and can be opened again.
    await tester.tap(find.text(t.guide.stepModel));
    await tester.pumpAndSettle();
    expect(find.text('Qwen3-TTS 1.7B').hitTestable(), findsOneWidget);
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(find.text(t.training.fromProject).hitTestable(), findsOneWidget);

    await tester.tap(find.text(t.guide.skip).last);
    await tester.pumpAndSettle();
    expect(find.text(t.synthesis.recent), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(jsonDecode(prefs.getString('guide')!)['done'], isTrue);
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('the guide and Settings link the tutorial once it has one', (
    tester,
  ) async {
    api.engineModels = [
      const EngineModel(
        engineId: 'test',
        setting: 'model',
        path: 'C:/other.gguf',
        problem: Problem(code: ProblemCode.notFound, detail: 'C:/other.gguf'),
      ),
    ];
    Future<void> expectEntry(
      Map<AppLocale, String> tutorials,
      String? label,
    ) async {
      final entries = label == null ? findsNothing : findsWidgets;
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(const SizedBox());
      await _openStudio(tester, const Size(1100, 760), tutorials: tutorials);
      expect(find.text(t.guide.title), findsWidgets);
      expect(find.text(label ?? t.guide.tutorial), entries);
      await _navigate(tester, Destination.settings);
      expect(find.text(t.guide.reopen), findsOneWidget);
      expect(find.text(label ?? t.guide.tutorial), entries);
    }

    const chinese = {AppLocale.zhCn: 'https://example.com/zh'};
    await expectEntry(const {}, null);
    await expectEntry(chinese, 'Tutorial (in Chinese)');
    await expectEntry({
      ...chinese,
      AppLocale.en: 'https://example.com/en',
    }, 'Tutorial');
    LocaleSettings.setLocaleSync(AppLocale.zhCn);
    await expectEntry(chinese, '使用教程');
  });

  testWidgets('the guide speaks with a recording and shows the outcome', (
    tester,
  ) async {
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
    await _openStudio(tester, const Size(1280, 860));
    final listen = find.text(t.guide.listen);
    await tester.ensureVisible(listen);
    await tester.pumpAndSettle();
    await tester.tap(listen);
    await tester.pump(const Duration(milliseconds: 200));
    expect(api.requestParams.last['clip'], _assetPath);
    api.response.completeError('engine failed');
    await tester.pumpAndSettle();
    expect(find.text(t.problem.other).hitTestable(), findsWidgets);
    expect(api.errors, contains('engine failed'));

    await tester.tap(listen);
    await tester.pump(const Duration(milliseconds: 200));
    api.response.complete(const SynthesisOutcome(entry: _spoken));
    await tester.pumpAndSettle();
    expect(find.text(t.guide.success).hitTestable(), findsOneWidget);
    await tester.tap(find.text(t.guide.finish));
    await tester.pumpAndSettle();
    expect(find.text(t.synthesis.recent), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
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
    expect(find.textContaining('测试历史错误'), findsNothing);
    expect(find.textContaining(t.problem.other), findsOneWidget);
    expect(api.errors, hasLength(1));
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
    expect(find.text(t.engines.launchSettings), findsOneWidget);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(StudioShell)),
    );
    expect(container.read(engineSelectionProvider), 'test');
  });

  for (final locale in [AppLocale.en, AppLocale.zhCn]) {
    for (final scale in [1.0, 1.25, 1.5, 2.0]) {
      testWidgets('no destination is cut short in $locale at $scale', (
        tester,
      ) async {
        LocaleSettings.setLocaleSync(locale);
        addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.en));
        await _openStudio(tester, const Size(1360, 1000), textScale: scale);
        final shell = find.byType(StudioShell);
        for (final destination in Destination.values) {
          final label = find.descendant(
            of: shell,
            matching: find.text(destination.label),
          );
          for (final element in label.evaluate()) {
            final paragraph =
                find
                        .descendant(
                          of: find.byElementPredicate(
                            (other) => other == element,
                          ),
                          matching: find.byType(RichText),
                        )
                        .evaluate()
                        .first
                        .renderObject!
                    as RenderParagraph;
            expect(
              paragraph.didExceedMaxLines,
              isFalse,
              reason: destination.label,
            );
          }
        }
        // Icons take over only where a label would not fit.
        if (scale == 1 && locale == AppLocale.zhCn) {
          expect(
            find.descendant(of: shell, matching: find.text(t.app.library)),
            findsWidgets,
          );
        }
        // Pages keep the size of the window.
        expect(
          MediaQuery.sizeOf(tester.element(find.byType(DestinationPages))),
          const Size(1360, 1000),
        );
        expect(tester.takeException(), isNull);
      });
    }
  }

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

  testWidgets('Generate loads the engine first, and cancelling stops it', (
    tester,
  ) async {
    api
      ..loads = true
      ..snapshots = [_snapshot(EnginePhase.stopped)];
    await _openStudio(tester, const Size(1360, 900));
    await tester.enterText(find.byType(EditableText).first, 'Hello.');
    await tester.pumpAndSettle();
    Future<void> generate() async {
      await tester.tap(find.text(t.synthesis.generate));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(t.synthesis.loadingModel(time: '0:00')), findsOneWidget);
    }

    await generate();
    expect(api.started, ['test']);
    await tester.tap(find.text(t.common.cancel));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(api.stopped, ['test']);
    expect(api.words, isEmpty);

    await generate();
    api.enter(EnginePhase.ready);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(api.words, ['Hello.']);
    api.response.complete(const SynthesisOutcome(entry: _spoken));
    await tester.pumpAndSettle();
    expect(find.text(_spoken.text), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the first engine chosen knows the language of the interface', (
    tester,
  ) async {
    LocaleSettings.setLocaleSync(AppLocale.zhCn);
    addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.en));
    final engine = (jsonDecode(api.engines) as List).first as Map;
    api.engines = jsonEncode([
      engine,
      {
        ...engine,
        'manifest': {...engine['manifest'] as Map, 'id': 'other'},
      },
    ]);
    final models = Completer<List<ModelEntry>>();
    final container = ProviderContainer(
      overrides: [
        startupProvider.overrideWithValue(
          const AsyncData(_StudioApi.bootstrap),
        ),
        modelsProvider.overrideWith(() => _LateModels(models.future)),
      ],
    );
    addTearDown(container.dispose);
    final better = container.listen(betterEngineProvider(null), (_, _) {});
    await tester.pumpAndSettle();
    // Nothing is chosen while the languages are unknown.
    expect(better.read(), isNull);
    models.complete([
      _model(),
      _model(engineId: 'other', languages: const ['zh']),
    ]);
    await tester.pumpAndSettle();
    expect(better.read(), 'other');
  });

  testWidgets('Jianying is hidden without its injector', (tester) async {
    // The test font is too wide for the English names beside the icons.
    LocaleSettings.setLocaleSync(AppLocale.zhCn);
    addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.en));
    api.injector = false;
    await _openStudio(tester, const Size(1360, 900));
    expect(find.text(t.app.jianying), findsNothing);
    expect(find.text(t.app.library), findsWidgets);
  });

  testWidgets('a folded sidebar stays folded', (tester) async {
    // The test font is too wide for the English names beside the icons.
    LocaleSettings.setLocaleSync(AppLocale.zhCn);
    addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.en));
    await _openStudio(tester, const Size(1360, 900));
    final label = find.text(t.app.library).hitTestable();
    expect(label, findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('sidebarExpanded', false);
    await tester.pumpWidget(const SizedBox());
    await _openStudio(tester, const Size(1360, 900));
    expect(label, findsNothing);
  });

  testWidgets('a long recording is cut to the chosen part', (tester) async {
    api.recordingSeconds = 42;
    await _openStudio(tester, const Size(1360, 1000));
    await _navigate(tester, Destination.library);
    final dialog = showReferenceImport(
      tester.element(find.byType(LibraryPage)),
      _ref(tester),
      'C:/clips/long.m4a',
    );
    await tester.pumpAndSettle();
    expect(
      find.text(t.library.recordingLong(seconds: '42.0', kept: 15)),
      findsOneWidget,
    );
    await tester.tap(find.text(t.library.import).last);
    await tester.pumpAndSettle();
    expect(await dialog, isNotNull);
    expect(api.referenceRanges, [(0.0, 15.0)]);
  });

  testWidgets('a damaged recording says so and is not imported', (
    tester,
  ) async {
    await _openStudio(tester, const Size(1360, 1000));
    await _navigate(tester, Destination.library);
    unawaited(
      showReferenceImport(
        tester.element(find.byType(LibraryPage)),
        _ref(tester),
        'C:/clips/broken.mp3',
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(t.problem.audioUnreadable), findsOneWidget);
    expect(find.text(t.library.chooseAnother), findsOneWidget);
    await tester.tap(find.text(t.library.import).last);
    await tester.pumpAndSettle();
    expect(api.references, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the details of a result read as a list', (tester) async {
    await _openStudio(tester, const Size(1360, 1000));
    await _navigate(tester, Destination.history);
    final more = find.byWidgetPredicate(
      (widget) => widget is FrostButton && widget.label == t.common.more,
    );
    await tester.tap(more.first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.history.details).last);
    await tester.pumpAndSettle();
    expect(find.text('语速'), findsOneWidget);
    expect(find.text('另一种参考音频'), findsOneWidget);
    expect(find.text('1729'), findsOneWidget);
    expect(find.text(t.history.copyJson), findsOneWidget);
    expect(find.textContaining('{'), findsNothing);
  });

  test('voices of several runs are left for the user to tick', () {
    TrainingItem item(String group, {bool recommended = false}) => TrainingItem(
      path: 'C:/runs/$group',
      kind: 'lora',
      group: group,
      groupName: group,
      name: group,
      stage: TrainingStage.final_,
      number: BigInt.zero,
      evidence: BaseEvidence.config,
      baseModel: 'irodori-v5-small',
      state: TrainingState.ready,
      recommended: recommended,
    );
    final first = item('a', recommended: true);
    expect(voicesOf([first]).single.checked, isTrue);
    expect(
      voicesOf([first, item('b', recommended: true)]).map((v) => v.checked),
      [false, false],
    );
  });

  test('a draft without text or beyond the limit cannot be spoken', () {
    final form = EngineDescription.fromJson({
      'max_text_chars': 5,
      'params': [
        {'key': 'clip', 'type': 'asset', 'label': 'Clip', 'required': true},
      ],
    });
    String? blocker(String text, Json params, [EngineDescription? form]) =>
        draftBlocker('test', text, params, form);
    expect(blocker(' ', {}), t.synthesis.enterText);
    expect(blocker('Hello.', {}), isNull);
    expect(blocker('Hello.', {'clip': 'x'}, form), t.synthesis.overLimit(n: 5));
    expect(blocker('Hi.', {'clip': 'x'}, form), isNull);
  });
}

const _spoken = HistoryEntry(
  id: 'spoken',
  createdMs: 0,
  source: 'studio',
  engineId: 'test',
  engineName: 'Test',
  text: 'こんにちは。',
  paramsJson: '{}',
  metadataJson: '{}',
  audioPath: 'C:/Studio/user/outputs/spoken.wav',
  sampleRate: 24000,
  durationSecs: 2,
  elapsedSecs: 1,
);

class _LateModels extends Models {
  _LateModels(this.models);

  final Future<List<ModelEntry>> models;

  @override
  Future<List<ModelEntry>> build() => models;
}

ModelEntry _model({
  String id = 'irodori-v5-small',
  String engineId = 'test',
  List<String> languages = const ['ja'],
  ModelPhase phase = ModelPhase.notInstalled,
  int done = 0,
  Problem? problem,
}) => ModelEntry(
  id: id,
  name: 'Irodori-TTS v5 Small',
  descriptionJson: '{"zh":"日语语音合成","en":"Japanese speech synthesis"}',
  engineId: engineId,
  baseModel: 'irodori-v5-small',
  languages: languages,
  downloadBytes: BigInt.from(2 << 30),
  installedBytes: BigInt.from(3 << 30),
  diskBytes: BigInt.from(5 << 30),
  converts: true,
  path: 'C:/Studio/models/irodori-tts-v5-small.gguf',
  phase: phase,
  done: BigInt.from(done),
  total: BigInt.from(2 << 30),
  bytesPerSecond: BigInt.from(done == 0 ? 0 : 10 << 20),
  source: 'modelscope',
  problem: problem,
);

final _models = [
  _model(phase: ModelPhase.downloading, done: 1 << 30),
  _model(
    id: 'paused',
    phase: ModelPhase.paused,
    done: 1 << 30,
    problem: const Problem(code: ProblemCode.network, detail: _longPath),
  ),
  _model(id: 'damaged', phase: ModelPhase.damaged),
];

TrainingItem _item(
  String name, {
  String? path,
  TrainingState state = TrainingState.ready,
  String? base = 'irodori-v5-small',
  String kind = 'lora',
  bool recommended = false,
  int step = 100,
  Problem? problem,
}) => TrainingItem(
  path: path ?? 'C:/runs/$name',
  kind: kind,
  group: 'run',
  groupName: _longAssetName,
  name: name,
  stage: TrainingStage.step,
  number: BigInt.from(step),
  baseModel: base,
  evidence: base == null ? BaseEvidence.none : BaseEvidence.config,
  state: state,
  problem: problem,
  recommended: recommended,
  loraScale: 1,
  maxLoraScale: 2,
);

final _training = TrainingScan(
  root: 'C:/runs',
  unreadable: const [_longPath],
  items: [
    _item('voice', recommended: true, step: 200),
    _item('unknown', state: TrainingState.needsBase, base: null),
    _item(
      'speaker',
      state: TrainingState.needsSpeaker,
      problem: const Problem(
        code: ProblemCode.missingSpeakerEmbedding,
        detail: 'speaker_embedding.safetensors',
      ),
    ),
    _item(
      'cut',
      state: TrainingState.unusable,
      problem: const Problem(
        code: ProblemCode.incompleteCheckpoint,
        detail: 'adapter_config.json',
      ),
    ),
  ],
);

/// Progress text, without the room kept for more figures.
Finder _figures(String text) => find.byWidgetPredicate(
  (widget) => widget is FigureText && plainFigures(widget.text) == text,
);

Future<void> _openStudio(
  WidgetTester tester,
  Size size, {
  double textScale = 1,
  Map<AppLocale, String> tutorials = const {},
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  // The shell reads the window's own size.
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    TranslationProvider(
      child: ProviderScope(
        overrides: [
          startupProvider.overrideWithValue(
            const AsyncData(_StudioApi.bootstrap),
          ),
          playbackProvider.overrideWith(_SilentPlayback.new),
          tutorialsProvider.overrideWithValue(tutorials),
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

Future<void> _showEngine(WidgetTester tester, String id) async {
  await _navigate(tester, Destination.engines);
  final container = ProviderScope.containerOf(
    tester.element(find.byType(StudioShell)),
  );
  await container.read(engineSelectionProvider.notifier).select(id);
  await tester.pumpAndSettle();
}

const _precisionEngine = '''
  [{"directory":"C:/engines/test","manifest":{
    "id":"test","name":"Test engine","version":"1.0","launch":{},
    "settings":[
      {"key":"device","type":"enum","label":"Device","default":"cuda:0","options":[
        {"value":"auto","label":"Auto"},{"value":"cuda:0","label":"CUDA 0"}]},
      {"key":"weight_precision","type":"enum","label":"Precision","default":"auto",
       "options":[{"value":"auto","label":"Auto"},{"value":"bf16","label":"BF16"},
                  {"value":"q8_0","label":"Q8_0"}]}
    ]
  }}]
''';

const _description = '''
        {"params":[
          {"key":"speed","type":"float","label":"语速","min":0.5,"max":2,"default":1},
          {"key":"speaker","type":"enum","label":"说话人","default":"a","options":[
            {"value":"a","label":"默认参考音频用于合成"},
            {"value":"b","label":"另一种参考音频"}
          ]},
          {"key":"style","type":"string","label":"风格","suggestions":[
            {"value":"温柔"},{"value":"活泼"},{"value":"沉稳而缓慢的叙述语气"}
          ]},
          {"key":"seed","type":"int","label":"种子","nullable":true},
          {"key":"clip","type":"asset","label":"参考音频","default":"",
           "kinds":["reference","speaker_embedding"],"family":"qwen3_tts"}
        ]}
        ''';

EngineSnapshot _snapshot(
  EnginePhase phase, {
  String id = 'test',
  Problem? problem,
}) => EngineSnapshot(
  id: id,
  phase: phase,
  problem: problem,
  busy: false,
  waiting: phase == EnginePhase.ready ? 12 : 0,
  baseUrl: phase == EnginePhase.ready ? 'http://127.0.0.1:51234' : null,
  processId: phase == EnginePhase.ready ? 4242 : null,
  descriptionJson: phase == EnginePhase.ready ? _description : null,
);

EngineSnapshot _failedSnapshot(
  ProblemCode code,
  String detail, {
  String id = 'test',
}) => EngineSnapshot(
  id: id,
  phase: EnginePhase.failed,
  message: detail,
  problem: Problem(code: code, detail: detail),
  busy: false,
  waiting: 0,
);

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
  Future<void> play(String path) async {}

  @override
  Future<void> toggle(String path) async =>
      last = [(path: path, label: '', start: null, end: null)];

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
  final requestParams = <Map<String, Object?>>[];
  late Completer<SynthesisOutcome> response;
  @override
  Future<SynthesisOutcome> crateApiEnginesSynthesize({
    required String requestId,
    required String engineId,
    required String text,
    required String paramsJson,
  }) {
    words.add(text);
    requestParams.add(jsonDecode(paramsJson) as Map<String, Object?>);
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
  final references = <String>[];
  final referenceRanges = <(double?, double?)>[];
  final errors = <String>[];
  var recordingSeconds = 8.0;
  final trainingImports = <TrainingImport>[];
  final speakerAudio = <String>[];

  /// Keeps an import running until it is cancelled.
  Completer<void>? heldImport;
  final modelActions = <String>[];
  var models = _models;
  var engineModels = const <EngineModel>[];
  final modelEvents = StreamController<ModelEntry>.broadcast();
  var training = _training;
  final wrongBases = {'irodori-v4-large'};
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
  var gateway = const GatewayStatus(
    phase: GatewayPhase.failed,
    error: '测试网关错误',
  );
  final gatewayEvents = StreamController<GatewayStatus>.broadcast();
  final started = <String>[];
  final stopped = <String>[];
  final engineEvents = StreamController<EngineSnapshot>.broadcast();

  /// Whether a started engine begins to load.
  var loads = false;
  var gatewayStarts = 0;
  var injector = true;
  var snapshots = [_snapshot(EnginePhase.ready)];
  var shutdowns = 0;
  var historyError = false;
  final historyEvents = StreamController<HistoryEntry>.broadcast();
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
        paramsJson: '{"speed":1.2,"speaker":"b","reference":"$_longPath"}',
        metadataJson:
            '{"seed":1729,"summary":"识别一致","warning":"参考音频较短，相似度可能不稳定"}',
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
  Future<AssetEntry> crateApiAssetsImportReference({
    required String source,
    required String name,
    required String text,
    required String language,
    double? start,
    double? end,
  }) async {
    references.add(source);
    referenceRanges.add((start, end));
    final entry = AssetEntry(
      id: 'imported',
      directory: '$_assetPath-imported',
      kind: 'reference',
      name: name,
    );
    assets = [...assets, entry];
    return entry;
  }

  @override
  List<String> crateApiAssetsRecordingExtensions() => const ['wav', 'm4a'];

  @override
  Future<double> crateApiAssetsRecordingDuration({required String path}) async {
    if (path.contains('broken')) {
      throw const Problem(code: ProblemCode.audioUnreadable, detail: 'broken');
    }
    return recordingSeconds;
  }

  @override
  void crateApiStudioLogError({required String text}) => errors.add(text);

  @override
  bool crateApiJianyingInjectorAvailable() => injector;

  @override
  Future<List<ModelEntry>> crateApiModelsListModels() async => models;

  @override
  Stream<ModelEntry> crateApiModelsWatchModels() => modelEvents.stream;

  /// The optional model that recognizes speech in recordings.
  var speech = _speechModel(ModelPhase.installed);
  var speechShortfall = BigInt.zero;

  /// The recordings of each check, and with what.
  final checks = <(List<Json>, {bool speech, String device})>[];
  String? aliases;
  final checkEvents = StreamController<CheckProgress>.broadcast();
  Future<CheckReport> Function(List<Json> rows, bool speech) report =
      (rows, speech) async => CheckReport(
        rowsJson: jsonEncode([for (final row in rows) _checked(row, speech)]),
      );

  /// Changes the state of the speech model and tells the app.
  void enterSpeech(ModelEntry entry) => modelEvents.add(speech = entry);

  @override
  Future<ModelEntry> crateApiQualitySpeechModel() async => speech;

  @override
  Future<BigInt> crateApiQualitySpeechModelShortfall() => Future.delayed(
    // Reading the disk takes longer than showing the next view.
    const Duration(milliseconds: 400),
    () => speechShortfall,
  );

  @override
  Future<void> crateApiQualityDeleteSpeechModel() async {
    modelActions.add('delete speech-check');
    enterSpeech(_speechModel(ModelPhase.notInstalled));
  }

  @override
  Stream<CheckProgress> crateApiQualityWatchChecks() => checkEvents.stream;

  @override
  void crateApiQualityCancelCheck() => modelActions.add('stop check');

  @override
  Future<CheckReport> crateApiQualityCheckRecordings({
    required String rowsJson,
    required String aliasesJson,
    required bool speech,
    required String device,
  }) {
    final rows = jsonList(jsonDecode(rowsJson)).map(jsonObject).toList();
    checks.add((rows, speech: speech, device: device));
    aliases = aliasesJson;
    return report(rows, speech);
  }

  @override
  List<DownloadSource> crateApiModelsDownloadSources() => const [
    DownloadSource(id: 'modelscope', nameJson: '{"zh":"魔搭","en":"ModelScope"}'),
  ];

  @override
  Future<List<EngineModel>> crateApiModelsEngineModels() async => engineModels;

  @override
  Future<void> crateApiModelsInstallModel({required String id}) async =>
      modelActions.add('install $id');

  @override
  Future<void> crateApiModelsPauseModel({required String id}) async =>
      modelActions.add('pause $id');

  @override
  Future<void> crateApiModelsCancelModel({required String id}) async =>
      modelActions.add('cancel $id');

  @override
  List<BaseModel> crateApiTrainingBaseModels() => const [
    BaseModel(id: 'qwen3-tts-12hz-1.7b-base', name: 'Qwen3-TTS 1.7B'),
    BaseModel(id: 'qwen3-tts-12hz-0.6b-base', name: 'Qwen3-TTS 0.6B'),
    BaseModel(id: 'index-tts-2.5', name: 'IndexTTS 2.5'),
    BaseModel(id: 'irodori-v5-small', name: 'Irodori-TTS v5 Small'),
    BaseModel(id: 'irodori-v4.1-small', name: 'Irodori-TTS v4 / v4.1 Small'),
    BaseModel(id: 'irodori-v4-large', name: 'Irodori-TTS v4 Large'),
  ];

  @override
  Future<TrainingScan> crateApiTrainingScanTraining({
    required String path,
  }) async => training;

  @override
  void crateApiTrainingCancelTraining() => heldImport?.completeError(
    const Problem(code: ProblemCode.cancelled, detail: ''),
  );

  @override
  Future<void> crateApiTrainingCloseTraining() async {}

  @override
  Future<void> crateApiTrainingCheckTrainingBase({
    required String path,
    String? inner,
    required String baseModel,
  }) async {
    if (wrongBases.contains(baseModel)) {
      throw const Problem(
        code: ProblemCode.structureMismatch,
        detail: 'Irodori-TTS v4 Large',
      );
    }
  }

  @override
  Future<AssetEntry> crateApiTrainingImportTraining({
    required TrainingImport request,
  }) async {
    trainingImports.add(request);
    await heldImport?.future;
    final entry = AssetEntry(
      id: request.name,
      directory: '$_assetPath/${request.name}',
      kind: 'lora',
      name: request.name,
      family: 'irodori_tts',
      model: request.baseModel,
    );
    assets = [...assets, entry];
    return entry;
  }

  @override
  Future<String?> crateApiTrainingTrainingAudio({
    required String path,
    String? inner,
  }) async => 'C:/runs/reference.wav';

  @override
  Future<TrainingItem> crateApiTrainingComputeSpeaker({
    required String path,
    String? inner,
    required String audio,
  }) async {
    speakerAudio.add(audio);
    if (speakerAudio.length == 1) {
      throw const Problem(code: ProblemCode.audioTooShort, detail: 'a.wav');
    }
    return _item('speaker', path: 'C:/temp/completed');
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
  Future<GatewayStatus> crateApiStudioGatewayStatus() async => gateway;

  @override
  Future<GatewayStatus> crateApiStudioStartGateway() async {
    gatewayStarts++;
    return gateway;
  }

  @override
  Future<List<EngineConflict>> crateApiEnginesStartConflicts({
    required String id,
  }) async => const [];

  /// Replaces the state of the only engine and tells the app.
  void enter(EnginePhase phase, {Problem? problem}) {
    snapshots = [_snapshot(phase, problem: problem)];
    engineEvents.add(snapshots.single);
  }

  @override
  Future<void> crateApiEnginesStartEngine({required String id}) async {
    started.add(id);
    if (loads) enter(EnginePhase.starting);
  }

  @override
  Future<void> crateApiEnginesStopEngine({required String id}) async {
    stopped.add(id);
    enter(EnginePhase.stopped);
  }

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
  Future<List<EngineSnapshot>> crateApiEnginesEngineSnapshots() async =>
      snapshots;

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
  Stream<GatewayStatus> crateApiStudioWatchGateway() => gatewayEvents.stream;

  @override
  Stream<EngineSnapshot> crateApiEnginesWatchEngines() => engineEvents.stream;

  @override
  Stream<HistoryEntry> crateApiStudioWatchHistory() => historyEvents.stream;

  @override
  Stream<LogLine> crateApiStudioWatchLogs() => const Stream.empty();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
