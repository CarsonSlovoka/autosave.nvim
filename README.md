# autosave.nvim

啟用自動儲存時離開 Insert mode 後預設等待 2.5 秒沒有文字異動才自動儲存已修改的普通檔案

啟用自動格式化時於寫入檔案前優先使用已指定的外部 Formatter 並可在未指定時使用 Neovim 內建的 LSP 進行格式化

## 安裝

需要 Neovim 0.12 或更新版本

不考慮 Neovim 0.12 以前的版本相容性

若從仍包含 `lua/autosave/format.lua` 的舊版本升級請先移除舊專案目錄再解壓縮新版或手動刪除舊的 `format.lua` 以免 Lua 優先載入舊模組

更新後請重新啟動 Neovim 以重新載入所有模組

將專案目錄加入 Neovim 的 runtimepath

在 init.lua 加入以下設定

```lua
require("autosave").setup()
```

## 設定

可透過 `setup()` 傳入選項以覆寫預設值

```lua
require("autosave").setup({
  autosave_enabled = true,
  autoformat_enabled = true,
  save_delay_ms = 2500,
  format_timeout_ms = 3000,
  formatters = {},
  formatters_by_ft = {},
  lsp_fallback = true,
})
```

| 選項 | 型別 | 預設值 | 說明 |
| --- | --- | --- | --- |
| `autosave_enabled` | boolean | true | 是否啟用自動儲存 |
| `autoformat_enabled` | boolean | true | 是否啟用存檔前格式化 |
| `save_delay_ms` | integer | 2500 | 最後一次文字異動後的自動儲存等待時間（毫秒） |
| `format_timeout_ms` | integer | 3000 | 每次同步 LSP 請求或外部程序的逾時時間（毫秒） |
| `formatters` | table<string, autosave.FormatterDefinition> | `{}` | 自訂或覆寫外部 Formatter 定義 |
| `formatters_by_ft` | table<string, string[]> | `{}` | 依 filetype 指定外部 Formatter |
| `lsp_fallback` | boolean | true | 未指定外部 Formatter 時是否使用 LSP |

- 所有選項皆可省略且省略時使用預設值
- 開關選項及 `lsp_fallback` 都必須為布林值
- 兩個時間選項都必須為整數且不得超過 2147483647 毫秒
- `save_delay_ms` 最小值為 0 且設為 0 時不額外等待仍透過計時器排入主事件迴圈
- `format_timeout_ms` 最小值為 1
- `formatters_by_ft` 的索引必須為非空的 filetype 字串且值必須為 Formatter 名稱清單
- 每個 filetype 可指定一個或多個內建或自訂 Formatter 並依清單順序串接執行
- `formatters` 中的每個定義須包含非空的 `command` 及字串清單或函數形式的 `args`
- 自訂 Formatter 定義優先於同名內建定義且僅在 `formatters_by_ft` 指定時執行
- 未指定外部 Formatter 或指定空清單時依 `lsp_fallback` 決定是否執行 LSP
- 傳入未知選項或無效數值時直接回報錯誤
- 設定驗證失敗時保留原有設定及排程
- 重複執行 `setup()` 時重新合併預設值與本次傳入的選項並取消原有排程
- 手動儲存不受 `save_delay_ms` 影響且啟用自動格式化時使用 `format_timeout_ms` 進行格式化

例如將自動儲存等待時間改為 5 秒並保留其他預設設定

```lua
require("autosave").setup({
  save_delay_ms = 5000,
})
```

## 指令與公開 API

自動儲存與自動格式化各自擁有獨立的全域開關

在執行 `setup()` 後即可透過下列指令或 Lua API 在執行期間切換功能

### Neovim 指令

| 指令 | 說明 |
| --- | --- |
| `:AutoSaveEnable` | 啟用自動儲存 |
| `:AutoSaveDisable` | 停用自動儲存並取消所有等待中的排程 |
| `:AutoSaveToggle` | 切換自動儲存 |
| `:AutoFormatEnable` | 啟用存檔前格式化 |
| `:AutoFormatDisable` | 停用存檔前格式化 |
| `:AutoFormatToggle` | 切換存檔前格式化 |

