///
/// Generated file. Do not edit.
///
// coverage:ignore-file
// ignore_for_file: type=lint, unused_import

part of 'translations.g.dart';

// Path: <root>
typedef TranslationsEn = Translations; // ignore: unused_element

class Translations with BaseTranslations<AppLocale, Translations> {
  /// Returns the current translations of the given [context].
  ///
  /// Usage:
  /// final t = Translations.of(context);
  static Translations of(BuildContext context) =>
      InheritedLocaleData.of<AppLocale, Translations>(context).translations;

  /// You can call this constructor and build your own translation instance of this locale.
  /// Constructing via the enum [AppLocale.build] is preferred.
  Translations({
    Map<String, Node>? overrides,
    PluralResolver? cardinalResolver,
    PluralResolver? ordinalResolver,
    TranslationMetadata<AppLocale, Translations>? meta,
  }) : assert(
         overrides == null,
         'Set "translation_overrides: true" in order to enable this feature.',
       ),
       _meta =
           meta ??
           TranslationMetadata(
             locale: AppLocale.en,
             overrides: overrides ?? {},
             cardinalResolver: cardinalResolver,
             ordinalResolver: ordinalResolver,
           ) {
    _meta.setFlatMapFunction(_flatMapFunction);
  }

  /// Metadata for the translations of <en>.
  final TranslationMetadata<AppLocale, Translations> _meta;
  @override
  TranslationMetadata<AppLocale, Translations> get $meta => _meta;

  /// Access flat map
  dynamic operator [](String key) => _meta.getTranslation(key);

  late final Translations _root = this; // ignore: unused_field

  Translations $copyWith({
    TranslationMetadata<AppLocale, Translations>? meta,
  }) => Translations(meta: meta ?? this.$meta);

  // Translations
  late final Translations$common$en common = Translations$common$en.internal(
    _root,
  );
  late final Translations$frost$en frost = Translations$frost$en.internal(
    _root,
  );
  late final Translations$app$en app = Translations$app$en.internal(_root);
  late final Translations$logs$en logs = Translations$logs$en.internal(_root);
  late final Translations$synthesis$en synthesis =
      Translations$synthesis$en.internal(_root);
  late final Translations$params$en params = Translations$params$en.internal(
    _root,
  );
  late final Translations$engines$en engines = Translations$engines$en.internal(
    _root,
  );
  late final Translations$library$en library = Translations$library$en.internal(
    _root,
  );
  late final Translations$models$en models = Translations$models$en.internal(
    _root,
  );
  late final Translations$problem$en problem = Translations$problem$en.internal(
    _root,
  );
  late final Translations$training$en training =
      Translations$training$en.internal(_root);
  late final Translations$guide$en guide = Translations$guide$en.internal(
    _root,
  );
  late final Translations$history$en history = Translations$history$en.internal(
    _root,
  );
  late final Translations$jianying$en jianying =
      Translations$jianying$en.internal(_root);
  late final Translations$settings$en settings =
      Translations$settings$en.internal(_root);
  late final Translations$production$en production =
      Translations$production$en.internal(_root);
}

// Path: common
class Translations$common$en {
  Translations$common$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Cancel'
  String get cancel => 'Cancel';

  /// en: 'Delete'
  String get delete => 'Delete';

  /// en: 'Apply'
  String get apply => 'Apply';

  /// en: 'Save'
  String get save => 'Save';

  /// en: 'Undo'
  String get undo => 'Undo';

  /// en: 'Off'
  String get off => 'Off';

  /// en: 'Play'
  String get play => 'Play';

  /// en: 'Pause'
  String get pause => 'Pause';

  /// en: 'Refresh'
  String get refresh => 'Refresh';

  /// en: 'Copy all'
  String get copyAll => 'Copy all';

  /// en: 'Restore default'
  String get restoreDefault => 'Restore default';

  /// en: 'Rescan'
  String get rescan => 'Rescan';

  /// en: 'Start engine'
  String get startEngine => 'Start engine';

  /// en: 'Engine'
  String get engine => 'Engine';

  /// en: 'Address'
  String get address => 'Address';

  /// en: 'Running'
  String get running => 'Running';

  /// en: 'Failed'
  String get failed => 'Failed';

  /// en: 'Stopped'
  String get stopped => 'Stopped';

  /// en: 'Shared'
  String get shared => 'Shared';

  /// en: 'No logs yet'
  String get noLogs => 'No logs yet';

  /// en: 'Refresh failed: $error'
  String refreshFailed({required Object error}) => 'Refresh failed: ${error}';

  /// en: ', '
  String get listSeparator => ', ';

  /// en: ': '
  String get colon => ': ';

  /// en: 'Advanced'
  String get advanced => 'Advanced';

  /// en: 'Stop'
  String get stop => 'Stop';

  /// en: 'More'
  String get more => 'More';
}

// Path: frost
class Translations$frost$en {
  Translations$frost$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Retry'
  String get retry => 'Retry';

