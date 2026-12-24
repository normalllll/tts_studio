import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/desktop.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:tts_studio/app/explorer.dart';
import 'package:tts_studio/app/frost_config.dart';
import 'package:tts_studio/app/links.dart';
import 'package:tts_studio/app/logic.dart';
import 'package:tts_studio/app/navigation.dart';
import 'package:tts_studio/guide/logic.dart';
import 'package:tts_studio/intl/locale_preferences.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/params/param_form.dart';
import 'package:tts_studio/settings/gateway_problem.dart';
import 'package:tts_studio/settings/logic.dart';
import 'package:tts_studio/settings/models.dart';
import 'package:tts_studio/shared/problem.dart' show errorText;
import 'package:tts_studio/src/rust/api/studio.dart';

/// The settings categories, in the order of the category column.
enum SettingsCategory {
  general,
  appearance,
  engines,
  directories,
  gateway;

  String get label => switch (this) {
    SettingsCategory.general => t.settings.general,
    SettingsCategory.appearance => t.settings.appearance,
    SettingsCategory.engines => t.settings.engines,
    SettingsCategory.directories => t.settings.directories,
    SettingsCategory.gateway => t.settings.gateway,
  };

  FrostIconData get icon => switch (this) {
    SettingsCategory.general => AppIcons.settings,
    SettingsCategory.appearance => AppIcons.palette,
    SettingsCategory.gateway => AppIcons.gateway,
    SettingsCategory.engines => AppIcons.engines,
    SettingsCategory.directories => studioIconSet.folder,
  };
}

/// Saves [next]; every row takes effect as soon as it changes.
Future<void> _save(WidgetRef ref, StudioSettings next, {String? done}) async {
  try {
    await ref.read(settingsProvider.notifier).save(next);
    if (done != null) FrostToast.success(done);
  } catch (error) {
    FrostToast.error(errorText(error));
  }
}

/// Settings: a category column beside the selected category's rows; on
/// narrow windows the categories alone, each opening its own page.
class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  var _selected = 0;
  var _open = false;

  void _select(int index, {bool open = false}) => setState(() {
    _selected = index;
    _open = open || _open;
  });

  @override
  Widget build(BuildContext context) {
    final startup = ref.watch(startupProvider).requireValue;
    final categories = SettingsCategory.values;
    return FrostSettingsSections(
      labels: [for (final category in categories) category.label],
      icons: [for (final category in categories) category.icon],
      selectedIndex: _selected,
      onSelected: _select,
      header: FrostPageHeader(title: FrostText(t.settings.title)),
      status: startup.settingsError == null
          ? null
          : FrostInlineBanner(
              tone: FrostBannerTone.negative,
              title: t.settings.unreadableTitle,
              message: t.settings.unreadableMessage,
            ),
      compact: FrostSectionsCompact(
        navigationBuilder: (_) => SingleChildScrollView(
          primary: false,
          child: FrostContentColumn(
            maxWidth: FrostMetrics.readingMaxWidth,
            child: FrostGroupedSection(
              children: [
                for (final category in categories)
                  FrostListRow(
                    leading: FrostGlyph.icon(category.icon),
                    title: category.label,
                    accessory: FrostRowAccessory.chevron,
                    onPressed: () => _select(category.index, open: true),
                  ),
              ],
            ),
          ),
        ),
        section: _open
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FrostPageHeader(
                    title: FrostText(categories[_selected].label),
                  ),
                  Expanded(child: _Section(category: categories[_selected])),
                ],
              )
            : null,
        onClose: () => setState(() => _open = false),
        onNavigate: (index) => _select(index, open: true),
      ),
      sectionBuilder: (context, index) =>
          _Section(category: categories[index], showsTitle: true),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.category, this.showsTitle = false});
  final SettingsCategory category;

  /// Whether the category name heads the rows (wide windows, where no page
  /// header names it).
  final bool showsTitle;

  @override
  Widget build(BuildContext context) => CustomScrollView(
    slivers: [
      FrostSliverContentColumn(
        maxWidth: FrostMetrics.readingMaxWidth,
        sliver: SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(
              top: FrostGap.group,
              bottom: FrostGap.section,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (showsTitle) ...[
                  FrostText(category.label, role: FrostTextRole.title2),
                  const SizedBox(height: FrostGap.group),
                ],
                switch (category) {
                  SettingsCategory.general => const _General(),
                  SettingsCategory.appearance => const _Appearance(),
                  SettingsCategory.gateway => const _Gateway(),
                  SettingsCategory.engines => const _Engines(),
                  SettingsCategory.directories => const _Directories(),
                },
              ],
            ),
          ),
        ),
      ),
    ],
  );
}

