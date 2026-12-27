# iPad 實機測試與兩台機器的分工

> 本文接續 [`IOS_SETUP.md`](../IOS_SETUP.md)，專講「把 App 跑到 iPad 上」這件事，
> 以及 Windows 筆電與 Mac mini 各自負責什麼。
> 環境安裝、簽章原理、上架流程請看那一份，這裡不重複。
>
> 最後更新：2026-12-12。當時狀態：Mac mini 已完成 `pod install`，
> 並已實際建置、安裝、啟動於 iPad（A16，iPadOS 27.2.1）驗證通過，
> `origin/main` = `06219a0`，版號 `1.1.0+11`。

---

## 0. 分工：哪件事在哪台做

Flutter 的 iOS 建置依賴 Xcode 工具鏈，而 Xcode 只有 macOS 版。
Windows 上 `flutter build ios` / `flutter run -d <iPad>` 一定失敗，沒有變通方式
（虛擬機跑 macOS 違反 Apple 授權，且 GPU／USB 轉送問題多，不建議）。

| 工作 | 機器 |
|---|---|
| 改 `lib/` 的 Dart 程式、跑 `flutter test` | 兩台都可以 |
| 編 Android 版、出 Play 商店包 | **Windows 筆電**（上架金鑰只在這台） |
| 編 iOS 版、裝到 iPad、上 App Store | **Mac mini**（Xcode 與簽章憑證只在這台） |

**iOS 相關的一切都在 Mac mini 本機操作**，人就坐在這台前面。
曾評估過從 Windows 遠端連進 Mac mini，最後放棄，原因與留下的設定見附錄 A。

---

## 1. Mac mini：跑 iPad 實機測試

專案路徑：`~/Insulating-paper/Downloads/Insulating-paper/tint_app`

### 1-1. 同步並裝依賴

```bash
cd ~/Insulating-paper/Downloads/Insulating-paper/tint_app && git pull && flutter pub get
```

`origin` 走 SSH 且金鑰已掛好（GitHub 上名為 `mac-mini`），`git pull` 不會問帳密。

`ios/Podfile.lock` 有變動時才需要重跑 pod：

```bash
cd ios && pod install && cd ..
```

> 第一次 `pod install` 會下載 GoogleMLKit（含中文辨識模型，約 300-400MB）。
> 完成後確認輸出中有 `GoogleMLKit/TextRecognitionChinese`，
> 沒有的話中文標貼會辨識不到。

### 1-2. iPad 端設定

1. 用線接上 Mac mini，iPad 跳出「信任這部電腦？」選**信任**
2. iPad 設定 → 隱私權與安全性 → **開發者模式** → 開啟 → 重新開機
3. 專案最低支援 **iOS/iPadOS 15.5**（受 ML Kit 6.x 限制），iPad 系統版本要達標
4. `TARGETED_DEVICE_FAMILY` 已設為 `"1,2"`，iPhone 與 iPad 都是原生支援，
   不會以 iPhone 相容模式的小視窗執行

### 1-3. 簽章（這台機器做一次就好）

```bash
open ios/Runner.xcworkspace
```

**一定要開 `.xcworkspace`，不是 `.xcodeproj`**（後者不含 CocoaPods 相依）。

Xcode 左側點 `Runner` → `Signing & Capabilities` → `Debug` 分頁：

- 勾 **Automatically manage signing**
- `Team` 選你的 Apple 帳戶（Personal Team 也可以）
- Bundle ID 會顯示 `com.jefflgk.tintapp.dev`，**不要改**
  （Debug／Profile 用 `.dev`、Release 用 `com.jefflgk.tintapp`，分開的原因見 `IOS_SETUP.md` 第 3 節）

換機器或重灌後要重設一次。

> ⚠️ **這個設定會寫進版控檔案。** 選好 Team 之後，Xcode 會把
> `DEVELOPMENT_TEAM = <你的 Team ID>` 寫進 `ios/Runner.xcodeproj/project.pbxproj`，
> 而 `flutter build ios` / `flutter run` 每次建置也會自己再寫一次
> （Flutter 從鑰匙圈的憑證推算 Team ID），並順手正規化檔案格式
> （例如移除 `name = Pods;` 這類冗餘欄位）。
>
> 也就是說**每次 iOS 建置後 `git status` 都會是 dirty**。Team ID 是這台機器的
> 帳號資訊，不該進版控，建置完請還原：
>
> ```bash
> git restore ios/Runner.xcodeproj/project.pbxproj
> ```
>
> 還原後 Xcode 介面上的 `Team` 會變回空白。這不影響
> `flutter run` / `flutter build`（Flutter 自己處理簽章）；
> 只有要直接按 Xcode 的 ▶️ 按鈕時，才需要再選一次 Team。

### 1-4. 跑起來

