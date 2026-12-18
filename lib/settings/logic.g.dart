// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'logic.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(Settings)
final settingsProvider = SettingsProvider._();

final class SettingsProvider
    extends $NotifierProvider<Settings, StudioSettings> {
  SettingsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'settingsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$settingsHash();

  @$internal
  @override
  Settings create() => Settings();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(StudioSettings value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<StudioSettings>(value),
    );
  }
}

String _$settingsHash() => r'bad0a9325fe3510b948d672ef3d35bebc0837c2c';

abstract class _$Settings extends $Notifier<StudioSettings> {
  StudioSettings build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<StudioSettings, StudioSettings>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<StudioSettings, StudioSettings>,
              StudioSettings,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
