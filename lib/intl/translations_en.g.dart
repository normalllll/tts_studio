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

  /// en: 'Voice library'
  String get library => 'Voice library';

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

  /// en: 'Service for other software'
  String get gateway => 'Service for other software';

  /// en: '$name did not start'
  String engineFailed({required Object name}) => '${name} did not start';

  /// en: 'Loading $name'
  String engineLoading({required Object name}) => 'Loading ${name}';

  /// en: 'The service for other software did not start'
  String get gatewayFailed => 'The service for other software did not start';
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

  /// en: 'Generating, $seconds s so far'
  String elapsed({required Object seconds}) =>
      'Generating, ${seconds} s so far';

  /// en: 'Loading the model, $seconds s so far. The first time can take a few minutes.'
  String loadingModel({required Object seconds}) =>
      'Loading the model, ${seconds} s so far. The first time can take a few minutes.';

  /// en: 'Show all'
  String get allResults => 'Show all';
}

// Path: params
class Translations$params$en {
  Translations$params$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'This engine version cannot give a trained voice the delivery of a recording'
  String get unsupportedReference =>
      'This engine version cannot give a trained voice the delivery of a recording';

  /// en: 'These settings no longer work. Choose them again: $fields'
  String incompatible({required Object fields}) =>
      'These settings no longer work. Choose them again: ${fields}';

  /// en: 'Parameters'
  String get title => 'Parameters';

  /// en: 'Refresh parameters and voice library'
  String get refresh => 'Refresh parameters and voice library';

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

  /// en: 'Not in the voice library'
  String get notInLibrary => 'Not in the voice library';

  /// en: 'No recordings yet. Choose one with the microphone button.'
  String get noReferences =>
      'No recordings yet. Choose one with the microphone button.';

  /// en: 'The voice library has none of these yet.'
  String get noAssets => 'The voice library has none of these yet.';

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

  /// en: 'Choose a recording…'
  String get chooseRecording => 'Choose a recording…';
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

  /// en: 'Starts this engine when the app opens.'
  String get autoStartHint => 'Starts this engine when the app opens.';

  /// en: 'Start on request'
  String get onDemand => 'Start on request';

  /// en: 'Starts the engine when other software asks for speech while it is not running. At the limit of running engines the request fails instead of stopping another engine.'
  String get onDemandHint =>
      'Starts the engine when other software asks for speech while it is not running. At the limit of running engines the request fails instead of stopping another engine.';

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

  /// en: 'Recording'
  String get kindReference => 'Recording';

  /// en: 'Qwen3 voice'
  String get kindQwen3Voice => 'Qwen3 voice';

  /// en: 'Irodori voice'
  String get kindIrodoriLora => 'Irodori voice';

  /// en: 'Speaker profile'
  String get kindSpeakerEmbedding => 'Speaker profile';

  /// en: 'IndexTTS voice (condition vector)'
  String get kindGptCondition => 'IndexTTS voice (condition vector)';

  /// en: 'IndexTTS voice (LoRA)'
  String get kindS2melLora => 'IndexTTS voice (LoRA)';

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

  /// en: 'Recording (phone recording, MP3, WAV and more)…'
  String get importReference =>
      'Recording (phone recording, MP3, WAV and more)…';

  /// en: 'Import recording'
  String get importTitle => 'Import recording';

  /// en: 'Type'
  String get type => 'Type';

  /// en: 'All types'
  String get allTypes => 'All types';

  /// en: 'All engines'
  String get allEngines => 'All engines';

  /// en: 'Open voice library folder'
  String get openFolder => 'Open voice library folder';

  /// en: 'Import'
  String get import => 'Import';

  /// en: 'The voice library cannot be read. $error'
  String readFailed({required Object error}) =>
      'The voice library cannot be read. ${error}';

  /// en: 'Reading the voice library'
  String get reading => 'Reading the voice library';

  /// en: 'The voice library is empty'
  String get empty => 'The voice library is empty';

  /// en: 'Import a voice from a training project or add a recording. You can also drop a recording here.'
  String get emptyHint =>
      'Import a voice from a training project or add a recording. You can also drop a recording here.';