  /// en: '(one) {Retry in $n second} (other) {Retry in $n seconds}'
  String retryAfter({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(
        n,
        one: 'Retry in ${n} second',
        other: 'Retry in ${n} seconds',
      );

  /// en: 'Something went wrong'
  String get error => 'Something went wrong';

  /// en: 'Error details'
  String get errorDetails => 'Error details';

  /// en: 'Copy details'
  String get copyDetails => 'Copy details';

  /// en: 'Copied'
  String get copied => 'Copied';

  /// en: 'Loading'
  String get loading => 'Loading';

  /// en: 'Done'
  String get actionSucceeded => 'Done';

  /// en: 'Action failed'
  String get actionFailed => 'Action failed';

  /// en: 'Failed to load'
  String get loadFailed => 'Failed to load';

  /// en: 'No more items'
  String get noMoreItems => 'No more items';

  /// en: 'Nothing here yet'
  String get noItems => 'Nothing here yet';

  /// en: 'Pull to refresh'
  String get pullToRefresh => 'Pull to refresh';

  /// en: 'Release to refresh'
  String get releaseToRefresh => 'Release to refresh';

  /// en: 'Refreshing'
  String get refreshing => 'Refreshing';

  /// en: 'Refreshed'
  String get refreshComplete => 'Refreshed';

  /// en: 'Refresh failed'
  String get refreshFailed => 'Refresh failed';

  /// en: 'Previous'
  String get previous => 'Previous';

  /// en: 'Next'
  String get next => 'Next';

  /// en: 'Back'
  String get back => 'Back';

  /// en: 'More'
  String get more => 'More';

  /// en: 'Expand navigation'
  String get expandNavigation => 'Expand navigation';

  /// en: 'Collapse navigation'
  String get collapseNavigation => 'Collapse navigation';

  /// en: '(one) {$n item} (other) {$n items}'
  String navigationItems({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(
        n,
        one: '${n} item',
        other: '${n} items',
      );

  /// en: ', '
  String get navigationSeparator => ', ';

  /// en: 'Clear text'
  String get clearText => 'Clear text';

  /// en: 'Search'
  String get search => 'Search';

  /// en: 'No results for “$query”'
  String noResults({required Object query}) => 'No results for “${query}”';

  /// en: 'Clear search'
  String get clearSearch => 'Clear search';

  /// en: 'Dismiss'
  String get dismiss => 'Dismiss';

  /// en: 'Show more'
  String get expandText => 'Show more';

  /// en: 'Show less'
  String get collapseText => 'Show less';

  /// en: 'All'
  String get showAll => 'All';

  /// en: 'Copy'
  String get copy => 'Copy';

  /// en: 'Reset'
  String get clearAll => 'Reset';

  /// en: 'Show password'
  String get showPassword => 'Show password';

  /// en: 'Hide password'
  String get hidePassword => 'Hide password';

  /// en: 'Choose date'
  String get chooseDate => 'Choose date';

  /// en: 'Choose time'
  String get chooseTime => 'Choose time';

  /// en: 'Increase'
  String get increment => 'Increase';

  /// en: 'Decrease'
  String get decrement => 'Decrease';

  /// en: 'Drag to reorder'
  String get reorderHandle => 'Drag to reorder';

  /// en: 'Ascending'
  String get sortAscending => 'Ascending';

  /// en: 'Descending'
  String get sortDescending => 'Descending';

  /// en: 'Loop'
  String get loop => 'Loop';

  /// en: 'Mute'
  String get mute => 'Mute';

  /// en: 'Unmute'
  String get unmute => 'Unmute';

  /// en: 'Full screen'
  String get fullscreen => 'Full screen';

  /// en: 'Exit full screen'
  String get exitFullscreen => 'Exit full screen';

  /// en: 'Minimize'
  String get minimize => 'Minimize';

  /// en: 'Maximize'
  String get maximize => 'Maximize';

  /// en: 'Restore'
  String get restore => 'Restore';

  /// en: 'Close'
  String get close => 'Close';

  /// en: 'Clear'
  String get clear => 'Clear';

  /// en: 'Choose'
  String get choose => 'Choose';

  /// en: 'Show in folder'
  String get showInFolder => 'Show in folder';

  /// en: '(one) {$n selected} (other) {$n selected}'
  String selectedCount({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(
        n,
        one: '${n} selected',
        other: '${n} selected',
      );

  /// en: 'Page $page of $total'
  String pageOf({required Object page, required Object total}) =>
      'Page ${page} of ${total}';

  /// en: 'Select all'
  String get selectAll => 'Select all';

  /// en: 'Done'
  String get done => 'Done';

  /// en: 'Queued'
  String get taskQueued => 'Queued';

  /// en: 'In progress'
  String get taskRunning => 'In progress';

  /// en: 'Paused'
  String get taskPaused => 'Paused';

  /// en: 'Completed'
  String get taskCompleted => 'Completed';

  /// en: 'Cancelled'
  String get taskCancelled => 'Cancelled';

  /// en: 'Remove'
  String get remove => 'Remove';

  /// en: 'Playback position'
  String get seek => 'Playback position';

  /// en: 'Live'
  String get live => 'Live';

  /// en: '(one) {Show $n reply} (other) {Show $n replies}'
  String showReplies({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(
        n,
        one: 'Show ${n} reply',
        other: 'Show ${n} replies',
      );
}

// Path: app
class Translations$app$en {
  Translations$app$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Synthesis'
  String get synthesis => 'Synthesis';

  /// en: 'Engines'
  String get engines => 'Engines';

  /// en: 'LoRA / Reference audio'
  String get library => 'LoRA / Reference audio';

  /// en: 'Jianying'
  String get jianying => 'Jianying';

  /// en: 'History'
  String get history => 'History';

  /// en: 'Settings'
  String get settings => 'Settings';

  /// en: 'Logs'
  String get logs => 'Logs';

  /// en: 'Starting'
  String get starting => 'Starting';

  /// en: 'Startup failed: $error'
  String startupFailed({required Object error}) => 'Startup failed: ${error}';

  /// en: 'Local gateway'
  String get gateway => 'Local gateway';

  /// en: '$name did not start'
  String engineFailed({required Object name}) => '${name} did not start';

  /// en: 'Loading $name'
  String engineLoading({required Object name}) => 'Loading ${name}';

  /// en: '$name cannot use the graphics card'
  String engineOnCpu({required Object name}) =>
      '${name} cannot use the graphics card';

  /// en: 'The local gateway did not start'
  String get gatewayFailed => 'The local gateway did not start';
}

// Path: logs
class Translations$logs$en {
  Translations$logs$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Log source'
  String get source => 'Log source';

  /// en: 'All'
  String get all => 'All';

  /// en: 'Engines'
  String get engines => 'Engines';

  /// en: 'Logs copied'
  String get copied => 'Logs copied';
}

// Path: synthesis
class Translations$synthesis$en {
  Translations$synthesis$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'No engines available'
  String get noEngines => 'No engines available';

  /// en: 'Some program files may be missing. Extract the complete package again, then open TTS Studio.'
  String get noEnginesHint =>
      'Some program files may be missing. Extract the complete package again, then open TTS Studio.';

  /// en: 'Go to Engines'
  String get goToEngines => 'Go to Engines';

  /// en: '$count queued'
  String queued({required Object count}) => '${count} queued';

  /// en: 'Engine settings'
  String get engineSettings => 'Engine settings';

  /// en: 'Recent'
  String get recent => 'Recent';

  /// en: 'Generated audio appears here'
  String get recentEmpty => 'Generated audio appears here';

  /// en: 'The engine is not running'
  String get engineNotReady => 'The engine is not running';

  /// en: 'Enter the text to speak first'
  String get enterText => 'Enter the text to speak first';

  /// en: '(one) {At most $n character. Shorten the text or generate it in parts.} (other) {At most $n characters. Shorten the text or generate it in parts.}'
  String overLimit({
    required num n,
  }) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(
    n,
    one: 'At most ${n} character. Shorten the text or generate it in parts.',
    other: 'At most ${n} characters. Shorten the text or generate it in parts.',
  );

  /// en: 'Fill in the required parameters: $names'
  String completeParams({required Object names}) =>
      'Fill in the required parameters: ${names}';

  /// en: 'Generation failed'
  String get generationFailed => 'Generation failed';

  /// en: 'Enter the text to speak'
  String get textPlaceholder => 'Enter the text to speak';

  /// en: '(one) {$n char} (other) {$n chars}'
  String characters({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(
        n,
        one: '${n} char',
        other: '${n} chars',
      );

  /// en: 'Clear'
  String get clearText => 'Clear';

  /// en: 'Cancelling'
  String get cancelling => 'Cancelling';

  /// en: 'Generate'
  String get generate => 'Generate';

  /// en: 'Generating $time'
  String elapsed({required Object time}) => 'Generating ${time}';

  /// en: 'Loading the model $time'
  String loadingModel({required Object time}) => 'Loading the model ${time}';

  /// en: 'Show all'
  String get allResults => 'Show all';

  /// en: 'The first time can take a few minutes'
  String get firstLoad => 'The first time can take a few minutes';

  /// en: 'Generating'
  String get generating => 'Generating';
}

// Path: params
class Translations$params$en {
  Translations$params$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'This engine version cannot use reference audio together with a LoRA'
  String get unsupportedReference =>
      'This engine version cannot use reference audio together with a LoRA';

  /// en: 'These settings no longer work. Choose them again: $fields'
  String incompatible({required Object fields}) =>
      'These settings no longer work. Choose them again: ${fields}';

  /// en: 'Parameters'
  String get title => 'Parameters';

  /// en: 'Refresh parameters, LoRAs and reference audio'
  String get refresh => 'Refresh parameters, LoRAs and reference audio';

  /// en: 'Parameters refreshed'
  String get refreshed => 'Parameters refreshed';

  /// en: 'Restore defaults'
  String get resetAll => 'Restore defaults';

  /// en: 'All parameters reset to defaults'
  String get allReset => 'All parameters reset to defaults';

  /// en: 'This engine shows its parameters once it is running'
  String get waiting => 'This engine shows its parameters once it is running';

  /// en: 'Generate starts it for you.'
  String get waitingHint => 'Generate starts it for you.';

  /// en: 'This engine has no adjustable parameters'
  String get none => 'This engine has no adjustable parameters';

  /// en: 'Presets'
  String get presets => 'Presets';

  /// en: 'Apply preset'
  String get applyPreset => 'Apply preset';

  /// en: 'Applied preset “$name”'
  String presetApplied({required Object name}) => 'Applied preset “${name}”';

  /// en: 'Delete preset'
  String get deletePreset => 'Delete preset';

  /// en: 'Deleted preset “$name”'
  String presetDeleted({required Object name}) => 'Deleted preset “${name}”';

  /// en: 'Save current parameters as preset'
  String get saveAsPreset => 'Save current parameters as preset';

  /// en: 'Save preset'
  String get savePreset => 'Save preset';

  /// en: 'Preset name'
  String get presetName => 'Preset name';

  /// en: 'Updated preset “$name”'
  String presetUpdated({required Object name}) => 'Updated preset “${name}”';

  /// en: 'Saved preset “$name”'
  String presetSaved({required Object name}) => 'Saved preset “${name}”';

  /// en: 'Advanced parameters · $count'
  String advanced({required Object count}) => 'Advanced parameters · ${count}';

  /// en: 'Restore default'
  String get resetOne => 'Restore default';

  /// en: 'The engine decides. Click to set it yourself.'
  String get autoOn => 'The engine decides. Click to set it yourself.';

  /// en: 'Let the engine decide'
  String get autoOff => 'Let the engine decide';

  /// en: 'Random'
  String get random => 'Random';

  /// en: 'Auto'
  String get auto => 'Auto';

  /// en: 'Preview'
  String get preview => 'Preview';

  /// en: 'Choose a folder'
  String get chooseFolder => 'Choose a folder';

  /// en: 'Choose a file'
  String get chooseFile => 'Choose a file';

  /// en: 'None'
  String get noAsset => 'None';

  /// en: 'Not imported'
  String get notInLibrary => 'Not imported';

  /// en: 'No reference audio yet. Import some with the button beside this.'
  String get noReferences =>
      'No reference audio yet. Import some with the button beside this.';

  /// en: 'None imported yet'
  String get noAssets => 'None imported yet';

  /// en: 'Required'
  String get required => 'Required';

  /// en: 'Must be at least $min'
  String tooSmall({required Object min}) => 'Must be at least ${min}';

  /// en: 'Must be at most $max'
  String tooLarge({required Object max}) => 'Must be at most ${max}';

  /// en: 'Enter a number'
  String get notNumber => 'Enter a number';

  /// en: 'Choose again'
  String get chooseAgain => 'Choose again';

  /// en: 'Import reference audio'
  String get chooseRecording => 'Import reference audio';
}

// Path: engines
class Translations$engines$en {
  Translations$engines$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Not started'
  String get notStarted => 'Not started';

  /// en: 'Starting'
  String get starting => 'Starting';

  /// en: 'Generating'
  String get generating => 'Generating';

  /// en: 'Ready'
  String get ready => 'Ready';

  /// en: 'Stopping'
  String get stopping => 'Stopping';

  /// en: 'Stop an engine that is in use?'
  String get stopBusyTitle => 'Stop an engine that is in use?';

  /// en: '$names: generating or has queued requests. The limit on running engines has been reached, so starting this engine stops it and cancels those requests.'
  String stopBusyMessage({required Object names}) =>
      '${names}: generating or has queued requests. The limit on running engines has been reached, so starting this engine stops it and cancels those requests.';

  /// en: 'Stop and start'
  String get stopAndStart => 'Stop and start';

  /// en: 'Engine folders rescanned'
  String get rescanned => 'Engine folders rescanned';

  /// en: '(one) {$n engine folder could not be read} (other) {$n engine folders could not be read}'
  String scanProblems({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(
        n,
        one: '${n} engine folder could not be read',
        other: '${n} engine folders could not be read',
      );

  /// en: 'Engines · $count'
  String title({required Object count}) => 'Engines · ${count}';

  /// en: 'Could not read the engine list: $error'
  String listFailed({required Object error}) =>
      'Could not read the engine list: ${error}';

  /// en: 'Reading engines'
  String get reading => 'Reading engines';

  /// en: 'No engines found'
  String get noneFound => 'No engines found';

  /// en: 'Some program files may be missing. Extract the complete package again. Engines you add yourself go into the engines folder, one subfolder each.'
  String get noneFoundHint =>
      'Some program files may be missing. Extract the complete package again. Engines you add yourself go into the engines folder, one subfolder each.';

  /// en: 'Select an engine'
  String get select => 'Select an engine';

  /// en: 'Startup settings'
  String get launchSettings => 'Startup settings';

  /// en: 'Changes apply after the engine restarts'
  String get restartToApply => 'Changes apply after the engine restarts';

  /// en: 'Process'
  String get process => 'Process';

  /// en: 'Weight precision'
  String get weightPrecision => 'Weight precision';

  /// en: 'Engine folder'
  String get pluginFolder => 'Engine folder';

  /// en: 'Homepage'
  String get homepage => 'Homepage';

  /// en: 'Restart'
  String get restart => 'Restart';

  /// en: 'Stop'
  String get stop => 'Stop';

  /// en: 'Start engine'
  String get start => 'Start engine';

  /// en: 'How it runs'
  String get runMode => 'How it runs';

  /// en: 'Mode'
  String get mode => 'Mode';

  /// en: 'Run by TTS Studio'
  String get managed => 'Run by TTS Studio';

  /// en: 'Connect to a service elsewhere'
  String get external => 'Connect to a service elsewhere';

  /// en: 'TTS Studio starts and stops it, and ends it when you exit.'
  String get managedHint =>
      'TTS Studio starts and stops it, and ends it when you exit.';

  /// en: 'Connects to a service with the same interface that is already running.'
  String get externalHint =>
      'Connects to a service with the same interface that is already running.';

  /// en: 'Service URL'
  String get serviceUrl => 'Service URL';

  /// en: 'Start with TTS Studio'
  String get autoStart => 'Start with TTS Studio';

  /// en: 'Start on request'
  String get onDemand => 'Start on request';

  /// en: 'At the limit of running engines the request fails instead of stopping another engine.'
  String get onDemandHint =>
      'At the limit of running engines the request fails instead of stopping another engine.';

  /// en: 'Engine log'
  String get log => 'Engine log';

  late final Translations$engines$problem$en problem =
      Translations$engines$problem$en.internal(_root);

  /// en: 'They lack files or have invalid content and were skipped. The log has the details.'
  String get scanProblemsHint =>
      'They lack files or have invalid content and were skipped. The log has the details.';

  /// en: 'Runtime'
  String get runtimeInfo => 'Runtime';
}

// Path: library
class Translations$library$en {
  Translations$library$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Reference audio'
  String get kindReference => 'Reference audio';

  /// en: 'Speaker embedding'
  String get kindSpeakerEmbedding => 'Speaker embedding';

  /// en: 'Condition vector'
  String get kindGptCondition => 'Condition vector';

  /// en: 'Automatic'
  String get unspecified => 'Automatic';

  /// en: 'Chinese'
  String get chinese => 'Chinese';

  /// en: 'Japanese'
  String get japanese => 'Japanese';

  /// en: 'English'
  String get english => 'English';

  /// en: 'Korean'
  String get korean => 'Korean';

  /// en: 'German'
  String get german => 'German';

  /// en: 'French'
  String get french => 'French';

  /// en: 'Russian'
  String get russian => 'Russian';

  /// en: 'Portuguese'
  String get portuguese => 'Portuguese';

  /// en: 'Spanish'
  String get spanish => 'Spanish';

  /// en: 'Italian'
  String get italian => 'Italian';

  /// en: 'Import reference audio'
  String get importReference => 'Import reference audio';

  /// en: 'Import reference audio'
  String get importTitle => 'Import reference audio';

  /// en: 'Type'
  String get type => 'Type';

  /// en: 'All types'
  String get allTypes => 'All types';

  /// en: 'All engines'
  String get allEngines => 'All engines';

  /// en: 'Open folder'
  String get openFolder => 'Open folder';

  /// en: 'Import'
  String get import => 'Import';

  /// en: 'The LoRA / reference audio folder cannot be read. $error'
  String readFailed({required Object error}) =>
      'The LoRA / reference audio folder cannot be read. ${error}';

  /// en: 'Reading LoRA / reference audio'
  String get reading => 'Reading LoRA / reference audio';

  /// en: 'No LoRA models or reference audio yet'
  String get empty => 'No LoRA models or reference audio yet';

  /// en: 'Choose Import, or drop a LoRA folder, a LoRA file or an audio file here.'
  String get emptyHint =>
      'Choose Import, or drop a LoRA folder, a LoRA file or an audio file here.';

  /// en: '(one) {$n folder could not be read} (other) {$n folders could not be read}'
  String unreadable({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(
        n,
        one: '${n} folder could not be read',
        other: '${n} folders could not be read',
      );

  /// en: 'Nothing matches the filters'
  String get noMatches => 'Nothing matches the filters';

  /// en: 'Deleted “$name”'
  String deleted({required Object name}) => 'Deleted “${name}”';

  /// en: 'Open in File Explorer'
  String get openInExplorer => 'Open in File Explorer';

  /// en: 'Imported “$name”'
  String imported({required Object name}) => 'Imported “${name}”';

  /// en: 'Name'
  String get name => 'Name';

  /// en: 'Reference text'
  String get referenceText => 'Reference text';

  /// en: 'Word for word what the audio says, or empty. Best left empty to synthesize another language.'
  String get referenceTextHelp =>
      'Word for word what the audio says, or empty. Best left empty to synthesize another language.';

  /// en: 'Language'
  String get language => 'Language';

  /// en: 'Their content is incomplete, so they were skipped. The log has the details.'
  String get unreadableHint =>
      'Their content is incomplete, so they were skipped. The log has the details.';

  /// en: 'Enter a name'
  String get nameRequired => 'Enter a name';

  /// en: '$seconds s long'
  String recordingLength({required Object seconds}) => '${seconds} s long';

  /// en: 'The reference audio is $seconds s long; 3–15 s work best. The first $kept s are selected; you can choose another part.'
  String recordingLong({required Object seconds, required Object kept}) =>
      'The reference audio is ${seconds} s long; 3–15 s work best. The first ${kept} s are selected; you can choose another part.';

  /// en: 'The reference audio is only $seconds s long; 3–15 s work best.'
  String recordingShort({required Object seconds}) =>
      'The reference audio is only ${seconds} s long; 3–15 s work best.';

  /// en: 'Reading the reference audio'
  String get readingRecording => 'Reading the reference audio';

  /// en: '$seconds s selected'
  String selectedLength({required Object seconds}) => '${seconds} s selected';

  /// en: 'Release to import'
  String get dropRelease => 'Release to import';

  /// en: 'This file cannot be used. Drop a LoRA folder, a LoRA file ($weights) or an audio file ($formats).'
  String dropUnsupported({required Object weights, required Object formats}) =>
      'This file cannot be used. Drop a LoRA folder, a LoRA file (${weights}) or an audio file (${formats}).';

  /// en: 'Choose another'
  String get chooseAnother => 'Choose another';

  /// en: 'LoRA models'
  String get kindLora => 'LoRA models';

  /// en: 'Delete “$name”?'
  String deleteTitle({required Object name}) => 'Delete “${name}”?';

  /// en: 'Only the copy in the app is deleted. The original files stay.'
  String get deleteMessage =>
      'Only the copy in the app is deleted. The original files stay.';
}

// Path: models
class Translations$models$en {
  Translations$models$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Models'
  String get title => 'Models';

  /// en: 'Checking models'
  String get reading => 'Checking models';

  /// en: 'Could not check the models: $error'
  String readFailed({required Object error}) =>
      'Could not check the models: ${error}';

  /// en: 'Download from'
  String get source => 'Download from';

  /// en: 'Automatic'
  String get sourceAuto => 'Automatic';

  /// en: 'ModelScope first, the other one when it cannot be reached'
  String get sourceAutoHint =>
      'ModelScope first, the other one when it cannot be reached';

  /// en: '$download download · needs $disk of free space to install'
  String size({required Object download, required Object disk}) =>
      '${download} download · needs ${disk} of free space to install';

  /// en: 'Takes $size'
  String installedSize({required Object size}) => 'Takes ${size}';

  /// en: 'Download and install'
  String get install => 'Download and install';

  /// en: 'Resume'
  String get resume => 'Resume';

  /// en: 'Pause'
  String get pause => 'Pause';

  /// en: 'Cancel installation'
  String get cancel => 'Cancel installation';

  /// en: 'Keep installing'
  String get keepInstalling => 'Keep installing';

  /// en: 'Cancel the installation?'
  String get cancelTitle => 'Cancel the installation?';

  /// en: 'The $size downloaded so far will be deleted. To continue later, choose Pause instead.'
  String cancelMessage({required Object size}) =>
      'The ${size} downloaded so far will be deleted. To continue later, choose Pause instead.';

  /// en: 'Retry'
  String get retry => 'Retry';

  /// en: 'Use'
  String get use => 'Use';

  /// en: 'In use'
  String get inUse => 'In use';

  /// en: 'Installed'
  String get ready => 'Installed';

  /// en: 'Now using $name, once the engine is restarted'
  String usedRestart({required Object name}) =>
      'Now using ${name}, once the engine is restarted';

  /// en: '$name is installed'
  String installed({required Object name}) => '${name} is installed';

  /// en: 'Waiting for the model before it'
  String get queued => 'Waiting for the model before it';

  /// en: 'Downloading from $source'
  String downloading({required Object source}) => 'Downloading from ${source}';

  /// en: 'Connecting to the download source'
  String get connecting => 'Connecting to the download source';

  /// en: '$speed/s'
  String speed({required Object speed}) => '${speed}/s';

  /// en: '$n min left'
  String timeLeft({required Object n}) => '${n} min left';

  /// en: 'Checking the downloaded file'
  String get verifying => 'Checking the downloaded file';

  /// en: 'Converting to a usable model'
  String get converting => 'Converting to a usable model';

  /// en: 'Checking the result'
  String get checking => 'Checking the result';

  /// en: 'Paused'
  String get paused => 'Paused';

  /// en: 'The file is incomplete or damaged'
  String get damaged => 'The file is incomplete or damaged';

  /// en: 'Delete or move it in its folder, then install again.'
  String get damagedHint =>
      'Delete or move it in its folder, then install again.';

  /// en: 'Show in folder'
  String get showFile => 'Show in folder';

  /// en: 'Use a model file you have'
  String get existing => 'Use a model file you have';

  /// en: 'GGUF format'
  String get existingHint => 'GGUF format';

  /// en: 'Choose file'
  String get chooseFile => 'Choose file';

  /// en: 'In use: $name'
  String current({required Object name}) => 'In use: ${name}';

  /// en: 'Using the file you chose'
  String get yourFile => 'Using the file you chose';

  /// en: 'Use the downloaded one'
  String get useDownloaded => 'Use the downloaded one';

  /// en: 'Choose an existing model file'
  String get chooseExisting => 'Choose an existing model file';

  /// en: '$name (your file)'
  String userFile({required Object name}) => '${name} (your file)';

  /// en: 'Optional: dubbing review · only the review needs it, synthesis does not'
  String get speechGroup =>
      'Optional: dubbing review · only the review needs it, synthesis does not';

  /// en: 'Dubbing review model'
  String get speechName => 'Dubbing review model';

  /// en: 'The dubbing review model is installed'
  String get speechInstalled => 'The dubbing review model is installed';

  /// en: 'Repair'
  String get repair => 'Repair';

  /// en: 'Repair downloads only the damaged file again.'
  String get repairHint => 'Repair downloads only the damaged file again.';

  /// en: 'Delete the dubbing review model?'
  String get deleteSpeechTitle => 'Delete the dubbing review model?';

  /// en: 'This frees $size. Reviews then only do the basic check; existing reports, marks and caption boundaries in use are kept.'
  String deleteSpeechMessage({required Object size}) =>
      'This frees ${size}. Reviews then only do the basic check; existing reports, marks and caption boundaries in use are kept.';
}

// Path: problem
class Translations$problem$en {
  Translations$problem$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Cancelled.'
  String get cancelled => 'Cancelled.';

  /// en: 'File or folder not found: $detail. It may have been moved or deleted; choose it again.'
  String notFound({required Object detail}) =>
      'File or folder not found: ${detail}. It may have been moved or deleted; choose it again.';

  /// en: 'Windows denied access: $detail. Choose another place, or check the folder's permissions.'
  String permissionDenied({required Object detail}) =>
      'Windows denied access: ${detail}. Choose another place, or check the folder\'s permissions.';

  /// en: 'Not enough disk space: $needed needed, $available free. Free some space, then continue.'
  String diskFull({required Object needed, required Object available}) =>
      'Not enough disk space: ${needed} needed, ${available} free. Free some space, then continue.';

  /// en: 'Not enough disk space. Free some space and try again.'
  String get diskFullPlain =>
      'Not enough disk space. Free some space and try again.';

  /// en: 'No download source can be reached. Check your connection, then choose Resume; what was downloaded is kept. You can also pick another source on the Models page.'
  String get network =>
      'No download source can be reached. Check your connection, then choose Resume; what was downloaded is kept. You can also pick another source on the Models page.';

  /// en: '$detail was changed or removed at the download source. Pick another source, or update TTS Studio.'
  String sourceChanged({required Object detail}) =>
      '${detail} was changed or removed at the download source. Pick another source, or update TTS Studio.';

  /// en: '$detail did not match its checksum and was discarded. Try again; if it keeps failing, pick another source.'
  String hashMismatch({required Object detail}) =>
      '${detail} did not match its checksum and was discarded. Try again; if it keeps failing, pick another source.';

  /// en: 'There already is a file with this name: $detail. Move or rename it first, so it is not overwritten.'
  String modelFileExists({required Object detail}) =>
      'There already is a file with this name: ${detail}. Move or rename it first, so it is not overwritten.';

  /// en: 'The converter is missing: $detail. Extract the complete package again.'
  String converterMissing({required Object detail}) =>
      'The converter is missing: ${detail}. Extract the complete package again.';

  /// en: 'The model could not be converted: $detail. Try again; if it keeps failing, cancel the installation and download again.'
  String conversionFailed({required Object detail}) =>
      'The model could not be converted: ${detail}. Try again; if it keeps failing, cancel the installation and download again.';

  /// en: '$detail is not a GGUF model file. Choose a .gguf model, or download one on the Models page.'
  String notAModel({required Object detail}) =>
      '${detail} is not a GGUF model file. Choose a .gguf model, or download one on the Models page.';

  /// en: '$detail was made for another program and does not work here. Choose a model downloaded by TTS Studio.'
  String foreignModel({required Object detail}) =>
      '${detail} was made for another program and does not work here. Choose a model downloaded by TTS Studio.';

  /// en: '$detail is incomplete; it may not have finished downloading. Download it again.'
  String incompleteModel({required Object detail}) =>
      '${detail} is incomplete; it may not have finished downloading. Download it again.';

  /// en: 'This model belongs to another engine: $detail. Choose it under that engine.'
  String wrongEngine({required Object detail}) =>
      'This model belongs to another engine: ${detail}. Choose it under that engine.';

  /// en: 'This version of the model is not supported: $detail. Install one that the Models page lists.'
  String unusableVariant({required Object detail}) =>
      'This version of the model is not supported: ${detail}. Install one that the Models page lists.';

  /// en: '$detail is missing. Choose the complete folder the training software saved.'
  String missingFile({required Object detail}) =>
      '${detail} is missing. Choose the complete folder the training software saved.';

  /// en: 'The speaker embedding is missing. It can be computed again from the reference audio used for training.'
  String get missingSpeakerEmbedding =>
      'The speaker embedding is missing. It can be computed again from the reference audio used for training.';

  /// en: '$detail is damaged or incomplete. Use another checkpoint, or copy it again.'
  String damagedFile({required Object detail}) =>
      '${detail} is damaged or incomplete. Use another checkpoint, or copy it again.';

  /// en: 'This checkpoint was not saved completely ($detail); training may have been interrupted. Choose another one.'
  String incompleteCheckpoint({required Object detail}) =>
      'This checkpoint was not saved completely (${detail}); training may have been interrupted. Choose another one.';

  /// en: 'This is a complete fine-tuned model, which is not supported. Train a LoRA to import it.'
  String get fullModel =>
      'This is a complete fine-tuned model, which is not supported. Train a LoRA to import it.';

  /// en: 'This is a base model, not a training result. Choose the folder your training was saved in.'
  String get baseModelFolder =>
      'This is a base model, not a training result. Choose the folder your training was saved in.';

  /// en: 'It was trained on $detail, which TTS Studio does not support. Train on a supported model instead.'
  String unsupportedVersion({required Object detail}) =>
      'It was trained on ${detail}, which TTS Studio does not support. Train on a supported model instead.';

  /// en: 'Unsupported LoRA model: $detail. LoRAs of Qwen3-TTS, IndexTTS and Irodori-TTS are supported.'
  String unknownLora({required Object detail}) =>
      'Unsupported LoRA model: ${detail}. LoRAs of Qwen3-TTS, IndexTTS and Irodori-TTS are supported.';

  /// en: 'No training result was recognized here: $detail. Choose the folder your training software saves to, or the one above it.'
  String notTrainingResult({required Object detail}) =>
      'No training result was recognized here: ${detail}. Choose the folder your training software saves to, or the one above it.';

  /// en: 'The base model does not match: by its files, this belongs to $detail. Choose that model.'
  String baseMismatch({required Object detail}) =>
      'The base model does not match: by its files, this belongs to ${detail}. Choose that model.';

  /// en: 'The files do not have the structure of $detail. Choose the model that was used for training.'
  String structureMismatch({required Object detail}) =>
      'The files do not have the structure of ${detail}. Choose the model that was used for training.';

  /// en: 'The configuration has a problem: $detail. Use another checkpoint, or copy the whole folder again.'
  String invalidConfig({required Object detail}) =>
      'The configuration has a problem: ${detail}. Use another checkpoint, or copy the whole folder again.';

  /// en: 'The LoRA scale must be between 0 and $detail.'
  String invalidScale({required Object detail}) =>
      'The LoRA scale must be between 0 and ${detail}.';

  /// en: 'This kind of PyTorch file cannot be read: $detail. Save it as safetensors in the training software, or use another checkpoint.'
  String unsupportedPytorchFile({required Object detail}) =>
      'This kind of PyTorch file cannot be read: ${detail}. Save it as safetensors in the training software, or use another checkpoint.';

  /// en: '$detail holds a full training state and cannot be imported. Choose the saved LoRA folder, or export the LoRA on its own in the training software.'
  String trainingStateFile({required Object detail}) =>
      '${detail} holds a full training state and cannot be imported. Choose the saved LoRA folder, or export the LoRA on its own in the training software.';

  /// en: '$detail holds no LoRA weights. Choose the LoRA folder or file your training software saved.'
  String notALora({required Object detail}) =>
      '${detail} holds no LoRA weights. Choose the LoRA folder or file your training software saved.';

  /// en: 'The speaker embedding could not be computed: $detail. Try again. If it keeps failing, the log has the details.'
  String speakerFailed({required Object detail}) =>
      'The speaker embedding could not be computed: ${detail}. Try again. If it keeps failing, the log has the details.';

  /// en: '$detail holds more than weights; none of it was run. Get the file again from a source you trust, or ask its author for safetensors.'
  String unsafePytorchFile({required Object detail}) =>
      '${detail} holds more than weights; none of it was run. Get the file again from a source you trust, or ask its author for safetensors.';

  /// en: 'A review is in progress. Wait until it is done, or stop it first.'
  String get checkRunning =>
      'A review is in progress. Wait until it is done, or stop it first.';

  /// en: 'This model is not installed yet; there is no file $detail. Download it, or choose a model file you already have.'
  String modelNotInstalled({required Object detail}) =>
      'This model is not installed yet; there is no file ${detail}. Download it, or choose a model file you already have.';

  /// en: 'The graphics card is out of memory. Close other programs that use it and try again, or switch to settings that need less memory.'
  String get outOfMemory =>
      'The graphics card is out of memory. Close other programs that use it and try again, or switch to settings that need less memory.';

  /// en: 'The driver of your NVIDIA graphics card is not installed, so the engine cannot use the card and runs on the CPU or not at all. Install the NVIDIA driver, then start the engine again.'
  String get driverMissing =>
      'The driver of your NVIDIA graphics card is not installed, so the engine cannot use the card and runs on the CPU or not at all. Install the NVIDIA driver, then start the engine again.';

  /// en: 'The graphics driver is too old, so the engine cannot use the graphics card and runs on the CPU or not at all. Update the NVIDIA driver, then start the engine again.'
  String get driverOutdated =>
      'The graphics driver is too old, so the engine cannot use the graphics card and runs on the CPU or not at all. Update the NVIDIA driver, then start the engine again.';

  /// en: 'The engine cannot use the graphics card chosen in its settings. Set the device to Auto; without a usable NVIDIA card it runs on the CPU, which is slower.'
  String get gpuUnavailable =>
      'The engine cannot use the graphics card chosen in its settings. Set the device to Auto; without a usable NVIDIA card it runs on the CPU, which is slower.';

  /// en: 'The engine cannot use your NVIDIA graphics card and is running on the CPU, which is slower. Update the NVIDIA driver, restart the computer, then start the engine again.'
  String get gpuUnusable =>
      'The engine cannot use your NVIDIA graphics card and is running on the CPU, which is slower. Update the NVIDIA driver, restart the computer, then start the engine again.';

  /// en: 'The engine does not support this NVIDIA graphics card and can only use the CPU, which is slower. It needs a GTX 16 or RTX 20 series card or newer.'
  String get gpuUnsupported =>
      'The engine does not support this NVIDIA graphics card and can only use the CPU, which is slower. It needs a GTX 16 or RTX 20 series card or newer.';

  /// en: 'Program files are incomplete: $detail is missing, so the engine cannot use the graphics card and runs on the CPU or not at all. Quit TTS Studio and extract the CUDA package into its folder again, replacing the existing files. If it happens again, add the folder to the antivirus exclusions.'
  String cudaLibraryMissing({required Object detail}) =>
      'Program files are incomplete: ${detail} is missing, so the engine cannot use the graphics card and runs on the CPU or not at all. Quit TTS Studio and extract the CUDA package into its folder again, replacing the existing files. If it happens again, add the folder to the antivirus exclusions.';

  /// en: '$detail is damaged or from another version, so the engine cannot use the graphics card and runs on the CPU or not at all. Quit TTS Studio and extract the CUDA package into its folder again, replacing the existing files.'
  String cudaLibraryMismatch({required Object detail}) =>
      '${detail} is damaged or from another version, so the engine cannot use the graphics card and runs on the CPU or not at all. Quit TTS Studio and extract the CUDA package into its folder again, replacing the existing files.';

  /// en: 'Program files are incomplete: $detail is missing, so the engine cannot start. Quit TTS Studio and extract the package into its folder again, replacing the existing files. If it happens again, add the folder to the antivirus exclusions.'
  String engineLibraryMissing({required Object detail}) =>
      'Program files are incomplete: ${detail} is missing, so the engine cannot start. Quit TTS Studio and extract the package into its folder again, replacing the existing files. If it happens again, add the folder to the antivirus exclusions.';

  /// en: '$detail is damaged or from another version, so the engine cannot start. Quit TTS Studio and extract the package into its folder again, replacing the existing files.'
  String engineLibraryMismatch({required Object detail}) =>
      '${detail} is damaged or from another version, so the engine cannot start. Quit TTS Studio and extract the package into its folder again, replacing the existing files.';

  /// en: 'This graphics card does not support the chosen precision (BF16 and TF32 need an RTX 30 series card or newer). Restore the default precision and start again.'
  String get precisionUnsupported =>
      'This graphics card does not support the chosen precision (BF16 and TF32 need an RTX 30 series card or newer). Restore the default precision and start again.';

  /// en: 'The base model does not match: the selected LoRA, condition vector or speaker embedding was trained on $detail. Switch the engine to that base model on the Models page, or choose another one.'
  String baseModelMismatch({required Object detail}) =>
      'The base model does not match: the selected LoRA, condition vector or speaker embedding was trained on ${detail}. Switch the engine to that base model on the Models page, or choose another one.';

  /// en: 'The base model does not match: the selected LoRA, condition vector or speaker embedding was trained on a different one. Switch to the matching base model on the Models page, or choose another one.'
  String get baseModelMismatchPlain =>
      'The base model does not match: the selected LoRA, condition vector or speaker embedding was trained on a different one. Switch to the matching base model on the Models page, or choose another one.';

  /// en: 'Port in use: $detail is taken by another program or reserved by Windows. Use another port, or close that program and try again.'
  String portInUse({required Object detail}) =>
      'Port in use: ${detail} is taken by another program or reserved by Windows. Use another port, or close that program and try again.';

  /// en: 'That did not work. Try again. If it keeps failing, open Logs at the bottom left for the details.'
  String get other =>
      'That did not work. Try again. If it keeps failing, open Logs at the bottom left for the details.';

  /// en: 'This engine lacks tts_studio_engine.py. Copy it from the sdk/python folder of TTS Studio Tools to the engine's folder $detail, then start the engine again.'
  String engineSdkMissing({required Object detail}) =>
      'This engine lacks tts_studio_engine.py. Copy it from the sdk/python folder of TTS Studio Tools to the engine\'s folder ${detail}, then start the engine again.';

  /// en: 'Program files are incomplete: an engine is missing, possibly removed by antivirus software. Extract the package again. If it happens again, add the program folder to the antivirus exclusions.'
  String get engineMissing =>
      'Program files are incomplete: an engine is missing, possibly removed by antivirus software. Extract the package again. If it happens again, add the program folder to the antivirus exclusions.';

  /// en: 'The engine stopped unexpectedly. Try again. If it keeps happening, close other programs that use the GPU or a lot of memory. The log has the details.'
  String get engineExited =>
      'The engine stopped unexpectedly. Try again. If it keeps happening, close other programs that use the GPU or a lot of memory. The log has the details.';

  /// en: 'The engine did not start in time. Try again. If it keeps happening, close other programs that use the GPU or a lot of memory.'
  String get engineTimeout =>
      'The engine did not start in time. Try again. If it keeps happening, close other programs that use the GPU or a lot of memory.';

  /// en: 'The service at the address you entered cannot be reached. Make sure it is running and check the address on the Engines page.'
  String get engineUnreachable =>
      'The service at the address you entered cannot be reached. Make sure it is running and check the address on the Engines page.';

  /// en: 'This audio format is not supported. Convert it to MP3, M4A or WAV and choose it again.'
  String get audioUnsupported =>
      'This audio format is not supported. Convert it to MP3, M4A or WAV and choose it again.';

  /// en: 'This file cannot be read and may be damaged. Choose another audio file.'
  String get audioUnreadable =>
      'This file cannot be read and may be damaged. Choose another audio file.';

  /// en: 'This audio is shorter than 0.1 seconds. Choose the complete reference audio.'
  String get audioTooShort =>
      'This audio is shorter than 0.1 seconds. Choose the complete reference audio.';
}

// Path: training
class Translations$training$en {
  Translations$training$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Import LoRA folder'
  String get fromProject => 'Import LoRA folder';

  /// en: 'Import LoRA file (.zip / .safetensors / .bin / .pt)'
  String get fromFile => 'Import LoRA file (.zip / .safetensors / .bin / .pt)';

  /// en: 'Choose the LoRA folder'
  String get chooseProject => 'Choose the LoRA folder';

  /// en: 'Choose the LoRA file'
  String get chooseFile => 'Choose the LoRA file';

  /// en: 'Import LoRA models / condition vectors'
  String get titleBoth => 'Import LoRA models / condition vectors';

  /// en: 'Import LoRA models'
  String get titleLora => 'Import LoRA models';

  /// en: 'Import condition vectors'
  String get titleCondition => 'Import condition vectors';

  /// en: 'Import speaker embeddings'
  String get titleSpeaker => 'Import speaker embeddings';

  /// en: 'Reading the chosen files'
  String get scanning => 'Reading the chosen files';

  /// en: 'Files are only read; the project is not changed.'
  String get scanningHint => 'Files are only read; the project is not changed.';

  /// en: 'No LoRA models or condition vectors found'
  String get empty => 'No LoRA models or condition vectors found';

  /// en: 'LoRAs of Irodori-TTS and Qwen3-TTS, and LoRAs and condition vectors of IndexTTS are supported. Complete fine-tuned models are not. Choose the output folder of your training.'
  String get emptyHint =>
      'LoRAs of Irodori-TTS and Qwen3-TTS, and LoRAs and condition vectors of IndexTTS are supported. Complete fine-tuned models are not. Choose the output folder of your training.';

  /// en: 'Choose another folder'
  String get chooseAgain => 'Choose another folder';

  /// en: '(one) {$n folder could not be opened and was skipped} (other) {$n folders could not be opened and were skipped}'
  String unreadable({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(
        n,
        one: '${n} folder could not be opened and was skipped',
        other: '${n} folders could not be opened and were skipped',
      );

  /// en: 'You can select several and compare them after importing.'
  String get hint => 'You can select several and compare them after importing.';

  /// en: '$n selected'
  String selected({required Object n}) => '${n} selected';

  /// en: 'final'
  String get finalStage => 'final';

  /// en: 'saved version'
  String get saved => 'saved version';

  /// en: 'best'
  String get best => 'best';

  /// en: 'best, step $n'
  String bestStep({required Object n}) => 'best, step ${n}';

  /// en: 'step $n'
  String step({required Object n}) => 'step ${n}';

  /// en: 'epoch $n'
  String epoch({required Object n}) => 'epoch ${n}';

  /// en: 'LoRA model'
  String get kindLora => 'LoRA model';

  /// en: 'speaker embedding'
  String get kindSpeaker => 'speaker embedding';

  /// en: 'condition vector'
  String get kindCondition => 'condition vector';

  /// en: 'Base model'
  String get base => 'Base model';

  /// en: 'Base model used for training'
  String get baseQuestion => 'Base model used for training';

  /// en: 'The files do not say which base model was used for training. Choose it.'
  String get baseUnknown =>
      'The files do not say which base model was used for training. Choose it.';

  /// en: 'Choose base model'
  String get chooseBase => 'Choose base model';

  /// en: 'from the training configuration'
  String get evidenceConfig => 'from the training configuration';

  /// en: 'from the record saved with it'
  String get evidenceRecord => 'from the record saved with it';

  /// en: 'from the structure of the weights'
  String get evidenceTensors => 'from the structure of the weights';

  /// en: 'chosen by you'
  String get evidenceUser => 'chosen by you';

  /// en: 'Already imported'
  String get stateImported => 'Already imported';

  /// en: 'Adjust'
  String get adjust => 'Adjust';

  /// en: 'Adjust “$name”'
  String adjustTitle({required Object name}) => 'Adjust “${name}”';

  /// en: 'Name'
  String get name => 'Name';

  /// en: 'LoRA scale'
  String get strength => 'LoRA scale';

  /// en: 'Raise it for a closer match, lower it when speech is unclear or distorted.'
  String get strengthHelp =>
      'Raise it for a closer match, lower it when speech is unclear or distorted.';

  /// en: 'Done'
  String get done => 'Done';

  /// en: 'Compute speaker embedding'
  String get extract => 'Compute speaker embedding';

  /// en: 'Speaker embedding of “$name”'
  String extractTitle({required Object name}) =>
      'Speaker embedding of “${name}”';

  /// en: 'Make sure this is the reference audio used for training.'
  String get confirmAudio =>
      'Make sure this is the reference audio used for training.';

  /// en: 'The training folder does not tell the reference audio. Choose the one used for training.'
  String get chooseAudio =>
      'The training folder does not tell the reference audio. Choose the one used for training.';

  /// en: 'Reference audio used for training'
  String get audio => 'Reference audio used for training';

  /// en: 'Other audio gives a different speaker embedding.'
  String get audioHelp => 'Other audio gives a different speaker embedding.';

  /// en: 'Not chosen'
  String get notChosen => 'Not chosen';

  /// en: 'This needs the base model $name. Download it first; you can continue once it is installed.'
  String needsBase({required Object name}) =>
      'This needs the base model ${name}. Download it first; you can continue once it is installed.';

  /// en: 'Compute'
  String get startExtract => 'Compute';

  /// en: 'Computing the speaker embedding'
  String get extracting => 'Computing the speaker embedding';

  /// en: 'Speaker embedding computed'
  String get extracted => 'Speaker embedding computed';

  /// en: 'The final version is selected. You can select several and compare them after importing.'
  String get hintSingle =>
      'The final version is selected. You can select several and compare them after importing.';

  /// en: 'Select all'
  String get selectAll => 'Select all';

  /// en: 'Select none'
  String get selectNone => 'Select none';

  /// en: 'Import LoRA / condition vector folder'
  String get withConditionFolder => 'Import LoRA / condition vector folder';

  /// en: 'Import LoRA / condition vector file (.zip / .safetensors / .bin / .pt)'
  String get withConditionFile =>
      'Import LoRA / condition vector file (.zip / .safetensors / .bin / .pt)';
}

// Path: guide
class Translations$guide$en {
  Translations$guide$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Getting started'
  String get title => 'Getting started';

  /// en: 'Skip guide'
  String get skip => 'Skip guide';

  /// en: 'Tutorial'
  String get tutorial => 'Tutorial';

  /// en: 'Tutorial (in Chinese)'
  String get tutorialChinese => 'Tutorial (in Chinese)';

  /// en: 'Opens in the browser'
  String get tutorialHint => 'Opens in the browser';

  /// en: 'Getting started'
  String get reopen => 'Getting started';

  /// en: 'Open'
  String get open => 'Open';

  /// en: 'Base model'
  String get stepModel => 'Base model';

  /// en: 'LoRA model / Reference audio'
  String get stepSpeaker => 'LoRA model / Reference audio';

  /// en: 'Listen'
  String get stepListen => 'Listen';

  /// en: 'LoRA model'
  String get trained => 'LoRA model';

  /// en: 'Reference audio (zero-shot)'
  String get recording => 'Reference audio (zero-shot)';

  /// en: 'A LoRA model only works with the base model it was trained on.'
  String get modelUnknown =>
      'A LoRA model only works with the base model it was trained on.';

  /// en: 'Read the base model from a LoRA folder'
  String get identify => 'Read the base model from a LoRA folder';

  /// en: 'Recommended'
  String get recommended => 'Recommended';

  /// en: 'Separate emotion control'
  String get emotion => 'Separate emotion control';

  /// en: '$name cannot be downloaded here yet. Choose a GGUF file you have.'
  String noDownload({required Object name}) =>
      '${name} cannot be downloaded here yet. Choose a GGUF file you have.';

  /// en: 'Choose'
  String get choose => 'Choose';

  /// en: 'not added'
  String get noneYet => 'not added';

  /// en: 'Reference audio'
  String get reference => 'Reference audio';

  /// en: '3–15 s, one speaker'
  String get referenceHint => '3–15 s, one speaker';

  /// en: 'IndexTTS still needs reference audio with a LoRA or condition vector'
  String get indexReference =>
      'IndexTTS still needs reference audio with a LoRA or condition vector';

  /// en: 'What to say'
  String get text => 'What to say';

  /// en: 'Generate and listen'
  String get listen => 'Generate and listen';

  /// en: 'The first time loads the model, which can take a few minutes.'
  String get listenHint =>
      'The first time loads the model, which can take a few minutes.';

  /// en: 'Generated. From now on, enter text on the Synthesis page.'
  String get success =>
      'Generated. From now on, enter text on the Synthesis page.';

  /// en: 'Done'
  String get finish => 'Done';

  /// en: 'Finish step 1 first'
  String get needModel => 'Finish step 1 first';

  /// en: 'Finish step 2 first'
  String get needSpeaker => 'Finish step 2 first';

  /// en: 'Program files are incomplete: the engine for it is missing. Extract the package again.'
  String get engineMissing =>
      'Program files are incomplete: the engine for it is missing. Extract the package again.';

  /// en: '你好，很高兴认识你。今天天气不错，我们一起出去走走吧。'
  String get sampleZh => '你好，很高兴认识你。今天天气不错，我们一起出去走走吧。';

  /// en: 'こんにちは。今日はとてもいい天気ですね。一緒に散歩に行きましょう。'
  String get sampleJa => 'こんにちは。今日はとてもいい天気ですね。一緒に散歩に行きましょう。';

  /// en: 'Hello, nice to meet you. The weather is lovely today, so let's go for a walk.'
  String get sampleEn =>
      'Hello, nice to meet you. The weather is lovely today, so let\'s go for a walk.';

  /// en: 'Next'
  String get next => 'Next';

  /// en: 'Using “$name”'
  String usingLora({required Object name}) => 'Using “${name}”';

  /// en: 'Generate again'
  String get regenerate => 'Generate again';

  /// en: 'Uses less GPU memory'
  String get lighter => 'Uses less GPU memory';

  /// en: 'LoRA model / Condition vector'
  String get trainedOrCondition => 'LoRA model / Condition vector';

  /// en: '$n languages'
  String languages({required Object n}) => '${n} languages';

  /// en: 'Choose a base model first'
  String get chooseModel => 'Choose a base model first';

  /// en: 'Install the chosen base model first'
  String get installModel => 'Install the chosen base model first';

  /// en: 'Choose a LoRA model or reference audio first'
  String get chooseSpeaker => 'Choose a LoRA model or reference audio first';
}

// Path: history
class Translations$history$en {
  Translations$history$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Search text or engine'
  String get searchPlaceholder => 'Search text or engine';

  /// en: 'Source'
  String get source => 'Source';

  /// en: 'All'
  String get all => 'All';

  /// en: 'Manual'
  String get manual => 'Manual';

  /// en: 'Could not read the history: $error'
  String readFailed({required Object error}) =>
      'Could not read the history: ${error}';

  /// en: 'Reading the history'
  String get reading => 'Reading the history';

  /// en: 'No history yet'
  String get empty => 'No history yet';

  /// en: 'Audio from manual synthesis, Jianying dubbing and the API is saved here.'
  String get emptyHint =>
      'Audio from manual synthesis, Jianying dubbing and the API is saved here.';

  /// en: '(one) {$n clip · $duration total} (other) {$n clips · $duration total}'
  String summary({required num n, required Object duration}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(
        n,
        one: '${n} clip · ${duration} total',
        other: '${n} clips · ${duration} total',
      );

  /// en: '$month/$day $time'
  String date({
    required Object month,
    required Object day,
    required Object time,
  }) => '${month}/${day} ${time}';

  /// en: 'Delete this record?'
  String get deleteTitle => 'Delete this record?';

  /// en: 'The record and its audio file will be permanently deleted. This cannot be undone.'
  String get deleteMessage =>
      'The record and its audio file will be permanently deleted. This cannot be undone.';

  /// en: 'Record deleted'
  String get deleted => 'Record deleted';

  /// en: 'Delete failed: $error'
  String deleteFailed({required Object error}) => 'Delete failed: ${error}';

  /// en: 'took ${seconds}s'
  String elapsed({required Object seconds}) => 'took ${seconds}s';

  /// en: 'seed $seed'
  String seed({required Object seed}) => 'seed ${seed}';

  /// en: 'Edit again'
  String get reuse => 'Edit again';

  /// en: 'Waveform'
  String get waveform => 'Waveform';

  /// en: 'Hide details'
  String get hideDetails => 'Hide details';

  /// en: 'Details'
  String get details => 'Details';

  /// en: 'Save as reference audio'
  String get saveRecording => 'Save as reference audio';

  /// en: 'Open folder'
  String get openFolder => 'Open folder';

  /// en: 'Copy JSON'
  String get copyJson => 'Copy JSON';

  /// en: 'JSON copied'
  String get jsonCopied => 'JSON copied';

  /// en: 'The engine warns that this audio may be cut off or differ from the settings. Listen to it to check. Details has the message.'
  String get warning =>
      'The engine warns that this audio may be cut off or differ from the settings. Listen to it to check. Details has the message.';

  /// en: 'Yes'
  String get yes => 'Yes';

  /// en: 'No'
  String get no => 'No';

  /// en: 'Automatic'
  String get auto => 'Automatic';

  late final Translations$history$fields$en fields =
      Translations$history$fields$en.internal(_root);

  /// en: 'Show $n new'
  String newResults({required Object n}) => 'Show ${n} new';

  /// en: 'Listen to check'
  String get warningShort => 'Listen to check';
}

// Path: jianying
class Translations$jianying$en {
  Translations$jianying$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Jianying dubbing'
  String get title => 'Jianying dubbing';

  /// en: 'Jianying's text to speech uses the local engine with the settings below, whichever of its voices you pick.'
  String get intro =>
      'Jianying\'s text to speech uses the local engine with the settings below, whichever of its voices you pick.';

  /// en: 'Gateway running'
  String get stepGateway => 'Gateway running';

  /// en: 'Engine ready'
  String get stepEngine => 'Engine ready';

  /// en: 'Jianying injected'
  String get stepInjected => 'Jianying injected';

  /// en: 'Endpoints'
  String get interface => 'Endpoints';

  /// en: 'Stop gateway'
  String get stopGateway => 'Stop gateway';

  /// en: 'Start gateway'
  String get startGateway => 'Start gateway';

  /// en: 'Injected'
  String get injected => 'Injected';

  /// en: 'Injecting'
  String get injecting => 'Injecting';

  /// en: 'Not responding'
  String get unresponsive => 'Not responding';

  /// en: 'Not connected'
  String get offline => 'Not connected';

  /// en: 'Jianying injection'
  String get injection => 'Jianying injection';

  /// en: 'Jianying process'
  String get process => 'Jianying process';

  /// en: 'Gateway port'
  String get port => 'Gateway port';

  /// en: 'Inject again'
  String get reinject => 'Inject again';

  /// en: 'Inject into Jianying'
  String get inject => 'Inject into Jianying';

  /// en: 'Engine'
  String get dubbingEngine => 'Engine';

  /// en: 'Save to history'
  String get saveHistory => 'Save to history';

  /// en: 'Choose an engine first.'
  String get chooseEngine => 'Choose an engine first.';

  /// en: 'Parameters can be edited once the engine is ready. While it is not running, Jianying tasks fail unless “Start on request” is on for it on the Engines page.'
  String get engineRequired =>
      'Parameters can be edited once the engine is ready. While it is not running, Jianying tasks fail unless “Start on request” is on for it on the Engines page.';

  /// en: 'Dubbing settings'
  String get dubbingSettings => 'Dubbing settings';

  /// en: 'Use Synthesis parameters'
  String get useDraft => 'Use Synthesis parameters';

  /// en: 'The Synthesis page has a different engine selected. Switch it to this one first.'
  String get draftMismatch =>
      'The Synthesis page has a different engine selected. Switch it to this one first.';

  /// en: 'Using the Synthesis parameters'
  String get draftApplied => 'Using the Synthesis parameters';

  /// en: 'Default parameters restored'
  String get defaultsApplied => 'Default parameters restored';

  /// en: 'Jianying could not be connected. Close it, open it again and choose “Inject”.'
  String get failed =>
      'Jianying could not be connected. Close it, open it again and choose “Inject”.';
}

// Path: settings
class Translations$settings$en {
  Translations$settings$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Appearance'
  String get appearance => 'Appearance';

  /// en: 'Gateway'
  String get gateway => 'Gateway';

  /// en: 'Engines'
  String get engines => 'Engines';

  /// en: 'Folders'
  String get directories => 'Folders';

  /// en: 'Settings'
  String get title => 'Settings';

  /// en: 'The settings file could not be read'
  String get unreadableTitle => 'The settings file could not be read';

  /// en: 'The defaults are in use, and the next change overwrites the file. Copy it first if you want to keep the old content. The log has the details.'
  String get unreadableMessage =>
      'The defaults are in use, and the next change overwrites the file. Copy it first if you want to keep the old content. The log has the details.';

  /// en: 'Language'
  String get language => 'Language';

  /// en: 'System'
  String get languageSystem => 'System';

  /// en: 'Display mode'
  String get displayMode => 'Display mode';

  /// en: 'System'
  String get followSystem => 'System';

  /// en: 'Light'
  String get light => 'Light';

  /// en: 'Dark'
  String get dark => 'Dark';

  /// en: 'Tone'
  String get tone => 'Tone';

  /// en: 'Neutral'
  String get neutral => 'Neutral';

  /// en: 'Cool'
  String get cool => 'Cool';

  /// en: 'Warm'
  String get warm => 'Warm';

  /// en: 'Following the system uses the neutral tone. You are editing the light mode accent.'
  String get followSystemLight =>
      'Following the system uses the neutral tone. You are editing the light mode accent.';

  /// en: 'Following the system uses the neutral tone. You are editing the dark mode accent.'
  String get followSystemDark =>
      'Following the system uses the neutral tone. You are editing the dark mode accent.';

  /// en: 'Light accent'
  String get lightAccent => 'Light accent';

  /// en: 'Dark accent'
  String get darkAccent => 'Dark accent';

  /// en: 'Pink'
  String get accentPink => 'Pink';

  /// en: 'Blue'
  String get accentBlue => 'Blue';

  /// en: 'Teal'
  String get accentTeal => 'Teal';

  /// en: 'Purple'
  String get accentPurple => 'Purple';

  /// en: 'Amber'
  String get accentAmber => 'Amber';

  /// en: 'Orange'
  String get accentOrange => 'Orange';

  /// en: 'Custom'
  String get custom => 'Custom';

  /// en: 'Current color'
  String get currentColor => 'Current color';

  /// en: '#$hex · Default'
  String defaultColor({required Object hex}) => '#${hex} · Default';

  /// en: 'Transparency effects are turned off in Windows, so the window does not show Mica.'
  String get micaBlocked =>
      'Transparency effects are turned off in Windows, so the window does not show Mica.';

  /// en: 'Window background'
  String get windowBackground => 'Window background';

  /// en: 'Enter a 6-digit hex color, for example #FF5C9A'
  String get invalidHex => 'Enter a 6-digit hex color, for example #FF5C9A';

  /// en: 'This color has low contrast; text may be hard to read'
  String get weakContrast =>
      'This color has low contrast; text may be hard to read';

  /// en: 'This color is too light to use in light mode'
  String get tooLight => 'This color is too light to use in light mode';

  /// en: 'This color is too dark to use in dark mode'
  String get tooDark => 'This color is too dark to use in dark mode';

  /// en: 'Custom light accent'
  String get customLight => 'Custom light accent';

  /// en: 'Custom dark accent'
  String get customDark => 'Custom dark accent';

  /// en: 'Use default'
  String get useDefault => 'Use default';

  /// en: 'Apply anyway'
  String get applyAnyway => 'Apply anyway';

  /// en: 'Preview'
  String get preview => 'Preview';

  /// en: 'Button preview'
  String get buttonPreview => 'Button preview';

  /// en: 'Hue'
  String get hue => 'Hue';

  /// en: 'Saturation'
  String get saturation => 'Saturation';

  /// en: 'Brightness'
  String get brightness => 'Brightness';

  /// en: 'Saved. Applies after the gateway restarts.'
  String get restartToApply => 'Saved. Applies after the gateway restarts.';

  /// en: 'Restart now'
  String get restartNow => 'Restart now';

  /// en: 'Changes apply after the gateway restarts. With “LAN”, other devices on your network can access it too.'
  String get gatewayFooter =>
      'Changes apply after the gateway restarts. With “LAN”, other devices on your network can access it too.';

  /// en: 'Listen address'
  String get listenAddress => 'Listen address';

  /// en: 'This PC (127.0.0.1)'
  String get localOnly => 'This PC (127.0.0.1)';

  /// en: 'LAN (0.0.0.0)'
  String get lan => 'LAN (0.0.0.0)';

  /// en: 'Port'
  String get port => 'Port';

  /// en: 'Start with TTS Studio'
  String get gatewayAutoStart => 'Start with TTS Studio';

  /// en: 'HTTP endpoint: POST /tts. Jianying dubbing uses the gateway too.'
  String get gatewayHint =>
      'HTTP endpoint: POST /tts. Jianying dubbing uses the gateway too.';

  /// en: 'Status'
  String get status => 'Status';

  /// en: 'Copy address'
  String get copyAddress => 'Copy address';

  /// en: 'Address copied'
  String get addressCopied => 'Address copied';

  /// en: '0 means no limit. At the limit, starting an engine by hand stops another one (asking first if it is in use); a start triggered by a request fails.'
  String get limitFooter =>
      '0 means no limit. At the limit, starting an engine by hand stops another one (asking first if it is in use); a start triggered by a request fails.';

  /// en: 'Running engine limit'
  String get runningLimit => 'Running engine limit';

  /// en: 'Applies to every result from the Synthesis page, the gateway and Jianying: silence below 1% of the peak (about −40 dB) is cut from the start and end, keeping 0.1 s on each side. History and Jianying store the trimmed audio.'
  String get trimFooter =>
      'Applies to every result from the Synthesis page, the gateway and Jianying: silence below 1% of the peak (about −40 dB) is cut from the start and end, keeping 0.1 s on each side. History and Jianying store the trimmed audio.';

  /// en: 'Trim silence'
  String get trimSilence => 'Trim silence';

  /// en: 'Relative paths start from the program folder: $dir'
  String relativePaths({required Object dir}) =>
      'Relative paths start from the program folder: ${dir}';

  /// en: 'Audio output folder'
  String get outputDir => 'Audio output folder';

  /// en: 'Each result is saved as a WAV file with a JSON record of the same name.'
  String get outputDirHelp =>
      'Each result is saved as a WAV file with a JSON record of the same name.';

  /// en: 'LoRA / reference audio folder'
  String get assetDir => 'LoRA / reference audio folder';

  /// en: 'Engine folders'
  String get engineDirs => 'Engine folders';

  /// en: 'Subfolders containing engine.json are picked up. Separate several folders with semicolons.'
  String get engineDirsHelp =>
      'Subfolders containing engine.json are picked up. Separate several folders with semicolons.';

  /// en: 'Settings file'
  String get settingsFile => 'Settings file';

  /// en: 'Show settings file'
  String get showSettingsFile => 'Show settings file';

  /// en: 'Use another port'
  String get otherPort => 'Use another port';

  /// en: 'Port $port is used now. Software set to the old address needs the new one.'
  String portChanged({required Object port}) =>
      'Port ${port} is used now. Software set to the old address needs the new one.';

  /// en: 'General'
  String get general => 'General';
}

// Path: production
class Translations$production$en {
  Translations$production$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Dubbing'
  String get title => 'Dubbing';

  /// en: 'Character / style'
  String get actor => 'Character / style';

  /// en: 'Check the time range and the caption boundaries'
  String get badRange => 'Check the time range and the caption boundaries';

  /// en: 'Save as reference audio'
  String get reference => 'Save as reference audio';

  /// en: 'Start (s)'
  String get start => 'Start (s)';

  /// en: 'End (s)'
  String get end => 'End (s)';

  /// en: 'Edit and relink'
  String get relink => 'Edit and relink';

  /// en: 'Check missing or incompatible settings'
  String get missingStyle => 'Check missing or incompatible settings';

  /// en: 'Random seed each time'
  String get randomSeed => 'Random seed each time';

  /// en: 'The reference text is what the audio actually says, not the text to synthesize.'
  String get literal =>
      'The reference text is what the audio actually says, not the text to synthesize.';

  /// en: 'Choose audition clip'
  String get audition => 'Choose audition clip';

  /// en: 'Also save a style preset'
  String get saveStyle => 'Also save a style preset';

  /// en: 'Name already in use'
  String get duplicate => 'Name already in use';

  /// en: 'Segment $n has no audio, or its text changed after it was made'
  String missingTake({required Object n}) =>
      'Segment ${n} has no audio, or its text changed after it was made';

  /// en: 'The duration or speed set for segment $n cannot be reached. Adjust it.'
  String badTiming({required Object n}) =>
      'The duration or speed set for segment ${n} cannot be reached. Adjust it.';

  /// en: 'There is no reliable caption boundary yet. Set the time between the captions before splitting.'
  String get uncertainSplit =>
      'There is no reliable caption boundary yet. Set the time between the captions before splitting.';

  /// en: 'Turn a script into finished dubbing'
  String get startTitle => 'Turn a script into finished dubbing';

  /// en: 'Paste the script'
  String get stepPaste => 'Paste the script';

  /// en: 'Choose LoRA / reference audio'
  String get stepChoices => 'Choose LoRA / reference audio';

  /// en: 'Generate'
  String get stepGenerate => 'Generate';

  /// en: 'Listen and redo'
  String get stepListen => 'Listen and redo';

  /// en: 'Export'
  String get stepExport => 'Export';

  /// en: 'Paste the script here. Lines written as “Anna: Is anyone there?” are assigned to that role.'
  String get placeholder =>
      'Paste the script here. Lines written as “Anna: Is anyone there?” are assigned to that role.';

  /// en: 'Import TXT'
  String get importText => 'Import TXT';

  /// en: 'This file is not in UTF-8. Save it as UTF-8 and import it again'
  String get notUtf8 =>
      'This file is not in UTF-8. Save it as UTF-8 and import it again';

  /// en: 'Use text from Synthesis'
  String get useSynthesisText => 'Use text from Synthesis';

  /// en: 'Synthesis has no text yet'
  String get noSynthesisText => 'Synthesis has no text yet';

  /// en: 'Next: preview segments'
  String get toPreview => 'Next: preview segments';

  /// en: 'Continue a project'
  String get resume => 'Continue a project';

  /// en: 'No project opened yet'
  String get noRecent => 'No project opened yet';

  /// en: 'Last opened · $n segments, $done done'
  String lastOpened({required Object n, required Object done}) =>
      'Last opened · ${n} segments, ${done} done';

  /// en: 'Continue'
  String get continueProject => 'Continue';

  /// en: 'Back'
  String get back => 'Back';

  /// en: 'New dubbing project'
  String get newTitle => 'New dubbing project';

  /// en: 'Add lines'
  String get append => 'Add lines';

  /// en: 'Discard'
  String get discard => 'Discard';

  /// en: 'Script discarded'
  String get discarded => 'Script discarded';

  /// en: '(one) {Create $n segment} (other) {Create $n segments}'
  String create({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(
        n,
        one: 'Create ${n} segment',
        other: 'Create ${n} segments',
      );

  /// en: '(one) {Add $n segment} (other) {Add $n segments}'
  String appendCount({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(
        n,
        one: 'Add ${n} segment',
        other: 'Add ${n} segments',
      );

  /// en: 'Script'
  String get script => 'Script';

  /// en: '(one) {$n segment} (other) {$n segments}'
  String splitInto({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(
        n,
        one: '${n} segment',
        other: '${n} segments',
      );

  /// en: 'Paste a script to see its segments here'
  String get previewEmpty => 'Paste a script to see its segments here';

  /// en: 'Read “role: line”'
  String get labels => 'Read “role: line”';

  /// en: 'Split at line breaks'
  String get breakLines => 'Split at line breaks';

  /// en: 'At most'
  String get limit => 'At most';

  /// en: 'characters'
  String get chars => 'characters';

  /// en: 'Group sentences'
  String get group => 'Group sentences';

  /// en: 'One per sentence'
  String get single => 'One per sentence';

  /// en: 'Roles'
  String get roles => 'Roles';

  /// en: 'They start with the current Synthesis settings'
  String get rolesHint => 'They start with the current Synthesis settings';

  /// en: 'Existing roles keep their settings in the project'
  String get rolesHintAppend =>
      'Existing roles keep their settings in the project';

  /// en: 'Lines without a role go to'
  String get narratorField => 'Lines without a role go to';

  /// en: 'Narrator'
  String get narrator => 'Narrator';

  /// en: 'Untitled'
  String get untitled => 'Untitled';

  /// en: '$role: $reason'
  String choiceProblem({required Object role, required Object reason}) =>
      '${role}: ${reason}';

  /// en: 'Save to'
  String get saveTo => 'Save to';

  /// en: 'Change'
  String get changeLocation => 'Change';

  /// en: 'Name and location'
  String get nameAndPlace => 'Name and location';

  /// en: 'Project name'
  String get projectName => 'Project name';

  /// en: 'Use default location'
  String get defaultPlace => 'Use default location';

  /// en: 'New project'
  String get newProject => 'New project';

  /// en: 'Open project'
  String get open => 'Open project';

  /// en: 'Continue last project'
  String get recent => 'Continue last project';

  /// en: 'Rename'
  String get rename => 'Rename';

  /// en: 'Open project folder'
  String get showFolder => 'Open project folder';

  /// en: '$done / $n segments done'
  String progress({required Object done, required Object n}) =>
      '${done} / ${n} segments done';

  /// en: '$done / $n segments done · about $time'
  String progressLength({
    required Object done,
    required Object n,
    required Object time,
  }) => '${done} / ${n} segments done · about ${time}';

  /// en: 'Review'
  String get inspect => 'Review';

  /// en: 'Export'
  String get export => 'Export';

  /// en: '(one) {$n segment still to generate before exporting} (other) {$n segments still to generate before exporting}'
  String exportBlocked({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(
        n,
        one: '${n} segment still to generate before exporting',
        other: '${n} segments still to generate before exporting',
      );

  /// en: '(one) {Generate $n segment} (other) {Generate $n segments}'
  String generateRest({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(
        n,
        one: 'Generate ${n} segment',
        other: 'Generate ${n} segments',
      );

  /// en: '(one) {Resume $n segment} (other) {Resume $n segments}'
  String continueQueue({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(
        n,
        one: 'Resume ${n} segment',
        other: 'Resume ${n} segments',
      );

  /// en: 'Generation options'
  String get generateOptions => 'Generation options';

  /// en: 'Retry failed segments only'
  String get retryFailed => 'Retry failed segments only';

  /// en: '(one) {$n segment} (other) {$n segments}'
  String countSegments({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(
        n,
        one: '${n} segment',
        other: '${n} segments',
      );

  /// en: 'Qwen3 only'
  String get qwenOnly => 'Qwen3 only';

  /// en: 'Group segments with the same LoRA / reference audio'
  String get byLora => 'Group segments with the same LoRA / reference audio';

  /// en: 'Continuity between segments (experimental)'
  String get continuity => 'Continuity between segments (experimental)';

  /// en: 'Off, each segment on its own'
  String get continuityOff => 'Off, each segment on its own';

  /// en: 'Continue from the previous segment'
  String get continuityCodes => 'Continue from the previous segment';

  /// en: 'Refer to the previous audio'
  String get continuityAudio => 'Refer to the previous audio';

  /// en: 'Runs in script order and keeps the fixed reference audio. It borrows only the previous segment of the same role, up to 8 seconds. Older takes, doubtful segments, blank lines and restarts end the chain.'
  String get continuityHint =>
      'Runs in script order and keeps the fixed reference audio. It borrows only the previous segment of the same role, up to 8 seconds. Older takes, doubtful segments, blank lines and restarts end the chain.';

  /// en: 'Generating segment $n'
  String generating({required Object n}) => 'Generating segment ${n}';

  /// en: '$step / $total in this batch · other segments can be edited meanwhile'
  String batchNote({required Object step, required Object total}) =>
      '${step} / ${total} in this batch · other segments can be edited meanwhile';

  /// en: 'Starting $name for segment $n'
  String loadingEngine({required Object name, required Object n}) =>
      'Starting ${name} for segment ${n}';

  /// en: 'Pause after this segment'
  String get pauseAfter => 'Pause after this segment';

  /// en: 'Pausing after this segment'
  String get pausing => 'Pausing after this segment';

  /// en: 'Cancelling'
  String get cancelling => 'Cancelling';

  /// en: 'Paused'
  String get paused => 'Paused';

  /// en: '(one) {$n segment left; finished ones are kept} (other) {$n segments left; finished ones are kept}'
  String pausedNote({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(
        n,
        one: '${n} segment left; finished ones are kept',
        other: '${n} segments left; finished ones are kept',
      );

  /// en: 'Clear queue'
  String get clearQueue => 'Clear queue';

  /// en: '(one) {$n segment failed} (other) {$n segments failed}'
  String someFailed({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(
        n,
        one: '${n} segment failed',
        other: '${n} segments failed',
      );

  /// en: 'Open a segment to see why; earlier versions are kept'
  String get someFailedNote =>
      'Open a segment to see why; earlier versions are kept';

  /// en: '$name not found: $path. It may have been moved or deleted. Choose another and retry.'
  String assetGone({required Object name, required Object path}) =>
      '${name} not found: ${path}. It may have been moved or deleted. Choose another and retry.';

  /// en: '(one) {$n segment not generated yet} (other) {$n segments not generated yet}'
  String rest({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(
        n,
        one: '${n} segment not generated yet',
        other: '${n} segments not generated yet',
      );

  /// en: '(one) {$n segment with changed text} (other) {$n segments with changed text}'
  String restChanged({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(
        n,
        one: '${n} segment with changed text',
        other: '${n} segments with changed text',
      );

  /// en: '$rest, $changed'
  String restBoth({required Object rest, required Object changed}) =>
      '${rest}, ${changed}';

  /// en: 'Generation can be paused; finished segments are kept'
  String get restNote => 'Generation can be paused; finished segments are kept';

  /// en: 'All generated'
  String get finished => 'All generated';

  /// en: '(one) {$n segment to review; export once it sounds right} (other) {$n segments to review; export once they sound right}'
  String finishedReview({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(
        n,
        one: '${n} segment to review; export once it sounds right',
        other: '${n} segments to review; export once they sound right',
      );

  /// en: 'Nothing left to review, ready to export'
  String get finishedClean => 'Nothing left to review, ready to export';

  /// en: 'Show only these'
  String get onlyReview => 'Show only these';

  /// en: 'Synthesis is generating. Continue once it is done'
  String get synthesisBusy =>
      'Synthesis is generating. Continue once it is done';

  /// en: '(one) {All $n role} (other) {All $n roles}'
  String allRoles({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(
        n,
        one: 'All ${n} role',
        other: 'All ${n} roles',
      );

  /// en: 'Show fewer'
  String get fewerRoles => 'Show fewer';

  /// en: 'Several settings'
  String get mixedChoices => 'Several settings';

  /// en: 'LoRA / reference audio'
  String get changeChoice => 'LoRA / reference audio';

  /// en: '$role · LoRA / reference audio'
  String choiceFor({required Object role}) =>
      '${role} · LoRA / reference audio';

  /// en: 'Choose LoRA / Reference audio'
  String get noChoice => 'Choose LoRA / Reference audio';

  /// en: 'Use the current Synthesis settings'
  String get synthesisChoice => 'Use the current Synthesis settings';

  /// en: 'Presets (▶ to listen first)'
  String get presetChoices => 'Presets (▶ to listen first)';

  /// en: 'LoRA models'
  String get loraModels => 'LoRA models';

  /// en: 'Reference audio'
  String get recordings => 'Reference audio';

  /// en: 'Condition vectors / speaker embeddings'
  String get conditions => 'Condition vectors / speaker embeddings';

  /// en: 'Engine'
  String get recordingsWith => 'Engine';

  /// en: 'No matches'
  String get noMatches => 'No matches';

  /// en: 'Search'
  String get searchChoices => 'Search';

  /// en: 'Listen'
  String get listenChoice => 'Listen';

  /// en: 'No audio to listen to'
  String get noPreview => 'No audio to listen to';

  /// en: 'No engine can use it'
  String get noEngineFits => 'No engine can use it';

  /// en: 'Needs the $name model'
  String needsModel({required Object name}) => 'Needs the ${name} model';

  /// en: 'Save the settings of segment $n as a preset'
  String saveChoiceOf({required Object n}) =>
      'Save the settings of segment ${n} as a preset';

  /// en: 'Change to “$name”?'
  String changeChoiceTitle({required Object name}) => 'Change to “${name}”?';

  /// en: '“$name” is generated by $engine, not the current engine. It loads before the first segment.'
  String changeEngine({required Object name, required Object engine}) =>
      '“${name}” is generated by ${engine}, not the current engine. It loads before the first segment.';

  /// en: '(one) {$n recorded segment needs to be redone. Its old take stays under Versions.} (other) {$n recorded segments need to be redone. Their old takes stay under Versions.}'
  String changeRedo({
    required num n,
  }) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(
    n,
    one:
        '${n} recorded segment needs to be redone. Its old take stays under Versions.',
    other:
        '${n} recorded segments need to be redone. Their old takes stay under Versions.',
  );

  /// en: '(one) {$n locked segment stays as it is.} (other) {$n locked segments stay as they are.}'
  String changeLocked({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(
        n,
        one: '${n} locked segment stays as it is.',
        other: '${n} locked segments stay as they are.',
      );

  /// en: 'Change'
  String get changeConfirm => 'Change';

  /// en: 'Changed to “$name”'
  String choiceChanged({required Object name}) => 'Changed to “${name}”';

  /// en: 'These segments are all locked'
  String get allLocked => 'These segments are all locked';

  /// en: 'All'
  String get all => 'All';

  /// en: 'Unfinished'
  String get unfinished => 'Unfinished';

  /// en: 'To review'
  String get review => 'To review';

  /// en: 'Select all'
  String get selectAll => 'Select all';

  /// en: 'Select segment $n'
  String selectSegment({required Object n}) => 'Select segment ${n}';

  /// en: 'Select all segments to review'
  String get selectReview => 'Select all segments to review';

  /// en: 'Use all reliable caption boundaries'
  String get acceptBatch => 'Use all reliable caption boundaries';

  /// en: '(one) {Caption boundaries set for $n segment} (other) {Caption boundaries set for $n segments}'
  String boundariesUsed({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(
        n,
        one: 'Caption boundaries set for ${n} segment',
        other: 'Caption boundaries set for ${n} segments',
      );

  /// en: 'Nothing to select'
  String get nothingSelectable => 'Nothing to select';

  /// en: '$n selected'
  String selectedCount({required Object n}) => '${n} selected';

  /// en: 'By role'
  String get byRole => 'By role';

  /// en: 'To review'
  String get selectFlagged => 'To review';

  /// en: 'Redo selected'
  String get redoSelected => 'Redo selected';

  /// en: 'Clear selection'
  String get clearSelection => 'Clear selection';

  /// en: 'Done'
  String get stateDone => 'Done';

  /// en: 'To review'
  String get stateReview => 'To review';

  /// en: 'Failed'
  String get stateFailed => 'Failed';

  /// en: 'Generating'
  String get stateRunning => 'Generating';

  /// en: 'Queued'
  String get stateQueued => 'Queued';

  /// en: 'Not generated'
  String get stateMissing => 'Not generated';

  /// en: 'Text changed'
  String get stateStale => 'Text changed';

  /// en: 'Locked, will not be redone'
  String get lockedHint => 'Locked, will not be redone';

  /// en: 'Listen'
  String get listen => 'Listen';

  /// en: 'Retry'
  String get retry => 'Retry';

  /// en: '$n s'
  String seconds({required Object n}) => '${n} s';

  /// en: 'Everything is generated'
  String get emptyUnfinished => 'Everything is generated';

  /// en: 'Nothing to review'
  String get emptyReview => 'Nothing to review';

  /// en: 'No segments in this project'
  String get emptyProject => 'No segments in this project';

  /// en: 'Segments'
  String get segmentList => 'Segments';

  /// en: 'Segment $n'
  String segment({required Object n}) => 'Segment ${n}';

  /// en: 'Previous segment'
  String get previousSegment => 'Previous segment';

  /// en: 'Next segment'
  String get nextSegment => 'Next segment';

  /// en: 'Lock, skipped when redoing'
  String get lock => 'Lock, skipped when redoing';

  /// en: 'Unlock'
  String get unlock => 'Unlock';

  /// en: 'Audio'
  String get recording => 'Audio';

  /// en: 'Processed'
  String get processed => 'Processed';

  /// en: 'With neighbors'
  String get neighbours => 'With neighbors';

  /// en: 'What to listen to'
  String get listenMode => 'What to listen to';

  /// en: 'At $from to $to on the full track'
  String onTrack({required Object from, required Object to}) =>
      'At ${from} to ${to} on the full track';

  /// en: 'One caption per line'
  String get captionsHint => 'One caption per line';

  /// en: 'One caption per line, with the boundary times between'
  String get captionsCutHint =>
      'One caption per line, with the boundary times between';

  /// en: 'Caption $n'
  String caption({required Object n}) => 'Caption ${n}';

  /// en: 'Set boundary'
  String get setCut => 'Set boundary';

  /// en: 'Boundary time'
  String get cutAt => 'Boundary time';

  /// en: 'Where the caption above ends in the audio. Leave it unset to let the export estimate it'
  String get cutHelp =>
      'Where the caption above ends in the audio. Leave it unset to let the export estimate it';

  /// en: 'Leave unset'
  String get clearCut => 'Leave unset';

  /// en: 'Listen here'
  String get listenHere => 'Listen here';

  /// en: 'Caption boundaries are estimated on export'
  String get estimatedCuts => 'Caption boundaries are estimated on export';

  /// en: 'Suggested boundaries $times, reliable'
  String suggestedCuts({required Object times}) =>
      'Suggested boundaries ${times}, reliable';

  /// en: 'Suggested boundaries $times, not reliable, listen first'
  String suggestedCutsUnsure({required Object times}) =>
      'Suggested boundaries ${times}, not reliable, listen first';

  /// en: 'Use'
  String get useCuts => 'Use';

  /// en: 'Set the time between every two captions, or leave all of them unset'
  String get cutsIncomplete =>
      'Set the time between every two captions, or leave all of them unset';

  /// en: 'Versions'
  String get versions => 'Versions';

  /// en: '(one) {$n take; redoing keeps the old ones} (other) {$n takes; redoing keeps the old ones}'
  String versionsHint({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(
        n,
        one: '${n} take; redoing keeps the old ones',
        other: '${n} takes; redoing keeps the old ones',
      );

  /// en: 'In use'
  String get inUse => 'In use';

  /// en: 'Use this'
  String get useVersion => 'Use this';

  /// en: 'Seed $seed'
  String versionInfo({required Object seed}) => 'Seed ${seed}';

  /// en: 'Duration and pauses'
  String get timing => 'Duration and pauses';

  /// en: '$speed× · $pause s after'
  String timingSummary({required Object speed, required Object pause}) =>
      '${speed}× · ${pause} s after';

  /// en: '$speed×'
  String timingSummaryLast({required Object speed}) => '${speed}×';

  /// en: 'Speed'
  String get speed => 'Speed';

  /// en: '×'
  String get speedUnit => '×';

  /// en: 'Pitch'
  String get pitch => 'Pitch';

  /// en: 'semitones'
  String get pitchUnit => 'semitones';

  /// en: 's'
  String get secondsUnit => 's';

  /// en: 'Between sentences'
  String get sentencePause => 'Between sentences';

  /// en: 'Before the next segment'
  String get segmentPause => 'Before the next segment';

  /// en: 'Target length'
  String get target => 'Target length';

  /// en: '0 for no target'
  String get noTarget => '0 for no target';

  /// en: 'Keep pauses fixed'
  String get lockGaps => 'Keep pauses fixed';

  /// en: 'Only the speed changes to reach the target'
  String get lockGapsHint => 'Only the speed changes to reach the target';

  /// en: 'Even out loudness'
  String get normalize => 'Even out loudness';

  /// en: 'Audio $source s, about $total s processed, at $speed×'
  String timingResult({
    required Object source,
    required Object total,
    required Object speed,
  }) => 'Audio ${source} s, about ${total} s processed, at ${speed}×';

  /// en: 'Outside the ±12% speed range. Change the text or redo it'
  String get tooFar =>
      'Outside the ±12% speed range. Change the text or redo it';

  /// en: 'Engine settings, changed in Synthesis: $values'
  String nativeTiming({required Object values}) =>
      'Engine settings, changed in Synthesis: ${values}';

  /// en: 'Revert'
  String get revert => 'Revert';

  /// en: 'Apply changes'
  String get apply => 'Apply changes';

  /// en: 'Redo segment'
  String get redo => 'Redo segment';

  /// en: 'Generate segment'
  String get generateOne => 'Generate segment';

  /// en: 'The text changed. Redo the segment to update the audio'
  String get textChanged =>
      'The text changed. Redo the segment to update the audio';

  /// en: 'Locked. Unlock it to edit or redo'
  String get lockedNote => 'Locked. Unlock it to edit or redo';

  /// en: 'Generating. It can be edited once it is done'
  String get heldRunning => 'Generating. It can be edited once it is done';

  /// en: 'Queued. It can be edited once it is generated'
  String get heldQueued => 'Queued. It can be edited once it is generated';

  /// en: 'A queued segment continues from this one. It can be edited after that'
  String get heldContext =>
      'A queued segment continues from this one. It can be edited after that';

  /// en: 'The current batch needs some of these segments. Change them once it ends'
  String get heldLines =>
      'The current batch needs some of these segments. Change them once it ends';

  /// en: 'Available once the current batch ends or is cancelled'
  String get heldProject =>
      'Available once the current batch ends or is cancelled';

  /// en: 'The changes to segment $n are not applied'
  String leaveTitle({required Object n}) =>
      'The changes to segment ${n} are not applied';

  /// en: 'Apply them first?'
  String get leaveMessage => 'Apply them first?';

  /// en: 'Discard changes'
  String get discardEdits => 'Discard changes';

  /// en: 'Keep editing'
  String get keepEditing => 'Keep editing';

  /// en: 'Pick a segment to listen to and edit it here'
  String get emptyDetails => 'Pick a segment to listen to and edit it here';

  /// en: 'Split after sentence'
  String get splitAfter => 'Split after sentence';

  /// en: 'Merge with next'
  String get mergeNext => 'Merge with next';

  /// en: 'Split again at $n characters'
  String reflow({required Object n}) => 'Split again at ${n} characters';

  /// en: 'Move up'
  String get moveUp => 'Move up';

  /// en: 'Move down'
  String get moveDown => 'Move down';

  /// en: 'Keep apart from next'
  String get keepBoundary => 'Keep apart from next';

  /// en: 'Carry the tone over from the previous (Qwen3)'
  String get contextGroup => 'Carry the tone over from the previous (Qwen3)';

  /// en: 'Start afresh here'
  String get sceneStart => 'Start afresh here';

  /// en: 'Redo without the previous segment'
  String get independentOnce => 'Redo without the previous segment';

  /// en: 'Redo once with the previous tone'
  String get assisted => 'Redo once with the previous tone';

  /// en: 'Listen to the untrimmed take'
  String get original => 'Listen to the untrimmed take';

  /// en: 'Save as preset'
  String get saveChoice => 'Save as preset';

  /// en: 'Dismiss notes'
  String get ignore => 'Dismiss notes';

  /// en: 'Restore notes'
  String get unignore => 'Restore notes';

  /// en: 'Delete segment'
  String get deleteSegment => 'Delete segment';

  /// en: 'Segment $n deleted'
  String segmentDeleted({required Object n}) => 'Segment ${n} deleted';

  /// en: 'Continued from the previous segment'
  String get codesUsed => 'Continued from the previous segment';

  /// en: 'Referred to the previous audio'
  String get audioUsed => 'Referred to the previous audio';

  /// en: 'Not continued from the previous segment'
  String get noPrior => 'Not continued from the previous segment';

  /// en: 'The LoRA, language or reference audio changed, so it started afresh'
  String get scopeReset =>
      'The LoRA, language or reference audio changed, so it started afresh';

  /// en: 'The next segment does not continue from this take'
  String get noCarry => 'The next segment does not continue from this take';

  /// en: 'The segment before was replaced later; this one is unchanged'
  String get changedPrior =>
      'The segment before was replaced later; this one is unchanged';

  /// en: 'Listen across $places'
  String checkSeam({required Object places}) => 'Listen across ${places}';

  /// en: 'Several segments in a row speed up. The next ones do not continue from here; please listen'
  String get accelerating =>
      'Several segments in a row speed up. The next ones do not continue from here; please listen';

  /// en: 'Speeding up'
  String get acceleratingShort => 'Speeding up';

  /// en: 'Check the join'
  String get seamShort => 'Check the join';

  /// en: 'May be cut off'
  String get cutOff => 'May be cut off';

  /// en: 'This segment has $chars characters; the engine takes $limit at a time. Split it'
  String overLimit({required Object chars, required Object limit}) =>
      'This segment has ${chars} characters; the engine takes ${limit} at a time. Split it';

  /// en: 'Too long'
  String get overShort => 'Too long';

  /// en: 'The reference audio and text exceed the model’s context length. Use shorter reference audio, or split into shorter segments'
  String get contextFull =>
      'The reference audio and text exceed the model’s context length. Use shorter reference audio, or split into shorter segments';

  /// en: 'Export dubbing'
  String get exportTitle => 'Export dubbing';

  /// en: '(one) {$n segment, about $time} (other) {$n segments, about $time}'
  String exportSummary({required num n, required Object time}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(
        n,
        one: '${n} segment, about ${time}',
        other: '${n} segments, about ${time}',
      );

  /// en: 'One complete track'
  String get exportTrack => 'One complete track';

  /// en: 'mix.wav, 48 kHz mono'
  String get exportTrackNote => 'mix.wav, 48 kHz mono';

  /// en: 'One caption file'
  String get exportCaptions => 'One caption file';

  /// en: 'mix.srt, timed to the track'
  String get exportCaptionsNote => 'mix.srt, timed to the track';

  /// en: 'Each segment and caption'
  String get exportParts => 'Each segment and caption';

  /// en: 'Named by order and role'
  String get exportPartsNote => 'Named by order and role';

  /// en: 'The caption boundaries of segment $list are estimated. Listen to them after exporting.'
  String exportEstimated({required Object list}) =>
      'The caption boundaries of segment ${list} are estimated. Listen to them after exporting.';

  /// en: 'The caption boundaries of segment $list and others, $n in all, are estimated. Listen to them after exporting.'
  String exportEstimatedMore({required Object list, required Object n}) =>
      'The caption boundaries of segment ${list} and others, ${n} in all, are estimated. Listen to them after exporting.';

  /// en: 'View segment'
  String get goSee => 'View segment';

  /// en: 'Every export goes into a new folder'
  String get exportNewFolder => 'Every export goes into a new folder';

  /// en: 'Exporting'
  String get exporting => 'Exporting';

  /// en: 'Exported'
  String get exported => 'Exported';

  /// en: 'Open folder'
  String get openFolder => 'Open folder';

  /// en: 'Back to segments'
  String get toSegments => 'Back to segments';

  /// en: 'Review'
  String get qcTitle => 'Review';

  /// en: '$n checked, $bad with doubts'
  String qcSummary({required Object n, required Object bad}) =>
      '${n} checked, ${bad} with doubts';

  /// en: '$n files checked, $bad with doubts'
  String qcFolderSummary({required Object n, required Object bad}) =>
      '${n} files checked, ${bad} with doubts';

  /// en: 'Not checked yet'
  String get qcIdle => 'Not checked yet';

  /// en: 'Check the audio for problems'
  String get qcEmptyTitle => 'Check the audio for problems';

  /// en: 'Checks loudness, pauses, clipping, tempo and pitch. With the dubbing review model it also finds missing, extra and misread words, and suggests where to split captions.'
  String get qcEmpty =>
      'Checks loudness, pauses, clipping, tempo and pitch. With the dubbing review model it also finds missing, extra and misread words, and suggests where to split captions.';

  /// en: 'No audio to check yet'
  String get qcNoRecordings => 'No audio to check yet';

  /// en: 'No doubts found'
  String get qcNoDoubts => 'No doubts found';

  /// en: 'Settings'
  String get qcSettings => 'Settings';

  /// en: 'Review settings'
  String get qcSettingsTitle => 'Review settings';

  /// en: 'Check'
  String get check => 'Check';

  /// en: 'Check again'
  String get checkAgain => 'Check again';

  /// en: 'Checking'
  String get checking => 'Checking';

  /// en: 'Check another WAV folder'
  String get checkFolder => 'Check another WAV folder';

  /// en: 'Show project report'
  String get projectReport => 'Show project report';

  /// en: 'Select all doubtful segments'
  String get selectSuspects => 'Select all doubtful segments';

  /// en: 'Doubtful'
  String get doubtful => 'Doubtful';

  /// en: 'Play them all'
  String get playAll => 'Play them all';

  /// en: 'Stop'
  String get stopPlaying => 'Stop';

  /// en: '(one) {Redo $n selected} (other) {Redo $n selected}'
  String redoChosen({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(
        n,
        one: 'Redo ${n} selected',
        other: 'Redo ${n} selected',
      );

  /// en: 'Redo'
  String get redoOne => 'Redo';

  /// en: 'Fine'
  String get good => 'Fine';

  /// en: 'Faulty'
  String get bad => 'Faulty';

  /// en: 'Verdict'
  String get verdict => 'Verdict';

  /// en: 'Dismiss'
  String get ignoreShort => 'Dismiss';

  /// en: 'Heard: $text'
  String heard({required Object text}) => 'Heard: ${text}';

  /// en: 'Suggested boundary'
  String get suggestAt => 'Suggested boundary';

  /// en: 'Boundary suggested by the last full check'
  String get suggestBefore => 'Boundary suggested by the last full check';

  /// en: 'reliable'
  String get suggestSure => 'reliable';

  /// en: 'not reliable, listen first'
  String get suggestUnsure => 'not reliable, listen first';

  /// en: 'Whole'
  String get whole => 'Whole';

  /// en: '$n marked: $wrong false alarms, $missed missed. The results are only hints and never change the audio.'
  String labelled({
    required Object n,
    required Object wrong,
    required Object missed,
  }) =>
      '${n} marked: ${wrong} false alarms, ${missed} missed. The results are only hints and never change the audio.';

  /// en: 'The results are only hints and never change the audio.'
  String get qcReference =>
      'The results are only hints and never change the audio.';

  /// en: 'Pitch $hz Hz'
  String pitchValue({required Object hz}) => 'Pitch ${hz} Hz';

  /// en: 'Speaker similarity $n'
  String similarity({required Object n}) => 'Speaker similarity ${n}';

  /// en: 'The audio changed. Please check again'
  String get changedTakes => 'The audio changed. Please check again';

  /// en: 'Pronunciations'
  String get aliases => 'Pronunciations';

  /// en: 'Read this way, a word is no error, for example TTS as “tee tee ess”. Leave the pronunciation empty for a word that is not read.'
  String get aliasesHelp =>
      'Read this way, a word is no error, for example TTS as “tee tee ess”. Leave the pronunciation empty for a word that is not read.';

  /// en: 'In the script'
  String get aliasWord => 'In the script';

  /// en: 'Pronunciation'
  String get aliasReading => 'Pronunciation';

  /// en: 'Add row'
  String get aliasAdd => 'Add row';

  /// en: 'Remove this row'
  String get aliasRemove => 'Remove this row';

  /// en: 'One row has only a pronunciation. Fill in how the script writes it'
  String get aliasNoWord =>
      'One row has only a pronunciation. Fill in how the script writes it';

  /// en: '“$word” is in more than one row. Keep only one'
  String aliasTwice({required Object word}) =>
      '“${word}” is in more than one row. Keep only one';

  /// en: 'The saved pronunciations cannot be read. Enter them again in the check’s Settings'
  String get badAliases =>
      'The saved pronunciations cannot be read. Enter them again in the check’s Settings';

  /// en: 'Basic check of $n, $bad with doubts'
  String qcSummaryBasic({required Object n, required Object bad}) =>
      'Basic check of ${n}, ${bad} with doubts';

  /// en: 'Basic check of $n files, $bad with doubts'
  String qcFolderSummaryBasic({required Object n, required Object bad}) =>
      'Basic check of ${n} files, ${bad} with doubts';

  /// en: 'The basic check found no problems; the words were not checked.'
  String get qcNoDoubtsBasic =>
      'The basic check found no problems; the words were not checked.';

  /// en: 'The basic check found no problems in the other $n; the words were not checked.'
  String qcRestBasic({required Object n}) =>
      'The basic check found no problems in the other ${n}; the words were not checked.';

  /// en: 'No doubts found; the words of $n were not checked.'
  String qcNoDoubtsPart({required Object n}) =>
      'No doubts found; the words of ${n} were not checked.';

  /// en: 'Download the dubbing review model?'
  String get qcPromptTitle => 'Download the dubbing review model?';

  /// en: 'It finds missing, extra and misread words and suggests where to split captions. Only the review needs it, synthesis and export do not.'
  String get qcPrompt =>
      'It finds missing, extra and misread words and suggests where to split captions. Only the review needs it, synthesis and export do not.';

  /// en: '$download download · needs about $disk of free space'
  String qcPromptSize({required Object download, required Object disk}) =>
      '${download} download · needs about ${disk} of free space';

  /// en: 'Not enough disk space, $size more is needed. Free some space to download it later.'
  String qcPromptShort({required Object size}) =>
      'Not enough disk space, ${size} more is needed. Free some space to download it later.';

  /// en: 'Without it, loudness, pauses, clipping, tempo and pitch are still checked. You can download or delete it on the Models page at any time.'
  String get qcPromptNote =>
      'Without it, loudness, pauses, clipping, tempo and pitch are still checked. You can download or delete it on the Models page at any time.';

  /// en: 'Download and check'
  String get qcPromptDownload => 'Download and check';

  /// en: 'Not now'
  String get qcPromptLater => 'Not now';

  /// en: 'Basic check only'
  String get qcBasicOnly => 'Basic check only';

  /// en: 'Missing, extra and misread words and caption boundaries were not checked'
  String get qcNotSpeech =>
      'Missing, extra and misread words and caption boundaries were not checked';

  /// en: 'They need the dubbing review model.'
  String get qcNotSpeechNote => 'They need the dubbing review model.';

  /// en: 'Only the basic check is available'
  String get qcOnlyBasic => 'Only the basic check is available';

  /// en: 'Missing, extra and misread words and caption boundaries need the dubbing review model.'
  String get qcOnlyBasicNote =>
      'Missing, extra and misread words and caption boundaries need the dubbing review model.';

  /// en: 'Download ($size)'
  String qcDownload({required Object size}) => 'Download (${size})';

  /// en: 'Downloading the dubbing review model'
  String get qcDownloading => 'Downloading the dubbing review model';

  /// en: 'the check goes on afterwards'
  String get qcThenCheck => 'the check goes on afterwards';

  /// en: 'The download of the dubbing review model is paused'
  String get qcPaused => 'The download of the dubbing review model is paused';

  /// en: 'The dubbing review model was not installed'
  String get qcDownloadFailed => 'The dubbing review model was not installed';

  /// en: 'The dubbing review model is incomplete or damaged'
  String get qcDamaged => 'The dubbing review model is incomplete or damaged';

  /// en: 'Repair downloads only the damaged file again. Until then only the basic check is available.'
  String get qcDamagedNote =>
      'Repair downloads only the damaged file again. Until then only the basic check is available.';

  /// en: 'Checking the sound $done / $n'
  String qcMeasuring({required Object done, required Object n}) =>
      'Checking the sound ${done} / ${n}';

  /// en: 'Recognizing the words $done / $n'
  String qcRecognizing({required Object done, required Object n}) =>
      'Recognizing the words ${done} / ${n}';

  /// en: 'Aligning the words $done / $n'
  String qcAligning({required Object done, required Object n}) =>
      'Aligning the words ${done} / ${n}';

  /// en: 'You can leave this page; the check goes on.'
  String get qcRunningNote => 'You can leave this page; the check goes on.';

  /// en: 'Stop'
  String get qcStop => 'Stop';

  /// en: 'The check did not finish'
  String get qcFailed => 'The check did not finish';

  /// en: 'The graphics card is out of memory. Stop the engine first, or check on the CPU, which is slower.'
  String get qcOutOfMemory =>
      'The graphics card is out of memory. Stop the engine first, or check on the CPU, which is slower.';

  /// en: 'The chosen graphics card cannot be used. Check on the CPU, which is slower, or choose another device in Settings.'
  String get qcGpuUnavailable =>
      'The chosen graphics card cannot be used. Check on the CPU, which is slower, or choose another device in Settings.';

  /// en: 'The review program stopped unexpectedly. Try again. If it keeps happening, close other programs that use the GPU or a lot of memory. The log has the details.'
  String get qcExited =>
      'The review program stopped unexpectedly. Try again. If it keeps happening, close other programs that use the GPU or a lot of memory. The log has the details.';

  /// en: '$name is missing. Close the app and extract the package again over the existing files.'
  String qcLibraryMissing({required Object name}) =>
      '${name} is missing. Close the app and extract the package again over the existing files.';

  /// en: '$name is damaged or from another version. Close the app and extract the package again over the existing files.'
  String qcLibraryMismatch({required Object name}) =>
      '${name} is damaged or from another version. Close the app and extract the package again over the existing files.';

  /// en: 'Check on the CPU'
  String get qcUseCpu => 'Check on the CPU';

  /// en: 'Stop the engine and check'
  String get qcStopEngines => 'Stop the engine and check';

  /// en: 'Sound, words and caption boundaries will be checked'
  String get qcReady => 'Sound, words and caption boundaries will be checked';

  /// en: 'The dubbing review model is installed.'
  String get qcReadyNote => 'The dubbing review model is installed.';

  /// en: 'Sound, words and caption boundaries were checked'
  String get qcFull => 'Sound, words and caption boundaries were checked';

  /// en: 'The words and caption boundaries of $n were not checked'
  String qcPart({required Object n}) =>
      'The words and caption boundaries of ${n} were not checked';

  /// en: 'Check again to include them.'
  String get qcPartNote => 'Check again to include them.';

  /// en: 'Too long for the review model (over 115 seconds): $n. Shorten the text, generate again and check.'
  String qcPartLong({required Object n}) =>
      'Too long for the review model (over 115 seconds): ${n}. Shorten the text, generate again and check.';

  /// en: 'This recording is longer than 115 seconds. Its words and caption boundaries were not checked.'
  String get qcTooLong =>
      'This recording is longer than 115 seconds. Its words and caption boundaries were not checked.';

  /// en: 'This recording could not be recognized. Its words and caption boundaries were not checked. Check again, or listen to it.'
  String get qcUnread =>
      'This recording could not be recognized. Its words and caption boundaries were not checked. Check again, or listen to it.';

  /// en: 'The graphics driver is missing or too old, so the CPU was used. Install the latest NVIDIA driver.'
  String get qcFellBackDriver =>
      'The graphics driver is missing or too old, so the CPU was used. Install the latest NVIDIA driver.';

  /// en: '$name is missing or damaged, so the CPU was used. Extract the CUDA package again over the existing files.'
  String qcFellBackLibrary({required Object name}) =>
      '${name} is missing or damaged, so the CPU was used. Extract the CUDA package again over the existing files.';

  /// en: 'The graphics card could not be used, so the CPU was used.'
  String get qcFellBackGpu =>
      'The graphics card could not be used, so the CPU was used.';

  /// en: 'Device'
  String get qcDevice => 'Device';

  /// en: 'Auto'
  String get qcDeviceAuto => 'Auto';

  /// en: 'Used to recognize the words. Auto prefers the graphics card and falls back to the CPU.'
  String get qcDeviceHelp =>
      'Used to recognize the words. Auto prefers the graphics card and falls back to the CPU.';

  /// en: 'Long silence'
  String get silence => 'Long silence';

  /// en: 'Possible clipping'
  String get clip => 'Possible clipping';

  /// en: 'Possible abrupt ending'
  String get tail => 'Possible abrupt ending';

  /// en: 'Possible noise'
  String get noise => 'Possible noise';

  /// en: 'Possible breath'
  String get breath => 'Possible breath';

  /// en: 'Possible tonal bed'
  String get music => 'Possible tonal bed';

  /// en: 'Short or silent'
  String get short => 'Short or silent';

  /// en: 'Possible reverb'
  String get reverb => 'Possible reverb';

  /// en: 'Duplicate audio'
  String get same => 'Duplicate audio';

  /// en: 'Possible omission'
  String get omission => 'Possible omission';

  /// en: 'Possible repetition'
  String get repeat => 'Possible repetition';

  /// en: 'Unexpected words'
  String get extra => 'Unexpected words';

  /// en: 'Possible misreading'
  String get substitution => 'Possible misreading';

  /// en: 'Consecutive recognition differences'
  String get asrRun => 'Consecutive recognition differences';

  /// en: 'Speeding up'
  String get faster => 'Speeding up';

  /// en: 'Continuous speaker drift'
  String get drift => 'Continuous speaker drift';

  /// en: 'Speaker differs from the group'
  String get different => 'Speaker differs from the group';

  /// en: 'Loudness outlier'
  String get level => 'Loudness outlier';

  /// en: 'Tempo outlier'
  String get tempo => 'Tempo outlier';

  /// en: 'Note: different pitch'
  String get register => 'Note: different pitch';

  /// en: 'High pitch and loud'
  String get loud => 'High pitch and loud';

  /// en: 'Note: narrow pitch range'
  String get narrow => 'Note: narrow pitch range';

  /// en: '$name: $value $unit (group median $median $unit)'
  String versusGroup({
    required Object name,
    required Object value,
    required Object unit,
    required Object median,
  }) => '${name}: ${value} ${unit} (group median ${median} ${unit})';
}

// Path: engines.problem
class Translations$engines$problem$en {
  Translations$engines$problem$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'The engine did not start'
  String get title => 'The engine did not start';

  /// en: 'Download'
  String get download => 'Download';

  /// en: 'Choose an existing file'
  String get chooseFile => 'Choose an existing file';

  /// en: 'The model is installed. You can start the engine now.'
  String get modelReady =>
      'The model is installed. You can start the engine now.';

  /// en: 'Open the Models page'
  String get openModels => 'Open the Models page';

  /// en: 'Use Q8_0, which needs less memory'
  String get smallerPrecision => 'Use Q8_0, which needs less memory';

  /// en: 'Use the CPU'
  String get useCpu => 'Use the CPU';

  /// en: 'Open the driver download page'
  String get openDrivers => 'Open the driver download page';

  /// en: 'Set the device to Auto'
  String get autoDevice => 'Set the device to Auto';

  /// en: 'Restore the default precision and start'
  String get defaultPrecision => 'Restore the default precision and start';

  /// en: 'Start the engine again'
  String get startAgain => 'Start the engine again';

  /// en: 'Open program folder'
  String get openFolder => 'Open program folder';

  /// en: 'Open engine folder'
  String get openEngineFolder => 'Open engine folder';
}

// Path: history.fields
class Translations$history$fields$en {
  Translations$history$fields$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Seed'
  String get seed => 'Seed';

  /// en: 'Language'
  String get language => 'Language';

  /// en: 'Engine message'
  String get warning => 'Engine message';

  /// en: 'Parts'
  String get chunks => 'Parts';
}

/// The flat map containing all translations for locale <en>.
/// Only for edge cases! For simple maps, use the map function of this library.
///
/// The Dart AOT compiler has issues with very large switch statements,
/// so the map is split into smaller functions (512 entries each).
extension on Translations {
  dynamic _flatMapFunction(String path) {
    return switch (path) {
          'common.cancel' => 'Cancel',
          'common.delete' => 'Delete',
          'common.apply' => 'Apply',
          'common.save' => 'Save',
          'common.undo' => 'Undo',
          'common.off' => 'Off',
          'common.play' => 'Play',
          'common.pause' => 'Pause',
          'common.refresh' => 'Refresh',
          'common.copyAll' => 'Copy all',
          'common.restoreDefault' => 'Restore default',
          'common.rescan' => 'Rescan',
          'common.startEngine' => 'Start engine',
          'common.engine' => 'Engine',
          'common.address' => 'Address',
          'common.running' => 'Running',
          'common.failed' => 'Failed',
          'common.stopped' => 'Stopped',
          'common.shared' => 'Shared',
          'common.noLogs' => 'No logs yet',
          'common.refreshFailed' => ({
            required Object error,
          }) => 'Refresh failed: ${error}',
          'common.listSeparator' => ', ',
          'common.colon' => ': ',
          'common.advanced' => 'Advanced',
          'common.stop' => 'Stop',
          'common.more' => 'More',
          'frost.retry' => 'Retry',
          'frost.retryAfter' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('en'))(
                  n,
                  one: 'Retry in ${n} second',
                  other: 'Retry in ${n} seconds',
                ),
          'frost.error' => 'Something went wrong',
          'frost.errorDetails' => 'Error details',
          'frost.copyDetails' => 'Copy details',
          'frost.copied' => 'Copied',
          'frost.loading' => 'Loading',
          'frost.actionSucceeded' => 'Done',
          'frost.actionFailed' => 'Action failed',
          'frost.loadFailed' => 'Failed to load',
          'frost.noMoreItems' => 'No more items',
          'frost.noItems' => 'Nothing here yet',
          'frost.pullToRefresh' => 'Pull to refresh',
          'frost.releaseToRefresh' => 'Release to refresh',
          'frost.refreshing' => 'Refreshing',
          'frost.refreshComplete' => 'Refreshed',
          'frost.refreshFailed' => 'Refresh failed',
          'frost.previous' => 'Previous',
          'frost.next' => 'Next',
          'frost.back' => 'Back',
          'frost.more' => 'More',
          'frost.expandNavigation' => 'Expand navigation',
          'frost.collapseNavigation' => 'Collapse navigation',
          'frost.navigationItems' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('en'))(
                  n,
                  one: '${n} item',
                  other: '${n} items',
                ),
          'frost.navigationSeparator' => ', ',
          'frost.clearText' => 'Clear text',
          'frost.search' => 'Search',
          'frost.noResults' => ({
            required Object query,
          }) => 'No results for “${query}”',
          'frost.clearSearch' => 'Clear search',
          'frost.dismiss' => 'Dismiss',
          'frost.expandText' => 'Show more',
          'frost.collapseText' => 'Show less',
          'frost.showAll' => 'All',
          'frost.copy' => 'Copy',
          'frost.clearAll' => 'Reset',
          'frost.showPassword' => 'Show password',
          'frost.hidePassword' => 'Hide password',
          'frost.chooseDate' => 'Choose date',
          'frost.chooseTime' => 'Choose time',
          'frost.increment' => 'Increase',
          'frost.decrement' => 'Decrease',
          'frost.reorderHandle' => 'Drag to reorder',
          'frost.sortAscending' => 'Ascending',
          'frost.sortDescending' => 'Descending',
          'frost.loop' => 'Loop',
          'frost.mute' => 'Mute',
          'frost.unmute' => 'Unmute',
          'frost.fullscreen' => 'Full screen',
          'frost.exitFullscreen' => 'Exit full screen',
          'frost.minimize' => 'Minimize',
          'frost.maximize' => 'Maximize',
          'frost.restore' => 'Restore',
          'frost.close' => 'Close',
          'frost.clear' => 'Clear',
          'frost.choose' => 'Choose',
          'frost.showInFolder' => 'Show in folder',
          'frost.selectedCount' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('en'))(
                  n,
                  one: '${n} selected',
                  other: '${n} selected',
                ),
          'frost.pageOf' => ({
            required Object page,
            required Object total,
          }) => 'Page ${page} of ${total}',
          'frost.selectAll' => 'Select all',
          'frost.done' => 'Done',
          'frost.taskQueued' => 'Queued',
          'frost.taskRunning' => 'In progress',
          'frost.taskPaused' => 'Paused',
          'frost.taskCompleted' => 'Completed',
          'frost.taskCancelled' => 'Cancelled',
          'frost.remove' => 'Remove',
          'frost.seek' => 'Playback position',
          'frost.live' => 'Live',
          'frost.showReplies' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('en'))(
                  n,
                  one: 'Show ${n} reply',
                  other: 'Show ${n} replies',
                ),
          'app.synthesis' => 'Synthesis',
          'app.engines' => 'Engines',
          'app.library' => 'LoRA / Reference audio',
          'app.jianying' => 'Jianying',
          'app.history' => 'History',
          'app.settings' => 'Settings',
          'app.logs' => 'Logs',
          'app.starting' => 'Starting',
          'app.startupFailed' => ({
            required Object error,
          }) => 'Startup failed: ${error}',
          'app.gateway' => 'Local gateway',
          'app.engineFailed' => ({
            required Object name,
          }) => '${name} did not start',
          'app.engineLoading' => ({required Object name}) => 'Loading ${name}',
          'app.engineOnCpu' => ({
            required Object name,
          }) => '${name} cannot use the graphics card',
          'app.gatewayFailed' => 'The local gateway did not start',
          'logs.source' => 'Log source',
          'logs.all' => 'All',
          'logs.engines' => 'Engines',
          'logs.copied' => 'Logs copied',
          'synthesis.noEngines' => 'No engines available',
          'synthesis.noEnginesHint' => 'Some program files may be missing. Extract the complete package again, then open TTS Studio.',
          'synthesis.goToEngines' => 'Go to Engines',
          'synthesis.queued' => ({required Object count}) => '${count} queued',
          'synthesis.engineSettings' => 'Engine settings',
          'synthesis.recent' => 'Recent',
          'synthesis.recentEmpty' => 'Generated audio appears here',
          'synthesis.engineNotReady' => 'The engine is not running',
          'synthesis.enterText' => 'Enter the text to speak first',
          'synthesis.overLimit' =>
            ({
              required num n,
            }) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(
              n,
              one:
                  'At most ${n} character. Shorten the text or generate it in parts.',
              other:
                  'At most ${n} characters. Shorten the text or generate it in parts.',
            ),
          'synthesis.completeParams' => ({
            required Object names,
          }) => 'Fill in the required parameters: ${names}',
          'synthesis.generationFailed' => 'Generation failed',
          'synthesis.textPlaceholder' => 'Enter the text to speak',
          'synthesis.characters' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('en'))(
                  n,
                  one: '${n} char',
                  other: '${n} chars',
                ),
          'synthesis.clearText' => 'Clear',
          'synthesis.cancelling' => 'Cancelling',
          'synthesis.generate' => 'Generate',
          'synthesis.elapsed' => ({
            required Object time,
          }) => 'Generating ${time}',
          'synthesis.loadingModel' => ({
            required Object time,
          }) => 'Loading the model ${time}',
          'synthesis.allResults' => 'Show all',
          'synthesis.firstLoad' => 'The first time can take a few minutes',
          'synthesis.generating' => 'Generating',
          'params.unsupportedReference' => 'This engine version cannot use reference audio together with a LoRA',
          'params.incompatible' => ({
            required Object fields,
          }) => 'These settings no longer work. Choose them again: ${fields}',
          'params.title' => 'Parameters',
          'params.refresh' => 'Refresh parameters, LoRAs and reference audio',
          'params.refreshed' => 'Parameters refreshed',
          'params.resetAll' => 'Restore defaults',
          'params.allReset' => 'All parameters reset to defaults',
          'params.waiting' =>
            'This engine shows its parameters once it is running',
          'params.waitingHint' => 'Generate starts it for you.',
          'params.none' => 'This engine has no adjustable parameters',
          'params.presets' => 'Presets',
          'params.applyPreset' => 'Apply preset',
          'params.presetApplied' => ({
            required Object name,
          }) => 'Applied preset “${name}”',
          'params.deletePreset' => 'Delete preset',
          'params.presetDeleted' => ({
            required Object name,
          }) => 'Deleted preset “${name}”',
          'params.saveAsPreset' => 'Save current parameters as preset',
          'params.savePreset' => 'Save preset',
          'params.presetName' => 'Preset name',
          'params.presetUpdated' => ({
            required Object name,
          }) => 'Updated preset “${name}”',
          'params.presetSaved' => ({
            required Object name,
          }) => 'Saved preset “${name}”',
          'params.advanced' => ({
            required Object count,
          }) => 'Advanced parameters · ${count}',
          'params.resetOne' => 'Restore default',
          'params.autoOn' => 'The engine decides. Click to set it yourself.',
          'params.autoOff' => 'Let the engine decide',
          'params.random' => 'Random',
          'params.auto' => 'Auto',
          'params.preview' => 'Preview',
          'params.chooseFolder' => 'Choose a folder',
          'params.chooseFile' => 'Choose a file',
          'params.noAsset' => 'None',
          'params.notInLibrary' => 'Not imported',
          'params.noReferences' =>
            'No reference audio yet. Import some with the button beside this.',
          'params.noAssets' => 'None imported yet',
          'params.required' => 'Required',
          'params.tooSmall' => ({
            required Object min,
          }) => 'Must be at least ${min}',
          'params.tooLarge' => ({
            required Object max,
          }) => 'Must be at most ${max}',
          'params.notNumber' => 'Enter a number',
          'params.chooseAgain' => 'Choose again',
          'params.chooseRecording' => 'Import reference audio',
          'engines.notStarted' => 'Not started',
          'engines.starting' => 'Starting',
          'engines.generating' => 'Generating',
          'engines.ready' => 'Ready',
          'engines.stopping' => 'Stopping',
          'engines.stopBusyTitle' => 'Stop an engine that is in use?',
          'engines.stopBusyMessage' => ({
            required Object names,
          }) => '${names}: generating or has queued requests. The limit on running engines has been reached, so starting this engine stops it and cancels those requests.',
          'engines.stopAndStart' => 'Stop and start',
          'engines.rescanned' => 'Engine folders rescanned',
          'engines.scanProblems' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('en'))(
                  n,
                  one: '${n} engine folder could not be read',
                  other: '${n} engine folders could not be read',
                ),
          'engines.title' => ({required Object count}) => 'Engines · ${count}',
          'engines.listFailed' => ({
            required Object error,
          }) => 'Could not read the engine list: ${error}',
          'engines.reading' => 'Reading engines',
          'engines.noneFound' => 'No engines found',
          'engines.noneFoundHint' => 'Some program files may be missing. Extract the complete package again. Engines you add yourself go into the engines folder, one subfolder each.',
          'engines.select' => 'Select an engine',
          'engines.launchSettings' => 'Startup settings',
          'engines.restartToApply' => 'Changes apply after the engine restarts',
          'engines.process' => 'Process',
          'engines.weightPrecision' => 'Weight precision',
          'engines.pluginFolder' => 'Engine folder',
          'engines.homepage' => 'Homepage',
          'engines.restart' => 'Restart',
          'engines.stop' => 'Stop',
          'engines.start' => 'Start engine',
          'engines.runMode' => 'How it runs',
          'engines.mode' => 'Mode',
          'engines.managed' => 'Run by TTS Studio',
          'engines.external' => 'Connect to a service elsewhere',
          'engines.managedHint' =>
            'TTS Studio starts and stops it, and ends it when you exit.',
          'engines.externalHint' => 'Connects to a service with the same interface that is already running.',
          'engines.serviceUrl' => 'Service URL',
          'engines.autoStart' => 'Start with TTS Studio',
          'engines.onDemand' => 'Start on request',
          'engines.onDemandHint' => 'At the limit of running engines the request fails instead of stopping another engine.',
          'engines.log' => 'Engine log',
          'engines.problem.title' => 'The engine did not start',
          'engines.problem.download' => 'Download',
          'engines.problem.chooseFile' => 'Choose an existing file',
          'engines.problem.modelReady' =>
            'The model is installed. You can start the engine now.',
          'engines.problem.openModels' => 'Open the Models page',
          'engines.problem.smallerPrecision' =>
            'Use Q8_0, which needs less memory',
          'engines.problem.useCpu' => 'Use the CPU',
          'engines.problem.openDrivers' => 'Open the driver download page',
          'engines.problem.autoDevice' => 'Set the device to Auto',
          'engines.problem.defaultPrecision' =>
            'Restore the default precision and start',
          'engines.problem.startAgain' => 'Start the engine again',
          'engines.problem.openFolder' => 'Open program folder',
          'engines.problem.openEngineFolder' => 'Open engine folder',
          'engines.scanProblemsHint' => 'They lack files or have invalid content and were skipped. The log has the details.',
          'engines.runtimeInfo' => 'Runtime',
          'library.kindReference' => 'Reference audio',
          'library.kindSpeakerEmbedding' => 'Speaker embedding',
          'library.kindGptCondition' => 'Condition vector',
          'library.unspecified' => 'Automatic',
          'library.chinese' => 'Chinese',
          'library.japanese' => 'Japanese',
          'library.english' => 'English',
          'library.korean' => 'Korean',
          'library.german' => 'German',
          'library.french' => 'French',
          'library.russian' => 'Russian',
          'library.portuguese' => 'Portuguese',
          'library.spanish' => 'Spanish',
          'library.italian' => 'Italian',
          'library.importReference' => 'Import reference audio',
          'library.importTitle' => 'Import reference audio',
          'library.type' => 'Type',
          'library.allTypes' => 'All types',
          'library.allEngines' => 'All engines',
          'library.openFolder' => 'Open folder',
          'library.import' => 'Import',
          'library.readFailed' => ({
            required Object error,
          }) => 'The LoRA / reference audio folder cannot be read. ${error}',
          'library.reading' => 'Reading LoRA / reference audio',
          'library.empty' => 'No LoRA models or reference audio yet',
          'library.emptyHint' => 'Choose Import, or drop a LoRA folder, a LoRA file or an audio file here.',
          'library.unreadable' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('en'))(
                  n,
                  one: '${n} folder could not be read',
                  other: '${n} folders could not be read',
                ),
          'library.noMatches' => 'Nothing matches the filters',
          'library.deleted' => ({required Object name}) => 'Deleted “${name}”',
          'library.openInExplorer' => 'Open in File Explorer',
          'library.imported' => ({
            required Object name,
          }) => 'Imported “${name}”',
          'library.name' => 'Name',
          'library.referenceText' => 'Reference text',
          'library.referenceTextHelp' => 'Word for word what the audio says, or empty. Best left empty to synthesize another language.',
          'library.language' => 'Language',
          'library.unreadableHint' => 'Their content is incomplete, so they were skipped. The log has the details.',
          'library.nameRequired' => 'Enter a name',
          'library.recordingLength' => ({
            required Object seconds,
          }) => '${seconds} s long',
          'library.recordingLong' => ({
            required Object seconds,
            required Object kept,
          }) => 'The reference audio is ${seconds} s long; 3–15 s work best. The first ${kept} s are selected; you can choose another part.',
          'library.recordingShort' => ({
            required Object seconds,
          }) => 'The reference audio is only ${seconds} s long; 3–15 s work best.',
          'library.readingRecording' => 'Reading the reference audio',
          'library.selectedLength' => ({
            required Object seconds,
          }) => '${seconds} s selected',
          'library.dropRelease' => 'Release to import',
          'library.dropUnsupported' => ({
            required Object weights,
            required Object formats,
          }) => 'This file cannot be used. Drop a LoRA folder, a LoRA file (${weights}) or an audio file (${formats}).',
          'library.chooseAnother' => 'Choose another',
          'library.kindLora' => 'LoRA models',
          'library.deleteTitle' => ({
            required Object name,
          }) => 'Delete “${name}”?',
          'library.deleteMessage' =>
            'Only the copy in the app is deleted. The original files stay.',
          'models.title' => 'Models',
          'models.reading' => 'Checking models',
          'models.readFailed' => ({
            required Object error,
          }) => 'Could not check the models: ${error}',
          'models.source' => 'Download from',
          'models.sourceAuto' => 'Automatic',
          'models.sourceAutoHint' =>
            'ModelScope first, the other one when it cannot be reached',
          'models.size' => ({
            required Object download,
            required Object disk,
          }) => '${download} download · needs ${disk} of free space to install',
          'models.installedSize' => ({required Object size}) => 'Takes ${size}',
          'models.install' => 'Download and install',
          'models.resume' => 'Resume',
          'models.pause' => 'Pause',
          'models.cancel' => 'Cancel installation',
          'models.keepInstalling' => 'Keep installing',
          'models.cancelTitle' => 'Cancel the installation?',
          'models.cancelMessage' => ({
            required Object size,
          }) => 'The ${size} downloaded so far will be deleted. To continue later, choose Pause instead.',
          'models.retry' => 'Retry',
          'models.use' => 'Use',
          'models.inUse' => 'In use',
          'models.ready' => 'Installed',
          'models.usedRestart' => ({
            required Object name,
          }) => 'Now using ${name}, once the engine is restarted',
          'models.installed' => ({
            required Object name,
          }) => '${name} is installed',
          'models.queued' => 'Waiting for the model before it',
          'models.downloading' => ({
            required Object source,
          }) => 'Downloading from ${source}',
          'models.connecting' => 'Connecting to the download source',
          'models.speed' => ({required Object speed}) => '${speed}/s',
          'models.timeLeft' => ({required Object n}) => '${n} min left',
          'models.verifying' => 'Checking the downloaded file',
          'models.converting' => 'Converting to a usable model',
          'models.checking' => 'Checking the result',
          'models.paused' => 'Paused',
          'models.damaged' => 'The file is incomplete or damaged',
          'models.damagedHint' =>
            'Delete or move it in its folder, then install again.',
          'models.showFile' => 'Show in folder',
          'models.existing' => 'Use a model file you have',
          'models.existingHint' => 'GGUF format',
          'models.chooseFile' => 'Choose file',
          'models.current' => ({required Object name}) => 'In use: ${name}',
          'models.yourFile' => 'Using the file you chose',
          'models.useDownloaded' => 'Use the downloaded one',
          'models.chooseExisting' => 'Choose an existing model file',
          'models.userFile' => ({
            required Object name,
          }) => '${name} (your file)',
          'models.speechGroup' => 'Optional: dubbing review · only the review needs it, synthesis does not',
          'models.speechName' => 'Dubbing review model',
          'models.speechInstalled' => 'The dubbing review model is installed',
          'models.repair' => 'Repair',
          'models.repairHint' =>
            'Repair downloads only the damaged file again.',
          'models.deleteSpeechTitle' => 'Delete the dubbing review model?',
          'models.deleteSpeechMessage' => ({
            required Object size,
          }) => 'This frees ${size}. Reviews then only do the basic check; existing reports, marks and caption boundaries in use are kept.',
          'problem.cancelled' => 'Cancelled.',
          'problem.notFound' => ({
            required Object detail,
          }) => 'File or folder not found: ${detail}. It may have been moved or deleted; choose it again.',
          'problem.permissionDenied' => ({
            required Object detail,
          }) => 'Windows denied access: ${detail}. Choose another place, or check the folder\'s permissions.',
          'problem.diskFull' => ({
            required Object needed,
            required Object available,
          }) => 'Not enough disk space: ${needed} needed, ${available} free. Free some space, then continue.',
          'problem.diskFullPlain' =>
            'Not enough disk space. Free some space and try again.',
          'problem.network' => 'No download source can be reached. Check your connection, then choose Resume; what was downloaded is kept. You can also pick another source on the Models page.',
          'problem.sourceChanged' => ({
            required Object detail,
          }) => '${detail} was changed or removed at the download source. Pick another source, or update TTS Studio.',
          'problem.hashMismatch' => ({
            required Object detail,
          }) => '${detail} did not match its checksum and was discarded. Try again; if it keeps failing, pick another source.',
          'problem.modelFileExists' => ({
            required Object detail,
          }) => 'There already is a file with this name: ${detail}. Move or rename it first, so it is not overwritten.',
          'problem.converterMissing' => ({
            required Object detail,
          }) => 'The converter is missing: ${detail}. Extract the complete package again.',
          'problem.conversionFailed' => ({
            required Object detail,
          }) => 'The model could not be converted: ${detail}. Try again; if it keeps failing, cancel the installation and download again.',
          'problem.notAModel' => ({
            required Object detail,
          }) => '${detail} is not a GGUF model file. Choose a .gguf model, or download one on the Models page.',
          'problem.foreignModel' => ({
            required Object detail,
          }) => '${detail} was made for another program and does not work here. Choose a model downloaded by TTS Studio.',
          'problem.incompleteModel' => ({
            required Object detail,
          }) => '${detail} is incomplete; it may not have finished downloading. Download it again.',
          'problem.wrongEngine' => ({
            required Object detail,
          }) => 'This model belongs to another engine: ${detail}. Choose it under that engine.',
          'problem.unusableVariant' => ({
            required Object detail,
          }) => 'This version of the model is not supported: ${detail}. Install one that the Models page lists.',
          'problem.missingFile' => ({
            required Object detail,
          }) => '${detail} is missing. Choose the complete folder the training software saved.',
          'problem.missingSpeakerEmbedding' => 'The speaker embedding is missing. It can be computed again from the reference audio used for training.',
          'problem.damagedFile' => ({
            required Object detail,
          }) => '${detail} is damaged or incomplete. Use another checkpoint, or copy it again.',
          'problem.incompleteCheckpoint' => ({
            required Object detail,
          }) => 'This checkpoint was not saved completely (${detail}); training may have been interrupted. Choose another one.',
          'problem.fullModel' => 'This is a complete fine-tuned model, which is not supported. Train a LoRA to import it.',
          'problem.baseModelFolder' => 'This is a base model, not a training result. Choose the folder your training was saved in.',
          'problem.unsupportedVersion' => ({
            required Object detail,
          }) => 'It was trained on ${detail}, which TTS Studio does not support. Train on a supported model instead.',
          'problem.unknownLora' => ({
            required Object detail,
          }) => 'Unsupported LoRA model: ${detail}. LoRAs of Qwen3-TTS, IndexTTS and Irodori-TTS are supported.',
          'problem.notTrainingResult' => ({
            required Object detail,
          }) => 'No training result was recognized here: ${detail}. Choose the folder your training software saves to, or the one above it.',
          'problem.baseMismatch' => ({
            required Object detail,
          }) => 'The base model does not match: by its files, this belongs to ${detail}. Choose that model.',
          'problem.structureMismatch' => ({
            required Object detail,
          }) => 'The files do not have the structure of ${detail}. Choose the model that was used for training.',
          'problem.invalidConfig' => ({
            required Object detail,
          }) => 'The configuration has a problem: ${detail}. Use another checkpoint, or copy the whole folder again.',
          'problem.invalidScale' => ({
            required Object detail,
          }) => 'The LoRA scale must be between 0 and ${detail}.',
          'problem.unsupportedPytorchFile' => ({
            required Object detail,
          }) => 'This kind of PyTorch file cannot be read: ${detail}. Save it as safetensors in the training software, or use another checkpoint.',
          'problem.trainingStateFile' => ({
            required Object detail,
          }) => '${detail} holds a full training state and cannot be imported. Choose the saved LoRA folder, or export the LoRA on its own in the training software.',
          'problem.notALora' => ({
            required Object detail,
          }) => '${detail} holds no LoRA weights. Choose the LoRA folder or file your training software saved.',
          'problem.speakerFailed' => ({
            required Object detail,
          }) => 'The speaker embedding could not be computed: ${detail}. Try again. If it keeps failing, the log has the details.',
          'problem.unsafePytorchFile' => ({
            required Object detail,
          }) => '${detail} holds more than weights; none of it was run. Get the file again from a source you trust, or ask its author for safetensors.',
          'problem.checkRunning' =>
            'A review is in progress. Wait until it is done, or stop it first.',
          'problem.modelNotInstalled' => ({
            required Object detail,
          }) => 'This model is not installed yet; there is no file ${detail}. Download it, or choose a model file you already have.',
          'problem.outOfMemory' => 'The graphics card is out of memory. Close other programs that use it and try again, or switch to settings that need less memory.',
          'problem.driverMissing' => 'The driver of your NVIDIA graphics card is not installed, so the engine cannot use the card and runs on the CPU or not at all. Install the NVIDIA driver, then start the engine again.',
          'problem.driverOutdated' => 'The graphics driver is too old, so the engine cannot use the graphics card and runs on the CPU or not at all. Update the NVIDIA driver, then start the engine again.',
          'problem.gpuUnavailable' => 'The engine cannot use the graphics card chosen in its settings. Set the device to Auto; without a usable NVIDIA card it runs on the CPU, which is slower.',
          'problem.gpuUnusable' => 'The engine cannot use your NVIDIA graphics card and is running on the CPU, which is slower. Update the NVIDIA driver, restart the computer, then start the engine again.',
          'problem.gpuUnsupported' => 'The engine does not support this NVIDIA graphics card and can only use the CPU, which is slower. It needs a GTX 16 or RTX 20 series card or newer.',
          'problem.cudaLibraryMissing' => ({
            required Object detail,
          }) => 'Program files are incomplete: ${detail} is missing, so the engine cannot use the graphics card and runs on the CPU or not at all. Quit TTS Studio and extract the CUDA package into its folder again, replacing the existing files. If it happens again, add the folder to the antivirus exclusions.',
          'problem.cudaLibraryMismatch' => ({
            required Object detail,
          }) => '${detail} is damaged or from another version, so the engine cannot use the graphics card and runs on the CPU or not at all. Quit TTS Studio and extract the CUDA package into its folder again, replacing the existing files.',
          'problem.engineLibraryMissing' => ({
            required Object detail,
          }) => 'Program files are incomplete: ${detail} is missing, so the engine cannot start. Quit TTS Studio and extract the package into its folder again, replacing the existing files. If it happens again, add the folder to the antivirus exclusions.',
          'problem.engineLibraryMismatch' => ({
            required Object detail,
          }) => '${detail} is damaged or from another version, so the engine cannot start. Quit TTS Studio and extract the package into its folder again, replacing the existing files.',
          'problem.precisionUnsupported' => 'This graphics card does not support the chosen precision (BF16 and TF32 need an RTX 30 series card or newer). Restore the default precision and start again.',
          'problem.baseModelMismatch' => ({
            required Object detail,
          }) => 'The base model does not match: the selected LoRA, condition vector or speaker embedding was trained on ${detail}. Switch the engine to that base model on the Models page, or choose another one.',
          'problem.baseModelMismatchPlain' => 'The base model does not match: the selected LoRA, condition vector or speaker embedding was trained on a different one. Switch to the matching base model on the Models page, or choose another one.',
          'problem.portInUse' => ({
            required Object detail,
          }) => 'Port in use: ${detail} is taken by another program or reserved by Windows. Use another port, or close that program and try again.',
          'problem.other' => 'That did not work. Try again. If it keeps failing, open Logs at the bottom left for the details.',
          'problem.engineSdkMissing' => ({
            required Object detail,
          }) => 'This engine lacks tts_studio_engine.py. Copy it from the sdk/python folder of TTS Studio Tools to the engine\'s folder ${detail}, then start the engine again.',
          'problem.engineMissing' => 'Program files are incomplete: an engine is missing, possibly removed by antivirus software. Extract the package again. If it happens again, add the program folder to the antivirus exclusions.',
          'problem.engineExited' => 'The engine stopped unexpectedly. Try again. If it keeps happening, close other programs that use the GPU or a lot of memory. The log has the details.',
          'problem.engineTimeout' => 'The engine did not start in time. Try again. If it keeps happening, close other programs that use the GPU or a lot of memory.',
          'problem.engineUnreachable' => 'The service at the address you entered cannot be reached. Make sure it is running and check the address on the Engines page.',
          'problem.audioUnsupported' => 'This audio format is not supported. Convert it to MP3, M4A or WAV and choose it again.',
          'problem.audioUnreadable' => 'This file cannot be read and may be damaged. Choose another audio file.',
          'problem.audioTooShort' => 'This audio is shorter than 0.1 seconds. Choose the complete reference audio.',
          'training.fromProject' => 'Import LoRA folder',
          'training.fromFile' =>
            'Import LoRA file (.zip / .safetensors / .bin / .pt)',
          'training.chooseProject' => 'Choose the LoRA folder',
          'training.chooseFile' => 'Choose the LoRA file',
          'training.titleBoth' => 'Import LoRA models / condition vectors',
          'training.titleLora' => 'Import LoRA models',
          'training.titleCondition' => 'Import condition vectors',
          'training.titleSpeaker' => 'Import speaker embeddings',
          'training.scanning' => 'Reading the chosen files',
          'training.scanningHint' =>
            'Files are only read; the project is not changed.',
          'training.empty' => 'No LoRA models or condition vectors found',
          'training.emptyHint' => 'LoRAs of Irodori-TTS and Qwen3-TTS, and LoRAs and condition vectors of IndexTTS are supported. Complete fine-tuned models are not. Choose the output folder of your training.',
          'training.chooseAgain' => 'Choose another folder',
          'training.unreadable' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('en'))(
                  n,
                  one: '${n} folder could not be opened and was skipped',
                  other: '${n} folders could not be opened and were skipped',
                ),
          'training.hint' =>
            'You can select several and compare them after importing.',
          'training.selected' => ({required Object n}) => '${n} selected',
          'training.finalStage' => 'final',
          'training.saved' => 'saved version',
          'training.best' => 'best',
          'training.bestStep' => ({required Object n}) => 'best, step ${n}',
          'training.step' => ({required Object n}) => 'step ${n}',
          'training.epoch' => ({required Object n}) => 'epoch ${n}',
          'training.kindLora' => 'LoRA model',
          'training.kindSpeaker' => 'speaker embedding',
          'training.kindCondition' => 'condition vector',
          'training.base' => 'Base model',
          'training.baseQuestion' => 'Base model used for training',
          'training.baseUnknown' => 'The files do not say which base model was used for training. Choose it.',
          'training.chooseBase' => 'Choose base model',
          'training.evidenceConfig' => 'from the training configuration',
          'training.evidenceRecord' => 'from the record saved with it',
          'training.evidenceTensors' => 'from the structure of the weights',
          'training.evidenceUser' => 'chosen by you',
          'training.stateImported' => 'Already imported',
          'training.adjust' => 'Adjust',
          'training.adjustTitle' => ({
            required Object name,
          }) => 'Adjust “${name}”',
          'training.name' => 'Name',
          'training.strength' => 'LoRA scale',
          'training.strengthHelp' => 'Raise it for a closer match, lower it when speech is unclear or distorted.',
          'training.done' => 'Done',
          'training.extract' => 'Compute speaker embedding',
          'training.extractTitle' => ({
            required Object name,
          }) => 'Speaker embedding of “${name}”',
          'training.confirmAudio' =>
            'Make sure this is the reference audio used for training.',
          'training.chooseAudio' => 'The training folder does not tell the reference audio. Choose the one used for training.',
          'training.audio' => 'Reference audio used for training',
          'training.audioHelp' =>
            'Other audio gives a different speaker embedding.',
          'training.notChosen' => 'Not chosen',
          'training.needsBase' => ({
            required Object name,
          }) => 'This needs the base model ${name}. Download it first; you can continue once it is installed.',
          'training.startExtract' => 'Compute',
          'training.extracting' => 'Computing the speaker embedding',
          'training.extracted' => 'Speaker embedding computed',
          'training.hintSingle' => 'The final version is selected. You can select several and compare them after importing.',
          'training.selectAll' => 'Select all',
          'training.selectNone' => 'Select none',
          'training.withConditionFolder' =>
            'Import LoRA / condition vector folder',
          'training.withConditionFile' => 'Import LoRA / condition vector file (.zip / .safetensors / .bin / .pt)',
          'guide.title' => 'Getting started',
          'guide.skip' => 'Skip guide',
          'guide.tutorial' => 'Tutorial',
          'guide.tutorialChinese' => 'Tutorial (in Chinese)',
          'guide.tutorialHint' => 'Opens in the browser',
          'guide.reopen' => 'Getting started',
          'guide.open' => 'Open',
          'guide.stepModel' => 'Base model',
          'guide.stepSpeaker' => 'LoRA model / Reference audio',
          'guide.stepListen' => 'Listen',
          'guide.trained' => 'LoRA model',
          'guide.recording' => 'Reference audio (zero-shot)',
          'guide.modelUnknown' =>
            'A LoRA model only works with the base model it was trained on.',
          'guide.identify' => 'Read the base model from a LoRA folder',
          'guide.recommended' => 'Recommended',
          'guide.emotion' => 'Separate emotion control',
          'guide.noDownload' => ({
            required Object name,
          }) => '${name} cannot be downloaded here yet. Choose a GGUF file you have.',
          'guide.choose' => 'Choose',
          'guide.noneYet' => 'not added',
          'guide.reference' => 'Reference audio',
          'guide.referenceHint' => '3–15 s, one speaker',
          'guide.indexReference' => 'IndexTTS still needs reference audio with a LoRA or condition vector',
          'guide.text' => 'What to say',
          'guide.listen' => 'Generate and listen',
          'guide.listenHint' =>
            'The first time loads the model, which can take a few minutes.',
          'guide.success' =>
            'Generated. From now on, enter text on the Synthesis page.',
          'guide.finish' => 'Done',
          'guide.needModel' => 'Finish step 1 first',
          'guide.needSpeaker' => 'Finish step 2 first',
          'guide.engineMissing' => 'Program files are incomplete: the engine for it is missing. Extract the package again.',
          'guide.sampleZh' => '你好，很高兴认识你。今天天气不错，我们一起出去走走吧。',
          'guide.sampleJa' => 'こんにちは。今日はとてもいい天気ですね。一緒に散歩に行きましょう。',
          'guide.sampleEn' => 'Hello, nice to meet you. The weather is lovely today, so let\'s go for a walk.',
          'guide.next' => 'Next',
          'guide.usingLora' => ({required Object name}) => 'Using “${name}”',
          'guide.regenerate' => 'Generate again',
          'guide.lighter' => 'Uses less GPU memory',
          'guide.trainedOrCondition' => 'LoRA model / Condition vector',
          'guide.languages' => ({required Object n}) => '${n} languages',
          'guide.chooseModel' => 'Choose a base model first',
          'guide.installModel' => 'Install the chosen base model first',
          'guide.chooseSpeaker' =>
            'Choose a LoRA model or reference audio first',
          'history.searchPlaceholder' => 'Search text or engine',
          'history.source' => 'Source',
          'history.all' => 'All',
          'history.manual' => 'Manual',
          'history.readFailed' => ({
            required Object error,
          }) => 'Could not read the history: ${error}',
          'history.reading' => 'Reading the history',
          'history.empty' => 'No history yet',
          'history.emptyHint' => 'Audio from manual synthesis, Jianying dubbing and the API is saved here.',
          'history.summary' =>
            ({required num n, required Object duration}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('en'))(
                  n,
                  one: '${n} clip · ${duration} total',
                  other: '${n} clips · ${duration} total',
                ),
          'history.date' => ({
            required Object month,
            required Object day,
            required Object time,
          }) => '${month}/${day} ${time}',
          'history.deleteTitle' => 'Delete this record?',
          'history.deleteMessage' => 'The record and its audio file will be permanently deleted. This cannot be undone.',
          'history.deleted' => 'Record deleted',
          'history.deleteFailed' => ({
            required Object error,
          }) => 'Delete failed: ${error}',
          'history.elapsed' => ({
            required Object seconds,
          }) => 'took ${seconds}s',
          'history.seed' => ({required Object seed}) => 'seed ${seed}',
          'history.reuse' => 'Edit again',
          'history.waveform' => 'Waveform',
          'history.hideDetails' => 'Hide details',
          'history.details' => 'Details',
          'history.saveRecording' => 'Save as reference audio',
          'history.openFolder' => 'Open folder',
          'history.copyJson' => 'Copy JSON',
          'history.jsonCopied' => 'JSON copied',
          'history.warning' => 'The engine warns that this audio may be cut off or differ from the settings. Listen to it to check. Details has the message.',
          'history.yes' => 'Yes',
          'history.no' => 'No',
          'history.auto' => 'Automatic',
          'history.fields.seed' => 'Seed',
          'history.fields.language' => 'Language',
          'history.fields.warning' => 'Engine message',
          'history.fields.chunks' => 'Parts',
          'history.newResults' => ({required Object n}) => 'Show ${n} new',
          'history.warningShort' => 'Listen to check',
          'jianying.title' => 'Jianying dubbing',
          _ => null,
        } ??
        switch (path) {
          'jianying.intro' => 'Jianying\'s text to speech uses the local engine with the settings below, whichever of its voices you pick.',
          'jianying.stepGateway' => 'Gateway running',
          'jianying.stepEngine' => 'Engine ready',
          'jianying.stepInjected' => 'Jianying injected',
          'jianying.interface' => 'Endpoints',
          'jianying.stopGateway' => 'Stop gateway',
          'jianying.startGateway' => 'Start gateway',
          'jianying.injected' => 'Injected',
          'jianying.injecting' => 'Injecting',
          'jianying.unresponsive' => 'Not responding',
          'jianying.offline' => 'Not connected',
          'jianying.injection' => 'Jianying injection',
          'jianying.process' => 'Jianying process',
          'jianying.port' => 'Gateway port',
          'jianying.reinject' => 'Inject again',
          'jianying.inject' => 'Inject into Jianying',
          'jianying.dubbingEngine' => 'Engine',
          'jianying.saveHistory' => 'Save to history',
          'jianying.chooseEngine' => 'Choose an engine first.',
          'jianying.engineRequired' => 'Parameters can be edited once the engine is ready. While it is not running, Jianying tasks fail unless “Start on request” is on for it on the Engines page.',
          'jianying.dubbingSettings' => 'Dubbing settings',
          'jianying.useDraft' => 'Use Synthesis parameters',
          'jianying.draftMismatch' => 'The Synthesis page has a different engine selected. Switch it to this one first.',
          'jianying.draftApplied' => 'Using the Synthesis parameters',
          'jianying.defaultsApplied' => 'Default parameters restored',
          'jianying.failed' => 'Jianying could not be connected. Close it, open it again and choose “Inject”.',
          'settings.appearance' => 'Appearance',
          'settings.gateway' => 'Gateway',
          'settings.engines' => 'Engines',
          'settings.directories' => 'Folders',
          'settings.title' => 'Settings',
          'settings.unreadableTitle' => 'The settings file could not be read',
          'settings.unreadableMessage' => 'The defaults are in use, and the next change overwrites the file. Copy it first if you want to keep the old content. The log has the details.',
          'settings.language' => 'Language',
          'settings.languageSystem' => 'System',
          'settings.displayMode' => 'Display mode',
          'settings.followSystem' => 'System',
          'settings.light' => 'Light',
          'settings.dark' => 'Dark',
          'settings.tone' => 'Tone',
          'settings.neutral' => 'Neutral',
          'settings.cool' => 'Cool',
          'settings.warm' => 'Warm',
          'settings.followSystemLight' => 'Following the system uses the neutral tone. You are editing the light mode accent.',
          'settings.followSystemDark' => 'Following the system uses the neutral tone. You are editing the dark mode accent.',
          'settings.lightAccent' => 'Light accent',
          'settings.darkAccent' => 'Dark accent',
          'settings.accentPink' => 'Pink',
          'settings.accentBlue' => 'Blue',
          'settings.accentTeal' => 'Teal',
          'settings.accentPurple' => 'Purple',
          'settings.accentAmber' => 'Amber',
          'settings.accentOrange' => 'Orange',
          'settings.custom' => 'Custom',
          'settings.currentColor' => 'Current color',
          'settings.defaultColor' => ({
            required Object hex,
          }) => '#${hex} · Default',
          'settings.micaBlocked' => 'Transparency effects are turned off in Windows, so the window does not show Mica.',
          'settings.windowBackground' => 'Window background',
          'settings.invalidHex' =>
            'Enter a 6-digit hex color, for example #FF5C9A',
          'settings.weakContrast' =>
            'This color has low contrast; text may be hard to read',
          'settings.tooLight' => 'This color is too light to use in light mode',
          'settings.tooDark' => 'This color is too dark to use in dark mode',
          'settings.customLight' => 'Custom light accent',
          'settings.customDark' => 'Custom dark accent',
          'settings.useDefault' => 'Use default',
          'settings.applyAnyway' => 'Apply anyway',
          'settings.preview' => 'Preview',
          'settings.buttonPreview' => 'Button preview',
          'settings.hue' => 'Hue',
          'settings.saturation' => 'Saturation',
          'settings.brightness' => 'Brightness',
          'settings.restartToApply' =>
            'Saved. Applies after the gateway restarts.',
          'settings.restartNow' => 'Restart now',
          'settings.gatewayFooter' => 'Changes apply after the gateway restarts. With “LAN”, other devices on your network can access it too.',
          'settings.listenAddress' => 'Listen address',
          'settings.localOnly' => 'This PC (127.0.0.1)',
          'settings.lan' => 'LAN (0.0.0.0)',
          'settings.port' => 'Port',
          'settings.gatewayAutoStart' => 'Start with TTS Studio',
          'settings.gatewayHint' =>
            'HTTP endpoint: POST /tts. Jianying dubbing uses the gateway too.',
          'settings.status' => 'Status',
          'settings.copyAddress' => 'Copy address',
          'settings.addressCopied' => 'Address copied',
          'settings.limitFooter' => '0 means no limit. At the limit, starting an engine by hand stops another one (asking first if it is in use); a start triggered by a request fails.',
          'settings.runningLimit' => 'Running engine limit',
          'settings.trimFooter' => 'Applies to every result from the Synthesis page, the gateway and Jianying: silence below 1% of the peak (about −40 dB) is cut from the start and end, keeping 0.1 s on each side. History and Jianying store the trimmed audio.',
          'settings.trimSilence' => 'Trim silence',
          'settings.relativePaths' => ({
            required Object dir,
          }) => 'Relative paths start from the program folder: ${dir}',
          'settings.outputDir' => 'Audio output folder',
          'settings.outputDirHelp' => 'Each result is saved as a WAV file with a JSON record of the same name.',
          'settings.assetDir' => 'LoRA / reference audio folder',
          'settings.engineDirs' => 'Engine folders',
          'settings.engineDirsHelp' => 'Subfolders containing engine.json are picked up. Separate several folders with semicolons.',
          'settings.settingsFile' => 'Settings file',
          'settings.showSettingsFile' => 'Show settings file',
          'settings.otherPort' => 'Use another port',
          'settings.portChanged' => ({
            required Object port,
          }) => 'Port ${port} is used now. Software set to the old address needs the new one.',
          'settings.general' => 'General',
          'production.title' => 'Dubbing',
          'production.actor' => 'Character / style',
          'production.badRange' =>
            'Check the time range and the caption boundaries',
          'production.reference' => 'Save as reference audio',
          'production.start' => 'Start (s)',
          'production.end' => 'End (s)',
          'production.relink' => 'Edit and relink',
          'production.missingStyle' => 'Check missing or incompatible settings',
          'production.randomSeed' => 'Random seed each time',
          'production.literal' => 'The reference text is what the audio actually says, not the text to synthesize.',
          'production.audition' => 'Choose audition clip',
          'production.saveStyle' => 'Also save a style preset',
          'production.duplicate' => 'Name already in use',
          'production.missingTake' => ({
            required Object n,
          }) => 'Segment ${n} has no audio, or its text changed after it was made',
          'production.badTiming' => ({
            required Object n,
          }) => 'The duration or speed set for segment ${n} cannot be reached. Adjust it.',
          'production.uncertainSplit' => 'There is no reliable caption boundary yet. Set the time between the captions before splitting.',
          'production.startTitle' => 'Turn a script into finished dubbing',
          'production.stepPaste' => 'Paste the script',
          'production.stepChoices' => 'Choose LoRA / reference audio',
          'production.stepGenerate' => 'Generate',
          'production.stepListen' => 'Listen and redo',
          'production.stepExport' => 'Export',
          'production.placeholder' => 'Paste the script here. Lines written as “Anna: Is anyone there?” are assigned to that role.',
          'production.importText' => 'Import TXT',
          'production.notUtf8' =>
            'This file is not in UTF-8. Save it as UTF-8 and import it again',
          'production.useSynthesisText' => 'Use text from Synthesis',
          'production.noSynthesisText' => 'Synthesis has no text yet',
          'production.toPreview' => 'Next: preview segments',
          'production.resume' => 'Continue a project',
          'production.noRecent' => 'No project opened yet',
          'production.lastOpened' => ({
            required Object n,
            required Object done,
          }) => 'Last opened · ${n} segments, ${done} done',
          'production.continueProject' => 'Continue',
          'production.back' => 'Back',
          'production.newTitle' => 'New dubbing project',
          'production.append' => 'Add lines',
          'production.discard' => 'Discard',
          'production.discarded' => 'Script discarded',
          'production.create' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('en'))(
                  n,
                  one: 'Create ${n} segment',
                  other: 'Create ${n} segments',
                ),
          'production.appendCount' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('en'))(
                  n,
                  one: 'Add ${n} segment',
                  other: 'Add ${n} segments',
                ),
          'production.script' => 'Script',
          'production.splitInto' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('en'))(
                  n,
                  one: '${n} segment',
                  other: '${n} segments',
                ),
          'production.previewEmpty' =>
            'Paste a script to see its segments here',
          'production.labels' => 'Read “role: line”',
          'production.breakLines' => 'Split at line breaks',
          'production.limit' => 'At most',
          'production.chars' => 'characters',
          'production.group' => 'Group sentences',
          'production.single' => 'One per sentence',
          'production.roles' => 'Roles',
          'production.rolesHint' =>
            'They start with the current Synthesis settings',
          'production.rolesHintAppend' =>
            'Existing roles keep their settings in the project',
          'production.narratorField' => 'Lines without a role go to',
          'production.narrator' => 'Narrator',
          'production.untitled' => 'Untitled',
          'production.choiceProblem' => ({
            required Object role,
            required Object reason,
          }) => '${role}: ${reason}',
          'production.saveTo' => 'Save to',
          'production.changeLocation' => 'Change',
          'production.nameAndPlace' => 'Name and location',
          'production.projectName' => 'Project name',
          'production.defaultPlace' => 'Use default location',
          'production.newProject' => 'New project',
          'production.open' => 'Open project',
          'production.recent' => 'Continue last project',
          'production.rename' => 'Rename',
          'production.showFolder' => 'Open project folder',
          'production.progress' => ({
            required Object done,
            required Object n,
          }) => '${done} / ${n} segments done',
          'production.progressLength' => ({
            required Object done,
            required Object n,
            required Object time,
          }) => '${done} / ${n} segments done · about ${time}',
          'production.inspect' => 'Review',
          'production.export' => 'Export',
          'production.exportBlocked' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('en'))(
                  n,
                  one: '${n} segment still to generate before exporting',
                  other: '${n} segments still to generate before exporting',
                ),
          'production.generateRest' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('en'))(
                  n,
                  one: 'Generate ${n} segment',
                  other: 'Generate ${n} segments',
                ),
          'production.continueQueue' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('en'))(
                  n,
                  one: 'Resume ${n} segment',
                  other: 'Resume ${n} segments',
                ),
          'production.generateOptions' => 'Generation options',
          'production.retryFailed' => 'Retry failed segments only',
          'production.countSegments' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('en'))(
                  n,
                  one: '${n} segment',
                  other: '${n} segments',
                ),
          'production.qwenOnly' => 'Qwen3 only',
          'production.byLora' =>
            'Group segments with the same LoRA / reference audio',
          'production.continuity' =>
            'Continuity between segments (experimental)',
          'production.continuityOff' => 'Off, each segment on its own',
          'production.continuityCodes' => 'Continue from the previous segment',
          'production.continuityAudio' => 'Refer to the previous audio',
          'production.continuityHint' => 'Runs in script order and keeps the fixed reference audio. It borrows only the previous segment of the same role, up to 8 seconds. Older takes, doubtful segments, blank lines and restarts end the chain.',
          'production.generating' => ({
            required Object n,
          }) => 'Generating segment ${n}',
          'production.batchNote' => ({
            required Object step,
            required Object total,
          }) => '${step} / ${total} in this batch · other segments can be edited meanwhile',
          'production.loadingEngine' => ({
            required Object name,
            required Object n,
          }) => 'Starting ${name} for segment ${n}',
          'production.pauseAfter' => 'Pause after this segment',
          'production.pausing' => 'Pausing after this segment',
          'production.cancelling' => 'Cancelling',
          'production.paused' => 'Paused',
          'production.pausedNote' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('en'))(
                  n,
                  one: '${n} segment left; finished ones are kept',
                  other: '${n} segments left; finished ones are kept',
                ),
          'production.clearQueue' => 'Clear queue',
          'production.someFailed' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('en'))(
                  n,
                  one: '${n} segment failed',
                  other: '${n} segments failed',
                ),
          'production.someFailedNote' =>
            'Open a segment to see why; earlier versions are kept',
          'production.assetGone' => ({
            required Object name,
            required Object path,
          }) => '${name} not found: ${path}. It may have been moved or deleted. Choose another and retry.',
          'production.rest' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('en'))(
                  n,
                  one: '${n} segment not generated yet',
                  other: '${n} segments not generated yet',
                ),
          'production.restChanged' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('en'))(
                  n,
                  one: '${n} segment with changed text',
                  other: '${n} segments with changed text',
                ),
          'production.restBoth' => ({
            required Object rest,
            required Object changed,
          }) => '${rest}, ${changed}',
          'production.restNote' =>
            'Generation can be paused; finished segments are kept',
          'production.finished' => 'All generated',
          'production.finishedReview' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('en'))(
                  n,
                  one: '${n} segment to review; export once it sounds right',
                  other:
                      '${n} segments to review; export once they sound right',
                ),
          'production.finishedClean' =>
            'Nothing left to review, ready to export',
          'production.onlyReview' => 'Show only these',
          'production.synthesisBusy' =>
            'Synthesis is generating. Continue once it is done',
          'production.allRoles' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('en'))(
                  n,
                  one: 'All ${n} role',
                  other: 'All ${n} roles',
                ),
          'production.fewerRoles' => 'Show fewer',
          'production.mixedChoices' => 'Several settings',
          'production.changeChoice' => 'LoRA / reference audio',
          'production.choiceFor' => ({
            required Object role,
          }) => '${role} · LoRA / reference audio',
          'production.noChoice' => 'Choose LoRA / Reference audio',
          'production.synthesisChoice' => 'Use the current Synthesis settings',
          'production.presetChoices' => 'Presets (▶ to listen first)',
          'production.loraModels' => 'LoRA models',
          'production.recordings' => 'Reference audio',
          'production.conditions' => 'Condition vectors / speaker embeddings',
          'production.recordingsWith' => 'Engine',
          'production.noMatches' => 'No matches',
          'production.searchChoices' => 'Search',
          'production.listenChoice' => 'Listen',
          'production.noPreview' => 'No audio to listen to',
          'production.noEngineFits' => 'No engine can use it',
          'production.needsModel' => ({
            required Object name,
          }) => 'Needs the ${name} model',
          'production.saveChoiceOf' => ({
            required Object n,
          }) => 'Save the settings of segment ${n} as a preset',
          'production.changeChoiceTitle' => ({
            required Object name,
          }) => 'Change to “${name}”?',
          'production.changeEngine' => ({
            required Object name,
            required Object engine,
          }) => '“${name}” is generated by ${engine}, not the current engine. It loads before the first segment.',
          'production.changeRedo' =>
            ({
              required num n,
            }) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(
              n,
              one:
                  '${n} recorded segment needs to be redone. Its old take stays under Versions.',
              other:
                  '${n} recorded segments need to be redone. Their old takes stay under Versions.',
            ),
          'production.changeLocked' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('en'))(
                  n,
                  one: '${n} locked segment stays as it is.',
                  other: '${n} locked segments stay as they are.',
                ),
          'production.changeConfirm' => 'Change',
          'production.choiceChanged' => ({
            required Object name,
          }) => 'Changed to “${name}”',
          'production.allLocked' => 'These segments are all locked',
          'production.all' => 'All',
          'production.unfinished' => 'Unfinished',
          'production.review' => 'To review',
          'production.selectAll' => 'Select all',
          'production.selectSegment' => ({
            required Object n,
          }) => 'Select segment ${n}',
          'production.selectReview' => 'Select all segments to review',
          'production.acceptBatch' => 'Use all reliable caption boundaries',
          'production.boundariesUsed' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('en'))(
                  n,
                  one: 'Caption boundaries set for ${n} segment',
                  other: 'Caption boundaries set for ${n} segments',
                ),
          'production.nothingSelectable' => 'Nothing to select',
          'production.selectedCount' => ({
            required Object n,
          }) => '${n} selected',
          'production.byRole' => 'By role',
          'production.selectFlagged' => 'To review',
          'production.redoSelected' => 'Redo selected',
          'production.clearSelection' => 'Clear selection',
          'production.stateDone' => 'Done',
          'production.stateReview' => 'To review',
          'production.stateFailed' => 'Failed',
          'production.stateRunning' => 'Generating',
          'production.stateQueued' => 'Queued',
          'production.stateMissing' => 'Not generated',
          'production.stateStale' => 'Text changed',
          'production.lockedHint' => 'Locked, will not be redone',
          'production.listen' => 'Listen',
          'production.retry' => 'Retry',
          'production.seconds' => ({required Object n}) => '${n} s',
          'production.emptyUnfinished' => 'Everything is generated',
          'production.emptyReview' => 'Nothing to review',
          'production.emptyProject' => 'No segments in this project',
          'production.segmentList' => 'Segments',
          'production.segment' => ({required Object n}) => 'Segment ${n}',
          'production.previousSegment' => 'Previous segment',
          'production.nextSegment' => 'Next segment',
          'production.lock' => 'Lock, skipped when redoing',
          'production.unlock' => 'Unlock',
          'production.recording' => 'Audio',
          'production.processed' => 'Processed',
          'production.neighbours' => 'With neighbors',
          'production.listenMode' => 'What to listen to',
          'production.onTrack' => ({
            required Object from,
            required Object to,
          }) => 'At ${from} to ${to} on the full track',
          'production.captionsHint' => 'One caption per line',
          'production.captionsCutHint' =>
            'One caption per line, with the boundary times between',
          'production.caption' => ({required Object n}) => 'Caption ${n}',
          'production.setCut' => 'Set boundary',
          'production.cutAt' => 'Boundary time',
          'production.cutHelp' => 'Where the caption above ends in the audio. Leave it unset to let the export estimate it',
          'production.clearCut' => 'Leave unset',
          'production.listenHere' => 'Listen here',
          'production.estimatedCuts' =>
            'Caption boundaries are estimated on export',
          'production.suggestedCuts' => ({
            required Object times,
          }) => 'Suggested boundaries ${times}, reliable',
          'production.suggestedCutsUnsure' => ({
            required Object times,
          }) => 'Suggested boundaries ${times}, not reliable, listen first',
          'production.useCuts' => 'Use',
          'production.cutsIncomplete' => 'Set the time between every two captions, or leave all of them unset',
          'production.versions' => 'Versions',
          'production.versionsHint' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('en'))(
                  n,
                  one: '${n} take; redoing keeps the old ones',
                  other: '${n} takes; redoing keeps the old ones',
                ),
          'production.inUse' => 'In use',
          'production.useVersion' => 'Use this',
          'production.versionInfo' => ({
            required Object seed,
          }) => 'Seed ${seed}',
          'production.timing' => 'Duration and pauses',
          'production.timingSummary' => ({
            required Object speed,
            required Object pause,
          }) => '${speed}× · ${pause} s after',
          'production.timingSummaryLast' => ({
            required Object speed,
          }) => '${speed}×',
          'production.speed' => 'Speed',
          'production.speedUnit' => '×',
          'production.pitch' => 'Pitch',
          'production.pitchUnit' => 'semitones',
          'production.secondsUnit' => 's',
          'production.sentencePause' => 'Between sentences',
          'production.segmentPause' => 'Before the next segment',
          'production.target' => 'Target length',
          'production.noTarget' => '0 for no target',
          'production.lockGaps' => 'Keep pauses fixed',
          'production.lockGapsHint' =>
            'Only the speed changes to reach the target',
          'production.normalize' => 'Even out loudness',
          'production.timingResult' => ({
            required Object source,
            required Object total,
            required Object speed,
          }) => 'Audio ${source} s, about ${total} s processed, at ${speed}×',
          'production.tooFar' =>
            'Outside the ±12% speed range. Change the text or redo it',
          'production.nativeTiming' => ({
            required Object values,
          }) => 'Engine settings, changed in Synthesis: ${values}',
          'production.revert' => 'Revert',
          'production.apply' => 'Apply changes',
          'production.redo' => 'Redo segment',
          'production.generateOne' => 'Generate segment',
          'production.textChanged' =>
            'The text changed. Redo the segment to update the audio',
          'production.lockedNote' => 'Locked. Unlock it to edit or redo',
          'production.heldRunning' =>
            'Generating. It can be edited once it is done',
          'production.heldQueued' =>
            'Queued. It can be edited once it is generated',
          'production.heldContext' => 'A queued segment continues from this one. It can be edited after that',
          'production.heldLines' => 'The current batch needs some of these segments. Change them once it ends',
          'production.heldProject' =>
            'Available once the current batch ends or is cancelled',
          'production.leaveTitle' => ({
            required Object n,
          }) => 'The changes to segment ${n} are not applied',
          'production.leaveMessage' => 'Apply them first?',
          'production.discardEdits' => 'Discard changes',
          'production.keepEditing' => 'Keep editing',
          'production.emptyDetails' =>
            'Pick a segment to listen to and edit it here',
          'production.splitAfter' => 'Split after sentence',
          'production.mergeNext' => 'Merge with next',
          'production.reflow' => ({
            required Object n,
          }) => 'Split again at ${n} characters',
          'production.moveUp' => 'Move up',
          'production.moveDown' => 'Move down',
          'production.keepBoundary' => 'Keep apart from next',
          'production.contextGroup' =>
            'Carry the tone over from the previous (Qwen3)',
          'production.sceneStart' => 'Start afresh here',
          'production.independentOnce' => 'Redo without the previous segment',
          'production.assisted' => 'Redo once with the previous tone',
          'production.original' => 'Listen to the untrimmed take',
          'production.saveChoice' => 'Save as preset',
          'production.ignore' => 'Dismiss notes',
          'production.unignore' => 'Restore notes',
          'production.deleteSegment' => 'Delete segment',
          'production.segmentDeleted' => ({
            required Object n,
          }) => 'Segment ${n} deleted',
          'production.codesUsed' => 'Continued from the previous segment',
          'production.audioUsed' => 'Referred to the previous audio',
          'production.noPrior' => 'Not continued from the previous segment',
          'production.scopeReset' => 'The LoRA, language or reference audio changed, so it started afresh',
          'production.noCarry' =>
            'The next segment does not continue from this take',
          'production.changedPrior' =>
            'The segment before was replaced later; this one is unchanged',
          'production.checkSeam' => ({
            required Object places,
          }) => 'Listen across ${places}',
          'production.accelerating' => 'Several segments in a row speed up. The next ones do not continue from here; please listen',
          'production.acceleratingShort' => 'Speeding up',
          'production.seamShort' => 'Check the join',
          'production.cutOff' => 'May be cut off',
          'production.overLimit' => ({
            required Object chars,
            required Object limit,
          }) => 'This segment has ${chars} characters; the engine takes ${limit} at a time. Split it',
          'production.overShort' => 'Too long',
          'production.contextFull' => 'The reference audio and text exceed the model’s context length. Use shorter reference audio, or split into shorter segments',
          'production.exportTitle' => 'Export dubbing',
          'production.exportSummary' =>
            ({required num n, required Object time}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('en'))(
                  n,
                  one: '${n} segment, about ${time}',
                  other: '${n} segments, about ${time}',
                ),
          'production.exportTrack' => 'One complete track',
          'production.exportTrackNote' => 'mix.wav, 48 kHz mono',
          'production.exportCaptions' => 'One caption file',
          'production.exportCaptionsNote' => 'mix.srt, timed to the track',
          'production.exportParts' => 'Each segment and caption',
          'production.exportPartsNote' => 'Named by order and role',
          'production.exportEstimated' => ({
            required Object list,
          }) => 'The caption boundaries of segment ${list} are estimated. Listen to them after exporting.',
          'production.exportEstimatedMore' => ({
            required Object list,
            required Object n,
          }) => 'The caption boundaries of segment ${list} and others, ${n} in all, are estimated. Listen to them after exporting.',
          'production.goSee' => 'View segment',
          'production.exportNewFolder' => 'Every export goes into a new folder',
          'production.exporting' => 'Exporting',
          'production.exported' => 'Exported',
          'production.openFolder' => 'Open folder',
          'production.toSegments' => 'Back to segments',
          'production.qcTitle' => 'Review',
          'production.qcSummary' => ({
            required Object n,
            required Object bad,
          }) => '${n} checked, ${bad} with doubts',
          'production.qcFolderSummary' => ({
            required Object n,
            required Object bad,
          }) => '${n} files checked, ${bad} with doubts',
          'production.qcIdle' => 'Not checked yet',
          'production.qcEmptyTitle' => 'Check the audio for problems',
          'production.qcEmpty' => 'Checks loudness, pauses, clipping, tempo and pitch. With the dubbing review model it also finds missing, extra and misread words, and suggests where to split captions.',
          'production.qcNoRecordings' => 'No audio to check yet',
          'production.qcNoDoubts' => 'No doubts found',
          'production.qcSettings' => 'Settings',
          'production.qcSettingsTitle' => 'Review settings',
          'production.check' => 'Check',
          'production.checkAgain' => 'Check again',
          'production.checking' => 'Checking',
          'production.checkFolder' => 'Check another WAV folder',
          'production.projectReport' => 'Show project report',
          'production.selectSuspects' => 'Select all doubtful segments',
          'production.doubtful' => 'Doubtful',
          'production.playAll' => 'Play them all',
          'production.stopPlaying' => 'Stop',
          'production.redoChosen' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('en'))(
                  n,
                  one: 'Redo ${n} selected',
                  other: 'Redo ${n} selected',
                ),
          'production.redoOne' => 'Redo',
          'production.good' => 'Fine',
          'production.bad' => 'Faulty',
          'production.verdict' => 'Verdict',
          'production.ignoreShort' => 'Dismiss',
          'production.heard' => ({required Object text}) => 'Heard: ${text}',
          'production.suggestAt' => 'Suggested boundary',
          'production.suggestBefore' =>
            'Boundary suggested by the last full check',
          'production.suggestSure' => 'reliable',
          'production.suggestUnsure' => 'not reliable, listen first',
          'production.whole' => 'Whole',
          'production.labelled' => ({
            required Object n,
            required Object wrong,
            required Object missed,
          }) => '${n} marked: ${wrong} false alarms, ${missed} missed. The results are only hints and never change the audio.',
          'production.qcReference' =>
            'The results are only hints and never change the audio.',
          'production.pitchValue' => ({required Object hz}) => 'Pitch ${hz} Hz',
          'production.similarity' => ({
            required Object n,
          }) => 'Speaker similarity ${n}',
          'production.changedTakes' => 'The audio changed. Please check again',
          'production.aliases' => 'Pronunciations',
          'production.aliasesHelp' => 'Read this way, a word is no error, for example TTS as “tee tee ess”. Leave the pronunciation empty for a word that is not read.',
          'production.aliasWord' => 'In the script',
          'production.aliasReading' => 'Pronunciation',
          'production.aliasAdd' => 'Add row',
          'production.aliasRemove' => 'Remove this row',
          'production.aliasNoWord' => 'One row has only a pronunciation. Fill in how the script writes it',
          'production.aliasTwice' => ({
            required Object word,
          }) => '“${word}” is in more than one row. Keep only one',
          'production.badAliases' => 'The saved pronunciations cannot be read. Enter them again in the check’s Settings',
          'production.qcSummaryBasic' => ({
            required Object n,
            required Object bad,
          }) => 'Basic check of ${n}, ${bad} with doubts',
          'production.qcFolderSummaryBasic' => ({
            required Object n,
            required Object bad,
          }) => 'Basic check of ${n} files, ${bad} with doubts',
          'production.qcNoDoubtsBasic' =>
            'The basic check found no problems; the words were not checked.',
          'production.qcRestBasic' => ({
            required Object n,
          }) => 'The basic check found no problems in the other ${n}; the words were not checked.',
          'production.qcNoDoubtsPart' => ({
            required Object n,
          }) => 'No doubts found; the words of ${n} were not checked.',
          'production.qcPromptTitle' => 'Download the dubbing review model?',
          'production.qcPrompt' => 'It finds missing, extra and misread words and suggests where to split captions. Only the review needs it, synthesis and export do not.',
          'production.qcPromptSize' => ({
            required Object download,
            required Object disk,
          }) => '${download} download · needs about ${disk} of free space',
          'production.qcPromptShort' => ({
            required Object size,
          }) => 'Not enough disk space, ${size} more is needed. Free some space to download it later.',
          'production.qcPromptNote' => 'Without it, loudness, pauses, clipping, tempo and pitch are still checked. You can download or delete it on the Models page at any time.',
          'production.qcPromptDownload' => 'Download and check',
          'production.qcPromptLater' => 'Not now',
          'production.qcBasicOnly' => 'Basic check only',
          'production.qcNotSpeech' => 'Missing, extra and misread words and caption boundaries were not checked',
          'production.qcNotSpeechNote' => 'They need the dubbing review model.',
          'production.qcOnlyBasic' => 'Only the basic check is available',
          'production.qcOnlyBasicNote' => 'Missing, extra and misread words and caption boundaries need the dubbing review model.',
          'production.qcDownload' => ({
            required Object size,
          }) => 'Download (${size})',
          'production.qcDownloading' => 'Downloading the dubbing review model',
          'production.qcThenCheck' => 'the check goes on afterwards',
          'production.qcPaused' =>
            'The download of the dubbing review model is paused',
          'production.qcDownloadFailed' =>
            'The dubbing review model was not installed',
          'production.qcDamaged' =>
            'The dubbing review model is incomplete or damaged',
          'production.qcDamagedNote' => 'Repair downloads only the damaged file again. Until then only the basic check is available.',
          'production.qcMeasuring' => ({
            required Object done,
            required Object n,
          }) => 'Checking the sound ${done} / ${n}',
          'production.qcRecognizing' => ({
            required Object done,
            required Object n,
          }) => 'Recognizing the words ${done} / ${n}',
          'production.qcAligning' => ({
            required Object done,
            required Object n,
          }) => 'Aligning the words ${done} / ${n}',
          'production.qcRunningNote' =>
            'You can leave this page; the check goes on.',
          'production.qcStop' => 'Stop',
          'production.qcFailed' => 'The check did not finish',
          'production.qcOutOfMemory' => 'The graphics card is out of memory. Stop the engine first, or check on the CPU, which is slower.',
          'production.qcGpuUnavailable' => 'The chosen graphics card cannot be used. Check on the CPU, which is slower, or choose another device in Settings.',
          'production.qcExited' => 'The review program stopped unexpectedly. Try again. If it keeps happening, close other programs that use the GPU or a lot of memory. The log has the details.',
          'production.qcLibraryMissing' => ({
            required Object name,
          }) => '${name} is missing. Close the app and extract the package again over the existing files.',
          'production.qcLibraryMismatch' => ({
            required Object name,
          }) => '${name} is damaged or from another version. Close the app and extract the package again over the existing files.',
          'production.qcUseCpu' => 'Check on the CPU',
          'production.qcStopEngines' => 'Stop the engine and check',
          'production.qcReady' =>
            'Sound, words and caption boundaries will be checked',
          'production.qcReadyNote' => 'The dubbing review model is installed.',
          'production.qcFull' =>
            'Sound, words and caption boundaries were checked',
          'production.qcPart' => ({
            required Object n,
          }) => 'The words and caption boundaries of ${n} were not checked',
          'production.qcPartNote' => 'Check again to include them.',
          'production.qcPartLong' => ({
            required Object n,
          }) => 'Too long for the review model (over 115 seconds): ${n}. Shorten the text, generate again and check.',
          'production.qcTooLong' => 'This recording is longer than 115 seconds. Its words and caption boundaries were not checked.',
          'production.qcUnread' => 'This recording could not be recognized. Its words and caption boundaries were not checked. Check again, or listen to it.',
          'production.qcFellBackDriver' => 'The graphics driver is missing or too old, so the CPU was used. Install the latest NVIDIA driver.',
          'production.qcFellBackLibrary' => ({
            required Object name,
          }) => '${name} is missing or damaged, so the CPU was used. Extract the CUDA package again over the existing files.',
          'production.qcFellBackGpu' =>
            'The graphics card could not be used, so the CPU was used.',
          'production.qcDevice' => 'Device',
          'production.qcDeviceAuto' => 'Auto',
          'production.qcDeviceHelp' => 'Used to recognize the words. Auto prefers the graphics card and falls back to the CPU.',
          'production.silence' => 'Long silence',
          'production.clip' => 'Possible clipping',
          'production.tail' => 'Possible abrupt ending',
          'production.noise' => 'Possible noise',
          'production.breath' => 'Possible breath',
          'production.music' => 'Possible tonal bed',
          'production.short' => 'Short or silent',
          'production.reverb' => 'Possible reverb',
          'production.same' => 'Duplicate audio',
          'production.omission' => 'Possible omission',
          'production.repeat' => 'Possible repetition',
          'production.extra' => 'Unexpected words',
          'production.substitution' => 'Possible misreading',
          'production.asrRun' => 'Consecutive recognition differences',
          'production.faster' => 'Speeding up',
          'production.drift' => 'Continuous speaker drift',
          'production.different' => 'Speaker differs from the group',
          'production.level' => 'Loudness outlier',
          'production.tempo' => 'Tempo outlier',
          'production.register' => 'Note: different pitch',
          'production.loud' => 'High pitch and loud',
          'production.narrow' => 'Note: narrow pitch range',
          'production.versusGroup' => ({
            required Object name,
            required Object value,
            required Object unit,
            required Object median,
          }) => '${name}: ${value} ${unit} (group median ${median} ${unit})',
          _ => null,
        };
  }
}
