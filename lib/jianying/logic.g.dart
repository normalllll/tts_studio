// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'logic.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Injector state, polled while a page shows it. The bridge reports state
/// only when asked, so polling is the source of truth.

@ProviderFor(Injector)
final injectorProvider = InjectorProvider._();

/// Injector state, polled while a page shows it. The bridge reports state
/// only when asked, so polling is the source of truth.
final class InjectorProvider
    extends $AsyncNotifierProvider<Injector, core.InjectorStatus> {
  /// Injector state, polled while a page shows it. The bridge reports state
  /// only when asked, so polling is the source of truth.
  InjectorProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'injectorProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$injectorHash();

  @$internal
  @override
  Injector create() => Injector();
}

String _$injectorHash() => r'ad0fb15f4ac71ca15a002a47454750acb9d8e7bc';

/// Injector state, polled while a page shows it. The bridge reports state
/// only when asked, so polling is the source of truth.

abstract class _$Injector extends $AsyncNotifier<core.InjectorStatus> {
  FutureOr<core.InjectorStatus> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref as $Ref<AsyncValue<core.InjectorStatus>, core.InjectorStatus>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<core.InjectorStatus>, core.InjectorStatus>,
              AsyncValue<core.InjectorStatus>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
