// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'logic.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The manual synthesis form, persisted across launches.

@ProviderFor(Draft)
final draftProvider = DraftProvider._();

/// The manual synthesis form, persisted across launches.
final class DraftProvider extends $NotifierProvider<Draft, SynthesisDraft> {
  /// The manual synthesis form, persisted across launches.
  DraftProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'draftProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$draftHash();

  @$internal
  @override
  Draft create() => Draft();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SynthesisDraft value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SynthesisDraft>(value),
    );
  }
}

String _$draftHash() => r'da19acf12e8271ae53291a24b922051597778940';

/// The manual synthesis form, persisted across launches.

abstract class _$Draft extends $Notifier<SynthesisDraft> {
  SynthesisDraft build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<SynthesisDraft, SynthesisDraft>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<SynthesisDraft, SynthesisDraft>,
              SynthesisDraft,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

@ProviderFor(Generation)
final generationProvider = GenerationProvider._();

final class GenerationProvider
    extends $NotifierProvider<Generation, GenerationState> {
  GenerationProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'generationProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$generationHash();

  @$internal
  @override
  Generation create() => Generation();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(GenerationState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<GenerationState>(value),
    );
  }
}

String _$generationHash() => r'ec912709594db0b32f5896f6386b80f0479159b2';

abstract class _$Generation extends $Notifier<GenerationState> {
  GenerationState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<GenerationState, GenerationState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<GenerationState, GenerationState>,
              GenerationState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
