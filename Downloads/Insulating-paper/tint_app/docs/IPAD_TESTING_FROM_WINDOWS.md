# iPad 實機測試：Windows 筆電與 Mac mini 的分工

> 本文接續 [`IOS_SETUP.md`](../IOS_SETUP.md)，只處理「人在 Windows 筆電，要把 App 跑到 iPad 上」這個情境。
> 環境安裝、簽章原理、上架流程請看那一份，這裡不重複。
>
> 最後更新：2026-12-07。當時狀態：Mac mini 已完成 `pod install`，
> `origin/main` = `3b43f27`，版號 `1.1.0+11`。

---

## 0. 先認清一件事：Windows 編不出 iOS

Flutter 的 iOS 建置依賴 Xcode 工具鏈，而 Xcode 只有 macOS 版。
Windows 上 `flutter build ios` / `flutter run -d <iPad>` 一定失敗，沒有變通方式
（虛擬機跑 macOS 違反 Apple 授權，且 GPU／USB 轉送問題多，不建議）。

所以分工是固定的：

| 工作 | 機器 |
|---|---|
| 改 `lib/` 的 Dart 程式、跑 `flutter test` | Windows 筆電 ✅ |
| 編 Android 版、出 Play 商店包 | Windows 筆電 ✅（上架金鑰只在這台） |
| **編 iOS 版、裝到 iPad、上 App Store** | **Mac mini 專屬** ❌ Windows 做不到 |

結論：**iPad 實機測試必須在 Mac mini 上跑。**
人在 Windows 時，用下面第 2 節的遠端方式操作 Mac mini，或改用第 3 節的 TestFlight。

---

## 1. Windows 端：把 Mac 上的進度接下來

Mac mini 已經把下列成果推上 `origin/main`，Windows 端只要拉下來：

```bash
git pull origin main
```

| commit | 內容 |
|---|---|
| `43884ef` | `feat(a11y)` WCAG AA 文字配色常數（`lib/core/a11y/contrast.dart`）與各畫面套用 |
| `c6ab13c` | `fix(db)` 測試改用記憶體資料庫；無 FTS4 時的 LIKE 降級改成逐 token 跨欄位比對 |
| `3b43f27` | `chore(ios)` CocoaPods 整合、`ios/Podfile.lock`、SPM `Package.resolved` |

拉完在 Windows 跑一次測試確認沒壞：

```bash
flutter pub get && flutter test
```

> `c6ab13c` 之前，多個測試檔搶同一個磁碟上的 `tint_app.db`，
> `flutter test` 並行執行時會拋 `database is locked`。
> 現在各測試檔走 `inMemoryDatabasePath`，Windows 上也應該全綠。
> 若 `pubspec.lock` 的 `meta` / `test_api` 又被改動，是 Flutter 版本不一致，
> 見 `IOS_SETUP.md` 第 1 節的反推表。

### Windows 要避免的事

- **不要改 `ios/` 底下任何東西**，尤其 `Podfile.lock`、`project.pbxproj`。
  那些是 Mac 上 `pod install` 的產物，在 Windows 手動編輯只會製造衝突。
- **不要把整個資料夾用 USB／雲端硬碟同步**。`build/`、`.dart_tool/`、
  `.flutter-plugins-dependencies` 內含本機絕對路徑，一律走 git。

---

## 2. 做法 A：從 Windows 遠端操作 Mac mini（採用這條）

iPad 實體接在 Mac mini 上，Windows 只當遠端終端。

### 2-0. 這台 Mac mini 的現況（2026-12-07 實測）

| 項目 | 狀態 |
|---|---|
| 螢幕共享（VNC，port 5900） | **已開啟** |
| 遠端登入（SSH，port 22） | **不開**，刻意如此，見 2-2 |
| 電腦名稱 | `liangshiweideMac-mini.local` |
| 登入帳號 | `jeff` |
| 網路 | Wi-Fi（en1），IP `192.168.213.148`（DHCP，會變） |
| 睡眠 | 已是永不睡眠（`pmset` 的 `sleep 0`），遠端不會連到一半斷掉 |

### 2-1. 螢幕共享：Windows 端要裝 VNC 客戶端

