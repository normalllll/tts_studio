// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'logic.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Loads settings, discovers engines and starts auto-start services once.

@ProviderFor(startup)
final startupProvider = StartupProvider._();

/// Loads settings, discovers engines and starts auto-start services once.

final class StartupProvider
    extends
        $FunctionalProvider<
          AsyncValue<Bootstrap>,
          Bootstrap,
          FutureOr<Bootstrap>
        >
    with $FutureModifier<Bootstrap>, $FutureProvider<Bootstrap> {
  /// Loads settings, discovers engines and starts auto-start services once.
  StartupProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'startupProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$startupHash();

  @$internal
  @override
  $FutureProviderElement<Bootstrap> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<Bootstrap> create(Ref ref) {
    return startup(ref);
  }
}

String _$startupHash() => r'9c67f9767afa99b0a19afa4092788a9b313721a8';

/// Display mode, tones and accents, kept as one [FrostAppearance] record.
/// Dark with the default pink until the saved record is read.

@ProviderFor(AppAppearance)
final appAppearanceProvider = AppAppearanceProvider._();

/// Display mode, tones and accents, kept as one [FrostAppearance] record.
/// Dark with the default pink until the saved record is read.
final class AppAppearanceProvider
    extends $NotifierProvider<AppAppearance, FrostAppearance> {
  /// Display mode, tones and accents, kept as one [FrostAppearance] record.
  /// Dark with the default pink until the saved record is read.
  AppAppearanceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'appAppearanceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$appAppearanceHash();

  @$internal
  @override
  AppAppearance create() => AppAppearance();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(FrostAppearance value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<FrostAppearance>(value),
    );
  }
}

String _$appAppearanceHash() => r'faeffb9541b3400cc3816458e799633e53485f70';

/// Display mode, tones and accents, kept as one [FrostAppearance] record.
/// Dark with the default pink until the saved record is read.

abstract class _$AppAppearance extends $Notifier<FrostAppearance> {
  FrostAppearance build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<FrostAppearance, FrostAppearance>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<FrostAppearance, FrostAppearance>,
              FrostAppearance,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The chosen window background; Mica where the system offers it.

@ProviderFor(AppBackground)
final appBackgroundProvider = AppBackgroundProvider._();

/// The chosen window background; Mica where the system offers it.
final class AppBackgroundProvider
    extends $NotifierProvider<AppBackground, WindowBackground> {
  /// The chosen window background; Mica where the system offers it.
  AppBackgroundProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'appBackgroundProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$appBackgroundHash();

  @$internal
  @override
  AppBackground create() => AppBackground();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(WindowBackground value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<WindowBackground>(value),
    );
  }
}

String _$appBackgroundHash() => r'8f081fb6dd988dba49d65ff58e100493750eddd1';

/// The chosen window background; Mica where the system offers it.

abstract class _$AppBackground extends $Notifier<WindowBackground> {
  WindowBackground build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<WindowBackground, WindowBackground>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<WindowBackground, WindowBackground>,
              WindowBackground,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

@ProviderFor(Gateway)
final gatewayProvider = GatewayProvider._();

final class GatewayProvider extends $NotifierProvider<Gateway, GatewayStatus> {
  GatewayProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'gatewayProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$gatewayHash();

  @$internal
  @override
  Gateway create() => Gateway();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(GatewayStatus value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<GatewayStatus>(value),
    );
  }
}

String _$gatewayHash() => r'ced8cb45ecaaf55e93d15868ee56dfc8072413ab';

abstract class _$Gateway extends $Notifier<GatewayStatus> {
  GatewayStatus build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<GatewayStatus, GatewayStatus>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<GatewayStatus, GatewayStatus>,
              GatewayStatus,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

@ProviderFor(Logs)
final logsProvider = LogsProvider._();

final class LogsProvider extends $NotifierProvider<Logs, List<LogLine>> {
  LogsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'logsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$logsHash();

  @$internal
  @override
  Logs create() => Logs();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<LogLine> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<LogLine>>(value),
    );
  }
}

String _$logsHash() => r'7bafd766789ccee3c43996b5cf33de0d5ef1f2d6';

abstract class _$Logs extends $Notifier<List<LogLine>> {
  List<LogLine> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<List<LogLine>, List<LogLine>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<List<LogLine>, List<LogLine>>,
              List<LogLine>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
