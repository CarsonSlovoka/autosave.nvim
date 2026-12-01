# autosave.nvim

離開 Insert mode 時自動儲存已修改的普通檔案

寫入檔案前使用 Neovim 內建的 LSP 進行格式化

## 安裝

需要 Neovim 0.12 或更新版本

不考慮 Neovim 0.12 以前的版本相容性

將專案目錄加入 Neovim 的 runtimepath

在 init.lua 加入以下設定

```lua
require("autosave").setup()
```

## 自動儲存條件

- 離開 Insert mode
- Buffer 有效且已載入
- Neovim 允許寫入檔案且未設定 `nowrite`
- 屬於一般檔案的 buffer
- 已指定檔名
- 內容已修改
- 非唯讀且允許修改

## LSP 格式化

- 使用 BufWritePre 事件在寫入檔案前執行格式化
- 自動儲存與手動執行 `:w` 時皆會格式化符合條件的 buffer
- 僅格式化有效且已載入的一般檔案 buffer
- Buffer 必須已命名且非唯讀並允許修改
- 必須已有支援 `textDocument/formatting` 的 LSP client 連接至該 buffer
- 未連接支援格式化的 LSP client 時直接儲存
- 使用同步格式化並設定每次 LSP 格式化請求的逾時時間為 3000 毫秒
- 有多個支援格式化的 LSP client 時使用 Neovim 的預設處理方式
- 不負責安裝或啟動 LSP server

## 通知訊息

- 使用 `vim.notify()` 顯示帶有時間戳的通知
- LSP 格式化函數返回後顯示 `format done` 訊息及第一個符合條件的 LSP client 名稱
- 自動儲存目前使用 `update` 而非 `silent update` 以便除錯
- 自動儲存指令返回後顯示 `silent update done` 訊息
- `format done` 僅表示格式化函數已返回而不保證 LSP 請求成功

## 開發規範

- 以 Neovim 0.12 或更新版本的 API 為基礎
- 函數使用 LuaDoc 說明用途及參數型別
- 有回傳值的函數使用 `@return` 說明回傳型別及用途
- 優先事前檢查並避免不必要的 `pcall`

## 錯誤處理

- 優先檢查 buffer 狀態及自動儲存條件
- 不使用 `pcall` 捕捉儲存或格式化函數拋出的錯誤
- LSP 請求失敗或逾時由 Neovim 內建的 LSP 功能處理
- Lua 例外與寫入錯誤由 Neovim 直接回報而不強制繼續儲存

## 驗證方式

### 基本自動儲存

1. 使用 `nvim autosave-test.txt` 開啟測試檔案
2. 按下 `i` 進入 Insert mode 並輸入測試文字
3. 按下 `Esc` 回到 Normal mode
4. 執行 `:set modified?` 確認顯示 `nomodified` 狀態
5. 執行 `:echo readfile(expand('%:p'))` 確認內容已寫入檔案

### 停用寫入

1. 開啟已命名且可修改的測試檔案
2. 執行 `:set nowrite`
3. 進入 Insert mode 修改內容後按下 `Esc`
4. 執行 `:set modified?` 確認仍顯示 `modified`
5. 執行 `:set write` 恢復寫入功能
6. 再次進入並離開 Insert mode 確認自動儲存恢復正常

### LSP 格式化

測試前請暫時停用其他存檔時格式化的設定以避免重複執行

開啟已連接 LSP 的測試程式碼檔案

執行以下指令確認支援格式化的 LSP client 數量大於 0

```vim
:lua print(#vim.lsp.get_clients({ bufnr = 0, method = "textDocument/formatting" }))
```

1. 進入 Insert mode 並輸入排版不整齊但語法正確的程式碼
2. 按下 `Esc` 並確認程式碼已格式化
3. 執行 `:set modified?` 確認顯示 `nomodified` 狀態
4. 執行 `:echo readfile(expand('%:p'))` 確認磁碟上的內容已格式化
5. 在 Normal mode 使用 `p` 等不會進入 Insert mode 的指令插入未格式化的內容
6. 執行 `:w` 並確認程式碼已格式化且寫入檔案
7. 開啟沒有連接 LSP 的一般文字檔並確認自動儲存仍然正常

## 目前範圍

- 自動儲存僅支援 InsertLeave 事件
- 格式化僅使用 Neovim 內建的 LSP 功能
- 不包含外部格式化工具或其他自動儲存事件
- 不包含自訂設定或 Mark 保護功能