執行指令後會透過既有的通知模組顯示切換後的狀態

### Lua API

外部插件或使用者設定應透過 `require("autosave")` 取得公開 API

```lua
local autosave = require("autosave")

autosave.set_autosave(false)
autosave.set_autoformat(true)

autosave.toggle_autosave()
autosave.toggle_autoformat()

print(autosave.is_autosave_enabled())
print(autosave.is_autoformat_enabled())
```

| API | 回傳值 | 說明 |
| --- | --- | --- |
| `set_autosave(enabled)` | boolean | 設定自動儲存開關並回傳新狀態 |
| `set_autoformat(enabled)` | boolean | 設定自動格式化開關並回傳新狀態 |
| `toggle_autosave()` | boolean | 切換自動儲存並回傳新狀態 |
| `toggle_autoformat()` | boolean | 切換自動格式化並回傳新狀態 |
| `is_autosave_enabled()` | boolean | 查詢自動儲存是否啟用 |
| `is_autoformat_enabled()` | boolean | 查詢自動格式化是否啟用 |

設定開關時必須傳入布林值且無效參數不會變更既有狀態

Lua API 本身不會另外顯示開關通知

可透過下列指令設定快捷鍵

```lua
vim.keymap.set("n", "<leader>as", "<cmd>AutoSaveToggle<CR>", {
  desc = "切換自動儲存",
})

vim.keymap.set("n", "<leader>af", "<cmd>AutoFormatToggle<CR>", {
  desc = "切換自動格式化",
})
```

### 開關行為

- 開關適用於目前 Neovim 執行個體的所有 buffer
- 停用自動儲存立即取消所有等待中的排程且不會放棄尚未儲存的修改
- 重新啟用自動儲存不會立即儲存或恢復舊排程而是等待下一次符合條件的 InsertLeave 事件
- 停用自動格式化不會取消自動儲存排程
- 自動儲存與手動儲存都依照 BufWritePre 執行時的格式化開關決定是否進行格式化
- 手動執行 `:w` 不受自動儲存開關影響
- 開關不會中斷已經開始的寫入或格式化請求
- 開關變更僅在目前 Neovim 執行期間生效且不會寫回設定檔
- 重新執行 `setup()` 會依照本次設定與預設值重設開關
- 開關只影響本插件而不會停用其他插件註冊的存檔或格式化事件

## 專案結構

```text
autosave.nvim/
├── README.md
└── lua/
    └── autosave/
        ├── init.lua
        ├── config.lua
        ├── commands.lua
        ├── save.lua
        ├── log.lua
        └── format/
            ├── init.lua
            ├── lsp.lua
            ├── external.lua
            ├── definitions.lua
            └── diff.lua
```

- `init.lua` 負責插件進入點及公開 API 與 Autocmd 事件註冊
- `config.lua` 負責預設值及使用者設定的合併與驗證以及開關狀態
- `commands.lua` 負責註冊切換功能的指令並呼叫公開 API
- `save.lua` 負責儲存條件檢查及延遲儲存排程並管理各 buffer 的計時器
- `format/init.lua` 負責格式化條件檢查及選擇格式化方式
- `format/lsp.lua` 負責原有的 LSP 格式化
- `format/external.lua` 負責依序執行外部 Formatter 及檢查各程序結果
- `format/definitions.lua` 負責內建外部 Formatter 的執行指令定義
- `format/diff.lua` 負責將格式化結果轉換為 UTF-8 TextEdit
- `log.lua` 負責帶有時間戳的通知訊息
- 儲存與格式化透過 BufWritePre 事件銜接而不直接相依

## 自動儲存條件

- 已啟用自動儲存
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
- 到期後才執行儲存與存檔前格式化且不需要在 `InsertLeave` 設定 `nested = true`
- 計時器到期後需等待 Neovim 主事件迴圈可執行回呼才開始儲存

