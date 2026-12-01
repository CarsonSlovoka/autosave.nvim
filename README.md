# autosave.nvim

離開 Insert mode 後預設等待 2.5 秒沒有文字異動才自動儲存已修改的普通檔案

寫入檔案前使用 Neovim 內建的 LSP 進行格式化

## 安裝

需要 Neovim 0.12 或更新版本

不考慮 Neovim 0.12 以前的版本相容性

將專案目錄加入 Neovim 的 runtimepath

在 init.lua 加入以下設定

```lua
require("autosave").setup()
```

## 設定

可透過 `setup()` 傳入選項以覆寫預設值

```lua
require("autosave").setup({
  save_delay_ms = 2500,
  format_timeout_ms = 3000,
})
```

| 選項 | 型別 | 預設值 | 說明 |
| --- | --- | --- | --- |
| `save_delay_ms` | integer | 2500 | 最後一次文字異動後的自動儲存等待時間（毫秒） |
| `format_timeout_ms` | integer | 3000 | 每次同步 LSP 格式化請求的逾時時間（毫秒） |

- 所有選項皆可省略且省略時使用預設值
- 兩個時間選項都必須為整數且不得超過 2147483647 毫秒
- `save_delay_ms` 最小值為 0 且設為 0 時不額外等待仍透過計時器排入主事件迴圈
- `format_timeout_ms` 最小值為 1
- 傳入未知選項或無效數值時直接回報錯誤
- 設定驗證失敗時保留原有設定及排程
- 重複執行 `setup()` 時重新合併預設值與本次傳入的選項並取消原有排程
- 手動儲存不受 `save_delay_ms` 影響但仍使用 `format_timeout_ms` 進行格式化

例如將自動儲存等待時間改為 5 秒並保留其他預設設定

```lua
require("autosave").setup({
  save_delay_ms = 5000,
})
```

## 專案結構

```text
autosave.nvim/
├── README.md
└── lua/
    └── autosave/
        ├── init.lua
        ├── config.lua
        ├── save.lua
        ├── format.lua
        └── log.lua
```

- `init.lua` 負責插件進入點及 Autocmd 事件註冊
- `config.lua` 負責預設值及使用者設定的合併與驗證
- `save.lua` 負責儲存條件檢查及延遲儲存排程並管理各 buffer 的計時器
- `format.lua` 負責存檔前的 LSP 格式化
- `log.lua` 負責帶有時間戳的通知訊息
- 儲存與格式化透過 BufWritePre 事件銜接而不直接相依

## 自動儲存條件

- 離開 Insert mode 後經過 `save_delay_ms` 毫秒且沒有新的文字異動
- Buffer 有效且已載入
- Neovim 允許寫入檔案且未設定 `nowrite`
- 屬於一般檔案的 buffer
- 已指定檔名
- 內容已修改
- 非唯讀且允許修改

## 延遲儲存

- 使用 `vim.defer_fn()` 啟動非阻塞的單次計時器
- 每個 buffer 各自管理一個計時器
- 離開 Insert mode 後依照 `save_delay_ms` 開始倒數
- 倒數期間發生 `TextChanged` 且內容版本改變時重新開始倒數
- `TextChanged` 只重設既有排程而不獨立觸發自動儲存
- 單純移動游標不會重設倒數
- 重新進入 Insert mode 時取消該 buffer 的排程並於下次離開時重新開始
- 若倒數結束時 buffer 內容版本已改變而尚未處理 `TextChanged` 則重新開始倒數
- 切換至其他 buffer 不會取消原 buffer 的排程
- 手動執行 `:w` 不受延遲影響且 buffer 成功儲存為未修改狀態後取消原排程
- Buffer 卸載或重複執行 `setup()` 時取消相關排程並釋放計時器
- 到期後才執行儲存與 LSP 格式化且不需要在 `InsertLeave` 設定 `nested = true`
- 計時器到期後需等待 Neovim 主事件迴圈可執行回呼才開始儲存

## LSP 格式化

- 使用 BufWritePre 事件在寫入檔案前執行格式化
- 自動儲存與手動執行 `:w` 時皆會格式化符合條件的 buffer
- 僅格式化有效且已載入的一般檔案 buffer
- Buffer 必須已命名且非唯讀並允許修改
- 必須已有支援 `textDocument/formatting` 的 LSP client 連接至該 buffer
- 未連接支援格式化的 LSP client 時直接儲存
- 使用同步格式化並依照 `format_timeout_ms` 設定每次 LSP 格式化請求的逾時時間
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

