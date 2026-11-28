import 'dart:io';

import 'package:flutter/painting.dart';
import 'package:path_provider/path_provider.dart';

/// Computes and clears temporary/cover cache storage on the device.
abstract interface class CacheStorageService {
  /// Returns the total bytes currently occupied by temporary cache files.
  Future<int> computeCacheBytes();

  /// Clears temporary files and in-memory image caches.
  Future<void> clearCache();
}

/// [CacheStorageService] backed by the application temporary directory and
/// Flutter's [ImageCache].
class DirectoryCacheStorageService implements CacheStorageService {
  /// Creates a [DirectoryCacheStorageService].
  const new({
    Future<Directory> Function()? getTempDirectory,
    this._onClearImageCache,
  }) : _getTempDirectory = getTempDirectory ?? getTemporaryDirectory;

  final Future<Directory> Function() _getTempDirectory;
  final VoidCallback? _onClearImageCache;

  @override
  Future<int> computeCacheBytes() async {
    final dir = await _getTempDirectory();
    if (!dir.existsSync()) return 0;
    var total = 0;
    await for (final entity in dir.list(recursive: true, followLinks: false)) {
      if (entity is File) {
        try {
          total += await entity.length();
        } on FileSystemException {
          // Skip transient files that disappeared or are locked.
        }
      }
    }
    return total;
  }

  @override
  Future<void> clearCache() async {
    if (_onClearImageCache != null) {
      _onClearImageCache();
    } else {
      try {
        PaintingBinding.instance.imageCache
          ..clear()
          ..clearLiveImages();
      } on Object {
        // Ignore if binding is not initialized in pure unit tests.
      }
    }

    final dir = await _getTempDirectory();
    if (!dir.existsSync()) return;
    await for (final entity in dir.list(followLinks: false)) {
      try {
        await entity.delete(recursive: true);
      } on FileSystemException {
        // Skip locked files.
      }
    }
  }
}
