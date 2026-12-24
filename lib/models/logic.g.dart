// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'logic.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The downloadable base models and the state of each installation.

@ProviderFor(Models)
final modelsProvider = ModelsProvider._();

/// The downloadable base models and the state of each installation.
final class ModelsProvider
    extends $AsyncNotifierProvider<Models, List<core.ModelEntry>> {
  /// The downloadable base models and the state of each installation.
  ModelsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'modelsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$modelsHash();

  @$internal
  @override
  Models create() => Models();
}

String _$modelsHash() => r'7d75389af8d8e855e115efb7d4321e3bf0912e82';

/// The downloadable base models and the state of each installation.

abstract class _$Models extends $AsyncNotifier<List<core.ModelEntry>> {
  FutureOr<List<core.ModelEntry>> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref
            as $Ref<AsyncValue<List<core.ModelEntry>>, List<core.ModelEntry>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                AsyncValue<List<core.ModelEntry>>,
                List<core.ModelEntry>
              >,
              AsyncValue<List<core.ModelEntry>>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The optional model that checks what dubbing recordings say. No engine uses
/// it, so it is not among the base models.

@ProviderFor(SpeechModel)
final speechModelProvider = SpeechModelProvider._();

/// The optional model that checks what dubbing recordings say. No engine uses
/// it, so it is not among the base models.
final class SpeechModelProvider
    extends $AsyncNotifierProvider<SpeechModel, core.ModelEntry> {
  /// The optional model that checks what dubbing recordings say. No engine uses
  /// it, so it is not among the base models.
  SpeechModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'speechModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$speechModelHash();

  @$internal
  @override
  SpeechModel create() => SpeechModel();
}

String _$speechModelHash() => r'f7e5738a32f35fdf64f6b1fc8d2f3982c5de6759';

/// The optional model that checks what dubbing recordings say. No engine uses
/// it, so it is not among the base models.

abstract class _$SpeechModel extends $AsyncNotifier<core.ModelEntry> {
  FutureOr<core.ModelEntry> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AsyncValue<core.ModelEntry>, core.ModelEntry>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<core.ModelEntry>, core.ModelEntry>,
              AsyncValue<core.ModelEntry>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The model file each engine is set to, and whether it can load it.

@ProviderFor(EngineModels)
final engineModelsProvider = EngineModelsProvider._();

/// The model file each engine is set to, and whether it can load it.
final class EngineModelsProvider
    extends $AsyncNotifierProvider<EngineModels, List<core.EngineModel>> {
  /// The model file each engine is set to, and whether it can load it.
  EngineModelsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'engineModelsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$engineModelsHash();

  @$internal
  @override
  EngineModels create() => EngineModels();
}

String _$engineModelsHash() => r'ec8f63091ce7105ca65dc6c78dd16180b6aa662c';

/// The model file each engine is set to, and whether it can load it.

abstract class _$EngineModels extends $AsyncNotifier<List<core.EngineModel>> {
  FutureOr<List<core.EngineModel>> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref
            as $Ref<AsyncValue<List<core.EngineModel>>, List<core.EngineModel>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                AsyncValue<List<core.EngineModel>>,
                List<core.EngineModel>
              >,
              AsyncValue<List<core.EngineModel>>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The engine to speak with instead of [current], or null to keep it: a
/// missing or unusable choice gives way to the first engine that can speak.

@ProviderFor(betterEngine)
final betterEngineProvider = BetterEngineFamily._();

/// The engine to speak with instead of [current], or null to keep it: a
/// missing or unusable choice gives way to the first engine that can speak.

final class BetterEngineProvider
    extends $FunctionalProvider<String?, String?, String?>
    with $Provider<String?> {
  /// The engine to speak with instead of [current], or null to keep it: a
  /// missing or unusable choice gives way to the first engine that can speak.
  BetterEngineProvider._({
    required BetterEngineFamily super.from,
    required String? super.argument,
  }) : super(
         retry: null,
         name: r'betterEngineProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$betterEngineHash();

  @override
  String toString() {
    return r'betterEngineProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<String?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  String? create(Ref ref) {
    final argument = this.argument as String?;
    return betterEngine(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(String? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<String?>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is BetterEngineProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$betterEngineHash() => r'57a085b8e81ca3d69e6df6b5c04a70034b871308';

/// The engine to speak with instead of [current], or null to keep it: a
/// missing or unusable choice gives way to the first engine that can speak.

final class BetterEngineFamily extends $Family
    with $FunctionalFamilyOverride<String?, String?> {
  BetterEngineFamily._()
    : super(
        retry: null,
        name: r'betterEngineProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The engine to speak with instead of [current], or null to keep it: a
  /// missing or unusable choice gives way to the first engine that can speak.

  BetterEngineProvider call(String? current) =>
      BetterEngineProvider._(argument: current, from: this);

  @override
  String toString() => r'betterEngineProvider';
}

/// Whether nothing can speak yet: no engine has a usable model, and none is
/// connected to a service that brings its own. Null while unknown.

@ProviderFor(needsModel)
final needsModelProvider = NeedsModelProvider._();

/// Whether nothing can speak yet: no engine has a usable model, and none is
/// connected to a service that brings its own. Null while unknown.

final class NeedsModelProvider extends $FunctionalProvider<bool?, bool?, bool?>
    with $Provider<bool?> {
  /// Whether nothing can speak yet: no engine has a usable model, and none is
  /// connected to a service that brings its own. Null while unknown.
  NeedsModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'needsModelProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$needsModelHash();

  @$internal
  @override
  $ProviderElement<bool?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  bool? create(Ref ref) {
    return needsModel(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool?>(value),
    );
  }
}

String _$needsModelHash() => r'116a26cf9cab453cf218f055afd814ead5daef35';