> ⚠️ **Debug 版沒辦法從 iPad 桌面點開。** iOS 14 起，Debug 模式的 Flutter App
> 走 JIT 引擎，必須有偵錯器連著才能執行。直接點桌面圖示只會看到一段英文說明：
> *"In iOS 14+, debug mode Flutter apps can only be launched from Flutter tooling,
> IDEs with Flutter plugins or from Xcode."*
> 用 `xcrun devicectl` 啟動也一樣——行程會起來，但停在這個畫面。
>
> | 要做的事 | 用哪個模式 |
> |---|---|
> | 邊改邊測、要 hot reload | **Debug**，但必須全程保持 `flutter run` 連著 Mac |
> | 拿著 iPad 離開 Mac 自己操作、給別人試用 | **Profile**（`flutter run --profile`） |
>
> Profile 與 Debug 共用 Bundle ID `com.jefflgk.tintapp.dev`，後裝的會蓋掉先裝的，
> 桌面只會有一個圖示。裝過 Debug 之後要拔線使用，記得再裝一次 Profile。
>
> **付費開發者帳號開通前，不要把 Release 版裝到 iPad。** Release 用的是正式的
> `com.jefflgk.tintapp`，用免費帳戶簽章會把它註冊到 Personal Team 名下，
> 日後付費帳號可能註冊不了（原因見 `IOS_SETUP.md` 第 3 節）。
> 之前裝過的 Release 版是另一個圖示，可以用
> `xcrun devicectl device uninstall app --device <UDID> com.jefflgk.tintapp` 移除。

```bash
flutter devices
```

```bash
flutter run -d <iPad 的裝置名稱>
```

要拔線獨立使用時，改跑 Profile 版。裝好後在終端機按 `q` 結束，就能拔線從桌面點開：

```bash
flutter run --profile -d <iPad 的裝置名稱>
```

第一次安裝後 App 會裝上去但打不開，要在
**iPad 設定 → 一般 → VPN 與裝置管理 → 開發者 App → 信任**。

免費 Apple 帳戶簽出來的憑證 7 天後失效，App 會開不起來，重跑一次原本的安裝指令即可（拔線使用的話要帶 `--profile`）。
TestFlight 與上架需要付費開發者帳號（US$99/年），流程見 `IOS_SETUP.md` 第 5 節。

跑完記得還原被 Flutter 改掉的專案檔（原因見 1-3 節的提醒）：

```bash
git restore ios/Runner.xcodeproj/project.pbxproj
```

想分成建置與安裝兩步、而不要常駐在 `flutter run` 的互動模式，可以改用：

```bash
flutter build ios --profile && flutter install --profile -d <iPad 的 UDID>
```

---

## 2. iPad 必測清單

iPhone 的必測項目見 `IOS_SETUP.md` 第 4 節，以下是 iPad 才需要特別看的。
已打勾的項目於 2026-12-27 在 iPad（A16）上以 Profile 版 `1.1.0+11` 實測通過：

- [x] **橫向（landscape）版面不破** — iPad 預設就是橫著用，這是 iPhone 測不到的
- [x] 分割畫面／Slide Over 下不崩版
- [x] 大螢幕上的列表與卡片不會只佔左半邊、右邊一片空白
- [x] 字體大小調整（`font_scale_sheet.dart`）在 iPad 的尺規下仍正常
- [ ] **新配色在 iPad 螢幕上的對比度**（`43884ef` 那輪的改動）—
      iPad 面板偏冷，淺橘提示區塊上的 `kTextWarning` 要實際看一眼
      - ✅ **深色模式**：2026-12-27 初測不合格（橘色提示框內 2.95:1、2.67:1，
        文字色只照白底挑），補上深色模式亮色後重測為 9.54:1、8.79:1
      - 淺色模式尚未在 iPad 上實看
- [x] **相機拍標貼 → 中文 OCR** — iPad 後鏡頭規格比 iPhone 差，
      對焦與解析度都可能影響辨識率，務必實測
- [x] **關鍵字搜尋回得了結果** — 驗證 iPadOS 的 libsqlite3 有 `fts4`；
      若沒有會走 `c6ab13c` 那段 LIKE 降級，結果仍應正確但速度較慢
- [x] 彈窗／sheet 在大螢幕上的呈現位置合理（進階篩選、字體大小、右上角選單，直橫向皆看過）

---

## 3. Windows 筆電：接進度與該避免的事

Windows 仍是 Dart 開發與 Android 出版的主力。從 Mac 這邊拉進度：

```bash
git pull origin main
```

```bash
flutter pub get && flutter test
```

> 2026-12-07 這輪推上去的是 `43884ef`（WCAG AA 文字配色）、
> `c6ab13c`（測試改記憶體 DB、FTS4 降級比對補強）、
> `3b43f27`（CocoaPods 整合）、以及本文件。
>
> `c6ab13c` 之前，多個測試檔搶同一個磁碟上的 `tint_app.db`，
> `flutter test` 並行執行時會拋 `database is locked`。
> 現在各測試檔走 `inMemoryDatabasePath`，Windows 上也應該全綠。

### 要避免的事

- **不要在 Windows 改 `ios/` 底下任何東西**，尤其 `Podfile.lock`、`project.pbxproj`。
  那些是 Mac 上 `pod install` 的產物，手動編輯只會製造衝突。
