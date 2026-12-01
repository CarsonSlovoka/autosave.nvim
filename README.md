# autosave.nvim

離開 Insert mode 時自動儲存已修改的普通檔案

## 安裝

將專案目錄加入 Neovim 的 runtimepath

在 init.lua 加入以下設定

```lua
require("autosave").setup()
```

## 自動儲存條件

- 離開 Insert mode
- 屬於一般檔案的 buffer
- 已指定檔名
- 內容已修改
- 非唯讀且允許修改

## 驗證方式

1. 使用 `nvim autosave-test.txt` 開啟測試檔案
2. 按下 `i` 進入 Insert mode 並輸入測試文字
3. 按下 `Esc` 回到 Normal mode
4. 執行 `:set modified?` 確認顯示 `nomodified` 狀態
5. 執行 `:echo readfile(expand('%:p'))` 確認內容已寫入檔案

## 目前範圍

- 僅支援 InsertLeave 事件
- 不包含格式化功能
- 不包含其他自動儲存事件或自訂設定
