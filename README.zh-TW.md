# TileRudder

[English](README.md)

供個人使用的原生 macOS 選單列視窗管理工具。使用 Swift、AppKit 與公開 Accessibility API，沒有外部套件依賴。Apple Silicon （ `arm64` ）支援 macOS 13 以上；Intel （ `x86_64` ）以 macOS 14 Sonoma 為最低版本。每次產生單一架構 App，暫不支援 Mojave。

Intel 編譯、封裝與 Rosetta 邏輯測試已在 Apple Silicon 開發機驗證；先前以 macOS 15 為目標的版本已有使用者回報在 Intel Sequoia 初步使用正常，仍持續觀察，並非完整驗收。新的 macOS 14 目標版本仍待 Intel Sonoma GUI 實機驗證，請依 [手動驗證清單](docs/verification.md) 操作。

## 建置與啟動

需要 macOS 與 Xcode 或 Command Line Tools。建置固定使用直接 `swiftc` 、Swift 5 語言模式與明確的 macOS SDK；最低系統版本、App 名稱、識別碼及版本號統一放在 `Resources/Info.plist` 。所有腳本共用 `scripts/common.sh` 的工具鏈與編譯參數。

```bash
bash scripts/build-app.sh
open 'dist/TileRudder.app'

# 另外產生 Intel Sonoma 以上版本
TARGET_ARCH=x86_64 DIST_DIR=dist/intel bash scripts/build-app.sh
```

1. 先停用舊 SizeUp 的快捷鍵，或結束舊 SizeUp，避免相同按鍵被占用。
2. 在新 App 設定中按 System 分頁的「Open Accessibility Settings…」，於 macOS「隱私權與安全性 → 輔助使用」允許 TileRudder。
3. 按「Check Access」，並由選單列選「Re-register Shortcuts」。
4. 點選要排列的其他 App 視窗，使用快捷鍵或選單列動作。

建議將 App 放在固定位置後再授權。預設為本機 ad-hoc 簽章，重新建置或搬移後 macOS 可能要求重新授權。若有自己的簽章憑證，可用 `SIGN_IDENTITY` 指定；腳本不會修改系統權限。

## CI 入口

在 macOS runner 執行：

```bash
bash scripts/ci.sh

# Intel runner，或已安裝 Rosetta 的 Apple Silicon
TARGET_ARCH=x86_64 TEST_ARCH=x86_64 bash scripts/ci.sh
```

依序檢查 shell 語法、執行測試、建置 App、檢查識別碼、簽章、CPU 架構與 plist／Mach-O 最低系統版本，再封裝 ZIP 與 SHA-256。任一步驟失敗都回傳非零退出碼，包含透過 `tee` 記錄日誌的步驟。CI 不啟動 App、不註冊登入項目，也不讀寫使用者偏好設定。

預設產物放在 `.build/ci/<architecture>/artifacts/`，與日常的 `dist/TileRudder.app` 分開：

- `TileRudder.app` 與 `TileRudder-arm64.zip` （或 `x86_64` ）。
- ZIP 對應的 `.sha256` 檔案。
- `toolchain.txt` 、`tests.log` 與 `build.log` 。

| 環境變數 | 預設與用途 |
| --- | --- |
| `TEST_ARCH` | 預設為主機架構，可指定 `arm64` 或 `x86_64` 以測試對應架構。 |
| `CONFIGURATION` | `Release` 使用 `-O` ；`Debug` 使用 `-Onone -g` 。 |
| `TARGET_ARCH` | 主機架構，可指定 `arm64` 或 `x86_64` 。每次產生單一架構 App。 |
| `BUILD_DIR` | 一般建置為 `.build` ，CI 為 `.build/ci/<architecture>` 。快取與中間產物目錄。 |
| `DIST_DIR` | 一般建置為 `dist` ，CI 為 `$BUILD_DIR/artifacts` 。 |
| `SIGN_IDENTITY` | `-` ，使用 ad-hoc 簽章；可指定本機鑰匙圈已有的憑證。 |
| `DEVELOPER_DIR` | 沿用系統選擇；CI 可指定固定版本的 Xcode。 |

