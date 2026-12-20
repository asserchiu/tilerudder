# TileRudder

[English](README.md)

原生 macOS 選單列視窗管理工具。透過快捷鍵或配置面板，將視窗排成半屏、四角、最大化或自訂尺寸置中，也能跨螢幕搬移與還原操作。

不需帳號，沒有遙測，也不會存取網路。 App 介面使用英文。

選取格子，預覽視窗的預計配置範圍，放開滑鼠即可套用。下圖由實際的面板與示範螢幕合成，並非桌面截圖。

![格子選取與螢幕範圍預覽](docs/images/grid-preview.png)

## 系統需求

| Mac | 最低 macOS 版本 |
| --- | --- |
| Apple Silicon （ `arm64` ） | macOS 13 |
| Intel （ `x86_64` ） | macOS 14 |

## 下載與開始使用

1. 在 Apple 選單的「關於這台 Mac」查看晶片或處理器，再從 [最新 Release 下載頁](https://github.com/asserchiu/tilerudder/releases/latest) 下載對應的 ZIP ：
   - Apple Silicon （晶片名稱為 Apple M1 、 M2 等）： `TileRudder-arm64.zip` 。
   - Intel ： `TileRudder-x86_64.zip` 。
2. 想先檢查檔案是否完整，請保留 ZIP ，並見下方的 [核對下載檔案](#核對下載檔案可略過)；否則可略過。若瀏覽器沒有自動解壓縮，點兩下 ZIP ，得到 `TileRudder.app` 。
3. 將 `TileRudder.app` 移到固定位置，例如「應用程式」，再開啟。發布版未經 Apple 公證， macOS 可能阻擋開啟。若被阻擋，請先確認檔案來自此專案的 Release 頁面，再到「系統設定」→「隱私權與安全性」按「強制打開」，並依畫面指示確認。
4. 第一次開啟會自動顯示設定視窗的 **System** 分頁。按 **Open Accessibility Settings…**，在 macOS 的輔助使用設定允許 TileRudder ，再回到 App 按 **Check Access**，顯示 **Accessibility access is enabled** 即完成。若視窗沒有出現，請點選畫面頂端選單列的 TileRudder 圖示（分成四格的長方形），選 **Settings…**，再切到 **System** 分頁。
5. 點選其他 App 的視窗，按 `⌃⌥⌘←` （ Control + Option + Command + 左方向鍵）。視窗移到左半邊，就表示設定成功。也可以從選單列開啟配置面板（ **Layout Panel** ），用滑鼠選擇位置。

若快捷鍵沒有作用，或同時觸發其他視窗管理工具，請停用該工具的相同快捷鍵，再從 TileRudder 的選單選 **Re-register Shortcuts**。搬移 App 後，可能需要重新授予輔助使用權限。

### 核對下載檔案（可略過）

這個步驟只檢查 ZIP 在下載過程中是否損壞，略過不影響安裝。請保留 ZIP ，並從同一個 Release 頁面下載同名的 `.sha256` 檔案。若兩個檔案都在「下載項目」，開啟「終端機」，執行符合你的 Mac 的指令。

Apple Silicon ：

```bash
cd ~/Downloads
shasum -a 256 -c TileRudder-arm64.zip.sha256
```

Intel ：

```bash
cd ~/Downloads
shasum -a 256 -c TileRudder-x86_64.zip.sha256
```

結果的意思：

- `OK` ：檔案完整。
- `No such file or directory` ：找不到檔案。請確認 ZIP 與 `.sha256` 都在「下載項目」；瀏覽器自動解壓縮後，可能已將 ZIP 移到垃圾桶。
- 只有 `FAILED` ，沒有上述訊息：檔案可能損壞，請重新下載。

## 預設快捷鍵

⌃ = Control 、⌥ = Option 、⌘ = Command 。

| 動作 | 介面名稱 | 快捷鍵 |
| --- | --- | --- |
| 左／右／上／下半屏 | Left / Right / Top / Bottom Half | `⌃⌥⌘` + 方向鍵 |
| 左上／右上／左下／右下 | Top Left / Top Right / Bottom Left / Bottom Right | `⌃⌥⌘` + `U` / `I` / `J` / `K` |
| 最大化 | Maximize | `⌃⌥⌘M` |
| 置中並調整尺寸 | Center | `⌃⌥⌘C` |
| 上一個／下一個螢幕 | Previous / Next Display | `⌃⌥` + 左／右方向鍵 |
| 還原上一步 | Undo | `⌃⌥⌘/` |
| 開關配置面板 | Layout Panel | `⌃⌥⌘Space` |

在 **Settings → Shortcuts** 點選快捷鍵，再按下新組合即可更改；按 Escape 取消。組合須包含 Control 、 Option 或 Command ，且不能與 TileRudder 的其他快捷鍵重複。

若有快捷鍵無法註冊，選單會顯示數量，點選可查看是哪些；但不一定能偵測到所有與其他 App 的衝突。

按鍵名稱依美式鍵盤的實體位置標示，主鍵盤 Return 與數字鍵盤 Enter 分別顯示。

最大化會填滿目前桌面的可用區域，不會切換到 macOS 的全螢幕模式。

## 配置面板與常用尺寸

面板可切換 **Quick layouts**、**3 × 3** 與 **4 × 4**。Quick layouts 提供半屏、四角與最大化共九個按鈕，依畫面位置排列。

在 3 × 3 或 4 × 4 格線中，可以用三種方式選取範圍：

- 點選單格。
- 用 **Row** 或 **Col** 選取整列或整欄。
- 拖曳多格選取矩形範圍。例如在 3 × 3 選滿右側兩欄，視窗就會占右側三分之二。

游標移過及拖曳時，會在目標螢幕預覽選取的範圍，不會移動視窗；放開滑鼠即套用並關閉面板。拖曳格子後在格線區外放開，則取消該次選取。

三種配置模式由左至右為 Quick layouts 、3 × 3 、4 × 4 。點圖片可看完整尺寸。

[![三種配置面板橫向比較](docs/images/panel.png)](docs/images/panel.png)

面板的 **Center presets…** 可將視窗置中並套用常用尺寸；游標移過選項或用方向鍵選取時也會預覽。

按 Escape 、關閉面板或點擊其他 App ，會關閉面板而不套用。面板開啟期間會記住原本要操作的視窗；選用的配置模式則會保留到 App 結束。套用格線配置後，也可以用 Undo （ `⌃⌥⌘/` ）還原。

Center 預設為 **1280 × 800 邏輯點數**，不是 Retina 實體像素。在 **Settings → Layout** 輸入寬高，並選擇固定尺寸（ **Points** ）或螢幕百分比（ **Percent of Display** ），再選一種用法：

- **Set as Default**：更改 Center 的尺寸，包括快捷鍵、選單與面板。
- **Save Preset**：加入常用尺寸（ **Saved sizes** ），供面板的 **Center presets…** 選用。

初始的常用尺寸有 1280 × 800 、 75% 與 90% 三種。

使用 ↑ / ↓ 調整常用尺寸順序，或按 **Auto Sort**，先排固定尺寸，再排螢幕百分比，各群按寬度、再高度遞增排序。配置面板沿用儲存的順序。

設定頁由左至右為 Layout （尺寸與常用尺寸）、 Shortcuts （快捷鍵）、 System （輔助使用權限與登入啟動）。圖中採用示範設定；實際權限狀態以你的 Mac 為準。點圖片可看完整尺寸。

[![Layout、Shortcuts 與 System 設定頁](docs/images/settings.png)](docs/images/settings.png)

## 登入啟動與暫停快捷鍵

啟用 **Settings → System → Launch at Login**，即可在登入時啟動 TileRudder 。若 macOS 要求核准，請按 **Open Login Items Settings…** 前往核准。關閉此選項不會結束正在執行的 App 。

不想讓快捷鍵作用時，可從選單選擇：

- **停用**：選 **Disable Shortcuts**，直到選 **Enable Shortcuts** 才恢復。
- **暫停**：選 **Pause for…** 30 秒、 1 分鐘或 5 分鐘，時間到自動恢復；也可選 **Resume Shortcuts Now** 提早恢復。暫停時間包含休眠與 App 關閉的時間。

兩種情況下選單列圖示都會變淡，暫停時另外顯示倒數。選單與配置面板仍可用滑鼠操作。修改或重新註冊快捷鍵，不會解除停用或暫停。

## 選單與版本資訊

選單可直接排列視窗、停用或暫停快捷鍵、開啟設定，並複製版本資訊。

點選選單底部的版本資訊，可複製版本、build 、完整 commit 、CPU 架構與 macOS 版本，方便回報問題。 版本資訊後面的 `dirty` 表示建置時程式、資源或建置腳本有未提交變更； `unknown` 表示無法取得來源版本。複製不需要新增權限。

<img src="docs/images/menu.png" alt="TileRudder menu" width="360">

## 行為與限制

- 排列範圍扣除選單列與 Dock 。
- 螢幕依座標由左到右、再由上到下排序，首尾循環。跨螢幕搬移保留相對位置與尺寸。
- 最多可還原 30 次操作，已關閉的視窗會略過。
- 固定尺寸或有最小尺寸限制的視窗，可能無法完全符合配置；預覽顯示的是選取的範圍。
- 不支援 macOS 原生全螢幕視窗，也不支援在不同桌面（ Spaces ）之間搬移視窗。
- 沒有自動更新功能。

## 開發

若要自行從原始碼建置，請見 [建置說明](docs/development.md#build-the-app)；重新建置後，可能需要重新授予輔助使用權限。

建置設定、 CI 封裝、測試與診斷請見 [開發指南](docs/development.md)；在目標 Mac 上測試請使用 [手動驗證清單](docs/verification.md)。
