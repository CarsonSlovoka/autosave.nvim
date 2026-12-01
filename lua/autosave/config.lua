local definitions = require("autosave.format.definitions")

local M = {}

---@class autosave.Options
---@field autosave_enabled? boolean 是否啟用自動儲存
---@field autoformat_enabled? boolean 是否啟用存檔前格式化
---@field save_delay_ms? integer 自動儲存等待時間（毫秒）
---@field format_timeout_ms? integer 每次格式化請求或外部程序逾時時間（毫秒）
---@field formatters? table<string, autosave.FormatterDefinition> 自訂或覆寫的外部 Formatter 定義
---@field formatters_by_ft? table<string, string[]> 依 filetype 指定依序執行的外部 Formatter
---@field lsp_fallback? boolean 未指定外部 Formatter 時是否使用 LSP

---@class autosave.Config
---@field autosave_enabled boolean 是否啟用自動儲存
---@field autoformat_enabled boolean 是否啟用存檔前格式化
---@field save_delay_ms integer 自動儲存等待時間（毫秒）
---@field format_timeout_ms integer 每次格式化請求或外部程序逾時時間（毫秒）
---@field formatters table<string, autosave.FormatterDefinition> 自訂或覆寫的外部 Formatter 定義
---@field formatters_by_ft table<string, string[]> 依 filetype 指定依序執行的外部 Formatter
---@field lsp_fallback boolean 未指定外部 Formatter 時是否使用 LSP

---@type autosave.Config
local defaults = {
  autosave_enabled = true,
  autoformat_enabled = true,
  save_delay_ms = 2500,
  format_timeout_ms = 3000,
  formatters = {},
  formatters_by_ft = {},
  lsp_fallback = true,
}

---@type autosave.Config
local current = vim.tbl_extend("force", defaults, {})

--- 驗證毫秒設定值是否為有效範圍內的整數
---@param name string 設定名稱
---@param value integer 設定值
---@param minimum integer 最小允許值
local function validate_ms(name, value, minimum)
  assert(
    type(value) == "number" and value >= minimum and value <= 2147483647 and value % 1 == 0,
    string.format("autosave.setup: %s must be an integer between %d and 2147483647", name, minimum)
  )
end

--- 驗證開關設定值是否為布林值
---@param name string 設定名稱
---@param value boolean 設定值
local function validate_boolean(name, value)
  assert(type(value) == "boolean", string.format("autosave: %s must be a boolean", name))
end

--- 驗證自訂 Formatter 定義及固定命令列參數
---@param custom table<string, autosave.FormatterDefinition> 自訂 Formatter 定義
local function validate_definitions(custom)
  assert(type(custom) == "table", "autosave.setup: formatters must be a table")

  for name, definition in pairs(custom) do
    assert(type(name) == "string" and name:find("%S") and not name:find("\0", 1, true),
      "autosave.setup: formatter name must be a non-empty string")
    local prefix = "autosave.setup: formatter " .. name .. ": "
    assert(type(definition) == "table", prefix .. "definition must be a table")
    for key in pairs(definition) do
      assert(key == "command" or key == "args", prefix .. "unknown field " .. tostring(key))
    end
    assert(type(definition.command) == "string" and definition.command:find("%S")
      and not definition.command:find("\0", 1, true), prefix .. "command must be a non-empty string without NUL")
    assert(type(definition.args) == "function" or definitions.valid_args(definition.args),
      prefix .. "args must be a string list without NUL or a function")
  end
end

--- 驗證 filetype 與外部 Formatter 的對應設定
---@param value table<string, string[]> 使用者指定的外部 Formatter
---@param custom table<string, autosave.FormatterDefinition> 自訂 Formatter 定義
local function validate_formatters(value, custom)
  assert(type(value) == "table", "autosave.setup: formatters_by_ft must be a table")

  for ft, names in pairs(value) do
    assert(type(ft) == "string" and ft ~= "", "autosave.setup: filetype must be a non-empty string")
    assert(type(names) == "table" and vim.islist(names), "autosave.setup: formatter list must be a list: " .. ft)

    for _, name in ipairs(names) do
      assert(
        type(name) == "string" and definitions.get(name, custom) ~= nil,
        "autosave.setup: unknown formatter " .. tostring(name)
      )
    end
  end
end

--- 合併使用者設定與預設值並在驗證成功後套用
---@param opts? autosave.Options 使用者設定
function M.setup(opts)
  if opts == nil then
    opts = {}
  end

  assert(type(opts) == "table", "autosave.setup: options must be a table")

  for name in pairs(opts) do
    assert(defaults[name] ~= nil, "autosave.setup: unknown option " .. tostring(name))
  end

  ---@type autosave.Config
  local resolved = vim.tbl_extend("force", defaults, opts)

  validate_boolean("autosave_enabled", resolved.autosave_enabled)
  validate_boolean("autoformat_enabled", resolved.autoformat_enabled)
  validate_ms("save_delay_ms", resolved.save_delay_ms, 0)
  validate_ms("format_timeout_ms", resolved.format_timeout_ms, 1)

  validate_boolean("lsp_fallback", resolved.lsp_fallback)
  validate_definitions(resolved.formatters)
  validate_formatters(resolved.formatters_by_ft, resolved.formatters)
  resolved.formatters = vim.deepcopy(resolved.formatters)
  resolved.formatters_by_ft = vim.deepcopy(resolved.formatters_by_ft)

  current = resolved
end

--- 取得目前生效的設定供內部模組唯讀使用
---@return autosave.Config config 目前生效的設定
function M.get()
  return current
end

--- 更新自動儲存開關
---@param enabled boolean 是否啟用自動儲存
function M.set_autosave(enabled)
  validate_boolean("autosave_enabled", enabled)
  current.autosave_enabled = enabled
end

--- 更新存檔前格式化開關
---@param enabled boolean 是否啟用存檔前格式化
function M.set_autoformat(enabled)
  validate_boolean("autoformat_enabled", enabled)
  current.autoformat_enabled = enabled
end

return M