## LSP 格式化

- 未指定外部 Formatter 且 `lsp_fallback` 為 true 時使用 LSP
- 使用 BufWritePre 事件在寫入檔案前執行格式化
- 啟用自動格式化時自動儲存與手動執行 `:w` 皆會格式化符合條件的 buffer
- 僅格式化有效且已載入的一般檔案 buffer
- Buffer 必須已命名且非唯讀並允許修改
- 必須已有支援 `textDocument/formatting` 的 LSP client 連接至該 buffer
- 未連接支援格式化的 LSP client 時直接儲存
- 使用同步格式化並依照 `format_timeout_ms` 設定每次 LSP 格式化請求的逾時時間
- 有多個支援格式化的 LSP client 時使用 Neovim 的預設處理方式
- 不負責安裝或啟動 LSP server

## 外部 Formatter

目前內建 jq 與 isort 及 black 與 xmlstarlet 且預設不啟用任何外部 Formatter

請自行安裝所需的外部工具並確認 Neovim 可以從 PATH 找到執行檔

```vim
:echo executable('jq')
:echo executable('isort')
:echo executable('black')
:echo executable('xmlstarlet')
:set filetype?
```

使用以下設定讓 Python 檔案依序使用 isort 與 black 並讓 JSON 檔案使用 jq 及 XML 檔案使用 xmlstarlet

```lua
require("autosave").setup({
  formatters_by_ft = {
    python = { "isort", "black" },
    json = { "jq" },
    xml = { "xmlstarlet" },
  },
  lsp_fallback = true,
  format_timeout_ms = 3000,
})
```

- `python` 與 `json` 及 `xml` 是 Neovim 的 filetype 而不是副檔名
- jq 使用 `jq --monochrome-output --indent 2 .` 並以 stdin 接收目前 Buffer 內容及 stdout 輸出格式化結果
- 不經過 shell 執行且不直接寫入原始檔案
- 指定外部 Formatter 時不再執行 LSP 即使外部工具失敗也不改用 LSP
- 未指定外部 Formatter 時依 `lsp_fallback` 決定是否執行 LSP
- 設定 `lsp_fallback = false` 時只對明確指定的 filetype 使用外部 Formatter
- 自動儲存與手動 `:w` 共用相同格式化流程且皆受 `autoformat_enabled` 控制
- 外部工具逾時或回傳失敗時顯示警告並讓原本的儲存流程繼續
- 每個工具成功後才將 stdout 傳給下一個工具且檢查 Buffer 是否已在等待期間發生異動
- 整條串接成功後才將最終結果與原始 Buffer 比對並一次套用 TextEdit
- 任何工具不存在或執行失敗或逾時或回傳無效輸出時皆放棄整條串接的中間結果並繼續儲存
- 開始執行前先檢查清單中所有工具是否可執行
- `format_timeout_ms` 是每個外部程序各自的逾時時間而非整條串接的總時間
- 空白內容直接跳過格式化且不以空輸出覆寫非空白的 Buffer
- 不處理 binary 或含 NUL 的 Buffer 內容
- jq 會解析並重新輸出 JSON 而非單純調整空白且可能改變重複鍵或數字的表示與精度
- jq 會接受多個 JSON 值形成的輸入串流且不保證輸入是單一 JSON 文件
- 內建 jq 的預設縮排為兩個空格且可透過自訂定義覆寫

### Python Formatter 串接

內建 isort 與 black 均以 stdin 接收文字且以 stdout 回傳結果

| 工具 | 執行指令示意 |
| --- | --- |
| isort | `isort --profile black --quiet --stdout --filename <filename> -` |
| black | `black --quiet --stdin-filename <filename> -` |