下列既有功能驗證以預設的 2500 毫秒儲存等待時間為基準

### 自訂設定

1. 使用 `require("autosave").setup({ save_delay_ms = 5000 })` 啟用插件
2. 修改檔案並離開 Insert mode 後確認等待 5 秒才自動儲存
3. 使用 `require("autosave").setup({ format_timeout_ms = 5000 })` 更新設定
4. 執行 `:lua print(vim.inspect(require("autosave.config").get()))` 確認格式化逾時為 5000 毫秒且儲存等待時間恢復為 2500 毫秒
5. 傳入 `save_delay_ms = -1` 或未知選項確認 Neovim 回報設定錯誤
6. 使用 `require("autosave").setup()` 恢復所有預設值

### 基本自動儲存

1. 使用 `nvim autosave-test.txt` 開啟測試檔案
2. 按下 `i` 進入 Insert mode 並輸入測試文字
3. 按下 `Esc` 回到 Normal mode
4. 在 2.5 秒內執行 `:set modified?` 確認仍顯示 `modified`
5. 等待至少 2.5 秒且沒有文字異動後確認顯示 `nomodified`
6. 執行 `:echo readfile(expand('%:p'))` 確認內容已寫入檔案

### 倒數重設與取消

1. 修改檔案後按下 `Esc` 開始倒數
2. 在 2.5 秒內使用 `x` 或 `p` 等 Normal mode 指令修改文字
3. 確認從最後一次文字異動重新等待 2.5 秒才儲存
4. 再次修改檔案並於倒數結束前重新進入 Insert mode
5. 保持 Insert mode 超過 2.5 秒並確認沒有執行自動儲存
6. 按下 `Esc` 並等待 2.5 秒確認完成儲存
7. 再次修改檔案並在倒數期間執行 `:w` 確認立即儲存且不重複執行自動儲存

### 多 buffer 排程

1. 修改第一個檔案後按下 `Esc` 並切換至第二個檔案
2. 修改第二個檔案後按下 `Esc`
3. 確認兩個檔案分別從各自的文字異動時間開始倒數並寫入磁碟
4. 再次修改檔案後於倒數期間使用 `:bwipeout!` 放棄修改並確認不會寫入被卸載的 buffer

### 停用寫入

1. 開啟已命名且可修改的測試檔案
2. 執行 `:set nowrite`
3. 進入 Insert mode 修改內容後按下 `Esc`
4. 等待至少 2.5 秒後執行 `:set modified?` 確認仍顯示 `modified`
5. 執行 `:set write` 恢復寫入功能
6. 再次進入並離開 Insert mode 後等待 2.5 秒確認自動儲存恢復正常

### LSP 格式化

測試前請暫時停用其他存檔時格式化的設定以避免重複執行

開啟已連接 LSP 的測試程式碼檔案

執行以下指令確認支援格式化的 LSP client 數量大於 0

```vim
:lua print(#vim.lsp.get_clients({ bufnr = 0, method = "textDocument/formatting" }))
```

1. 進入 Insert mode 並輸入排版不整齊但語法正確的程式碼
2. 按下 `Esc` 並等待 2.5 秒確認程式碼已格式化
3. 執行 `:set modified?` 確認顯示 `nomodified` 狀態
4. 執行 `:echo readfile(expand('%:p'))` 確認磁碟上的內容已格式化
5. 在 Normal mode 使用 `p` 等不會進入 Insert mode 的指令插入未格式化的內容
6. 執行 `:w` 並確認程式碼已格式化且寫入檔案
7. 開啟沒有連接 LSP 的一般文字檔並確認自動儲存仍然正常

## 目前範圍

- 自動儲存僅由 InsertLeave 事件啟動並在指定的等待時間內沒有文字異動後執行
- 格式化僅使用 Neovim 內建的 LSP 功能
- 不包含外部格式化工具或其他獨立觸發自動儲存的事件
- 提供自動儲存等待時間及 LSP 格式化逾時時間設定
- 不包含 Mark 保護功能
