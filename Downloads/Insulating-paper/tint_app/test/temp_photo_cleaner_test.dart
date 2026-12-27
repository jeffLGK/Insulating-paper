import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:tint_app/core/image/temp_photo_cleaner.dart';

void main() {
  late Directory base, temp, photos;

  File make(Directory d, String name) =>
      File(p.join(d.path, name))..writeAsStringSync('x');

  setUp(() {
    base = Directory.systemTemp.createTempSync('cleaner_test');
    temp = Directory(p.join(base.path, 'tmp'))..createSync();
    photos = Directory(p.join(base.path, 'photos'))..createSync();
  });
  tearDown(() => base.deleteSync(recursive: true));

  test('刪除剛拍的照片與先前遺留的相機暫存照，不動其他檔案', () async {
    final now = make(temp, 'CAP_NEW.jpg');
    final old = make(temp, 'CAP_OLD.jpg');
    final android = make(temp, 'CAP123.jpg');
    final other = make(temp, 'cache.db');
    await TempPhotoCleaner.deleteCapture(now.path, tempRoots: [temp]);
    expect(now.existsSync(), isFalse);
    expect(old.existsSync(), isFalse);
    expect(android.existsSync(), isFalse);
    expect(other.existsSync(), isTrue);
  });

  test('暫存空間以外的照片一律不刪', () async {
    final mine = make(photos, 'CAP_MINE.jpg');
    final sibling = make(photos, 'CAP_2.jpg');
    await TempPhotoCleaner.deleteCapture(mine.path, tempRoots: [temp]);
    expect(await TempPhotoCleaner.deleteTemp(mine.path, tempRoots: [temp]),
        isFalse);
    expect(mine.existsSync(), isTrue);
    expect(sibling.existsSync(), isTrue);
  });

  test('以 .. 跳出暫存空間的路徑不刪', () async {
    final mine = make(photos, 'a.jpg');
    final sneaky = p.join(temp.path, '..', 'photos', 'a.jpg');
    await TempPhotoCleaner.deleteTemp(sneaky, tempRoots: [temp]);
    expect(mine.existsSync(), isTrue);
  });

  test('檔案不存在時不會丟出錯誤', () async {
    await TempPhotoCleaner.deleteCapture(p.join(temp.path, 'CAP_none.jpg'),
        tempRoots: [temp]);
  });
}