路徑含空白亦可使用；相對路徑以 repository 根目錄為準。腳本可從其他工作目錄呼叫。測試預設使用主機架構，可透過 `TEST_ARCH` 指定；測試視窗固定使用主機架構。測試使用 `-Onone` 保留所有斷言；`TARGET_ARCH` 僅控制正式 App 的目標架構。Apple Silicon 執行 Intel 測試需要已安裝 Rosetta，腳本不會自動安裝，無法執行時會回報失敗。Swift 編譯與 linker 警告皆視為失敗。Intel 使用 macOS 14 部署目標後，不再要求本機缺少的舊版 Swift 相容性函式庫；沒有忽略 linker 警告或移除相容性函式庫。這不代表支援 Intel macOS 13。

```bash
CONFIGURATION=Debug bash scripts/build-app.sh
TARGET_ARCH=x86_64 TEST_ARCH=x86_64 bash scripts/ci.sh
```

固定的是建置流程與參數，沒有綁死某一版已安裝的工具鏈。接入 CI 時應固定 runner／Xcode 版本；實際 Swift 與 SDK 版本會記錄於 `toolchain.txt` 。目前封裝用於建置驗證，不包含 Developer ID 發布、公證或上傳流程，也尚未設定遠端 CI 服務。

`Resources/Info.plist` 的 `LSMinimumSystemVersion` 定義預設最低版本，`LSMinimumSystemVersionByArchitecture` 將 Intel 設為 14.0；腳本會同步套用至編譯目標與產物 plist，並驗證 Mach-O 記錄一致。建置失敗不會取代上一份 App。

## 程式碼配置

- `InterfaceStyle.swift`：設定頁與配置面板共用的間距、字級與尺寸。五列清單高度由列數、列高與表頭計算；分頁高度沿用同一組留白設定。
- `Preferences.swift`、`Panel.swift`、`MenuIcons.swift`：各自的介面行為與繪圖；只有元件特有的繪圖數值留在元件內。
- `Layout.swift`、`WindowManager.swift`：排列幾何與 Accessibility 操作。
- `Settings.swift`、`HotKeys.swift`、`main.swift`：偏好設定、全域快捷鍵與 App 生命週期。

## 預設操作

| 動作 | 快捷鍵 |
| --- | --- |
| 左／右／上／下半屏 | `⌃⌥⌘ + ←／→／↑／↓` |
| 左上／右上／左下／右下 | `⌃⌥⌘ + U／I／J／K` |
| 最大化 | `⌃⌥⌘M` |
| 置中並調整尺寸 | `⌃⌥⌘C` |
| 上一個／下一個螢幕 | `⌃⌥ + ←／→` |
| 還原上一步 | `⌃⌥⌘/` |
| 開關配置面板 | `⌃⌥⌘Space` |

所有快捷鍵都能從設定重新錄製。錄製時按 Esc 取消，內部重複組合會被拒絕；其他 App 或系統占用造成的註冊失敗會顯示於選單列選單。按鍵採實體位置，名稱以美式鍵盤標示；主鍵盤 Return 與數字鍵盤 Enter 會分別顯示名稱。

最大化會填滿目前螢幕可用區域，不會進入 macOS 的獨立全螢幕 Space。

Center 預設為 **1280 × 800 邏輯點數**，不是 Retina 實體像素。設定可改成固定尺寸或寬／高百分比。「Set as Default」儲存 Center 快捷鍵的尺寸；「Save Preset」將尺寸加入配置面板。面板內另提供 75% 與 90% 預設。

## 配置面板

從選單列或快捷鍵開啟。九個圖示以空間位置排列：四個角、上下左右半屏，中央是最大化。移到圖示上會顯示目標範圍；點擊才改動視窗。下方提供置中尺寸與跨螢幕操作。

