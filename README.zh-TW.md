# TileRudder

[English](README.md)

原生 macOS 選單列視窗管理工具。透過快捷鍵或配置面板，將視窗排成半屏、四角、最大化或自訂尺寸置中，也能跨螢幕搬移與還原操作。

不需帳號，沒有遙測或網路傳輸。 App 介面使用英文。

## 系統需求

| Mac | 最低 macOS 版本 |
| --- | --- |
| Apple Silicon （ `arm64` ） | macOS 13 |
| Intel （ `x86_64` ） | macOS 14 |

## 建置與開始使用

在已安裝 Xcode 或 Command Line Tools 的 Mac 上，開啟終端機，進入這份原始碼的根目錄並執行：

```bash
bash scripts/build-app.sh
```

這會依目前 Mac 的架構產生 `dist/TileRudder.app` 。其他架構與封裝方式請見 [開發指南](docs/development.md)。

1. 將 App 移到固定位置，例如「應用程式」，再開啟。
2. 從選單列開啟 **Settings → System → Open Accessibility Settings…**，在 macOS 的輔助使用設定允許 TileRudder ，再回到 App 按 **Check Access**。
3. 停用其他視窗管理工具中衝突的快捷鍵。若快捷鍵先前被占用，再由選單列選 **Re-register Shortcuts**。
4. 點選其他 App 的視窗，再使用快捷鍵或由選單列開啟 **Layout Panel**。

本機建置預設使用 ad-hoc 簽章，未經公證。重新建置或搬移 App 後，可能需要重新授予輔助使用權限。

## 預設快捷鍵

⌃ = Control 、⌥ = Option 、⌘ = Command 。

| 動作 | 快捷鍵 |
| --- | --- |
| 左／右／上／下半屏 | `⌃⌥⌘` + 方向鍵 |
| 左上／右上／左下／右下 | `⌃⌥⌘` + `U` / `I` / `J` / `K` |
| 最大化 | `⌃⌥⌘M` |
| 置中並調整尺寸 | `⌃⌥⌘C` |
| 上一個／下一個螢幕 | `⌃⌥` + 左／右方向鍵 |
| 還原上一步 | `⌃⌥⌘/` |
| 開關配置面板 | `⌃⌥⌘Space` |

在 **Settings → Shortcuts** 錄製快捷鍵；按 Escape 取消。同一 App 內的重複組合會被拒絕，與其他 App 衝突造成的註冊失敗會顯示於選單。按鍵名稱依美式鍵盤的實體位置標示，主鍵盤 Return 與數字鍵盤 Enter 分別顯示。

最大化會填滿目前桌面的可用區域，不會進入 macOS 的獨立全螢幕 Space 。

## 配置面板與常用尺寸

面板可切換 **Quick layouts**、**3 × 3** 與 **4 × 4**。Quick layouts 以九個圖示呈現半屏、四角與最大化。格線模式可點選單格、用 **Row** 或 **Col** 選取整列或整欄，或拖曳多格選取矩形範圍。游標移過及拖曳時，會在目標螢幕預覽要求的範圍，不會移動視窗；放開滑鼠即套用並關閉面板。拖曳格子後在格線區外放開，則取消該次選取。

**Center presets…** 也會在游標移過選項或用方向鍵選取時預覽尺寸。按 Escape 、關閉面板或點擊其他 App 可取消；面板會記住原本要操作的視窗，並在 App 結束前保留所選配置模式。格線配置同樣支援 Undo 。

Center 預設為 **1280 × 800 邏輯點數**，不是 Retina 實體像素。在 **Settings → Layout** 選擇固定尺寸或螢幕百分比。**Set as Default** 更改 Center 快捷鍵的尺寸；**Save Preset** 將尺寸加入配置面板。初始設定包含 75% 與 90% 兩種常用尺寸。

使用 ↑ / ↓ 調整常用尺寸順序，或按 **Auto Sort**，先排 Points ，再排 Percent of Display ，各群按寬度、再高度遞增排序。配置面板沿用儲存的順序。

點選選單底部的版本資訊，可複製版本、build 、完整 commit 、CPU 架構與 macOS 版本，方便回報問題。 `dirty` 表示建置時程式或建置腳本有未提交變更； `unknown` 表示無法取得來源版本。複製不需要新增權限。

## 登入啟動與暫停快捷鍵

啟用 **Settings → System → Launch at Login**，即可在登入時啟動 TileRudder 。若 macOS 要求核准，請依連結開啟 Login Items Settings 。關閉此選項不會結束正在執行的 App 。

選單提供 **Disable Shortcuts**、暫停 30 秒／1 分鐘／5 分鐘，以及 **Resume Shortcuts Now**。停用時圖示變淡，暫停時顯示倒數。仍可點選選單與配置面板；修改或重新註冊快捷鍵不會解除停用。暫停時間包含休眠與 App 關閉的時間。

## 行為與限制

- 排列範圍扣除選單列與 Dock 。
- 螢幕依座標由左到右、再由上到下排序，首尾循環。跨螢幕搬移保留相對位置與尺寸。
- 最多保留 30 次操作供還原，略過已關閉的視窗。
- 固定尺寸或有最小尺寸限制的視窗，可能無法完全符合配置；預覽顯示的是要求的範圍。
- 不支援 macOS 原生全螢幕視窗，也不搬移 Spaces 。
- 沒有自動更新功能。

## 開發

建置設定、 CI 封裝、測試與診斷請見 [開發指南](docs/development.md)；在目標 Mac 上測試請使用 [手動驗證清單](docs/verification.md)。
