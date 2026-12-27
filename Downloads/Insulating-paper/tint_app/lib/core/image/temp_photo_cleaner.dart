// 清除拍照與選圖過程留下的暫存照片。
//
// 相機與選圖套件會把照片寫到 App 的暫存空間，但用完不會自行刪除。
// 隱私權政策承諾照片不會保留，因此辨識流程取得 bytes 後就要清掉。

import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class TempPhotoCleaner {
  TempPhotoCleaner._();

  /// 刪除相機剛拍的照片，並一併清掉同資料夾內先前遺留的相機暫存照。
  static Future<void> deleteCapture(String path,
      {List<Directory>? tempRoots}) async {
    if (!await deleteTemp(path, tempRoots: tempRoots)) return;
    try {
      await for (final f in File(path).parent.list(followLinks: false)) {
        // 相機套件的檔名：iOS 為 CAP_<uuid>.jpg，Android 為 CAP<數字>.jpg
        if (f is File &&
            RegExp(r'^CAP.*\.jpe?g$', caseSensitive: false)
                .hasMatch(p.basename(f.path))) {
          await f.delete();
        }
      }
    } catch (_) {
      // 清理失敗不影響辨識，下次拍照會再清一次。
    }
  }

  /// 刪除單一暫存檔；**只會刪除位於 App 暫存空間內的檔案**，
  /// 避免誤刪使用者自己的照片。回傳該路徑是否位於暫存空間。
  static Future<bool> deleteTemp(String path,
      {List<Directory>? tempRoots}) async {
    try {
      final file = File(path);
      if (!await file.exists()) return false;
      final real = await file.resolveSymbolicLinks();
      final roots =
          tempRoots ?? [await getTemporaryDirectory(), Directory.systemTemp];
      for (final root in roots) {
        if (!await root.exists()) continue;
        if (p.isWithin(await root.resolveSymbolicLinks(), real)) {
          await file.delete();
          return true;
        }
      }
    } catch (_) {
      // 同上
    }
    return false;
  }
}
