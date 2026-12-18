// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'logic.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The asset library on disk. Reload after the folder changes outside Studio.

@ProviderFor(AssetLibraryContent)
final assetLibraryContentProvider = AssetLibraryContentProvider._();

/// The asset library on disk. Reload after the folder changes outside Studio.
final class AssetLibraryContentProvider
    extends $AsyncNotifierProvider<AssetLibraryContent, core.AssetLibrary> {
  /// The asset library on disk. Reload after the folder changes outside Studio.
  AssetLibraryContentProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'assetLibraryContentProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$assetLibraryContentHash();

  @$internal
  @override
  AssetLibraryContent create() => AssetLibraryContent();
}

String _$assetLibraryContentHash() =>
    r'614092c00da1c1ad33152bceeb6b645fb46c36d6';

/// The asset library on disk. Reload after the folder changes outside Studio.

abstract class _$AssetLibraryContent extends $AsyncNotifier<core.AssetLibrary> {
  FutureOr<core.AssetLibrary> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref as $Ref<AsyncValue<core.AssetLibrary>, core.AssetLibrary>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<core.AssetLibrary>, core.AssetLibrary>,
              AsyncValue<core.AssetLibrary>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
