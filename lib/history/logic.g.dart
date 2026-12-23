// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'logic.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(History)
final historyProvider = HistoryProvider._();

final class HistoryProvider
    extends $AsyncNotifierProvider<History, List<core.HistoryEntry>> {
  HistoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'historyProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$historyHash();

  @$internal
  @override
  History create() => History();
}

String _$historyHash() => r'7beb114d7e87975e16c28efae82d9482f3917aaa';

abstract class _$History extends $AsyncNotifier<List<core.HistoryEntry>> {
  FutureOr<List<core.HistoryEntry>> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref
            as $Ref<
              AsyncValue<List<core.HistoryEntry>>,
              List<core.HistoryEntry>
            >;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                AsyncValue<List<core.HistoryEntry>>,
                List<core.HistoryEntry>
              >,
              AsyncValue<List<core.HistoryEntry>>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// One player for the whole app: starting a clip stops the previous one.

@ProviderFor(Playback)
final playbackProvider = PlaybackProvider._();

/// One player for the whole app: starting a clip stops the previous one.
final class PlaybackProvider
    extends $NotifierProvider<Playback, PlaybackState> {
  /// One player for the whole app: starting a clip stops the previous one.
  PlaybackProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'playbackProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$playbackHash();

  @$internal
  @override
  Playback create() => Playback();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PlaybackState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PlaybackState>(value),
    );
  }
}

String _$playbackHash() => r'945678823bf5d8492c586885af3fdb4dd2dd3958';

/// One player for the whole app: starting a clip stops the previous one.

abstract class _$Playback extends $Notifier<PlaybackState> {
  PlaybackState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<PlaybackState, PlaybackState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<PlaybackState, PlaybackState>,
              PlaybackState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// Peak envelope of a 16-bit PCM WAV, normalized to 0..1.

@ProviderFor(waveform)
final waveformProvider = WaveformFamily._();

/// Peak envelope of a 16-bit PCM WAV, normalized to 0..1.

final class WaveformProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<double>>,
          List<double>,
          FutureOr<List<double>>
        >
    with $FutureModifier<List<double>>, $FutureProvider<List<double>> {
  /// Peak envelope of a 16-bit PCM WAV, normalized to 0..1.
  WaveformProvider._({
    required WaveformFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'waveformProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$waveformHash();

  @override
  String toString() {
    return r'waveformProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<List<double>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<double>> create(Ref ref) {
    final argument = this.argument as String;
    return waveform(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is WaveformProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$waveformHash() => r'6fefaa5c76e4e2b086245aa85272dfddf00e7be6';

/// Peak envelope of a 16-bit PCM WAV, normalized to 0..1.

final class WaveformFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<List<double>>, String> {
  WaveformFamily._()
    : super(
        retry: null,
        name: r'waveformProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Peak envelope of a 16-bit PCM WAV, normalized to 0..1.

  WaveformProvider call(String path) =>
      WaveformProvider._(argument: path, from: this);

  @override
  String toString() => r'waveformProvider';
}
