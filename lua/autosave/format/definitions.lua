local M = {}

---@class autosave.FormatterDefinition
---@field command string 執行檔名稱
---@field args string[] 命令列參數

---@type table<string, autosave.FormatterDefinition>
local definitions = {
  jq = {
    command = "jq",
    args = { "--monochrome-output", "--indent", "2", "." },
  },
}

--- 取得內建 Formatter 定義
---@param name string Formatter 名稱
---@return autosave.FormatterDefinition? definition 工具定義
function M.get(name)
  return definitions[name]
end

return M
