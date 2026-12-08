import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:peekabites_app/data/meal_photo_store.dart';

void main() {
  late Directory directory;
  late MealPhotoStore store;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('peekabites_photos');
    store = MealPhotoStore(directory: directory);
  });

  tearDown(() async {
    if (await directory.exists()) await directory.delete(recursive: true);
  });

  test('saves, finds, and deletes a meal photo by user and meal', () async {
    final bytes = Uint8List.fromList([1, 2, 3, 4]);
    final path = await store.save(
      uid: 'user-1',
      mealId: 'meal-1',
      bytes: bytes,
    );

    expect(path, endsWith('user-1/meal-1.jpg'));
    final photo = await store.photo(uid: 'user-1', mealId: 'meal-1');
    expect(photo, isNotNull);
    expect(await photo!.readAsBytes(), bytes);

    expect(await store.photo(uid: 'user-2', mealId: 'meal-1'), isNull);

    await store.delete(uid: 'user-1', mealId: 'meal-1');
    expect(await store.photo(uid: 'user-1', mealId: 'meal-1'), isNull);
  });

  test('deleting a missing photo is harmless', () async {
    await store.delete(uid: 'user-1', mealId: 'missing');
  });

  test('rejects path traversal segments', () async {
    await expectLater(
      store.save(uid: '../user', mealId: 'meal', bytes: Uint8List(0)),
      throwsArgumentError,
    );
  });
}
