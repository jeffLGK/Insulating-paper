# iOS 版建置指南（Mac mini 到手後照這份做）

> Windows 端的前置作業已完成並進版控：`ios/` 專案、Podfile（含中文 OCR 模型）、
> Info.plist 權限文字、AppDelegate 背景任務註冊、iOS App 圖示。
> Mac 端只需安裝工具鏈 → `pod install` → 簽章 → 跑實機。

> iPad 實機測試，以及 Windows 筆電與 Mac mini 的分工，請看
> [`docs/IPAD_TESTING.md`](docs/IPAD_TESTING.md)。

---

## 0. 買 Mac mini 時的規格建議

| 項目 | 建議 | 原因 |
|---|---|---|
| 機型 | Mac mini（Apple Silicon，現售款即可） | 僅用於編譯／上架，不需要 Pro 機種 |
| 記憶體 | **16GB 以上** | Xcode + Flutter + 模擬器同時開會吃滿 8GB |
| 硬碟 | **512GB**（最低 256GB + 外接 SSD） | Xcode 約 20GB、iOS 平台元件約 10GB、CocoaPods 快取與建置產物約 15GB |
| 其他 | 沿用現有螢幕／鍵鼠即可；需一條 USB-C 線接 iPhone | mini 不含螢幕鍵鼠 |

公務機關採購可先查**共同供應契約**是否有 Apple 品項，通常比官網零售價低；
教育價不適用於機關採購。

---

## 1. Mac 到手後的環境安裝（約半天，多數時間在等下載）

```bash
# (1) 先把 macOS 更新到最新版（Xcode 會要求新系統）
# (2) 從 App Store 安裝 Xcode（約 15-20GB，網路慢會下載 1-2 小時）

# (3) Xcode 首次設定：同意授權、安裝命令列工具與 iOS 平台元件
sudo xcodebuild -license accept
sudo xcodebuild -runFirstLaunch
xcodebuild -downloadPlatform iOS

# (4) 安裝 Homebrew
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

# (5) 安裝 CocoaPods（用 Homebrew，避免系統 Ruby 權限問題）
brew install cocoapods

# (6) 安裝 Flutter 3.44.9（勿用 brew 裝，會自動裝成最新版）
git clone https://github.com/flutter/flutter.git -b 3.44.9 --depth 1 ~/development/flutter
echo 'export PATH="$HOME/development/flutter/bin:$PATH"' >> ~/.zshrc && source ~/.zshrc

# (7) 驗證
flutter doctor -v
flutter --version   # 應顯示 3.44.9
```

`flutter doctor` 的 Android 項目顯示紅字可以忽略（Mac 上不需要編 Android 版）。

### 為什麼要鎖 3.44.9

**本專案三台機器（筆電、桌機、Mac）統一使用 Flutter 3.44.9 stable。**
Play 商店上的 1.0.9+10 就是 3.44 這條線建出來的，iOS 首版沿用同一版最安全。
要升版時三台一起升，並重跑一次測試與實機驗證。