- `<filename>` 代表原始 Buffer 的完整檔案路徑且會作為獨立的命令列參數傳入
- 傳入檔案路徑供工具尋找專案設定及辨識檔案類型而非直接格式化磁碟檔案
- isort 使用 black profile 以減少兩個工具的格式化規則衝突
- 可單獨指定 `isort` 或 `black` 或依需求指定清單順序
- 建議使用 `python = { "isort", "black" }` 先整理 import 再格式化程式碼
- 若專案使用不同縮排或行長等規則請在工具各自支援的專案設定檔中設定
- 可透過自訂 Formatter 定義指定其他執行檔或命令列參數
- isort 可能重新排序或依專案設定新增與移除 import 並非僅修改空白

### XML 格式化

內建 xmlstarlet 使用下列命令並以 stdin 接收內容及 stdout 回傳結果

```sh
xmlstarlet fo --indent-spaces 2 --encode UTF-8 -
```

- 預設以兩個空格縮排並輸出 UTF-8
- 只處理 `fileencoding` 為空或 UTF-8 且 XML 宣告未指定其他編碼的 Buffer
- 遇到其他編碼時顯示警告並保留原始內容繼續儲存
- xmlstarlet 會解析並重新輸出 XML 且可能新增 XML 宣告或改變空白與實體表示等內容
- XML 混合內容與有意義的空白應先以測試檔案確認結果再啟用
- 不啟用網路存取或錯誤復原選項

### 自訂 Formatter

透過 `formatters` 定義工具並使用 `formatters_by_ft` 指定哪些 filetype 要執行該工具

例如新增四個空格縮排的 jq 並覆寫內建 xmlstarlet 的縮排設定

```lua
require("autosave").setup({
  formatters_by_ft = {
    python = { "isort", "black" },
    json = { "my_jq" },
    xml = { "xmlstarlet" },
  },
  formatters = {
    my_jq = {
      command = "jq",
      args = { "--monochrome-output", "--indent", "4", "." },
    },
    xmlstarlet = {
      command = "xmlstarlet",
      args = { "fo", "--indent-spaces", "4", "--encode", "UTF-8", "-" },
    },
  },
})
```

自訂定義可以使用新的名稱或完整覆寫同名內建工具且不會修改其他內建定義

| 欄位 | 型別 | 說明 |
| --- | --- | --- |
| `command` | string | 執行檔名稱或完整路徑 |
| `args` | string[] 或 fun(filename: string): string[] | 固定參數或依檔案路徑產生參數的函數 |

沒有命令列參數時使用 `args = {}`

若需要將目前檔案路徑傳給工具可使用函數形式的 `args`

```lua
require("autosave").setup({
  formatters_by_ft = {
    python = { "isort", "my_black" },
  },
  formatters = {
    my_black = {
      command = "black",
      ---@param filename string 原始 Buffer 的完整路徑
      ---@return string[] args 命令列參數
      args = function(filename)
        return { "--quiet", "--line-length", "100", "--stdin-filename", filename, "-" }
      end,
    },
  },
})
```

- 定義與固定參數於 `setup()` 時驗證且未知欄位或未知工具名稱會回報錯誤
- 動態參數在格式化前產生並驗證且所有工具的參數準備完成後才開始執行
- 回呼應僅產生參數而不修改 Buffer 或檔案
- 動態參數回呼拋出例外或回傳無效清單時警告並繼續儲存
- `command` 只包含執行檔名稱或路徑而不包含參數或 shell 指令
- 每個參數以獨立字串傳入且不經過 shell 展開
- 自訂工具必須以 stdin 接收 UTF-8 文字並以 stdout 回傳完整的 UTF-8 格式化結果且不直接修改磁碟檔案
- 自訂工具負責自身的輸入編碼及內容限制且覆寫內建 xmlstarlet 時不再套用其專用編碼檢查
- 自訂工具可與內建工具混合串接且所有工具成功後才套用最終 TextEdit
- 重複執行 `setup()` 時未指定的自訂定義會清除
- 尚未提供直接回傳格式化文字的 Lua Formatter Backend 或自行安裝工具的功能

### 文字差異更新