- **不要把整個資料夾用 USB／雲端硬碟同步**。`build/`、`.dart_tool/`、
  `.flutter-plugins-dependencies` 內含本機絕對路徑，一律走 git。
- **兩台的 Flutter 版本都要是 3.44.9**。不一致時 `pubspec.lock` 的
  `meta` / `test_api` 會被反覆改寫，反推方式見 `IOS_SETUP.md` 第 1 節。

---

## 4. 疑難排解（本情境專屬）

其他症狀見 `IOS_SETUP.md` 第 6 節。

| 症狀 | 處理 |
|---|---|
| Windows 跑 `flutter run -d <iPad>` 說找不到裝置 | 正常，Windows 看不到 iOS 裝置。iOS 一律在 Mac mini 上做 |
| `flutter devices` 在 Mac 上看不到 iPad | 線沒接好、iPad 沒按「信任這部電腦」、或開發者模式沒開（開完要重開機） |
| `git pull` 在 Mac 上要帳密 | Mac mini 的 `origin` 是 SSH 且金鑰已掛好，不該再問。會問表示跑到別的 clone 了 |
| Windows `git push` 要帳密 | Windows 那邊是 HTTPS，用 personal access token。不必改 SSH |
| iPad 上 App 圖示是灰的／點了閃退 | 憑證過期（免費帳戶 7 天），重跑 `flutter run` |
| 點桌面圖示跳出 `debug mode Flutter apps can only be launched from Flutter tooling...` | 裝的是 Debug 版，正常現象。要獨立執行請改跑 `flutter run --profile`（見 1-4 節） |
| Xcode 報 `Sandbox: rsync deny file-write` | Build Settings → `ENABLE_USER_SCRIPT_SANDBOXING` 設 `NO` |
| 中文完全辨識不到、英數字正常 | Chinese pod 沒裝成功，檢查 `ios/Podfile` 並重跑 `pod install` |
| iOS 建置後 `git status` 多出 `project.pbxproj` 改動 | 正常，Flutter 每次建置都會寫入 `DEVELOPMENT_TEAM`。`git restore ios/Runner.xcodeproj/project.pbxproj` 還原 |
| `codesign` 跳出「想存取鑰匙圈中的密碼」 | 輸入 **Mac 登入密碼**（非 Apple ID 密碼），按**永遠允許**，否則每簽一個 framework 就問一次 |

---

## 5. 兩台機器的狀態對照

| 項目 | Mac mini | Windows 筆電 |
|---|---|---|
| 主機名稱 | `liangshiweideMac-mini`（帳號 `jeff`） | — |
| git remote | SSH（`git@github.com:jeffLGK/Insulating-paper.git`） | HTTPS + token |
| Flutter | 3.44.9 | 3.44.9（務必一致） |
| Xcode | 27.2 | 無 |
| CocoaPods | 已安裝，`pod install` 完成 | 無 |
| Android 上架金鑰 | 無 | **只有這台，且不在版控** — 務必離線備份 |
| iOS 簽章憑證 | 只在這台的鑰匙圈，Xcode 自動管理 | 無 |
| 能做 iPad 測試 | ✅ | ❌ |

---

## 附錄 A：遠端連線（已評估後放棄）

2026-12-07 曾規劃「人在 Windows 筆電、遠端連進 Mac mini 做 iPad 測試」，
後來決定直接在 Mac mini 前面操作，這條路不採用。留下紀錄是為了避免日後
重複試錯，以及確保那些對外服務保持關閉。

**現行安全基線：螢幕共享與遠端登入都應保持關閉。**
檢查方式（在 Mac 上跑，兩個都該是 CLOSED）：

```bash
for p in 22 5900; do nc -z -G 2 127.0.0.1 $p >/dev/null 2>&1 && echo "$p OPEN" || echo "$p CLOSED"; done
```

開關位置都在 系統設定 → 一般 → 共享（「遠端登入」與「螢幕共享」）。

日後若真的需要遠端，幾個當時查到的事實：

- **Windows 內建的「遠端桌面連線」(mstsc) 連不上 macOS 螢幕共享。**
  mstsc 講 RDP、macOS 講 VNC，兩種協定不相通，要另外裝
  [RealVNC Viewer](https://www.realvnc.com/en/connect/download/viewer/)
  這類支援 Apple ARD 驗證的客戶端。
- **`sudo systemsetup -setremotelogin on` 在近幾版 macOS 會被擋**，回
  `Turning Remote Login on or off requires Full Disk Access privileges.`
  必須改走系統設定的開關。
- 只認舊式 VNC 密碼的客戶端（TightVNC、UltraVNC）需要另外到
  螢幕共享 ⓘ → 電腦設定 → 勾「VNC 檢視器可使用密碼控制螢幕」。
- Mac 的 IP 走 DHCP 會變，區網內用 `liangshiweideMac-mini.local` 比較穩。
- 要從區網外連，兩端裝 Tailscale 之類的組網工具，
  **不要把 5900／22 直接對外開 port**。