**Windows 內建的「遠端桌面連線」(mstsc) 連不上。** 它講 RDP，macOS 螢幕共享
講 VNC，兩種協定不相通。裝
[RealVNC Viewer](https://www.realvnc.com/en/connect/download/viewer/)（免費版夠用，
且支援 Apple 的 ARD 驗證方式）。連線位址：

```
liangshiweideMac-mini.local:5900
```

`.local` 連不到就改用 IP `192.168.213.148:5900`。帳密填 Mac 的登入帳號 `jeff`
與開機密碼。

> 若客戶端跳「不支援的驗證方式」（TightVNC、UltraVNC 這類只認舊式 VNC 密碼的
> 會這樣），到 Mac 的 系統設定 → 一般 → 共享 → 螢幕共享 ⓘ → 電腦設定 →
> 勾「VNC 檢視器可使用密碼控制螢幕」並設一組密碼。
> 這台目前沒開這個舊式選項。

### 2-2. SSH：決定不開，全部走螢幕共享

評估後不開遠端登入。螢幕共享已經能做完整套流程——在 Mac 桌面上開終端機跑
`flutter run`、開 Xcode 設簽章、看建置輸出，一樣都不缺。SSH 只是讓「純跑指令」
再順一點，不值得為它多開一個對外服務。

日後真要開，**別用終端機**。這行會被擋：

```bash
sudo systemsetup -setremotelogin on
```

回 `setremotelogin: Turning Remote Login on or off requires Full Disk Access
privileges.`（2026-12-07 實測）。近幾版 macOS 不讓終端機改這個開關，除非先給
終端機完整磁碟取用權。改走 系統設定 → 一般 → 共享 → 開啟 **遠端登入**。
開好之後 Windows 的 PowerShell 內建 OpenSSH，`ssh jeff@liangshiweideMac-mini.local`
即可連入。

### 2-3. 兩個會絆到人的地方

- **IP 會變。** Wi-Fi 走 DHCP，重開機或換網段後 `192.168.213.148` 可能失效。
  優先用 `liangshiweideMac-mini.local`（Windows 10/11 內建 mDNS 解析），
  或在路由器上給這台 Mac 設一個 DHCP 保留位址。
- **預設只能在同一個區網內連。** 要從外面連（例如在外面用手機熱點），
  兩端裝 [Tailscale](https://tailscale.com/) 之類的組網工具登入同一帳號即可。
  不要把 5900／22 直接對外開 port，那兩個是掃描機器人的常客。

---

## 3. 做法 B：Mac 建好包，iPad 無線安裝

人不在 Mac 旁邊、iPad 也不在 Mac 旁邊時用這條。**需要付費開發者帳號（US$99/年）。**

Mac mini 上：

```bash
flutter build ipa
```

產出的 `build/ios/ipa/*.ipa` 用 **Transporter** App 上傳到 App Store Connect，
在 TestFlight 分頁加測試人員，iPad 裝 TestFlight App 就能收到。

免費 Apple 帳戶**不能**用這條路——免費簽章的憑證只有 7 天效期，
且必須 iPad 實體接在 Mac 上才裝得進去。那種情況只能走做法 A。

---

## 4. 在 Mac mini 上跑 iPad 實機測試

以下指令在 Mac mini 執行（本機或 SSH 進去都行）。
專案路徑：`~/Insulating-paper/Downloads/Insulating-paper/tint_app`

### 4-1. 同步並裝依賴

```bash
cd ~/Insulating-paper/Downloads/Insulating-paper/tint_app && git pull && flutter pub get
```

`ios/Podfile.lock` 有變動時才需要重跑（`3b43f27` 之後第一次要跑）：

```bash
cd ios && pod install && cd ..
```

### 4-2. iPad 端設定

1. 用 USB-C 線接上 Mac mini，iPad 跳出「信任這部電腦？」選**信任**
2. iPad 設定 → 隱私權與安全性 → **開發者模式** → 開啟 → 重新開機
3. 專案最低支援 **iOS/iPadOS 15.5**（受 ML Kit 6.x 限制），iPad 系統版本要達標
4. `TARGETED_DEVICE_FAMILY` 已設為 `"1,2"`，iPhone 與 iPad 都是原生支援，
   不會以 iPhone 相容模式的小視窗執行

### 4-3. 簽章（換機器後必做一次）

```bash
open ios/Runner.xcworkspace
```

**一定要開 `.xcworkspace`，不是 `.xcodeproj`。**

Xcode 左側點 `Runner` → `Signing & Capabilities` → `Debug` 分頁：

- 勾 **Automatically manage signing**
- `Team` 選你的 Apple 帳戶（Personal Team 也可以）
- Bundle ID 會顯示 `com.jefflgk.tintapp.dev`，**不要改**
  （Debug 用 `.dev`、Release 用 `com.jefflgk.tintapp`，分開的原因見 `IOS_SETUP.md` 第 3 節）

Team ID 沒有寫進 `project.pbxproj`，所以**每台新 Mac 都要重設一次**，
而這個設定不進版控，不會污染 repo。

### 4-4. 跑起來

```bash
flutter devices
```

```bash
flutter run -d <iPad 的裝置名稱>
```

第一次安裝後 App 會裝上去但打不開，要在
**iPad 設定 → 一般 → VPN 與裝置管理 → 開發者 App → 信任**。

免費帳戶簽出來的憑證 7 天後失效，App 會開不起來，重跑一次 `flutter run` 即可。

---

## 5. iPad 必測清單

iPhone 的必測項目見 `IOS_SETUP.md` 第 4 節，以下是 iPad 才需要特別看的：

- [ ] **橫向（landscape）版面不破** — iPad 預設就是橫著用，這是 iPhone 測不到的
- [ ] 分割畫面／Slide Over 下不崩版
- [ ] 大螢幕上的列表與卡片不會只佔左半邊、右邊一片空白
- [ ] 字體大小調整（`font_scale_sheet.dart`）在 iPad 的尺規下仍正常
- [ ] **新配色在 iPad 螢幕上的對比度**（`43884ef` 這輪的改動）—
      iPad 面板偏冷，淺橘提示區塊上的 `kTextWarning` 要實際看一眼
- [ ] **相機拍標貼 → 中文 OCR** — iPad 後鏡頭規格比 iPhone 差，
      對焦與解析度都可能影響辨識率，務必實測
- [ ] **關鍵字搜尋回得了結果** — 驗證 iPadOS 的 libsqlite3 有 `fts4`；
      若沒有會走 `c6ab13c` 那段 LIKE 降級，結果仍應正確但速度較慢
- [ ] 彈窗／sheet 在大螢幕上的呈現位置合理

---

## 6. 疑難排解（本情境專屬）

其他症狀見 `IOS_SETUP.md` 第 6 節。

| 症狀 | 處理 |
|---|---|
| Windows 跑 `flutter run -d <iPad>` 說找不到裝置 | 正常，Windows 看不到 iOS 裝置。改走第 2 節遠端到 Mac |
| VNC 連上後畫面全黑 | Mac 顯示器睡眠（`displaysleep` 10 分鐘），在 VNC 視窗裡動一下滑鼠或按任意鍵就會亮；主機本身不會睡 |
| VNC 客戶端說驗證方式不支援 | 見 2-1，到螢幕共享的「電腦設定」開啟舊式 VNC 密碼，或改用 RealVNC Viewer |
| `liangshiweideMac-mini.local` 連不到 | 改用 IP。在 Mac 上跑 `ipconfig getifaddr en1` 查目前位址 |
| `git pull` 在 Mac 上要帳密 | Mac mini 的 `origin` 已改成 SSH 並掛好金鑰（GitHub 上名為 `mac-mini`），不該再問。會問表示路徑跑到別的 clone 了 |
| Windows `git push` 要帳密 | Windows 那邊仍是 HTTPS，用 personal access token。不必也改 SSH |
| 遠端連線中途斷掉 | 確認 Mac 沒被改成會睡眠：`pmset -g` 的 `sleep` 應為 `0` |
| iPad 上 App 圖示是灰的／點了閃退 | 憑證過期（免費帳戶 7 天），重跑 `flutter run` |
| Xcode 報 `Sandbox: rsync deny file-write` | Build Settings → `ENABLE_USER_SCRIPT_SANDBOXING` 設 `NO` |

---

## 7. 兩台機器的狀態對照

| 項目 | Mac mini | Windows 筆電 |
|---|---|---|
| git remote | SSH（`git@github.com:jeffLGK/Insulating-paper.git`） | HTTPS + token |
| Flutter | 3.44.9 | 3.44.9（務必一致，見 `IOS_SETUP.md` 第 1 節） |
| Xcode | 27.2 | 無 |
| CocoaPods | 已安裝，`pod install` 完成 | 無 |
| Android 上架金鑰 | 無 | **只有這台，且不在版控** — 務必離線備份 |
| iOS 簽章憑證 | 只在這台的鑰匙圈 | 無 |
| 能做 iPad 測試 | ✅ | ❌ |