若各機器自己裝「當下最新版」，`pubspec.lock` 會被不同版本反覆改寫
（下面說明原因），iOS 與 Android 的產出也可能不一致。
長期要管多台機器的話，改用 [FVM](https://fvm.app/) 比手動 clone 好維護。

### 用 pubspec.lock 反推某台機器的 Flutter 版本

`meta` 與 `test_api` 這兩個套件是被 Flutter SDK **寫死成固定版本**的
（見 SDK 內的 `packages/flutter/pubspec.yaml` 與 `packages/flutter_test/pubspec.yaml`），
所以 `pubspec.lock` 裡的值可以直接反推出產生它的 Flutter 版本：

| Flutter | `meta` | `test_api` |
|---|---|---|
| 3.41.0 ~ 3.41.9 | `1.17.0` | 0.7.8 ~ 0.7.10 |
| **3.44.0 ~ 3.44.9（本專案）** | **`1.18.0`** | **`0.7.11`** |
| 3.47.0 ~ 3.47.9 | `^1.18.3` | `0.7.12` |
| 3.50.0 | `^1.19.0` | `0.7.14` |

**症狀：** 某台機器 `flutter pub get` 後，`pubspec.lock` 的 `meta` / `test_api`
莫名被改動（且 `git checkout` 丟棄後又再出現）。
**原因：** 那台機器的 Flutter 版本和別台不同，SDK 的固定 pin 會強制覆寫。
**處理：** 把該機器切到 3.44.9，而不是去改 lock：

```bash
cd <FLUTTER_ROOT> && git checkout -B stable 3.44.9 && flutter --version
```

---

## 2. 取得專案並建置

> **動手前先確認 Windows 端沒有未提交的變更**，在 Windows 跑 `git status`，
> 有東西就先 commit + push。否則 Mac 上 clone 到的是舊狀態，
> 兩邊的 `pubspec.lock` 很容易再分叉。

`.git` 約 377MB（歷史含簡報與圖片），用 partial clone 可以省掉大量舊 blob 下載：

```bash
git clone --filter=blob:none https://github.com/jeffLGK/Insulating-paper.git
cd Insulating-paper/Downloads/Insulating-paper/tint_app
```

專案在 repo 內的路徑就是 `Downloads/Insulating-paper/tint_app`，
**不要在 Mac 上自行搬動目錄位置**，否則兩邊路徑分叉。
也不要用 USB 或雲端硬碟複製整個資料夾過去——裡面的 `build/`、`.dart_tool/`、
`.flutter-plugins-dependencies`（內含 Windows 絕對路徑）都是本機狀態，搬過去只會製造問題。

```bash
flutter pub get
```

```bash
cd ios && pod install && cd ..
```

`pod install` 第一次會下載 GoogleMLKit（含中文辨識模型，約 300-400MB），請耐心等。
**完成後務必確認輸出中有 `GoogleMLKit/TextRecognitionChinese`**，沒有的話中文標貼會辨識不到。

---

## 3. 簽章設定（Xcode）

```bash
open ios/Runner.xcworkspace
```

**重要：一定要開 `.xcworkspace`，不是 `.xcodeproj`**（後者不含 CocoaPods 相依）。

在 Xcode 左側點 `Runner` → `Signing & Capabilities`，上方分頁切到 `Debug`：

1. 勾選 **Automatically manage signing**
2. `Team` 選你的 Apple 帳戶（付費個人團隊，已於 2026-12-27 開通，見第 5 節）
3. `Bundle Identifier` 此處會顯示 `com.jefflgk.tintapp.dev`（Debug 專用，原因見下）
4. 確認 `Background Modes` 中的 **Background fetch** 已勾選（Info.plist 已設定，Xcode 會自動帶出）

`Release` 分頁同樣把 Team 設好即可，Bundle ID 保持 `com.jefflgk.tintapp` 不要改。

### Bundle ID 分兩組的原因（專案已設定完成，無需手動改）

| 組態 | Bundle ID | 用途 |
|---|---|---|
| Debug / Profile | `com.jefflgk.tintapp.dev` | 開發與實機測試（`flutter run` 預設走這組） |
| Release | `com.jefflgk.tintapp` | 正式上架，與 Android 版一致 |

分成兩組後，測試版與日後從 App Store 安裝的正式版可以同時裝在同一台裝置上，
資料各自獨立、互不覆蓋，所以維持現狀，不要併回同一個 ID。

> **當初的顧慮已解除。** 分組原本是怕免費的 Personal Team 先註冊了 `com.jefflgk.tintapp`，
> 付費後反而註冊不了。2026-12-27 開通時，Apple 把原本的 Personal Team 直接升級成付費團隊，
> Team ID 不變，兩個 Bundle ID 都已在付費團隊名下
> （可在 [Identifiers](https://developer.apple.com/account/resources/identifiers/list) 查看）。

設定位置：`ios/Runner.xcodeproj/project.pbxproj` 的 `PRODUCT_BUNDLE_IDENTIFIER`，
或在 Xcode → `Runner` → `Build Settings` → 搜尋 `Product Bundle Identifier`
→ 點開左側三角形即可分組態檢視。

### 簽章效期

付費團隊簽出來的描述檔（provisioning profile）效期一年，不必再每週重裝。
實際能用到哪天，以**描述檔與開發憑證兩者較早到期的為準**：
目前這組憑證是 **2027-12-12** 到期，到期前重新建置安裝一次即可。

檢查剛建置出來的 App 的描述檔到期日：

```bash
security cms -D -i build/ios/iphoneos/Runner.app/embedded.mobileprovision | grep -A1 ExpirationDate
```

如果到期日只有 7 天，代表 Xcode 還在沿用免費時期的舊描述檔。到
`~/Library/Developer/Xcode/UserData/Provisioning Profiles/` 把該檔移走再重新建置，
Xcode 就會向 Apple 取得新的（2026-12-27 實際遇過，這樣處理有效）。

---

## 4. 實機測試（模擬器不能測相機！）

iPhone 用線接上 Mac → iPhone 上「設定 → 隱私權與安全性 → 開發者模式」開啟 → 重開機。

```bash
flutter devices
```

```bash
flutter run -d <你的 iPhone 名稱>
```

### 必測清單（這幾項是 iOS 最容易出問題的地方）

- [ ] **相機拍標貼 → OCR 辨識出中文**（廠牌、型號、品名）— 驗證 Chinese pod 生效
- [ ] 從相簿選照片 → 裁切 → 辨識（image_picker + image_cropper）
- [ ] 權限彈窗的中文說明文字正確顯示
- [ ] 線上查詢與認證標識圖片能正常載入 — 驗證 TWCA 憑證鏈在 iOS 生效
- [ ] **關鍵字搜尋能正常回傳結果** — 驗證 iOS 的 libsqlite3 支援 `fts4`
      （`app_database.dart` 的全文虛擬表用 fts4；Windows 桌機測試環境的
      預編譯 sqlite3.dll 缺這個模組，導致 DB 相關測試在桌機全數失敗，
      Android 實機則正常。iOS 實機務必實際搜尋一次確認）
- [ ] 首次啟動自動同步（`_autoSyncIfNeeded`）正常完成
- [ ] 同步完成的本地通知能顯示
- [ ] 字體大小調整、深色模式、橫豎向切換
- [ ] 小螢幕（iPhone SE/13 mini）版面不破

---

## 5. 上架 App Store（以個人名義發布）

```bash
flutter build ipa
```

產出的 `build/ios/ipa/*.ipa` 用 Xcode 的 **Organizer** 或 **Transporter** App 上傳。

### 發布身分：個人，不掛機關

**本專案決定以個人名義發布，不掛公路局或任何機關。**
Android 版本來就是這樣上的（Play Console 帳戶類型「個人」、公開開發者名稱
`Jeff LGK`，見 `play_store_assets/play_console_checklist.md`），iOS 沿用同一個身分，
兩個商店的發布者才一致。

個人帳號省掉的事：**不需要 D-U-N-S 號碼、不需要機關授權文件，也不走採購或公文流程**
（那些是 organization 帳號才有的關卡，審核動輒 2-6 週）。

但有兩件事要先知道：

| 項目 | 個人帳號的實況 |
|---|---|
| 公開顯示的名稱 | **你的法定姓名**。Apple 個人帳號沒有自訂開發者名稱的選項，App Store 上顯示的就是註冊時填的英文姓名（與護照一致），無法像 Play 那樣自訂成 `Jeff LGK`。要顯示其他名稱只能改走 organization 帳號（又回到要 D-U-N-S） |
| 費用 | **US$99／年，需持續續繳**（Play 是 US$25 一次性）。斷繳後 App 會從 App Store 下架，已安裝在使用者手機上的不受影響 |

> ✅ **已於 2026-12-27 開通**，下次續約日 **2027-12-28**，年費 NT$3,400。
> 申請表的姓名與地址只接受英文；付款後約 10 分鐘就收到 App Store Connect 的開通信。
> 會員狀態與 Team ID 在 <https://developer.apple.com/account> 的 Membership details。

### 審查注意：別被當成官方 App

個人名義送審沒有機關文件可以佐證資料來源，審查員有可能詢問 VSCC 資料與標籤照片的
使用依據，或認為 App 看起來像官方出品。Android 那套作法直接沿用：

- 完整描述開頭保留「**※ 本 APP 為第三方查詢工具，非 VSCC（車輛安全審驗中心）官方出品**」
- **App Review Notes**（送審時給審查員看的備註欄）主動寫明資料取自公開資料庫
  `b2c.vscc.org.tw`、App 不代表 VSCC
- icon、截圖、主題圖片都不要出現 VSCC 標誌；截圖內若有知名隔熱紙品牌型號，考慮換通用型
- 若被問到是否由政府機關或代表政府開發，一律答**否**（與 Play Console 清單 3.9 一致）
- 上架地區只選台灣。歐盟 DSA 的 trader 身分**即使不在歐盟上架也要申報**；
  公開地址、電話與 email 的要求，只針對在歐盟上架的 trader

### App Store Connect 要準備的資料

| 項目 | 內容／注意事項 |
|---|---|
| 開發者帳號 | ✅ Apple Developer Program **個人**帳號，已開通（見上） |
| App 名稱 | 認證隔熱紙查詢（與 Android 版一致） |
| Bundle ID | `com.jefflgk.tintapp`（Release 組態；Debug 用 `.dev` 另一組，見第 3 節） |
| 隱私權政策網址 | 沿用現有的 `docs/privacy.html` 線上位址 |
| 隱私權標示 | **不可選「不收集資料」**：ML Kit 會傳送診斷與使用統計給 Google。勾「裝置 ID」「產品互動」「效能資料」「其他診斷資料」，用途皆為「分析」，皆不連結身分、不用於追蹤。照片與辨識文字僅在裝置端處理，不用勾。依據：[ML Kit iOS 資料揭露](https://developers.google.com/ml-kit/ios-data-disclosure) |
| 出口合規 | Info.plist 已設 `ITSAppUsesNonExemptEncryption = false`，不會再問 |
| 截圖 | 必備 **6.9 吋 iPhone**（1290×2796 或 1320×2868）；若支援 iPad 還要 13 吋。目前**無法用這台的模擬器截**：ML Kit 沒有 arm64 模擬器版，App 只能編成 x86_64，而 iOS 27.2 模擬器只支援 arm64 |
| 審查時間 | 通常 1-3 天；首次送審可能較久 |

**小技巧：** 若不想另外準備 iPad 截圖，可在 Xcode 的 `Runner` → `General` →
`Supported Destinations` 移除 iPad（或設 `TARGETED_DEVICE_FAMILY = 1`），
改為僅支援 iPhone。不過 iPad 已實測通過（見 `docs/IPAD_TESTING.md`），
建議保留支援，補一組 13 吋截圖即可。

建議正式送審前先用 **TestFlight** 發給同事試用一輪。

---

## 6. 疑難排解

| 症狀 | 處理 |
|---|---|
| `pod install` 找不到 GoogleMLKit | `pod repo update` 後重試 |
| CocoaPods 報 static/dynamic framework 衝突 | 把 Podfile 的 `use_frameworks!` 改成 `use_frameworks! :linkage => :static` |
| 建置報 `Sandbox: rsync deny file-write` | Xcode → Build Settings → `ENABLE_USER_SCRIPT_SANDBOXING` 設為 `NO` |
| 中文完全辨識不到、英數字正常 | Chinese pod 沒裝成功，檢查 ios/Podfile 第 54 行並重跑 `pod install` |
| 相機黑畫面 | 確認是實機；模擬器沒有相機硬體 |
| 背景同步沒在跑 | iOS 的 BGTaskScheduler 由系統決定時機，無法保證。App 啟動時的 `_autoSyncIfNeeded()` 是主要更新機制，此為預期行為 |
| ML Kit 相關的最低版本錯誤 | 最低 iOS 已設 15.5（ML Kit 6.x 要求），勿調低 |

---

## 7. 平台差異備忘

| 項目 | Android | iOS |
|---|---|---|
| 最低版本 | Android 5.0（minSdk 21） | **iOS 15.5**（受 ML Kit 限制，iPhone 6s 以後） |
| 中文 OCR 模型 | `android/app/build.gradle.kts` 的 `text-recognition-chinese` | `ios/Podfile` 的 `GoogleMLKit/TextRecognitionChinese` |
| 每週背景同步 | WorkManager，可靠 | BGTaskScheduler，**系統決定時機、不保證執行** |
| 權限說明 | AndroidManifest | `ios/Runner/Info.plist` 的 `NS*UsageDescription` |
| App 大小 | 約 60MB | 預估 80-120MB（ML Kit 中文模型較大） |

> Dart 程式碼（`lib/`）完全共用，後續功能開發仍可在 Windows 進行；
> 只有「編 iOS 版」與「上架」這兩件事需要 Mac。

---

## 8. 多機維護注意事項

- **Android 上架金鑰只存在 Windows 開發機，且不在版控內**
  （`key.properties` 與 keystore 都被 `.gitignore` 排除）。
  務必確認有離線備份——遺失後就無法再更新 Play 商店上的 `com.jefflgk.tintapp`。
  Android 版請固定在 Windows 出，不要試著搬到 Mac。
- **iOS 的簽章憑證反過來只在 Mac 的鑰匙圈裡**，由 Xcode 自動管理；
  若日後要上 CI（GitHub Actions macOS runner），憑證與 Provisioning Profile
  的匯出管理較繁瑣，初期建議維持手動建置。
- 三台機器的 Flutter 版本一律 **3.44.9**（見第 1 節，含版本不一致時的反推方式）。
- 根目錄的 `docs/` 是 GitHub Pages 的隱私權政策（對外公開），
  開發文件請勿放進該目錄。
