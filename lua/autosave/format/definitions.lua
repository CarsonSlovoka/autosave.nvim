local M = {}

---@class autosave.FormatterDefinition
---@field command string 執行檔名稱
---@field args string[]|fun(filename: string): string[] 命令列參數或依檔案路徑產生參數的函數

---@type table<string, autosave.FormatterDefinition>
local definitions = {
  isort = {
    command = "isort",
    --- 以原始檔案路徑提供 stdin 的設定搜尋依據
    ---@param filename string 原始檔案的完整路徑
    ---@return string[] args 命令列參數
    args = function(filename)
      return { "--profile", "black", "--quiet", "--stdout", "--filename", filename, "-" }
    end,
  },
  black = {
    command = "black",
    --- 提供 stdin 對應的原始檔案路徑以辨識專案設定及檔案類型
    ---@param filename string 原始檔案的完整路徑
    ---@return string[] args 命令列參數
    args = function(filename)
      return { "--quiet", "--stdin-filename", filename, "-" }
    end,
  },
  xmlstarlet = {
    command = "xmlstarlet",
    args = { "fo", "--indent-spaces", "2", "--encode", "UTF-8", "-" },
  },
  jq = {
    command = "jq",
    args = { "--monochrome-output", "--indent", "2", "." },
  },
}

--- 取得 Formatter 定義並優先使用使用者指定的同名定義
---@param name string Formatter 名稱
---@param custom? table<string, autosave.FormatterDefinition> 自訂 Formatter 定義
---@return autosave.FormatterDefinition? definition 工具定義
function M.get(name, custom)
  return (custom and custom[name]) or definitions[name]
end

--- 檢查命令列參數是否為不含 NUL 的字串清單
---@param args any 待驗證的命令列參數
---@return boolean valid 是否為有效參數清單
function M.valid_args(args)
  if type(args) ~= "table" or not vim.islist(args) then
    return false
  end

  for _, arg in ipairs(args) do
    if type(arg) ~= "string" or arg:find("\0", 1, true) then
      return false
    end
  end

  return true
end

--- 檢查內建 Formatter 的輸入限制
---@param definition autosave.FormatterDefinition 已選定的工具定義
---@param input string 待格式化的 UTF-8 文字
---@param fileencoding string Buffer 的檔案編碼
---@return string? reason 不適用的原因
function M.input_error(definition, input, fileencoding)
  if definition ~= definitions.xmlstarlet then
    return nil
  end

  -- Neovim 內部文字為 UTF-8，若 XML 宣告其他編碼則解析時可能誤讀內容
  if fileencoding ~= "" and fileencoding:lower() ~= "utf-8" then
    return "built-in xmlstarlet requires UTF-8 fileencoding"
  end

  local declaration = input:match("^%s*<%?xml%s+(.-)%?>")
  if declaration then
    local _, encoding = declaration:match([[encoding%s*=%s*(['"])(.-)%1]])
    if encoding and encoding:lower() ~= "utf-8" then
      return "built-in xmlstarlet requires a UTF-8 XML declaration"
    end
  end

  return nil
end

return M
