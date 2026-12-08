import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

/// Stores meal photos privately in the app's documents directory.
///
/// Files are scoped by user ID and meal ID and never uploaded anywhere.
class MealPhotoStore {
  MealPhotoStore({Directory? directory}) {
    _directory = directory;
  }

  /// Shared instance used by the app. Tests can replace it with a temp store.
  static MealPhotoStore instance = MealPhotoStore();

  static const _rootFolder = 'meal_photos';

  Directory? _directory;
  final Map<String, File?> _cache = <String, File?>{};

  Future<Directory> _root() async {
    final existing = _directory;
    if (existing != null) return existing;
    final documents = await getApplicationDocumentsDirectory();
    return _directory = Directory('${documents.path}/$_rootFolder');
  }

  Future<File> _fileFor(String uid, String mealId) async {
    final root = await _root();
    return File('${root.path}/${_segment(uid)}/${_segment(mealId)}.jpg');
  }

  /// Copies [bytes] to this meal's private photo file and returns its path.
  Future<String> save({
    required String uid,
    required String mealId,
    required Uint8List bytes,
  }) async {
    final file = await _fileFor(uid, mealId);
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes, flush: true);
    _cache[_key(uid, mealId)] = file;
    return file.path;
  }

  /// Returns the stored photo, or null when it does not exist.
  Future<File?> photo({required String uid, required String mealId}) async {
    final key = _key(uid, mealId);
    if (_cache.containsKey(key)) return _cache[key];
    try {
      final file = await _fileFor(uid, mealId);
      return _cache[key] = file.existsSync() ? file : null;
    } on Object {
      return _cache[key] = null;
    }
  }

  /// Deletes the stored photo. Never throws.
  Future<void> delete({required String uid, required String mealId}) async {
    _cache.remove(_key(uid, mealId));
    try {
      final file = await _fileFor(uid, mealId);
      if (file.existsSync()) file.deleteSync();
    } on Object {
      // Losing a local photo must never block deleting the meal record.
    }
  }

  Future<void> deleteForUser(String uid) async {
    try {
      final root = await _root();
      final folder = Directory('${root.path}/${_segment(uid)}');
      if (folder.existsSync()) folder.deleteSync(recursive: true);
    } on Object {
      // Best effort only.
    }
  }

  static String _key(String uid, String mealId) => '$uid/$mealId';

  static String _segment(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty ||
        trimmed.contains('/') ||
        trimmed.contains('\\') ||
        trimmed == '.' ||
        trimmed == '..') {
      throw ArgumentError.value(value, 'value', 'Invalid photo path segment');
    }
    return trimmed;
  }
}
