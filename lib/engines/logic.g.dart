// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'logic.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(InstalledEngines)
final installedEnginesProvider = InstalledEnginesProvider._();

final class InstalledEnginesProvider
    extends $AsyncNotifierProvider<InstalledEngines, List<EngineManifest>> {
  InstalledEnginesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'installedEnginesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$installedEnginesHash();

  @$internal
  @override
  InstalledEngines create() => InstalledEngines();
}

String _$installedEnginesHash() => r'fd76873a6ee7fab7e198549d626bca12b9f7480b';

abstract class _$InstalledEngines extends $AsyncNotifier<List<EngineManifest>> {
  FutureOr<List<EngineManifest>> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref
            as $Ref<AsyncValue<List<EngineManifest>>, List<EngineManifest>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                AsyncValue<List<EngineManifest>>,
                List<EngineManifest>
              >,
              AsyncValue<List<EngineManifest>>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

@ProviderFor(EngineStates)
final engineStatesProvider = EngineStatesProvider._();

final class EngineStatesProvider
    extends $NotifierProvider<EngineStates, Map<String, core.EngineSnapshot>> {
  EngineStatesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'engineStatesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$engineStatesHash();

  @$internal
  @override
  EngineStates create() => EngineStates();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Map<String, core.EngineSnapshot> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Map<String, core.EngineSnapshot>>(
        value,
      ),
    );
  }
}

String _$engineStatesHash() => r'a7c9d8ac8d94adce5afcdd9f0f667860348d093f';

abstract class _$EngineStates
    extends $Notifier<Map<String, core.EngineSnapshot>> {
  Map<String, core.EngineSnapshot> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref
            as $Ref<
              Map<String, core.EngineSnapshot>,
              Map<String, core.EngineSnapshot>
            >;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                Map<String, core.EngineSnapshot>,
                Map<String, core.EngineSnapshot>
              >,
              Map<String, core.EngineSnapshot>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

@ProviderFor(engineState)
final engineStateProvider = EngineStateFamily._();

final class EngineStateProvider
    extends
        $FunctionalProvider<
          core.EngineSnapshot?,
          core.EngineSnapshot?,
          core.EngineSnapshot?
        >
    with $Provider<core.EngineSnapshot?> {
  EngineStateProvider._({
    required EngineStateFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'engineStateProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$engineStateHash();

  @override
  String toString() {
    return r'engineStateProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<core.EngineSnapshot?> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  core.EngineSnapshot? create(Ref ref) {
    final argument = this.argument as String;
    return engineState(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(core.EngineSnapshot? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<core.EngineSnapshot?>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is EngineStateProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$engineStateHash() => r'6a88f0a4965d728163085450a3842032fb5a4445';

final class EngineStateFamily extends $Family
    with $FunctionalFamilyOverride<core.EngineSnapshot?, String> {
  EngineStateFamily._()
    : super(
        retry: null,
        name: r'engineStateProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  EngineStateProvider call(String id) =>
      EngineStateProvider._(argument: id, from: this);

  @override
  String toString() => r'engineStateProvider';
}

@ProviderFor(engineDescription)
final engineDescriptionProvider = EngineDescriptionFamily._();

final class EngineDescriptionProvider
    extends
        $FunctionalProvider<
          EngineDescription?,
          EngineDescription?,
          EngineDescription?
        >
    with $Provider<EngineDescription?> {
  EngineDescriptionProvider._({
    required EngineDescriptionFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'engineDescriptionProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$engineDescriptionHash();

  @override
  String toString() {
    return r'engineDescriptionProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<EngineDescription?> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  EngineDescription? create(Ref ref) {
    final argument = this.argument as String;
    return engineDescription(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(EngineDescription? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<EngineDescription?>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is EngineDescriptionProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$engineDescriptionHash() => r'710aacd34bd81b51552e0053b1dd0909c42a6fbf';

final class EngineDescriptionFamily extends $Family
    with $FunctionalFamilyOverride<EngineDescription?, String> {
  EngineDescriptionFamily._()
    : super(
        retry: null,
        name: r'engineDescriptionProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  EngineDescriptionProvider call(String id) =>
      EngineDescriptionProvider._(argument: id, from: this);

  @override
  String toString() => r'engineDescriptionProvider';
}

/// The parameters to edit for an engine: those it reports, or those declared
/// in its folder while it is not running.

@ProviderFor(engineForm)
final engineFormProvider = EngineFormFamily._();

/// The parameters to edit for an engine: those it reports, or those declared
/// in its folder while it is not running.

final class EngineFormProvider
    extends
        $FunctionalProvider<
          EngineDescription?,
          EngineDescription?,
          EngineDescription?
        >
    with $Provider<EngineDescription?> {
  /// The parameters to edit for an engine: those it reports, or those declared
  /// in its folder while it is not running.
  EngineFormProvider._({
    required EngineFormFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'engineFormProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$engineFormHash();

  @override
  String toString() {
    return r'engineFormProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<EngineDescription?> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  EngineDescription? create(Ref ref) {
    final argument = this.argument as String;
    return engineForm(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(EngineDescription? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<EngineDescription?>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is EngineFormProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$engineFormHash() => r'964f16b0e904404bca18dfcd6773c2c0e573bd22';

/// The parameters to edit for an engine: those it reports, or those declared
/// in its folder while it is not running.

final class EngineFormFamily extends $Family
    with $FunctionalFamilyOverride<EngineDescription?, String> {
  EngineFormFamily._()
    : super(
        retry: null,
        name: r'engineFormProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The parameters to edit for an engine: those it reports, or those declared
  /// in its folder while it is not running.

  EngineFormProvider call(String id) =>
      EngineFormProvider._(argument: id, from: this);

  @override
  String toString() => r'engineFormProvider';
}

@ProviderFor(engineManifest)
final engineManifestProvider = EngineManifestFamily._();

final class EngineManifestProvider
    extends
        $FunctionalProvider<EngineManifest?, EngineManifest?, EngineManifest?>
    with $Provider<EngineManifest?> {
  EngineManifestProvider._({
    required EngineManifestFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'engineManifestProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$engineManifestHash();

  @override
  String toString() {
    return r'engineManifestProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<EngineManifest?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  EngineManifest? create(Ref ref) {
    final argument = this.argument as String;
    return engineManifest(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(EngineManifest? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<EngineManifest?>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is EngineManifestProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$engineManifestHash() => r'6ae2272202159384ead11b6758efb01b1cee2ec2';

final class EngineManifestFamily extends $Family
    with $FunctionalFamilyOverride<EngineManifest?, String> {
  EngineManifestFamily._()
    : super(
        retry: null,
        name: r'engineManifestProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  EngineManifestProvider call(String id) =>
      EngineManifestProvider._(argument: id, from: this);

  @override
  String toString() => r'engineManifestProvider';
}