面板開啟時記住原本的目標視窗；面板本身不會成為排列目標。「Center presets…」選單中的尺寸也會在游標移過或使用方向鍵選取時預覽，點選才套用；取消選單則清除預覽。按 Esc、關閉面板，或點擊其他 App 可取消。若尚未授權或沒有可操作的視窗，面板仍能顯示，但配置按鈕停用。

## 行為與限制

- 排列範圍扣除 Dock 與選單列，以系統當下提供的可用區域為準。
- 螢幕順序依實際座標由左到右，同一 X 座標由上到下；首尾循環。
- 跨螢幕以原螢幕可用範圍的相對位置與尺寸換算至目標螢幕。
- 保留最多 30 次視窗操作供逐步還原；關閉的視窗會略過。螢幕已拔除時，還原會限制於現有螢幕。
- 固定尺寸或有最小尺寸限制的視窗會盡量置中並維持在螢幕內，無法完全吻合時顯示提示。
- 不操作 macOS 原生全螢幕視窗，也不搬移 Spaces。
- 沒有自動更新或網路傳輸；程式從全域快捷鍵與使用者操作觸發。
- 設定儲存於目前帳號的 `com.asserchiu.tilerudder` UserDefaults。

## 驗證

```bash
bash scripts/test.sh
```

不需 GUI 權限的 14 項檢查涵蓋奇數尺寸切割、負座標、固定／百分比置中、小螢幕裁切、跨螢幕比例、座標轉換、螢幕選取與預設快捷鍵。

請依 [手動驗證清單](docs/verification.md) 在目標系統操作，使用實體快捷鍵。實際授權後應確認：Safari／Finder／終端機的半屏與置中、四角、最大化、還原，以及不同解析度螢幕間搬移。配置預覽是預期區域；App 的最小視窗尺寸可能讓實際結果不同。

本機曾遇到 SwiftPM 的 PackageDescription 介面與動態函式庫版本不一致，因此使用直接 `swiftc` 建置與測試，不依賴 SwiftPM，也不修改本機工具鏈。

設定介面採英文，分為 Layout、Shortcuts、System 三個分頁。Saved sizes 使用固定約五列高的可捲動清單，可載入或移除常用尺寸，並以 ↑／↓ 調整順序。Auto Sort 先排 Points，再排 Percent of Display；每群按寬度、再高度遞增排序。排序會儲存並反映在配置面板的 preset 選單。尺寸單位使用兩段式選擇鈕，位於尺寸輸入框右側；設定視窗隨分頁內容調整高度。

開發用空白測試視窗可用 `bash scripts/build-fixture.sh` 建置；腳本會列出啟動指令。它僅將自己的視窗幾何與螢幕範圍寫入指定的本機 JSON，不讀取其他 App 內容。

視窗調整會等待目標 App 回應並核對位置與尺寸，最多重試約一秒；新的操作會取消上一輪重試。只有持續無法符合配置時，才套用視窗尺寸限制的替代位置。

開發診斷可用 `open 'dist/TileRudder.app' --args --diagnostics` 啟動。診斷日誌僅包含動作、程序 ID 與視窗幾何，不記錄視窗標題或內容。

選單列提供 Disable Shortcuts 與 Pause Shortcuts （ 30 秒、1 分鐘、5 分鐘）。停用時圖示變淡；暫停時圖示上方顯示剩餘秒數，到期自動恢復，也可選 Resume Shortcuts Now 提前恢復。狀態會保存，暫停時間包含休眠與退出 App 的時間。停用僅影響視窗快捷鍵，仍可點選選單和配置面板操作；錄製按鍵、修改設定或 Re-register Shortcuts 不會解除停用。

System 分頁整合輔助使用權限與登入啟動設定。Launch at Login 使用 macOS 原生 `SMAppService.mainApp` 登入項目。首次使用不會自動啟用；開關讀取系統實際狀態，若需要核准會提示開啟 Login Items Settings。建議先將 App 放在固定位置再啟用。關閉此選項只取消下次登入自動開啟，不會退出目前的 App。
