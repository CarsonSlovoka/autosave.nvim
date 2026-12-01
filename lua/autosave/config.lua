local M = {}

---@class autosave.Options
---@field save_delay_ms? integer 自動儲存等待時間（毫秒）
---@field format_timeout_ms? integer LSP 格式化請求逾時時間（毫秒）

---@class autosave.Config
---@field save_delay_ms integer 自動儲存等待時間（毫秒）
---@field format_timeout_ms integer LSP 格式化請求逾時時間（毫秒）

---@type autosave.Config
local defaults = {
  save_delay_ms = 2500,
  format_timeout_ms = 3000,
}

---@type autosave.Config
local current = defaults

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

  validate_ms("save_delay_ms", resolved.save_delay_ms, 0)
  validate_ms("format_timeout_ms", resolved.format_timeout_ms, 1)

  current = resolved
end

--- 取得目前生效的設定供內部模組唯讀使用
---@return autosave.Config config 目前生效的設定
function M.get()
  return current
end

return M