- 使用 `vim.text.diff()` 取得行級差異並縮小每個差異區塊的相同前綴與後綴
- 使用 UTF-8 位元組座標建立 `lsp.TextEdit` 並避免切割多位元組字元
- 使用 `vim.lsp.util.apply_text_edits()` 套用差異且不需要連接 LSP server
- 無文字差異時不呼叫文字更新 API
- 不主動改變 `endofline` 與 `fileformat` 且實際檔尾換行仍依 Neovim 的寫入設定決定
- 保留 Neovim 內建的基本位置追蹤能力但不保證所有 Mark 與 Changelist 及 Jumplist 位置皆能完整保留
- 尚未實作語意位置追蹤或額外的編輯器狀態復原機制

## 通知訊息

- 使用 `vim.notify()` 顯示帶有時間戳的通知
- LSP 格式化函數返回後顯示 `format done` 訊息及第一個符合條件的 LSP client 名稱
- 自動儲存目前使用 `update` 而非 `silent update` 以便除錯
- 自動儲存指令返回後顯示 `silent update done` 訊息
- LSP 的 `format done` 僅表示格式化函數已返回而不保證 LSP 請求成功
- 所有外部 Formatter 成功執行並通過結果檢查後顯示整條串接的名稱及 `format done` 例如 `[isort -> black] format done` 或 `[jq] format done`
- 外部 Formatter 失敗時顯示包含工具名稱及原因的警告

## 開發規範

- 以 Neovim 0.12 或更新版本的 API 為基礎
- 函數使用 LuaDoc 說明用途及參數型別
- 有回傳值的函數使用 `@return` 說明回傳型別及用途
- 優先事前檢查並避免不必要的 `pcall`

## 錯誤處理

- 優先檢查 buffer 狀態及自動儲存條件
- 不使用 `pcall` 捕捉整個儲存或格式化流程
- 僅對 `vim.system()` 的程序啟動呼叫及使用者自訂的動態參數回呼使用 `pcall` 以隔離無法事先排除的例外
- 透過 `vim.fn.executable()` 檢查外部工具是否可執行並依程序結束狀態與標準輸出判斷結果
- 外部 Formatter 的預期失敗與啟動例外只顯示警告且不套用格式化結果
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

### 功能開關

1. 使用 `:AutoSaveDisable` 停用自動儲存並修改檔案
2. 離開 Insert mode 後等待超過自動儲存時間並確認檔案仍未儲存
3. 執行 `:w` 確認手動儲存正常且啟用自動格式化時仍會執行 LSP 格式化
4. 使用 `:AutoSaveEnable` 啟用自動儲存並修改檔案後離開 Insert mode
5. 在倒數期間執行 `:AutoSaveToggle` 並確認排程取消且修改未遺失
6. 再次執行 `:AutoSaveToggle` 並確認不會恢復舊排程
7. 使用 `:AutoFormatDisable` 停用自動格式化並確認自動與手動儲存仍能正常寫入檔案
8. 使用 `:AutoFormatToggle` 啟用自動格式化並確認下一次儲存會重新執行 LSP 格式化
9. 執行 `:lua print(require("autosave").is_autosave_enabled())` 查詢自動儲存狀態
10. 執行 `:lua print(require("autosave").is_autoformat_enabled())` 查詢自動格式化狀態
11. 使用 `require("autosave").setup()` 恢復所有預設值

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

- 未指定外部 Formatter 且 `lsp_fallback` 為 true 時使用 LSP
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

### jq 格式化

先使用前述設定啟用 jq 並暫時停用其他插件的存檔前格式化

1. 開啟 `autosave-test.json` 並輸入下列 JSON 後執行 `:w`

```json
{"name":"測試","items":[1,2,3]}
```

預期內容如下

```json
{
  "name": "測試",
  "items": [
    1,
    2,
    3
  ]
}
```

