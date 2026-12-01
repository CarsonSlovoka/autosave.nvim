local M = {}

---@class autosave.FormatterDefinition
---@field command string 執行檔名稱
---@field args string[]|fun(filename: string): string[] 命令列參數或依檔案路徑產生參數的函數

---@type table<string, autosave.FormatterDefinition>
local definitions = {
  -- 💡 許多格式化工具都有提供輸出到: stdout 如此可以確保正確後再寫入硬碟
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