/// A label with its control beside it, or below it when they do not fit.
class _OptionsRow extends StatelessWidget {
  const _OptionsRow({required this.title, required this.control});
  final String title;
  final Widget control;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.all(FrostGap.of(context).rowInset),
    child: FrostFormRow(label: FrostText(title), control: control),
  );
}

/// A number field sized for its value beside a row title; the title is the
/// field's accessible name, so the field draws no label of its own.
class _NumberBox extends StatelessWidget {
  const _NumberBox({required this.label, required this.child});
  final String label;
  final Widget child;

  static const _width = 160.0;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: _width,
    child: Semantics(label: label, child: child),
  );
}

/// The interface language and the way back to the guide.
class _General extends ConsumerWidget {
  const _General();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tutorial = tutorialFrom(ref.watch(tutorialsProvider));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FrostGroupedSection(
          children: [
            _OptionsRow(
              title: t.settings.language,
              control: FrostPicker<AppLanguage>.segmented(
                label: t.settings.language,
                value: ref.watch(appLanguageProvider),
                // Each language is named in itself.
                options: [
                  FrostPickerOption(
                    value: AppLanguage.system,
                    label: t.settings.languageSystem,
                  ),
                  const FrostPickerOption(
                    value: AppLanguage.english,
                    label: 'English',
                  ),
                  const FrostPickerOption(
                    value: AppLanguage.simplifiedChinese,
                    label: '简体中文',
                  ),
                ],
                onChanged: ref.read(appLanguageProvider.notifier).set,
              ),
            ),
          ],
        ),
        const SizedBox(height: FrostGap.section),
        FrostGroupedSection(
          children: [
            FrostListRow(
              title: t.guide.reopen,
              subtitle: FrostRowSubtitle(t.guide.reopenHint),
              trailing: FrostButton.outlined(
                label: t.guide.open,
                onPressed: () {
                  ref.read(guideProvider.notifier).open();
                  ref
                      .read(destinationProvider.notifier)
                      .go(Destination.synthesis);
                },
              ),
            ),
            if (tutorial != null)
              FrostListRow(
                title: tutorial.chineseOnly
                    ? t.guide.tutorialChinese
                    : t.guide.tutorial,
                subtitle: FrostRowSubtitle(t.guide.tutorialHint),
                trailing: FrostButton.outlined(
                  label: t.guide.open,
                  onPressed: () => openInBrowser(tutorial.url),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Display mode, tone and accent for the brightness on screen, then the
/// window background.
class _Appearance extends ConsumerWidget {
  const _Appearance();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appAppearanceProvider);
    final notifier = ref.read(appAppearanceProvider.notifier);
    final brightness = switch (settings.mode) {
      FrostThemeMode.system => MediaQuery.platformBrightnessOf(context),
      FrostThemeMode.dark => Brightness.dark,
      FrostThemeMode.light => Brightness.light,
    };
    final light = brightness == Brightness.light;
    // Following the system uses the neutral tone of either brightness.
    final followsSystem = settings.mode == FrostThemeMode.system;
    final accent = settings.accentFor(brightness);
    final custom = settings.customAccentFor(brightness);
    final presets = studioPalettes.accentPresets;
    final preset = presets.indexOf(accent);
    final isDefault = accent == studioPalettes.defaultAccent(brightness);
    final background = ref.watch(appBackgroundProvider);
    final micaAvailable = FrostWindowCaptionScope.systemBackdropAvailableOf(
      context,
    );
    final micaBlocked =
        micaAvailable &&
        background == WindowBackground.mica &&
        !FrostWindowCaptionScope.systemBackdropActiveOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FrostGroupedSection(
          footer: !followsSystem
              ? null
              : light
              ? t.settings.followSystemLight
              : t.settings.followSystemDark,
          children: [
            FrostListRow(
              title: t.settings.displayMode,
              trailing: FrostPicker<FrostThemeMode>.segmented(
                label: t.settings.displayMode,
                value: settings.mode,
                options: [
                  FrostPickerOption(
                    value: FrostThemeMode.system,
                    label: t.settings.followSystem,
                  ),
                  FrostPickerOption(
                    value: FrostThemeMode.light,
                    label: t.settings.light,
                  ),
                  FrostPickerOption(
                    value: FrostThemeMode.dark,
                    label: t.settings.dark,
                  ),
                ],
                onChanged: notifier.setMode,
              ),
            ),
            FrostListRow(
              title: t.settings.tone,
              trailing: FrostPicker<FrostTone>.segmented(
                label: t.settings.tone,
                value: settings.effectiveToneFor(brightness),
                options: [
                  for (final (tone, label) in [
                    (FrostTone.neutral, t.settings.neutral),
                    (FrostTone.cool, t.settings.cool),
                    (FrostTone.warm, t.settings.warm),
                  ])
                    FrostPickerOption(
                      value: tone,
                      label: label,
                      enabled: !followsSystem,
                    ),
                ],
                onChanged: (tone) => notifier.setTone(brightness, tone),
              ),
            ),
            FrostListRow(
              title: light ? t.settings.lightAccent : t.settings.darkAccent,
              trailing: Wrap(
                spacing: FrostGap.inline,
                runSpacing: FrostGap.inline,
                children: [
                  for (final (index, color) in presets.indexed)
                    FrostColorSwatch(
                      color: color,
                      label: accentPresetNames[index],
                      selected: preset == index,
                      onPressed: () => notifier.setAccent(brightness, color),
                    ),
                  FrostColorSwatch(
                    color: custom ?? accent,
                    label: t.settings.custom,
                    icon: preset < 0 ? null : AppIcons.customColor,
                    selected: preset < 0,
                    onPressed: () => unawaited(
                      showFrostDialog<void>(
                        context: context,
                        builder: (context) => _CustomAccentEditor(
                          brightness: brightness,
                          initial: custom ?? accent,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            FrostListRow(
              title: t.settings.currentColor,
              value: isDefault
                  ? t.settings.defaultColor(hex: accentHex(accent))
                  : '#${accentHex(accent)}',
              trailing: isDefault
                  ? null
                  : FrostButton.quiet(
                      label: t.common.restoreDefault,
                      onPressed: () => notifier.restoreDefault(brightness),
                    ),
            ),
          ],
        ),
        if (micaAvailable) ...[
          const SizedBox(height: FrostGap.section),
          FrostGroupedSection(
            footer: micaBlocked ? t.settings.micaBlocked : null,
            children: [
              FrostListRow(
                title: t.settings.windowBackground,
                trailing: FrostPicker<WindowBackground>.segmented(
                  label: t.settings.windowBackground,
                  value: background,
                  options: [
                    const FrostPickerOption(
                      value: WindowBackground.mica,
                      label: 'Mica',
                    ),
                    FrostPickerOption(
                      value: WindowBackground.off,
                      label: t.common.off,
                    ),
                  ],
                  onChanged: ref.read(appBackgroundProvider.notifier).set,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Edits the custom accent for [brightness]: hue, saturation and brightness
/// sliders and a HEX field. Colours Frost cannot make legible are refused;
/// weak ones need Apply anyway.
class _CustomAccentEditor extends ConsumerStatefulWidget {
  const _CustomAccentEditor({required this.brightness, required this.initial});

  final Brightness brightness;
  final Color initial;

  @override
  ConsumerState<_CustomAccentEditor> createState() =>
      _CustomAccentEditorState();
}

class _CustomAccentEditorState extends ConsumerState<_CustomAccentEditor> {
  late HSVColor _hsv = HSVColor.fromColor(widget.initial);
  late Color _color = widget.initial;
  late final _hex = TextEditingController(
    text: '#${accentHex(widget.initial)}',
  );
  var _validHex = true;

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  void _setHsv(HSVColor value) => setState(() {
    _hsv = value;
    _color = value.toColor();
    _hex.text = '#${accentHex(_color)}';
    _validHex = true;
  });

  void _setHex(String value) {
    final parsed = parseAccentHex(value);
    setState(() {
      _validHex = parsed != null;
      if (parsed != null) {
        _color = parsed;
        _hsv = HSVColor.fromColor(parsed);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final light = widget.brightness == Brightness.light;
    final validation = validateAccent(
      _color,
      widget.brightness,
      studioPalettes,
    );
    final rejected = validation.severity == FrostAccentSeverity.rejected;
    final warning = validation.severity == FrostAccentSeverity.warning;
    final rejectedMessage = light ? t.settings.tooLight : t.settings.tooDark;
    final message = !_validHex
        ? t.settings.invalidHex
        : rejected
        ? rejectedMessage
        : warning
        ? t.settings.weakContrast
        : null;
    return FrostDialog(
      title: light ? t.settings.customLight : t.settings.customDark,
      // Always present, so the dialog keeps its size as the colour moves
      // between accepted and rejected.
      leadingAction: FrostDialogAction(
        label: t.settings.useDefault,
        enabled: rejected,
        onPressed: () {
          _setHsv(
            HSVColor.fromColor(studioPalettes.defaultAccent(widget.brightness)),
          );
          return false;
        },
      ),
      actions: [
        FrostDialogAction(label: t.common.cancel, role: FrostButtonRole.cancel),
        FrostDialogAction(
          label: warning ? t.settings.applyAnyway : t.common.apply,
          isDefault: true,
          enabled: _validHex && !rejected,
          onPressed: () => ref
              .read(appAppearanceProvider.notifier)
              .setAccent(widget.brightness, _color, custom: true),
        ),
      ],
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: FrostGap.related,
        children: [
          Row(
            spacing: FrostGap.group,
            children: [
              FrostColorSwatch(
                color: _color,
                label: t.settings.preview,
                selected: true,
              ),
              Expanded(
                child: FrostButton.prominent(
                  label: t.settings.buttonPreview,
                  onPressed: () {},
                ),
              ),
            ],
          ),
          for (final (label, value, max, change) in [
            (
              t.settings.hue,
              _hsv.hue,
              360.0,
              (double value) => _hsv.withHue(value),
            ),
            (
              t.settings.saturation,
              _hsv.saturation,
              1.0,
              (double value) => _hsv.withSaturation(value),
            ),
            (
              t.settings.brightness,
              _hsv.value,
              1.0,
              (double value) => _hsv.withValue(value),
            ),
          ])
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: FrostGap.inline,
              children: [
                FrostText(label),
                FrostSlider(
                  value: value,
                  max: max,
                  semanticLabel: label,
                  onChanged: (value) => _setHsv(change(value)),
                ),
              ],
            ),
          FrostTextField(controller: _hex, label: 'HEX', onChanged: _setHex),
          // Every message is laid out unseen and the slot is as tall as the
          // tallest, so a message coming and going while a slider is dragged
          // does not move the sliders under the pointer.
          Stack(
            children: [
              for (final candidate in [
                t.settings.invalidHex,
                rejectedMessage,
                t.settings.weakContrast,
              ])
                Visibility(
                  visible: false,
                  maintainSize: true,
                  maintainAnimation: true,
                  maintainState: true,
                  child: FrostText(candidate, role: FrostTextRole.footnote),
                ),
              if (message != null)
                FrostText(
                  message,
                  role: FrostTextRole.footnote,
                  tone: message == t.settings.weakContrast
                      ? FrostTextTone.secondary
                      : FrostTextTone.negative,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Gateway extends ConsumerWidget {
  const _Gateway();

  /// Saves a listen address or port, which the running gateway takes only
  /// when it restarts; offers that restart.
  static Future<void> _saveListen(WidgetRef ref, StudioSettings next) async {
    try {
      await ref.read(settingsProvider.notifier).save(next);
    } catch (error) {
      FrostToast.error(errorText(error));
      return;
    }
    if (ref.read(gatewayProvider).phase != GatewayPhase.running) return;
    final gateway = ref.read(gatewayProvider.notifier);
    FrostToast.success(
      t.settings.restartToApply,
      actionLabel: t.settings.restartNow,
      onAction: () async {
        try {
          await gateway.stop();
          await gateway.start();
        } catch (error) {
          FrostToast.error(errorText(error));
        }
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final gateway = ref.watch(gatewayProvider);
    final url = gateway.url;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FrostGroupedSection(
          footer: t.settings.gatewayFooter,
          children: [
            _OptionsRow(
              title: t.settings.listenAddress,
              control: FrostPicker<String>.segmented(
                label: t.settings.listenAddress,
                value: settings.gatewayHost,
                options: [
                  FrostPickerOption(
                    value: '127.0.0.1',
                    label: t.settings.localOnly,
                  ),
                  FrostPickerOption(value: '0.0.0.0', label: t.settings.lan),
                ],
                onChanged: (host) =>
                    _saveListen(ref, settings.withGateway(host: host)),
              ),
            ),
            FrostListRow(
              title: t.settings.port,
              trailing: _NumberBox(
                label: t.settings.port,
                child: FrostNumberField(
                  value: settings.gatewayPort,
                  min: 1,
                  max: 65535,
                  onChanged: (port) => _saveListen(
                    ref,
                    settings.withGateway(port: port.toInt()),
                  ),
                ),
              ),
            ),
            FrostListRow.toggle(
              title: t.settings.gatewayAutoStart,
              value: settings.gatewayAutoStart,
              onChanged: (on) =>
                  _save(ref, settings.withGateway(autoStart: on)),
            ),
          ],
        ),
        const SizedBox(height: FrostGap.section),
        if (gateway.phase == GatewayPhase.failed) ...[
          GatewayProblemBanner(status: gateway),
          const SizedBox(height: FrostGap.section),
        ],
        FrostGroupedSection(
          footer: t.settings.gatewayHint,
          children: [
            FrostListRow(
              title: t.settings.status,
              trailing: FrostBadge(
                label: switch (gateway.phase) {
                  GatewayPhase.running => t.common.running,
                  GatewayPhase.failed => t.common.failed,
                  GatewayPhase.stopped => t.common.stopped,
                },
                tone: switch (gateway.phase) {
                  GatewayPhase.running => FrostBadgeTone.positive,
                  GatewayPhase.failed => FrostBadgeTone.negative,
                  GatewayPhase.stopped => FrostBadgeTone.neutral,
                },
              ),
            ),
            FrostListRow(
              title: t.common.address,
              value: url ?? '${settings.gatewayHost}:${settings.gatewayPort}',
              trailing: url == null
                  ? null
                  : FrostButton.icon(
                      icon: studioIconSet.copy,
                      label: t.settings.copyAddress,
                      size: FrostControlSize.compact,
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: url));
                        FrostToast.copied(t.settings.addressCopied);
                      },
                    ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Engines extends ConsumerWidget {
  const _Engines();

  static const _maxLimit = 64;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FrostGroupedSection(
          footer: t.settings.limitFooter,
          children: [
            FrostListRow(
              title: t.settings.runningLimit,
              trailing: _NumberBox(
                label: t.settings.runningLimit,
                child: FrostNumberField(
                  value: settings.maxRunningEngines,
                  min: 0,
                  max: _maxLimit,
                  onChanged: (count) =>
                      _save(ref, settings.withMaxRunningEngines(count.toInt())),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: FrostGap.section),
        FrostGroupedSection(
          footer: t.settings.trimFooter,
          children: [
            FrostListRow(
              title: t.settings.trimSilence,
              trailing: FrostSwitch(
                value: settings.trimSilence,
                semanticLabel: t.settings.trimSilence,
                onChanged: (trim) => _save(ref, settings.withTrimSilence(trim)),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Directories extends ConsumerWidget {
  const _Directories();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final startup = ref.watch(startupProvider).requireValue;
    final inset = FrostGap.of(context).rowInset;
    return FrostGroupedSection(
      footer: t.settings.relativePaths(dir: startup.studioDir),
      children: [
        Padding(
          padding: EdgeInsets.all(inset),
          child: FrostPathField(
            path: settings.outputDir,
            label: t.settings.outputDir,
            help: t.settings.outputDirHelp,
            onChoose: () async {
              final picked = await FilePicker.pickDirectory(
                dialogTitle: t.settings.outputDir,
              );
              if (picked == null) return;
              await _save(ref, settings.withOutputDir(picked.toFilePath()));
            },
          ),
        ),
        Padding(
          padding: EdgeInsets.all(inset),
          child: FrostPathField(
            path: settings.assetDir,
            label: t.settings.assetDir,
            help: t.settings.assetDirHelp,
            onChoose: () async {
              final picked = await FilePicker.pickDirectory(
                dialogTitle: t.settings.assetDir,
              );
              if (picked == null) return;
              await _save(ref, settings.withAssetDir(picked.toFilePath()));
            },
          ),
        ),
        Padding(
          padding: EdgeInsets.all(inset),
          child: SyncedTextField(
            label: t.settings.engineDirs,
            help: t.settings.engineDirsHelp,
            value: settings.engineDirs.join(';'),
            commitOnBlur: true,
            onChanged: null,
            onSubmitted: (text) {
              final dirs = text
                  .split(';')
                  .map((s) => s.trim())
                  .where((s) => s.isNotEmpty)
                  .toList();
              if (dirs.join(';') == settings.engineDirs.join(';')) return;
              _save(ref, settings.withEngineDirs(dirs));
            },
          ),
        ),
        FrostListRow(
          title: t.settings.settingsFile,
          subtitle: FrostRowSubtitle(startup.settingsPath),
          trailing: FrostButton.plain(
            label: t.settings.showSettingsFile,
            icon: AppIcons.openFolder,
            size: FrostControlSize.compact,
            onPressed: () => revealInExplorer(startup.settingsPath),
          ),
        ),
      ],
    );
  }
}