2. 再次執行 `:w` 並確認內容不變且未額外產生文字異動
3. 修改 JSON 後離開 Insert mode 並確認依設定的等待時間自動格式化及儲存
4. 輸入無效 JSON 並執行 `:w` 確認警告及原始內容仍被寫入
5. 使用 `:AutoFormatDisable` 後執行 `:w` 確認不再格式化
6. 使用 `:AutoFormatEnable` 後確認 jq 恢復運作
7. 開啟未指定外部 Formatter 且有 LSP 的檔案確認仍可進行 LSP 格式化
8. 設定 `lsp_fallback = false` 並確認未指定外部 Formatter 的檔案不會由本插件格式化
9. 嘗試指定未知 Formatter 或使用非清單格式確認設定階段回報錯誤
10. 在格式化前設定 Mark 並記錄 `:marks` 與 `:changes` 及 `:jumps` 以觀察基本位置追蹤效果

### Python 多工具串接

先依照前述設定啟用 isort 與 black 並暫時停用其他插件的存檔前格式化

1. 確認 `:echo executable('isort')` 與 `:echo executable('black')` 皆回傳 1
2. 開啟 `autosave-test.py` 並輸入下列內容後執行 `:w`

```python
import sys
import os

result={"x":1,"y":2}
```

使用工具的預設格式化規則時預期內容如下

```python
import os
import sys

result = {"x": 1, "y": 2}
```

3. 確認顯示 `[isort -> black] format done` 且檔案內容已同時完成 import 排序與排版
4. 再次執行 `:w` 確認沒有不必要的文字異動
5. 修改程式碼後離開 Insert mode 並確認依設定時間自動執行完整串接與儲存
6. 在測試目錄使用無法解析的 Python 程式碼觸發 black 失敗並確認未套用 isort 的中間結果
7. 在測試環境讓其中一個工具無法執行並確認原始內容仍被儲存且不改用 LSP
8. 單獨指定 `python = { "black" }` 或 `python = { "isort" }` 確認只執行指定工具
9. 使用 `:AutoFormatDisable` 確認兩個外部工具皆不會執行
10. 確認 jq 與未指定外部工具的 LSP 格式化功能仍可正常運作

### XML 與自訂 Formatter 驗證

1. 確認 `:echo executable('xmlstarlet')` 回傳 1 且設定 `xml = { "xmlstarlet" }`
2. 開啟 UTF-8 的 `autosave-test.xml` 並輸入下列內容後執行 `:w`

```xml
<root><item>測試</item><item id="2"/></root>
```

預期內容如下

```xml
<?xml version="1.0" encoding="UTF-8"?>
<root>
  <item>測試</item>
  <item id="2"/>
</root>
```

3. 輸入不合法的 XML 並確認警告與原始內容仍被寫入
4. 使用非 UTF-8 XML 宣告測試內建編碼限制並確認不會套用格式化結果
5. 依照自訂 Formatter 範例將 jq 縮排設為四個空格並確認 JSON 的排版結果
6. 將自訂工具與內建工具混合串接並確認依照設定順序執行
7. 使用 `args = function() error("test") end` 測試動態參數回呼失敗時仍可儲存
8. 傳入無效的 Formatter 定義或未知工具名稱並確認設定驗證失敗且原有設定仍有效
9. 確認原有自動儲存及 LSP 格式化與功能開關維持正常

## 目前範圍

- 自動儲存僅由 InsertLeave 事件啟動並在指定的等待時間內沒有文字異動後執行
- 格式化支援 Neovim 內建 LSP 與外部 Formatter jq 及 isort 與 black 及 xmlstarlet 的多工具串接
- 支援自訂外部執行檔及固定或動態命令列參數
- 尚未支援 conform.nvim
- 不包含其他獨立觸發自動儲存的事件
- 提供自動儲存等待時間及格式化逾時時間設定
- 提供兩個獨立全域開關及對應指令與公開 Lua API
- 使用 Diff 與 Neovim 內建 TextEdit 機制提供基本位置追蹤但尚未實作完整 Mark 保護功能