  /// en: '(one) {$n folder could not be read} (other) {$n folders could not be read}'
  String unreadable({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(
        n,
        one: '${n} folder could not be read',
        other: '${n} folders could not be read',
      );

  /// en: 'No voices or recordings match the filters'
  String get noMatches => 'No voices or recordings match the filters';

  /// en: 'Deleted “$name”'
  String deleted({required Object name}) => 'Deleted “${name}”';

  /// en: 'Open in File Explorer'
  String get openInExplorer => 'Open in File Explorer';

  /// en: 'Imported “$name”'
  String imported({required Object name}) => 'Imported “${name}”';

  /// en: 'Name'
  String get name => 'Name';

  /// en: 'Words in the recording'
  String get referenceText => 'Words in the recording';

  /// en: 'Write down exactly what is said for a closer match. It also works without; leave it empty when the voice will speak another language.'
  String get referenceTextHelp =>
      'Write down exactly what is said for a closer match. It also works without; leave it empty when the voice will speak another language.';

  /// en: 'Language'
  String get language => 'Language';

  /// en: 'Their content is incomplete, so they were skipped. The log has the details.'
  String get unreadableHint =>
      'Their content is incomplete, so they were skipped. The log has the details.';

  /// en: 'Delete voice'
  String get deleteVoice => 'Delete voice';

  /// en: 'Delete recording'
  String get deleteRecording => 'Delete recording';

  /// en: 'Delete “$name” from TTS Studio? Only the copy in the app is deleted. The files in your training folder stay.'
  String deleteVoiceMessage({required Object name}) =>
      'Delete “${name}” from TTS Studio? Only the copy in the app is deleted. The files in your training folder stay.';

  /// en: 'Delete “$name” from TTS Studio? Only the copy in the app is deleted. The file you chose stays.'
  String deleteRecordingMessage({required Object name}) =>
      'Delete “${name}” from TTS Studio? Only the copy in the app is deleted. The file you chose stays.';

  /// en: 'Enter a name'
  String get nameRequired => 'Enter a name';

  /// en: '$seconds s long'
  String recordingLength({required Object seconds}) => '${seconds} s long';

  /// en: 'This recording is $seconds s long. 3 to 15 s work best, so the first $kept s are selected. You can choose another part and play it.'
  String recordingLong({required Object seconds, required Object kept}) =>
      'This recording is ${seconds} s long. 3 to 15 s work best, so the first ${kept} s are selected. You can choose another part and play it.';

  /// en: 'This recording is only $seconds s long. 3 to 15 s work best, and a short one gives a weaker match.'
  String recordingShort({required Object seconds}) =>
      'This recording is only ${seconds} s long. 3 to 15 s work best, and a short one gives a weaker match.';

  /// en: 'Reading the recording'
  String get readingRecording => 'Reading the recording';

  /// en: '$seconds s selected'
  String selectedLength({required Object seconds}) => '${seconds} s selected';

  /// en: 'Release to import this recording'
  String get dropRecording => 'Release to import this recording';

  /// en: 'This file cannot be used. Drop a recording, one of $formats.'
  String dropUnsupported({required Object formats}) =>
      'This file cannot be used. Drop a recording, one of ${formats}.';

  /// en: 'Choose another…'
  String get chooseAnother => 'Choose another…';
}

// Path: models
class Translations$models$en {
  Translations$models$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Models'
  String get title => 'Models';

  /// en: 'Base models; once downloaded, they can speak'
  String get subtitle => 'Base models; once downloaded, they can speak';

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

  /// en: 'Downloading from $source: $done of $total'
  String downloading({
    required Object source,
    required Object done,
    required Object total,
  }) => 'Downloading from ${source}: ${done} of ${total}';

  /// en: 'Connecting to the download source'
  String get connecting => 'Connecting to the download source';

  /// en: '$speed/s'
  String speed({required Object speed}) => '${speed}/s';

  /// en: '(one) {about $n minute} (other) {about $n minutes}'
  String minutesLeft({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(
        n,
        one: 'about ${n} minute',
        other: 'about ${n} minutes',
      );

  /// en: 'less than a minute'
  String get underMinute => 'less than a minute';

  /// en: 'Checking the downloaded file'
  String get verifying => 'Checking the downloaded file';

  /// en: 'Converting to a usable model'
  String get converting => 'Converting to a usable model';

  /// en: 'Checking the result'
  String get checking => 'Checking the result';

  /// en: 'Paused at $done of $total'
  String paused({required Object done, required Object total}) =>
      'Paused at ${done} of ${total}';

  /// en: 'The file is incomplete or damaged'
  String get damaged => 'The file is incomplete or damaged';

  /// en: 'Delete or move it in its folder, then install again.'
  String get damagedHint =>
      'Delete or move it in its folder, then install again.';

  /// en: 'Show in folder'
  String get showFile => 'Show in folder';

  /// en: 'Use a model file you have'
  String get existing => 'Use a model file you have';

  /// en: 'GGUF files you downloaded or copied from elsewhere work too.'
  String get existingHint =>
      'GGUF files you downloaded or copied from elsewhere work too.';

  /// en: 'Choose file…'
  String get chooseFile => 'Choose file…';

  /// en: 'In use: $name'
  String current({required Object name}) => 'In use: ${name}';

  /// en: 'Using the file you chose'
  String get yourFile => 'Using the file you chose';

  /// en: 'Use the downloaded one'
  String get useDownloaded => 'Use the downloaded one';

  /// en: 'Choose a model file you have…'
  String get chooseExisting => 'Choose a model file you have…';

  /// en: '$name (your file)'
  String userFile({required Object name}) => '${name} (your file)';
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

  /// en: 'Not enough disk space: $needed needed, $available free. Free some space, then choose Resume.'
  String diskFull({required Object needed, required Object available}) =>
      'Not enough disk space: ${needed} needed, ${available} free. Free some space, then choose Resume.';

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

  /// en: '$detail is missing. It holds the speaker's voice, which cannot be restored without it. The training project's environment can extract it again.'
  String missingSpeakerEmbedding({required Object detail}) =>
      '${detail} is missing. It holds the speaker\'s voice, which cannot be restored without it. The training project\'s environment can extract it again.';

  /// en: '$detail is damaged or incomplete. Use another checkpoint, or copy it again.'
  String damagedFile({required Object detail}) =>
      '${detail} is damaged or incomplete. Use another checkpoint, or copy it again.';

  /// en: 'This checkpoint was not saved completely ($detail); training may have been interrupted. Choose another one.'
  String incompleteCheckpoint({required Object detail}) =>
      'This checkpoint was not saved completely (${detail}); training may have been interrupted. Choose another one.';

  /// en: 'This is a complete fine-tuned model, which is not supported. Train a LoRA to import it.'
  String get fullModel =>
      'This is a complete fine-tuned model, which is not supported. Train a LoRA to import it.';

  /// en: 'This is an original base model, not a training result. Choose the folder your training was saved in.'
  String get baseModelFolder =>
      'This is an original base model, not a training result. Choose the folder your training was saved in.';

  /// en: 'It was trained on $detail, which TTS Studio does not support. Train on a supported model instead.'
  String unsupportedVersion({required Object detail}) =>
      'It was trained on ${detail}, which TTS Studio does not support. Train on a supported model instead.';

  /// en: '$detail is not a voice that TTS Studio supports. Choose a training result (LoRA) of Qwen3-TTS, IndexTTS or Irodori-TTS.'
  String unknownLora({required Object detail}) =>
      '${detail} is not a voice that TTS Studio supports. Choose a training result (LoRA) of Qwen3-TTS, IndexTTS or Irodori-TTS.';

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

  /// en: 'The voice strength must be between 0 and $detail.'
  String invalidScale({required Object detail}) =>
      'The voice strength must be between 0 and ${detail}.';

  /// en: '$detail is in PyTorch format and has to be exported with the training project's environment first.'
  String pytorchFormat({required Object detail}) =>
      '${detail} is in PyTorch format and has to be exported with the training project\'s environment first.';

  /// en: 'This Python does not run: $detail. It may have been moved or deleted; choose another one.'
  String pythonUnusable({required Object detail}) =>
      'This Python does not run: ${detail}. It may have been moved or deleted; choose another one.';

  /// en: 'Too old: $detail. Python 3.8 and PyTorch 1.13 or newer are needed; choose another environment.'
  String pythonTooOld({required Object detail}) =>
      'Too old: ${detail}. Python 3.8 and PyTorch 1.13 or newer are needed; choose another environment.';

  /// en: 'This environment lacks $detail. Choose the one used for training; TTS Studio does not install anything into it.'
  String modulesMissing({required Object detail}) =>
      'This environment lacks ${detail}. Choose the one used for training; TTS Studio does not install anything into it.';

  /// en: '$detail holds more than weights, so it was not opened for safety. Save it as safetensors in the training software, or use another checkpoint.'
  String unsafePytorchFile({required Object detail}) =>
      '${detail} holds more than weights, so it was not opened for safety. Save it as safetensors in the training software, or use another checkpoint.';

  /// en: 'This folder is not the original Qwen3-TTS Base model: $detail. Choose the Base model folder used for training.'
  String baseFolderUnusable({required Object detail}) =>
      'This folder is not the original Qwen3-TTS Base model: ${detail}. Choose the Base model folder used for training.';

  /// en: 'This audio cannot be used: $detail. Choose the WAV recording used for training.'
  String audioUnusable({required Object detail}) =>
      'This audio cannot be used: ${detail}. Choose the WAV recording used for training.';

  /// en: 'The export failed: $detail. Try another Python environment; details are in the user/logs folder.'
  String exportFailed({required Object detail}) =>
      'The export failed: ${detail}. Try another Python environment; details are in the user/logs folder.';

  /// en: 'This model is not installed yet; there is no file $detail. Download it, or choose a model file you already have.'
  String modelNotInstalled({required Object detail}) =>
      'This model is not installed yet; there is no file ${detail}. Download it, or choose a model file you already have.';

  /// en: 'The graphics card is out of memory. Close other programs that use it and try again, or switch to settings that need less memory.'
  String get outOfMemory =>
      'The graphics card is out of memory. Close other programs that use it and try again, or switch to settings that need less memory.';

  /// en: 'The graphics driver is too old, so the engine cannot use the graphics card and runs on the CPU or not at all. Update the NVIDIA driver, then start the engine again.'
  String get driverOutdated =>
      'The graphics driver is too old, so the engine cannot use the graphics card and runs on the CPU or not at all. Update the NVIDIA driver, then start the engine again.';

  /// en: 'The engine cannot use the graphics card chosen in its settings. Set the device to Auto; without a usable NVIDIA card it runs on the CPU, which is slower.'
  String get gpuUnavailable =>
      'The engine cannot use the graphics card chosen in its settings. Set the device to Auto; without a usable NVIDIA card it runs on the CPU, which is slower.';

  /// en: 'This graphics card does not support the chosen precision (BF16 and TF32 need an RTX 30 series card or newer). Restore the default precision and start again.'
  String get precisionUnsupported =>
      'This graphics card does not support the chosen precision (BF16 and TF32 need an RTX 30 series card or newer). Restore the default precision and start again.';

  /// en: 'The voice does not fit the base model: it was trained on $detail. Switch the engine to that base model on the Models page, or choose another voice.'
  String voiceMismatch({required Object detail}) =>
      'The voice does not fit the base model: it was trained on ${detail}. Switch the engine to that base model on the Models page, or choose another voice.';

  /// en: 'The voice does not fit the base model: it was trained on a different one. Switch to the matching base model on the Models page, or choose another voice.'
  String get voiceMismatchPlain =>
      'The voice does not fit the base model: it was trained on a different one. Switch to the matching base model on the Models page, or choose another voice.';

  /// en: 'Port in use: $detail is taken by another program or reserved by Windows. Use another port, or close that program and try again.'
  String portInUse({required Object detail}) =>
      'Port in use: ${detail} is taken by another program or reserved by Windows. Use another port, or close that program and try again.';

  /// en: 'That did not work. Try again. If it keeps failing, open Logs at the bottom left for the details.'
  String get other =>
      'That did not work. Try again. If it keeps failing, open Logs at the bottom left for the details.';

  /// en: 'Program files are incomplete: a speech engine is missing, possibly removed by antivirus software. Extract the package again. If it happens again, add the program folder to the antivirus exclusions.'
  String get engineMissing =>
      'Program files are incomplete: a speech engine is missing, possibly removed by antivirus software. Extract the package again. If it happens again, add the program folder to the antivirus exclusions.';

  /// en: 'The speech engine stopped unexpectedly. Try again. If it keeps happening, close other programs that use the GPU or a lot of memory. The log has the details.'
  String get engineExited =>
      'The speech engine stopped unexpectedly. Try again. If it keeps happening, close other programs that use the GPU or a lot of memory. The log has the details.';

  /// en: 'The speech engine did not become ready in time. Try again. If it keeps happening, close other programs that use the GPU or a lot of memory.'
  String get engineTimeout =>
      'The speech engine did not become ready in time. Try again. If it keeps happening, close other programs that use the GPU or a lot of memory.';

  /// en: 'The speech service you entered cannot be reached. Make sure it is running and check its address on the Engines page.'
  String get engineUnreachable =>
      'The speech service you entered cannot be reached. Make sure it is running and check its address on the Engines page.';

  /// en: 'This audio format cannot be opened. Save the recording as MP3, M4A or WAV in your recording app and choose it again.'
  String get audioUnsupported =>
      'This audio format cannot be opened. Save the recording as MP3, M4A or WAV in your recording app and choose it again.';

  /// en: 'This file cannot be read and may be damaged. Choose another recording.'
  String get audioUnreadable =>
      'This file cannot be read and may be damaged. Choose another recording.';
}

// Path: training
class Translations$training$en {
  Translations$training$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'From a training project…'
  String get fromProject => 'From a training project…';

  /// en: 'From a file (.zip, .safetensors)…'
  String get fromFile => 'From a file (.zip, .safetensors)…';

  /// en: 'Choose a training project or output folder'
  String get chooseProject => 'Choose a training project or output folder';

  /// en: 'Choose a voice file'
  String get chooseFile => 'Choose a voice file';

  /// en: 'Import trained voices'
  String get title => 'Import trained voices';

  /// en: 'Looking for training results'
  String get scanning => 'Looking for training results';

  /// en: 'Files are only read; the project is not changed.'
  String get scanningHint => 'Files are only read; the project is not changed.';

  /// en: 'No training results found'
  String get empty => 'No training results found';

  /// en: 'LoRAs of Irodori-TTS and Qwen3-TTS, and LoRAs and condition vectors of IndexTTS are supported. Make sure the folder is the one your training was saved in. Complete fine-tuned models are not supported.'
  String get emptyHint =>
      'LoRAs of Irodori-TTS and Qwen3-TTS, and LoRAs and condition vectors of IndexTTS are supported. Make sure the folder is the one your training was saved in. Complete fine-tuned models are not supported.';

  /// en: 'Choose another folder'
  String get chooseAgain => 'Choose another folder';

  /// en: '(one) {$n folder could not be opened and was skipped} (other) {$n folders could not be opened and were skipped}'
  String unreadable({required num n}) =>
      (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(
        n,
        one: '${n} folder could not be opened and was skipped',
        other: '${n} folders could not be opened and were skipped',
      );

  /// en: 'Select the voices to import. You can take several from one training and compare them afterwards.'
  String get hint =>
      'Select the voices to import. You can take several from one training and compare them afterwards.';

  /// en: 'Import $n'
  String importSelected({required Object n}) => 'Import ${n}';

  /// en: 'final'
  String get finalStage => 'final';

  /// en: 'saved voice'
  String get saved => 'saved voice';

  /// en: 'best'
  String get best => 'best';

  /// en: 'best, step $n'
  String bestStep({required Object n}) => 'best, step ${n}';

  /// en: 'step $n'
  String step({required Object n}) => 'step ${n}';

  /// en: 'epoch $n'
  String epoch({required Object n}) => 'epoch ${n}';

  /// en: 'voice (LoRA)'
  String get kindVoice => 'voice (LoRA)';

  /// en: 'speaker profile'
  String get kindSpeaker => 'speaker profile';

  /// en: 'voice (condition vector)'
  String get kindCondition => 'voice (condition vector)';

  /// en: 'Base model'
  String get base => 'Base model';

  /// en: 'Which model was it trained on?'
  String get baseQuestion => 'Which model was it trained on?';

  /// en: 'The files do not say which model it was trained on; please choose it'
  String get baseUnknown =>
      'The files do not say which model it was trained on; please choose it';

  /// en: 'Choose base model'
  String get chooseBase => 'Choose base model';

  /// en: 'from the training configuration'
  String get evidenceConfig => 'from the training configuration';

  /// en: 'from the voice's record'
  String get evidenceRecord => 'from the voice\'s record';

  /// en: 'from the structure of the weights'
  String get evidenceTensors => 'from the structure of the weights';

  /// en: 'chosen by you'
  String get evidenceUser => 'chosen by you';

  /// en: 'Already in the voice library'
  String get stateImported => 'Already in the voice library';

  /// en: 'Adjust'
  String get adjust => 'Adjust';

  /// en: 'Adjust “$name”'
  String adjustTitle({required Object name}) => 'Adjust “${name}”';

  /// en: 'Name'
  String get name => 'Name';

  /// en: 'Voice strength'
  String get strength => 'Voice strength';

  /// en: 'Raise it when the voice is not close enough, lower it when speech is unclear or distorted. You can change it later on the Speak page.'
  String get strengthHelp =>
      'Raise it when the voice is not close enough, lower it when speech is unclear or distorted. You can change it later on the Speak page.';

  /// en: 'Done'
  String get done => 'Done';

  /// en: 'Export with the project's environment'
  String get export => 'Export with the project\'s environment';

  /// en: 'Export “$name”'
  String exportTitle({required Object name}) => 'Export “${name}”';

  /// en: 'Its weights are in PyTorch format, so the Python environment used for training is needed once to convert them.'
  String get exportAdapter =>
      'Its weights are in PyTorch format, so the Python environment used for training is needed once to convert them.';

  /// en: 'It lacks the speaker's voice, which is computed again from the recording used for training.'
  String get exportSpeaker =>
      'It lacks the speaker\'s voice, which is computed again from the recording used for training.';

  /// en: 'TTS Studio runs its own script. It installs nothing and does not change the training project.'
  String get exportPromise =>
      'TTS Studio runs its own script. It installs nothing and does not change the training project.';

  /// en: 'Python environment'
  String get python => 'Python environment';

  /// en: 'None found in the folder; choose python.exe'
  String get pythonNone => 'None found in the folder; choose python.exe';

  /// en: 'Choose python.exe…'
  String get choosePython => 'Choose python.exe…';

  /// en: 'Checking this environment'
  String get pythonChecking => 'Checking this environment';

  /// en: 'Folder of the original Qwen3-TTS Base model'
  String get baseFolder => 'Folder of the original Qwen3-TTS Base model';

  /// en: 'The one used for training, with config.json and model.safetensors.'
  String get baseFolderHelp =>
      'The one used for training, with config.json and model.safetensors.';

  /// en: 'Recording used for training'
  String get audio => 'Recording used for training';

  /// en: 'Another recording changes the voice.'
  String get audioHelp => 'Another recording changes the voice.';

  /// en: 'Not chosen'
  String get notChosen => 'Not chosen';

  /// en: 'Export'
  String get startExport => 'Export';

  /// en: 'Exporting; this can take a minute or two'
  String get exporting => 'Exporting; this can take a minute or two';

  /// en: 'Exported and ready to import'
  String get exported => 'Exported and ready to import';

  /// en: 'The final version is selected. Import it, or select more to compare them afterwards.'
  String get hintSingle =>
      'The final version is selected. Import it, or select more to compare them afterwards.';

  /// en: 'Select all'
  String get selectAll => 'Select all';

  /// en: 'Select none'
  String get selectNone => 'Select none';
}

// Path: guide
class Translations$guide$en {
  Translations$guide$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Hear your first voice'
  String get title => 'Hear your first voice';

  /// en: 'Skip'
  String get skip => 'Skip';

  /// en: 'Tutorial'
  String get tutorial => 'Tutorial';

  /// en: 'Tutorial (in Chinese)'
  String get tutorialChinese => 'Tutorial (in Chinese)';

  /// en: 'Opens in the browser'
  String get tutorialHint => 'Opens in the browser';

  /// en: 'Getting started'
  String get reopen => 'Getting started';

  /// en: 'Open the three steps again: prepare a model, add a voice, listen'
  String get reopenHint =>
      'Open the three steps again: prepare a model, add a voice, listen';

  /// en: 'Open'
  String get open => 'Open';

  /// en: 'Prepare a model'
  String get stepModel => 'Prepare a model';

  /// en: 'Add a voice'
  String get stepVoice => 'Add a voice';

  /// en: 'Listen'
  String get stepListen => 'Listen';

  /// en: 'What do you have?'
  String get purpose => 'What do you have?';

  /// en: 'A voice I trained'
  String get trained => 'A voice I trained';

  /// en: 'A voice trained with other software (LoRA)'
  String get trainedHint => 'A voice trained with other software (LoRA)';

  /// en: 'Only a recording'
  String get recording => 'Only a recording';

  /// en: 'Imitates the voice in it, no training needed. A phone recording works'
  String get recordingHint =>
      'Imitates the voice in it, no training needed. A phone recording works';

  /// en: 'No recording and no trained voice yet? Record 3 to 15 seconds of one person speaking clearly on your phone, copy it to this computer and come back.'
  String get nothing =>
      'No recording and no trained voice yet? Record 3 to 15 seconds of one person speaking clearly on your phone, copy it to this computer and come back.';

  /// en: 'Which model was it trained on?'
  String get modelTrained => 'Which model was it trained on?';

  /// en: 'Choose a model'
  String get modelRecording => 'Choose a model';

  /// en: 'Not sure? Choose the training folder first; TTS Studio reads it from the files where it can.'
  String get modelUnknown =>
      'Not sure? Choose the training folder first; TTS Studio reads it from the files where it can.';

  /// en: 'Read it from the training folder'
  String get identify => 'Read it from the training folder';

  /// en: 'Recommended'
  String get recommended => 'Recommended';

  /// en: 'Separate control of the emotion'
  String get emotion => 'Separate control of the emotion';

  /// en: '$name cannot be downloaded here yet. Choose a GGUF file you have.'
  String noDownload({required Object name}) =>
      '${name} cannot be downloaded here yet. Choose a GGUF file you have.';

  /// en: 'Choose the folder of your training project and tick the voice to use.'
  String get voiceTrained =>
      'Choose the folder of your training project and tick the voice to use.';

  /// en: 'Voice to use'
  String get voiceChosen => 'Voice to use';

  /// en: 'From a training project…'
  String get importVoice => 'From a training project…';

  /// en: 'From a file…'
  String get importFile => 'From a file…';

  /// en: 'Choose'
  String get choose => 'Choose';

  /// en: 'Nothing added yet'
  String get noneYet => 'Nothing added yet';

  /// en: 'Recording'
  String get reference => 'Recording';

  /// en: 'Choose 3 to 15 seconds of one person speaking clearly. Phone recordings, MP3 and WAV all work, and you can drop the file into the window.'
  String get referenceHint =>
      'Choose 3 to 15 seconds of one person speaking clearly. Phone recordings, MP3 and WAV all work, and you can drop the file into the window.';

  /// en: 'IndexTTS needs a recording even with a trained voice.'
  String get indexReference =>
      'IndexTTS needs a recording even with a trained voice.';

  /// en: 'Choose a recording…'
  String get addReference => 'Choose a recording…';

  /// en: 'What to say'
  String get text => 'What to say';

  /// en: 'Generate and listen'
  String get listen => 'Generate and listen';

  /// en: 'The first time loads the model, which can take a few minutes.'
  String get listenHint =>
      'The first time loads the model, which can take a few minutes.';

  /// en: 'Generating'
  String get generating => 'Generating';

  /// en: 'It works! From now on, type any text on the Synthesis page to hear it.'
  String get success =>
      'It works! From now on, type any text on the Synthesis page to hear it.';

  /// en: 'Start using it'
  String get finish => 'Start using it';

  /// en: 'Finish step 1 first'
  String get needModel => 'Finish step 1 first';

  /// en: 'Finish step 2 first'
  String get needVoice => 'Finish step 2 first';

  /// en: 'Program files are incomplete: the speech engine for it is missing. Extract the package again.'
  String get engineMissing =>
      'Program files are incomplete: the speech engine for it is missing. Extract the package again.';

  /// en: '你好，很高兴认识你。今天天气不错，我们一起出去走走吧。'
  String get sampleZh => '你好，很高兴认识你。今天天气不错，我们一起出去走走吧。';

  /// en: 'こんにちは。今日はとてもいい天気ですね。一緒に散歩に行きましょう。'
  String get sampleJa => 'こんにちは。今日はとてもいい天気ですね。一緒に散歩に行きましょう。';

  /// en: 'Hello, nice to meet you. The weather is lovely today, so let's go for a walk.'
  String get sampleEn =>
      'Hello, nice to meet you. The weather is lovely today, so let\'s go for a walk.';

  /// en: 'Change'
  String get change => 'Change';

  /// en: 'Next'
  String get next => 'Next';

  /// en: 'Using “$name”. You can change it above.'
  String usingVoice({required Object name}) =>
      'Using “${name}”. You can change it above.';

  /// en: 'Generate again'
  String get regenerate => 'Generate again';

  /// en: 'Uses less GPU memory, for modest computers'
  String get lighter => 'Uses less GPU memory, for modest computers';

  /// en: '$step: $value'
  String stepDone({required Object step, required Object value}) =>
      '${step}: ${value}';

  /// en: '$voice, recording “$recording”'
  String voiceAndRecording({
    required Object voice,
    required Object recording,
  }) => '${voice}, recording “${recording}”';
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

  /// en: 'Save as recording'
  String get saveRecording => 'Save as recording';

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
}

// Path: jianying
class Translations$jianying$en {
  Translations$jianying$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Jianying dubbing'
  String get title => 'Jianying dubbing';

  /// en: 'Jianying's text to speech uses the local engine instead. Pick any of its voices: the settings below decide the actual voice and parameters.'
  String get intro =>
      'Jianying\'s text to speech uses the local engine instead. Pick any of its voices: the settings below decide the actual voice and parameters.';

  /// en: 'Service running'
  String get stepGateway => 'Service running';

  /// en: 'Voice engine ready'
  String get stepEngine => 'Voice engine ready';

  /// en: 'Jianying injected'
  String get stepInjected => 'Jianying injected';

  /// en: 'Endpoints'
  String get interface => 'Endpoints';

  /// en: 'Stop service'
  String get stopGateway => 'Stop service';

  /// en: 'Start service'
  String get startGateway => 'Start service';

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

  /// en: 'Voice engine'
  String get voiceEngine => 'Voice engine';

  /// en: 'Save to history'
  String get saveHistory => 'Save to history';

  /// en: 'Audio made for Jianying is also recorded on the History page, so you can replay and reuse it.'
  String get saveHistoryHint =>
      'Audio made for Jianying is also recorded on the History page, so you can replay and reuse it.';

  /// en: 'Choose an engine first.'
  String get chooseEngine => 'Choose an engine first.';

  /// en: 'Parameters can be edited once the engine is ready. While it is not running, Jianying tasks fail unless “Start on request” is on for it on the Engines page.'
  String get engineRequired =>
      'Parameters can be edited once the engine is ready. While it is not running, Jianying tasks fail unless “Start on request” is on for it on the Engines page.';

  /// en: 'Dubbing settings'
  String get voiceSettings => 'Dubbing settings';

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

  /// en: 'For other software'
  String get gateway => 'For other software';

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

  /// en: 'Saved. Applies after the service restarts.'
  String get restartToApply => 'Saved. Applies after the service restarts.';

  /// en: 'Restart now'
  String get restartNow => 'Restart now';

  /// en: 'Changes apply after this service restarts. With “LAN”, other devices on your network can use it too.'
  String get gatewayFooter =>
      'Changes apply after this service restarts. With “LAN”, other devices on your network can use it too.';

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

  /// en: 'Other software can generate speech through this address (HTTP, POST /tts). Jianying uses it too. You can ignore it if you do not need it.'
  String get gatewayHint =>
      'Other software can generate speech through this address (HTTP, POST /tts). Jianying uses it too. You can ignore it if you do not need it.';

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

  /// en: 'Voice library folder'
  String get assetDir => 'Voice library folder';

  /// en: 'Voices and recordings are kept here, one subfolder each.'
  String get assetDirHelp =>
      'Voices and recordings are kept here, one subfolder each.';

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

  /// en: 'With Whisper, checking the project suggests cuts for unlocked, unedited multi-caption takes. Click a time to listen. Only accepted cuts affect exports.'
  String get alignHint =>
      'With Whisper, checking the project suggests cuts for unlocked, unedited multi-caption takes. Click a time to listen. Only accepted cuts affect exports.';

  /// en: 'Ready to align'
  String get readyCuts => 'Ready to align';

  /// en: 'Uncertain — listen and set cuts manually'
  String get verifyCuts => 'Uncertain — listen and set cuts manually';

  /// en: 'Caption cuts:'
  String get activeCuts => 'Caption cuts:';

  /// en: 'Suggested cuts:'
  String get cutHints => 'Suggested cuts:';

  /// en: 'Use caption cuts'
  String get acceptCuts => 'Use caption cuts';

  /// en: 'Apply all confident cuts'
  String get acceptBatch => 'Apply all confident cuts';

  /// en: 'Select flagged units'
  String get selectReview => 'Select flagged units';

  /// en: 'Preview groups'
  String get preview => 'Preview groups';

  /// en: 'Across units (Qwen experiment)'
  String get continuity => 'Across units (Qwen experiment)';

  /// en: 'Reuse codes'
  String get codesMode => 'Reuse codes';

  /// en: 'Re-encode WAV'
  String get audioMode => 'Re-encode WAV';

  /// en: 'Runs in script order. Keeps the fixed reference and borrows only the last same-role take (one chunk, up to 8 s). Legacy takes, warnings, blank lines and scene starts break the chain. Following audio is for playback only.'
  String get continuityHint =>
      'Runs in script order. Keeps the fixed reference and borrows only the last same-role take (one chunk, up to 8 s). Legacy takes, warnings, blank lines and scene starts break the chain. Following audio is for playback only.';

  /// en: 'Reset context here'
  String get sceneStart => 'Reset context here';

  /// en: 'Skip context once'
  String get independentOnce => 'Skip context once';

  /// en: 'Previous codes reused'
  String get codesUsed => 'Previous codes reused';

  /// en: 'Previous WAV re-encoded'
  String get audioUsed => 'Previous WAV re-encoded';

  /// en: 'No previous context'
  String get noPrior => 'No previous context';

  /// en: 'The voice, language or recording changed, so the context was reset'
  String get scopeReset =>
      'The voice, language or recording changed, so the context was reset';

  /// en: 'Not eligible as context'
  String get noCarry => 'Not eligible as context';

  /// en: 'Earlier context changed; audio unchanged'
  String get changedPrior => 'Earlier context changed; audio unchanged';

  /// en: 'Listen across'
  String get checkSeam => 'Listen across';

  /// en: 'Two faster units in a row. Context paused for review.'
  String get accelerating =>
      'Two faster units in a row. Context paused for review.';

  /// en: 'Unit exceeds engine limit. Split into shorter units'
  String get overLimit => 'Unit exceeds engine limit. Split into shorter units';

  /// en: 'Model context full. Shorten the reference or reduce the unit size and split again.'
  String get contextFull =>
      'Model context full. Shorten the reference or reduce the unit size and split again.';

  /// en: 'Import TXT'
  String get importText => 'Import TXT';

  /// en: 'Parse speaker: dialogue'
  String get roleLabels => 'Parse speaker: dialogue';

  /// en: 'Select by role'
  String get selectRole => 'Select by role';

  /// en: 'Lock end boundary'
  String get keepBoundary => 'Lock end boundary';

  /// en: 'Split after caption'
  String get splitAfter => 'Split after caption';

  /// en: 'Resplit to size'
  String get reflow => 'Resplit to size';

  /// en: 'Queued'
  String get inQueue => 'Queued';

  /// en: 'Pause after unit'
  String get pauseAfter => 'Pause after unit';

  /// en: 'Finishing this unit'
  String get pausing => 'Finishing this unit';

  /// en: 'Resume queue'
  String get resumeQueue => 'Resume queue';

  /// en: 'Clear pending queue'
  String get clearQueue => 'Clear pending queue';

  /// en: 'Queue by voice (independent units)'
  String get batchVoices => 'Queue by voice (independent units)';

  /// en: 'Untrimmed original'
  String get original => 'Untrimmed original';

  /// en: 'Dubbing'
  String get title => 'Dubbing';

  /// en: 'Script and segmentation'
  String get script => 'Script and segmentation';

  /// en: 'Paste a script or leave blank to use the synthesis draft'
  String get placeholder =>
      'Paste a script or leave blank to use the synthesis draft';

  /// en: 'Character / style'
  String get actor => 'Character / style';

  /// en: 'Group sentences'
  String get group => 'Group sentences';

  /// en: 'Independent'
  String get independent => 'Independent';

  /// en: 'Keep line breaks'
  String get lines => 'Keep line breaks';

  /// en: 'Unit length'
  String get limit => 'Unit length';

  /// en: 'New project'
  String get newProject => 'New project';

  /// en: 'Append'
  String get append => 'Append';

  /// en: 'Open project'
  String get open => 'Open project';

  /// en: 'Resume'
  String get recent => 'Resume';

  /// en: 'Toggle all'
  String get all => 'Toggle all';

  /// en: 'Assign synthesis settings'
  String get assign => 'Assign synthesis settings';

  /// en: 'Review'
  String get review => 'Review';

  /// en: 'Generate pending'
  String get queue => 'Generate pending';

  /// en: 'Regenerate selected'
  String get batch => 'Regenerate selected';

  /// en: 'Export WAV and SRT'
  String get export => 'Export WAV and SRT';

  /// en: 'Selected'
  String get selected => 'Selected';

  /// en: 'Select'
  String get select => 'Select';

  /// en: 'Lock'
  String get lock => 'Lock';

  /// en: 'Locked'
  String get locked => 'Locked';

  /// en: 'Processed'
  String get listen => 'Processed';

  /// en: 'With neighbors'
  String get context => 'With neighbors';

  /// en: 'Edit text and timing'
  String get edit => 'Edit text and timing';

  /// en: 'Generate using previous take once (experimental)'
  String get assisted => 'Generate using previous take once (experimental)';

  /// en: 'Regenerate'
  String get redo => 'Regenerate';

  /// en: 'Merge down'
  String get merge => 'Merge down';

  /// en: 'Split first'
  String get split => 'Split first';

  /// en: 'Dismiss'
  String get ignore => 'Dismiss';

  /// en: 'Compare and select'
  String get versions => 'Compare and select';

  /// en: 'Check the time range and subtitle boundaries'
  String get badRange => 'Check the time range and subtitle boundaries';

  /// en: 'Save as recording'
  String get reference => 'Save as recording';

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

  /// en: 'Use the actual words in the recording, not the target script.'
  String get literal =>
      'Use the actual words in the recording, not the target script.';

  /// en: 'Choose audition clip'
  String get audition => 'Choose audition clip';

  /// en: 'Also save a style preset'
  String get saveStyle => 'Also save a style preset';

  /// en: 'Name already in use'
  String get duplicate => 'Name already in use';

  /// en: 'One caption per line'
  String get captions => 'One caption per line';

  /// en: 'Regenerate after text changes. Check the transition to unchanged neighbors.'
  String get neighbors =>
      'Regenerate after text changes. Check the transition to unchanged neighbors.';

  /// en: 'Caption cuts (original seconds, comma separated)'
  String get cuts => 'Caption cuts (original seconds, comma separated)';

  /// en: 'Estimated alignment — review caption boundaries'
  String get estimated => 'Estimated alignment — review caption boundaries';

  /// en: 'Engine controls (set in Synthesis)'
  String get nativeTiming => 'Engine controls (set in Synthesis)';

  /// en: 'Keep gaps fixed'
  String get lockGaps => 'Keep gaps fixed';

  /// en: 'Estimated duration'
  String get totalTime => 'Estimated duration';

  /// en: 'Original'
  String get sourceTime => 'Original';

  /// en: 'Effective tempo'
  String get effectiveTempo => 'Effective tempo';

  /// en: 'Post-processing, not model delivery'
  String get post => 'Post-processing, not model delivery';

  /// en: 'Tempo'
  String get speed => 'Tempo';

  /// en: 'Pitch (semitones)'
  String get pitch => 'Pitch (semitones)';

  /// en: 'Sentence gap (s)'
  String get sentence => 'Sentence gap (s)';

  /// en: 'Unit gap (s)'
  String get pause => 'Unit gap (s)';

  /// en: 'Target seconds (0 off)'
  String get target => 'Target seconds (0 off)';

  /// en: 'Normalize and limit'
  String get normalize => 'Normalize and limit';

  /// en: 'Outside ±12% — revise or regenerate'
  String get tooFar => 'Outside ±12% — revise or regenerate';

  /// en: 'Text changed — regenerate or revert'
  String get stale => 'Text changed — regenerate or revert';

  /// en: 'Voice similarity'
  String get similarity => 'Voice similarity';

  /// en: 'Takes changed. Please scan again.'
  String get changedTakes => 'Takes changed. Please scan again.';

  /// en: 'Play filtered takes'
  String get playBatch => 'Play filtered takes';

  /// en: 'Stop playback'
  String get stopBatch => 'Stop playback';

  /// en: 'Select only unlocked suspects'
  String get redoFlags => 'Select only unlocked suspects';

  /// en: 'Select for retake'
  String get redoOne => 'Select for retake';

  /// en: 'Show project report'
  String get report => 'Show project report';

  /// en: 'Play a timestamp or the whole take. Values show take / group median. Pitch notes alone do not flag a take.'
  String get reviewHint =>
      'Play a timestamp or the whole take. Values show take / group median. Pitch notes alone do not flag a take.';

  /// en: 'False positives / negatives'
  String get errors => 'False positives / negatives';

  /// en: 'Whole take'
  String get whole => 'Whole take';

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

  /// en: 'Duplicate recording'
  String get same => 'Duplicate recording';

  /// en: 'Possible omission'
  String get omission => 'Possible omission';

  /// en: 'Possible repetition'
  String get repeat => 'Possible repetition';

  /// en: 'Unexpected words'
  String get extra => 'Unexpected words';

  /// en: 'Possible misreading'
  String get substitution => 'Possible misreading';

  /// en: 'Consecutive ASR differences'
  String get asrRun => 'Consecutive ASR differences';

  /// en: 'Accelerating'
  String get faster => 'Accelerating';

  /// en: 'Continuous voice drift'
  String get drift => 'Continuous voice drift';

  /// en: 'Differs from the group's voice'
  String get different => 'Differs from the group\'s voice';

  /// en: 'Level outlier'
  String get level => 'Level outlier';

  /// en: 'Tempo outlier'
  String get tempo => 'Tempo outlier';

  /// en: 'Note: different pitch'
  String get register => 'Note: different pitch';

  /// en: 'High pitch and level'
  String get loud => 'High pitch and level';

  /// en: 'Note: narrow pitch range'
  String get narrow => 'Note: narrow pitch range';

  /// en: 'Dubbing review'
  String get laboratory => 'Dubbing review';

  /// en: 'Python interpreter'
  String get python => 'Python interpreter';

  /// en: 'Local Qwen3-TTS checkout with models'
  String get root => 'Local Qwen3-TTS checkout with models';

  /// en: 'Whisper model folder (optional)'
  String get whisper => 'Whisper model folder (optional)';

  /// en: 'Check voice drift'
  String get speaker => 'Check voice drift';

  /// en: 'Pronunciations (optional JSON)'
  String get aliases => 'Pronunciations (optional JSON)';

  /// en: 'Check project'
  String get analyze => 'Check project';

  /// en: 'Analyze WAV folder'
  String get scan => 'Analyze WAV folder';

  /// en: 'Check project takes or local WAVs with matching TXT transcripts. Listen and flag issues without modifying audio.'
  String get libraryHint =>
      'Check project takes or local WAVs with matching TXT transcripts. Listen and flag issues without modifying audio.';

  /// en: 'Choose a local Python executable'
  String get workerFailed => 'Choose a local Python executable';

  /// en: 'Script'
  String get reviewText => 'Script';

  /// en: 'Human label'
  String get annotation => 'Human label';

  /// en: 'Acceptable'
  String get ok => 'Acceptable';

  /// en: 'Problem'
  String get bad => 'Problem';

  /// en: 'Previous'
  String get previous => 'Previous';

  /// en: 'Next'
  String get next => 'Next';

  /// en: 'This needs FFmpeg. Install it, add it to PATH and open TTS Studio again.'
  String get noFfmpeg =>
      'This needs FFmpeg. Install it, add it to PATH and open TTS Studio again.';

  /// en: 'Segment $n has no recording, or its text changed after it was made'
  String missingTake({required Object n}) =>
      'Segment ${n} has no recording, or its text changed after it was made';

  /// en: 'The duration or speed set for segment $n cannot be reached. Adjust it.'
  String badTiming({required Object n}) =>
      'The duration or speed set for segment ${n} cannot be reached. Adjust it.';

  /// en: 'The caption boundaries are uncertain. Set them in the text and timing editor before splitting.'
  String get uncertainSplit =>
      'The caption boundaries are uncertain. Set them in the text and timing editor before splitting.';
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
          'app.library' => 'Voice library',
          'app.jianying' => 'Jianying',
          'app.history' => 'History',
          'app.settings' => 'Settings',
          'app.logs' => 'Logs',
          'app.starting' => 'Starting',
          'app.startupFailed' => ({
            required Object error,
          }) => 'Startup failed: ${error}',
          'app.gateway' => 'Service for other software',
          'app.engineFailed' => ({
            required Object name,
          }) => '${name} did not start',
          'app.engineLoading' => ({required Object name}) => 'Loading ${name}',
          'app.gatewayFailed' => 'The service for other software did not start',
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
            required Object seconds,
          }) => 'Generating, ${seconds} s so far',
          'synthesis.loadingModel' => ({
            required Object seconds,
          }) => 'Loading the model, ${seconds} s so far. The first time can take a few minutes.',
          'synthesis.allResults' => 'Show all',
          'params.unsupportedReference' => 'This engine version cannot give a trained voice the delivery of a recording',
          'params.incompatible' => ({
            required Object fields,
          }) => 'These settings no longer work. Choose them again: ${fields}',
          'params.title' => 'Parameters',
          'params.refresh' => 'Refresh parameters and voice library',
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
          'params.auto' => 'Auto',
          'params.preview' => 'Preview',
          'params.chooseFolder' => 'Choose a folder',
          'params.chooseFile' => 'Choose a file',
          'params.noAsset' => 'None',
          'params.notInLibrary' => 'Not in the voice library',
          'params.noReferences' =>
            'No recordings yet. Choose one with the microphone button.',
          'params.noAssets' => 'The voice library has none of these yet.',
          'params.required' => 'Required',
          'params.tooSmall' => ({
            required Object min,
          }) => 'Must be at least ${min}',
          'params.tooLarge' => ({
            required Object max,
          }) => 'Must be at most ${max}',
          'params.notNumber' => 'Enter a number',
          'params.chooseAgain' => 'Choose again',
          'params.chooseRecording' => 'Choose a recording…',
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
          'engines.autoStartHint' => 'Starts this engine when the app opens.',
          'engines.onDemand' => 'Start on request',
          'engines.onDemandHint' => 'Starts the engine when other software asks for speech while it is not running. At the limit of running engines the request fails instead of stopping another engine.',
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
          'engines.scanProblemsHint' => 'They lack files or have invalid content and were skipped. The log has the details.',
          'engines.runtimeInfo' => 'Runtime',
          'library.kindReference' => 'Recording',
          'library.kindQwen3Voice' => 'Qwen3 voice',
          'library.kindIrodoriLora' => 'Irodori voice',
          'library.kindSpeakerEmbedding' => 'Speaker profile',
          'library.kindGptCondition' => 'IndexTTS voice (condition vector)',
          'library.kindS2melLora' => 'IndexTTS voice (LoRA)',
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
          'library.importReference' =>
            'Recording (phone recording, MP3, WAV and more)…',
          'library.importTitle' => 'Import recording',
          'library.type' => 'Type',
          'library.allTypes' => 'All types',
          'library.allEngines' => 'All engines',
          'library.openFolder' => 'Open voice library folder',
          'library.import' => 'Import',
          'library.readFailed' => ({
            required Object error,
          }) => 'The voice library cannot be read. ${error}',
          'library.reading' => 'Reading the voice library',
          'library.empty' => 'The voice library is empty',
          'library.emptyHint' => 'Import a voice from a training project or add a recording. You can also drop a recording here.',
          'library.unreadable' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('en'))(
                  n,
                  one: '${n} folder could not be read',
                  other: '${n} folders could not be read',
                ),
          'library.noMatches' => 'No voices or recordings match the filters',
          'library.deleted' => ({required Object name}) => 'Deleted “${name}”',
          'library.openInExplorer' => 'Open in File Explorer',
          'library.imported' => ({
            required Object name,
          }) => 'Imported “${name}”',
          'library.name' => 'Name',
          'library.referenceText' => 'Words in the recording',
          'library.referenceTextHelp' => 'Write down exactly what is said for a closer match. It also works without; leave it empty when the voice will speak another language.',
          'library.language' => 'Language',
          'library.unreadableHint' => 'Their content is incomplete, so they were skipped. The log has the details.',
          'library.deleteVoice' => 'Delete voice',
          'library.deleteRecording' => 'Delete recording',
          'library.deleteVoiceMessage' => ({
            required Object name,
          }) => 'Delete “${name}” from TTS Studio? Only the copy in the app is deleted. The files in your training folder stay.',
          'library.deleteRecordingMessage' => ({
            required Object name,
          }) => 'Delete “${name}” from TTS Studio? Only the copy in the app is deleted. The file you chose stays.',
          'library.nameRequired' => 'Enter a name',
          'library.recordingLength' => ({
            required Object seconds,
          }) => '${seconds} s long',
          'library.recordingLong' => ({
            required Object seconds,
            required Object kept,
          }) => 'This recording is ${seconds} s long. 3 to 15 s work best, so the first ${kept} s are selected. You can choose another part and play it.',
          'library.recordingShort' => ({
            required Object seconds,
          }) => 'This recording is only ${seconds} s long. 3 to 15 s work best, and a short one gives a weaker match.',
          'library.readingRecording' => 'Reading the recording',
          'library.selectedLength' => ({
            required Object seconds,
          }) => '${seconds} s selected',
          'library.dropRecording' => 'Release to import this recording',
          'library.dropUnsupported' => ({
            required Object formats,
          }) => 'This file cannot be used. Drop a recording, one of ${formats}.',
          'library.chooseAnother' => 'Choose another…',
          'models.title' => 'Models',
          'models.subtitle' => 'Base models; once downloaded, they can speak',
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
            required Object done,
            required Object total,
          }) => 'Downloading from ${source}: ${done} of ${total}',
          'models.connecting' => 'Connecting to the download source',
          'models.speed' => ({required Object speed}) => '${speed}/s',
          'models.minutesLeft' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('en'))(
                  n,
                  one: 'about ${n} minute',
                  other: 'about ${n} minutes',
                ),
          'models.underMinute' => 'less than a minute',
          'models.verifying' => 'Checking the downloaded file',
          'models.converting' => 'Converting to a usable model',
          'models.checking' => 'Checking the result',
          'models.paused' => ({
            required Object done,
            required Object total,
          }) => 'Paused at ${done} of ${total}',
          'models.damaged' => 'The file is incomplete or damaged',
          'models.damagedHint' =>
            'Delete or move it in its folder, then install again.',
          'models.showFile' => 'Show in folder',
          'models.existing' => 'Use a model file you have',
          'models.existingHint' =>
            'GGUF files you downloaded or copied from elsewhere work too.',
          'models.chooseFile' => 'Choose file…',
          'models.current' => ({required Object name}) => 'In use: ${name}',
          'models.yourFile' => 'Using the file you chose',
          'models.useDownloaded' => 'Use the downloaded one',
          'models.chooseExisting' => 'Choose a model file you have…',
          'models.userFile' => ({
            required Object name,
          }) => '${name} (your file)',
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
          }) => 'Not enough disk space: ${needed} needed, ${available} free. Free some space, then choose Resume.',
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
          'problem.missingSpeakerEmbedding' => ({
            required Object detail,
          }) => '${detail} is missing. It holds the speaker\'s voice, which cannot be restored without it. The training project\'s environment can extract it again.',
          'problem.damagedFile' => ({
            required Object detail,
          }) => '${detail} is damaged or incomplete. Use another checkpoint, or copy it again.',
          'problem.incompleteCheckpoint' => ({
            required Object detail,
          }) => 'This checkpoint was not saved completely (${detail}); training may have been interrupted. Choose another one.',
          'problem.fullModel' => 'This is a complete fine-tuned model, which is not supported. Train a LoRA to import it.',
          'problem.baseModelFolder' => 'This is an original base model, not a training result. Choose the folder your training was saved in.',
          'problem.unsupportedVersion' => ({
            required Object detail,
          }) => 'It was trained on ${detail}, which TTS Studio does not support. Train on a supported model instead.',
          'problem.unknownLora' => ({
            required Object detail,
          }) => '${detail} is not a voice that TTS Studio supports. Choose a training result (LoRA) of Qwen3-TTS, IndexTTS or Irodori-TTS.',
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
          }) => 'The voice strength must be between 0 and ${detail}.',
          'problem.pytorchFormat' => ({
            required Object detail,
          }) => '${detail} is in PyTorch format and has to be exported with the training project\'s environment first.',
          'problem.pythonUnusable' => ({
            required Object detail,
          }) => 'This Python does not run: ${detail}. It may have been moved or deleted; choose another one.',
          'problem.pythonTooOld' => ({
            required Object detail,
          }) => 'Too old: ${detail}. Python 3.8 and PyTorch 1.13 or newer are needed; choose another environment.',
          'problem.modulesMissing' => ({
            required Object detail,
          }) => 'This environment lacks ${detail}. Choose the one used for training; TTS Studio does not install anything into it.',
          'problem.unsafePytorchFile' => ({
            required Object detail,
          }) => '${detail} holds more than weights, so it was not opened for safety. Save it as safetensors in the training software, or use another checkpoint.',
          'problem.baseFolderUnusable' => ({
            required Object detail,
          }) => 'This folder is not the original Qwen3-TTS Base model: ${detail}. Choose the Base model folder used for training.',
          'problem.audioUnusable' => ({
            required Object detail,
          }) => 'This audio cannot be used: ${detail}. Choose the WAV recording used for training.',
          'problem.exportFailed' => ({
            required Object detail,
          }) => 'The export failed: ${detail}. Try another Python environment; details are in the user/logs folder.',
          'problem.modelNotInstalled' => ({
            required Object detail,
          }) => 'This model is not installed yet; there is no file ${detail}. Download it, or choose a model file you already have.',
          'problem.outOfMemory' => 'The graphics card is out of memory. Close other programs that use it and try again, or switch to settings that need less memory.',
          'problem.driverOutdated' => 'The graphics driver is too old, so the engine cannot use the graphics card and runs on the CPU or not at all. Update the NVIDIA driver, then start the engine again.',
          'problem.gpuUnavailable' => 'The engine cannot use the graphics card chosen in its settings. Set the device to Auto; without a usable NVIDIA card it runs on the CPU, which is slower.',
          'problem.precisionUnsupported' => 'This graphics card does not support the chosen precision (BF16 and TF32 need an RTX 30 series card or newer). Restore the default precision and start again.',
          'problem.voiceMismatch' => ({
            required Object detail,
          }) => 'The voice does not fit the base model: it was trained on ${detail}. Switch the engine to that base model on the Models page, or choose another voice.',
          'problem.voiceMismatchPlain' => 'The voice does not fit the base model: it was trained on a different one. Switch to the matching base model on the Models page, or choose another voice.',
          'problem.portInUse' => ({
            required Object detail,
          }) => 'Port in use: ${detail} is taken by another program or reserved by Windows. Use another port, or close that program and try again.',
          'problem.other' => 'That did not work. Try again. If it keeps failing, open Logs at the bottom left for the details.',
          'problem.engineMissing' => 'Program files are incomplete: a speech engine is missing, possibly removed by antivirus software. Extract the package again. If it happens again, add the program folder to the antivirus exclusions.',
          'problem.engineExited' => 'The speech engine stopped unexpectedly. Try again. If it keeps happening, close other programs that use the GPU or a lot of memory. The log has the details.',
          'problem.engineTimeout' => 'The speech engine did not become ready in time. Try again. If it keeps happening, close other programs that use the GPU or a lot of memory.',
          'problem.engineUnreachable' => 'The speech service you entered cannot be reached. Make sure it is running and check its address on the Engines page.',
          'problem.audioUnsupported' => 'This audio format cannot be opened. Save the recording as MP3, M4A or WAV in your recording app and choose it again.',
          'problem.audioUnreadable' => 'This file cannot be read and may be damaged. Choose another recording.',
          'training.fromProject' => 'From a training project…',
          'training.fromFile' => 'From a file (.zip, .safetensors)…',
          'training.chooseProject' =>
            'Choose a training project or output folder',
          'training.chooseFile' => 'Choose a voice file',
          'training.title' => 'Import trained voices',
          'training.scanning' => 'Looking for training results',
          'training.scanningHint' =>
            'Files are only read; the project is not changed.',
          'training.empty' => 'No training results found',
          'training.emptyHint' => 'LoRAs of Irodori-TTS and Qwen3-TTS, and LoRAs and condition vectors of IndexTTS are supported. Make sure the folder is the one your training was saved in. Complete fine-tuned models are not supported.',
          'training.chooseAgain' => 'Choose another folder',
          'training.unreadable' =>
            ({required num n}) =>
                (_root.$meta.cardinalResolver ??
                PluralResolvers.cardinal('en'))(
                  n,
                  one: '${n} folder could not be opened and was skipped',
                  other: '${n} folders could not be opened and were skipped',
                ),
          'training.hint' => 'Select the voices to import. You can take several from one training and compare them afterwards.',
          'training.importSelected' => ({required Object n}) => 'Import ${n}',
          'training.finalStage' => 'final',
          'training.saved' => 'saved voice',
          'training.best' => 'best',
          'training.bestStep' => ({required Object n}) => 'best, step ${n}',
          'training.step' => ({required Object n}) => 'step ${n}',
          'training.epoch' => ({required Object n}) => 'epoch ${n}',
          'training.kindVoice' => 'voice (LoRA)',
          'training.kindSpeaker' => 'speaker profile',
          'training.kindCondition' => 'voice (condition vector)',
          'training.base' => 'Base model',
          'training.baseQuestion' => 'Which model was it trained on?',
          'training.baseUnknown' => 'The files do not say which model it was trained on; please choose it',
          'training.chooseBase' => 'Choose base model',
          'training.evidenceConfig' => 'from the training configuration',
          'training.evidenceRecord' => 'from the voice\'s record',
          'training.evidenceTensors' => 'from the structure of the weights',
          'training.evidenceUser' => 'chosen by you',
          'training.stateImported' => 'Already in the voice library',
          'training.adjust' => 'Adjust',
          'training.adjustTitle' => ({
            required Object name,
          }) => 'Adjust “${name}”',
          'training.name' => 'Name',
          'training.strength' => 'Voice strength',
          'training.strengthHelp' => 'Raise it when the voice is not close enough, lower it when speech is unclear or distorted. You can change it later on the Speak page.',
          'training.done' => 'Done',
          'training.export' => 'Export with the project\'s environment',
          'training.exportTitle' => ({
            required Object name,
          }) => 'Export “${name}”',
          'training.exportAdapter' => 'Its weights are in PyTorch format, so the Python environment used for training is needed once to convert them.',
          'training.exportSpeaker' => 'It lacks the speaker\'s voice, which is computed again from the recording used for training.',
          'training.exportPromise' => 'TTS Studio runs its own script. It installs nothing and does not change the training project.',
          'training.python' => 'Python environment',
          'training.pythonNone' =>
            'None found in the folder; choose python.exe',
          'training.choosePython' => 'Choose python.exe…',
          'training.pythonChecking' => 'Checking this environment',
          'training.baseFolder' =>
            'Folder of the original Qwen3-TTS Base model',
          'training.baseFolderHelp' => 'The one used for training, with config.json and model.safetensors.',
          'training.audio' => 'Recording used for training',
          'training.audioHelp' => 'Another recording changes the voice.',
          'training.notChosen' => 'Not chosen',
          'training.startExport' => 'Export',
          'training.exporting' => 'Exporting; this can take a minute or two',
          'training.exported' => 'Exported and ready to import',
          'training.hintSingle' => 'The final version is selected. Import it, or select more to compare them afterwards.',
          'training.selectAll' => 'Select all',
          'training.selectNone' => 'Select none',
          'guide.title' => 'Hear your first voice',
          'guide.skip' => 'Skip',
          'guide.tutorial' => 'Tutorial',
          'guide.tutorialChinese' => 'Tutorial (in Chinese)',
          'guide.tutorialHint' => 'Opens in the browser',
          'guide.reopen' => 'Getting started',
          'guide.reopenHint' =>
            'Open the three steps again: prepare a model, add a voice, listen',
          'guide.open' => 'Open',
          'guide.stepModel' => 'Prepare a model',
          'guide.stepVoice' => 'Add a voice',
          'guide.stepListen' => 'Listen',
          'guide.purpose' => 'What do you have?',
          'guide.trained' => 'A voice I trained',
          'guide.trainedHint' => 'A voice trained with other software (LoRA)',
          'guide.recording' => 'Only a recording',
          'guide.recordingHint' => 'Imitates the voice in it, no training needed. A phone recording works',
          'guide.nothing' => 'No recording and no trained voice yet? Record 3 to 15 seconds of one person speaking clearly on your phone, copy it to this computer and come back.',
          'guide.modelTrained' => 'Which model was it trained on?',
          'guide.modelRecording' => 'Choose a model',
          'guide.modelUnknown' => 'Not sure? Choose the training folder first; TTS Studio reads it from the files where it can.',
          'guide.identify' => 'Read it from the training folder',
          'guide.recommended' => 'Recommended',
          'guide.emotion' => 'Separate control of the emotion',
          'guide.noDownload' => ({
            required Object name,
          }) => '${name} cannot be downloaded here yet. Choose a GGUF file you have.',
          'guide.voiceTrained' => 'Choose the folder of your training project and tick the voice to use.',
          'guide.voiceChosen' => 'Voice to use',
          'guide.importVoice' => 'From a training project…',
          'guide.importFile' => 'From a file…',
          'guide.choose' => 'Choose',
          'guide.noneYet' => 'Nothing added yet',
          'guide.reference' => 'Recording',
          'guide.referenceHint' => 'Choose 3 to 15 seconds of one person speaking clearly. Phone recordings, MP3 and WAV all work, and you can drop the file into the window.',
          'guide.indexReference' =>
            'IndexTTS needs a recording even with a trained voice.',
          'guide.addReference' => 'Choose a recording…',
          'guide.text' => 'What to say',
          'guide.listen' => 'Generate and listen',
          'guide.listenHint' =>
            'The first time loads the model, which can take a few minutes.',
          'guide.generating' => 'Generating',
          'guide.success' => 'It works! From now on, type any text on the Synthesis page to hear it.',
          'guide.finish' => 'Start using it',
          'guide.needModel' => 'Finish step 1 first',
          'guide.needVoice' => 'Finish step 2 first',
          'guide.engineMissing' => 'Program files are incomplete: the speech engine for it is missing. Extract the package again.',
          'guide.sampleZh' => '你好，很高兴认识你。今天天气不错，我们一起出去走走吧。',
          'guide.sampleJa' => 'こんにちは。今日はとてもいい天気ですね。一緒に散歩に行きましょう。',
          'guide.sampleEn' => 'Hello, nice to meet you. The weather is lovely today, so let\'s go for a walk.',
          'guide.change' => 'Change',
          'guide.next' => 'Next',
          'guide.usingVoice' => ({
            required Object name,
          }) => 'Using “${name}”. You can change it above.',
          'guide.regenerate' => 'Generate again',
          'guide.lighter' => 'Uses less GPU memory, for modest computers',
          'guide.stepDone' => ({
            required Object step,
            required Object value,
          }) => '${step}: ${value}',
          'guide.voiceAndRecording' => ({
            required Object voice,
            required Object recording,
          }) => '${voice}, recording “${recording}”',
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
          'history.saveRecording' => 'Save as recording',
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
          'jianying.title' => 'Jianying dubbing',
          'jianying.intro' => 'Jianying\'s text to speech uses the local engine instead. Pick any of its voices: the settings below decide the actual voice and parameters.',
          'jianying.stepGateway' => 'Service running',
          'jianying.stepEngine' => 'Voice engine ready',
          _ => null,
        } ??
        switch (path) {
          'jianying.stepInjected' => 'Jianying injected',
          'jianying.interface' => 'Endpoints',
          'jianying.stopGateway' => 'Stop service',
          'jianying.startGateway' => 'Start service',
          'jianying.injected' => 'Injected',
          'jianying.injecting' => 'Injecting',
          'jianying.unresponsive' => 'Not responding',
          'jianying.offline' => 'Not connected',
          'jianying.injection' => 'Jianying injection',
          'jianying.process' => 'Jianying process',
          'jianying.port' => 'Gateway port',
          'jianying.reinject' => 'Inject again',
          'jianying.inject' => 'Inject into Jianying',
          'jianying.voiceEngine' => 'Voice engine',
          'jianying.saveHistory' => 'Save to history',
          'jianying.saveHistoryHint' => 'Audio made for Jianying is also recorded on the History page, so you can replay and reuse it.',
          'jianying.chooseEngine' => 'Choose an engine first.',
          'jianying.engineRequired' => 'Parameters can be edited once the engine is ready. While it is not running, Jianying tasks fail unless “Start on request” is on for it on the Engines page.',
          'jianying.voiceSettings' => 'Dubbing settings',
          'jianying.useDraft' => 'Use Synthesis parameters',
          'jianying.draftMismatch' => 'The Synthesis page has a different engine selected. Switch it to this one first.',
          'jianying.draftApplied' => 'Using the Synthesis parameters',
          'jianying.defaultsApplied' => 'Default parameters restored',
          'jianying.failed' => 'Jianying could not be connected. Close it, open it again and choose “Inject”.',
          'settings.appearance' => 'Appearance',
          'settings.gateway' => 'For other software',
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
            'Saved. Applies after the service restarts.',
          'settings.restartNow' => 'Restart now',
          'settings.gatewayFooter' => 'Changes apply after this service restarts. With “LAN”, other devices on your network can use it too.',
          'settings.listenAddress' => 'Listen address',
          'settings.localOnly' => 'This PC (127.0.0.1)',
          'settings.lan' => 'LAN (0.0.0.0)',
          'settings.port' => 'Port',
          'settings.gatewayAutoStart' => 'Start with TTS Studio',
          'settings.gatewayHint' => 'Other software can generate speech through this address (HTTP, POST /tts). Jianying uses it too. You can ignore it if you do not need it.',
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
          'settings.assetDir' => 'Voice library folder',
          'settings.assetDirHelp' =>
            'Voices and recordings are kept here, one subfolder each.',
          'settings.engineDirs' => 'Engine folders',
          'settings.engineDirsHelp' => 'Subfolders containing engine.json are picked up. Separate several folders with semicolons.',
          'settings.settingsFile' => 'Settings file',
          'settings.showSettingsFile' => 'Show settings file',
          'settings.otherPort' => 'Use another port',
          'settings.portChanged' => ({
            required Object port,
          }) => 'Port ${port} is used now. Software set to the old address needs the new one.',
          'settings.general' => 'General',
          'production.alignHint' => 'With Whisper, checking the project suggests cuts for unlocked, unedited multi-caption takes. Click a time to listen. Only accepted cuts affect exports.',
          'production.readyCuts' => 'Ready to align',
          'production.verifyCuts' => 'Uncertain — listen and set cuts manually',
          'production.activeCuts' => 'Caption cuts:',
          'production.cutHints' => 'Suggested cuts:',
          'production.acceptCuts' => 'Use caption cuts',
          'production.acceptBatch' => 'Apply all confident cuts',
          'production.selectReview' => 'Select flagged units',
          'production.preview' => 'Preview groups',
          'production.continuity' => 'Across units (Qwen experiment)',
          'production.codesMode' => 'Reuse codes',
          'production.audioMode' => 'Re-encode WAV',
          'production.continuityHint' => 'Runs in script order. Keeps the fixed reference and borrows only the last same-role take (one chunk, up to 8 s). Legacy takes, warnings, blank lines and scene starts break the chain. Following audio is for playback only.',
          'production.sceneStart' => 'Reset context here',
          'production.independentOnce' => 'Skip context once',
          'production.codesUsed' => 'Previous codes reused',
          'production.audioUsed' => 'Previous WAV re-encoded',
          'production.noPrior' => 'No previous context',
          'production.scopeReset' => 'The voice, language or recording changed, so the context was reset',
          'production.noCarry' => 'Not eligible as context',
          'production.changedPrior' =>
            'Earlier context changed; audio unchanged',
          'production.checkSeam' => 'Listen across',
          'production.accelerating' =>
            'Two faster units in a row. Context paused for review.',
          'production.overLimit' =>
            'Unit exceeds engine limit. Split into shorter units',
          'production.contextFull' => 'Model context full. Shorten the reference or reduce the unit size and split again.',
          'production.importText' => 'Import TXT',
          'production.roleLabels' => 'Parse speaker: dialogue',
          'production.selectRole' => 'Select by role',
          'production.keepBoundary' => 'Lock end boundary',
          'production.splitAfter' => 'Split after caption',
          'production.reflow' => 'Resplit to size',
          'production.inQueue' => 'Queued',
          'production.pauseAfter' => 'Pause after unit',
          'production.pausing' => 'Finishing this unit',
          'production.resumeQueue' => 'Resume queue',
          'production.clearQueue' => 'Clear pending queue',
          'production.batchVoices' => 'Queue by voice (independent units)',
          'production.original' => 'Untrimmed original',
          'production.title' => 'Dubbing',
          'production.script' => 'Script and segmentation',
          'production.placeholder' =>
            'Paste a script or leave blank to use the synthesis draft',
          'production.actor' => 'Character / style',
          'production.group' => 'Group sentences',
          'production.independent' => 'Independent',
          'production.lines' => 'Keep line breaks',
          'production.limit' => 'Unit length',
          'production.newProject' => 'New project',
          'production.append' => 'Append',
          'production.open' => 'Open project',
          'production.recent' => 'Resume',
          'production.all' => 'Toggle all',
          'production.assign' => 'Assign synthesis settings',
          'production.review' => 'Review',
          'production.queue' => 'Generate pending',
          'production.batch' => 'Regenerate selected',
          'production.export' => 'Export WAV and SRT',
          'production.selected' => 'Selected',
          'production.select' => 'Select',
          'production.lock' => 'Lock',
          'production.locked' => 'Locked',
          'production.listen' => 'Processed',
          'production.context' => 'With neighbors',
          'production.edit' => 'Edit text and timing',
          'production.assisted' =>
            'Generate using previous take once (experimental)',
          'production.redo' => 'Regenerate',
          'production.merge' => 'Merge down',
          'production.split' => 'Split first',
          'production.ignore' => 'Dismiss',
          'production.versions' => 'Compare and select',
          'production.badRange' =>
            'Check the time range and subtitle boundaries',
          'production.reference' => 'Save as recording',
          'production.start' => 'Start (s)',
          'production.end' => 'End (s)',
          'production.relink' => 'Edit and relink',
          'production.missingStyle' => 'Check missing or incompatible settings',
          'production.randomSeed' => 'Random seed each time',
          'production.literal' =>
            'Use the actual words in the recording, not the target script.',
          'production.audition' => 'Choose audition clip',
          'production.saveStyle' => 'Also save a style preset',
          'production.duplicate' => 'Name already in use',
          'production.captions' => 'One caption per line',
          'production.neighbors' => 'Regenerate after text changes. Check the transition to unchanged neighbors.',
          'production.cuts' =>
            'Caption cuts (original seconds, comma separated)',
          'production.estimated' =>
            'Estimated alignment — review caption boundaries',
          'production.nativeTiming' => 'Engine controls (set in Synthesis)',
          'production.lockGaps' => 'Keep gaps fixed',
          'production.totalTime' => 'Estimated duration',
          'production.sourceTime' => 'Original',
          'production.effectiveTempo' => 'Effective tempo',
          'production.post' => 'Post-processing, not model delivery',
          'production.speed' => 'Tempo',
          'production.pitch' => 'Pitch (semitones)',
          'production.sentence' => 'Sentence gap (s)',
          'production.pause' => 'Unit gap (s)',
          'production.target' => 'Target seconds (0 off)',
          'production.normalize' => 'Normalize and limit',
          'production.tooFar' => 'Outside ±12% — revise or regenerate',
          'production.stale' => 'Text changed — regenerate or revert',
          'production.similarity' => 'Voice similarity',
          'production.changedTakes' => 'Takes changed. Please scan again.',
          'production.playBatch' => 'Play filtered takes',
          'production.stopBatch' => 'Stop playback',
          'production.redoFlags' => 'Select only unlocked suspects',
          'production.redoOne' => 'Select for retake',
          'production.report' => 'Show project report',
          'production.reviewHint' => 'Play a timestamp or the whole take. Values show take / group median. Pitch notes alone do not flag a take.',
          'production.errors' => 'False positives / negatives',
          'production.whole' => 'Whole take',
          'production.silence' => 'Long silence',
          'production.clip' => 'Possible clipping',
          'production.tail' => 'Possible abrupt ending',
          'production.noise' => 'Possible noise',
          'production.breath' => 'Possible breath',
          'production.music' => 'Possible tonal bed',
          'production.short' => 'Short or silent',
          'production.reverb' => 'Possible reverb',
          'production.same' => 'Duplicate recording',
          'production.omission' => 'Possible omission',
          'production.repeat' => 'Possible repetition',
          'production.extra' => 'Unexpected words',
          'production.substitution' => 'Possible misreading',
          'production.asrRun' => 'Consecutive ASR differences',
          'production.faster' => 'Accelerating',
          'production.drift' => 'Continuous voice drift',
          'production.different' => 'Differs from the group\'s voice',
          'production.level' => 'Level outlier',
          'production.tempo' => 'Tempo outlier',
          'production.register' => 'Note: different pitch',
          'production.loud' => 'High pitch and level',
          'production.narrow' => 'Note: narrow pitch range',
          'production.laboratory' => 'Dubbing review',
          'production.python' => 'Python interpreter',
          'production.root' => 'Local Qwen3-TTS checkout with models',
          'production.whisper' => 'Whisper model folder (optional)',
          'production.speaker' => 'Check voice drift',
          'production.aliases' => 'Pronunciations (optional JSON)',
          'production.analyze' => 'Check project',
          'production.scan' => 'Analyze WAV folder',
          'production.libraryHint' => 'Check project takes or local WAVs with matching TXT transcripts. Listen and flag issues without modifying audio.',
          'production.workerFailed' => 'Choose a local Python executable',
          'production.reviewText' => 'Script',
          'production.annotation' => 'Human label',
          'production.ok' => 'Acceptable',
          'production.bad' => 'Problem',
          'production.previous' => 'Previous',
          'production.next' => 'Next',
          'production.noFfmpeg' => 'This needs FFmpeg. Install it, add it to PATH and open TTS Studio again.',
          'production.missingTake' => ({
            required Object n,
          }) => 'Segment ${n} has no recording, or its text changed after it was made',
          'production.badTiming' => ({
            required Object n,
          }) => 'The duration or speed set for segment ${n} cannot be reached. Adjust it.',
          'production.uncertainSplit' => 'The caption boundaries are uncertain. Set them in the text and timing editor before splitting.',
          _ => null,
        };
  }
}
