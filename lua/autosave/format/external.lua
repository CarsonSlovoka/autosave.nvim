local config = require("autosave.config")
local definitions = require("autosave.format.definitions")
local diff = require("autosave.format.diff")
local log = require("autosave.log")

local M = {}

--- 顯示外部 Formatter 錯誤並保留原始 Buffer
---@param name string Formatter 名稱
---@param message string 錯誤原因
local function warn(name, message)
  log.notify(string.format("[%s] %s; keeping buffer unchanged", name, message), vim.log.levels.WARN)
end

--- 同步執行單一外部 Formatter 並回傳尚未套用的格式化結果
---@param name string Formatter 名稱
---@param argv string[] 執行檔及命令列參數
---@param input string 待格式化的文字
---@param timeout_ms integer 單次外部程序逾時時間（毫秒）
---@return string? output 格式化結果，失敗時回傳 nil
local function run(name, argv, input, timeout_ms)
  -- executable 檢查無法排除程序啟動失敗，僅在此邊界捕捉例外
  local ok, process = pcall(vim.system, argv, { stdin = input, text = true })
  if not ok then
    warn(name, "failed to start: " .. tostring(process))
    return nil
  end

  ---@cast process vim.SystemObj
  local result = process:wait(timeout_ms)
  if result.code ~= 0 or result.signal ~= 0 then
    local reason = result.code == 124 and "format timeout" or
    string.format("format failed (exit %d, signal %d)", result.code, result.signal)
    local stderr = vim.trim(result.stderr or "")
    warn(name, reason .. (stderr ~= "" and ": " .. stderr or ""))
    return nil
  end

  local output = result.stdout
  if not output or not output:find("%S") or output:find("\0", 1, true) then
    warn(name, "invalid or empty formatter output")
    return nil
  end

  return output
end

--- 確認等待期間 Buffer 及其格式化條件未失效
---@param buf integer Buffer 編號
---@param changedtick integer 原始 Buffer 內容版本
---@param filename string 原始檔案的完整路徑
---@return boolean valid 是否仍可使用格式化結果
---@return string? reason 不可使用結果的原因
local function can_apply(buf, changedtick, filename)
  if not vim.api.nvim_buf_is_loaded(buf) or vim.api.nvim_buf_get_changedtick(buf) ~= changedtick
      or vim.api.nvim_buf_get_name(buf) ~= filename then
    return false, "buffer changed during formatting"
  end

  local opt = vim.bo[buf]
  if opt.readonly or not opt.modifiable or opt.buftype ~= "" or opt.binary then
    return false, "buffer is no longer eligible for formatting"
  end

  return true
end

--- 建立外部 Formatter 命令列參數並驗證動態參數
---@param name string Formatter 名稱
---@param definition autosave.FormatterDefinition 工具定義
---@param filename string 原始檔案的完整路徑
---@param custom boolean 是否為自訂定義
---@return string[]? argv 完整命令列參數，失敗時回傳 nil
local function build_argv(name, definition, filename, custom)
  local args = definition.args
  if type(args) == "function" then
    if custom then
      -- 隔離使用者提供的回呼例外，避免單一 Formatter 設定阻止儲存
      local ok, result = pcall(args, filename)
      if not ok then
        warn(name, "args callback failed: " .. tostring(result))
        return nil
      end
      args = result
    else
      args = args(filename)
    end
  end

  if not definitions.valid_args(args) then
    warn(name, "args must be a string list without NUL")
    return nil
  end

  local argv = { definition.command }
  vim.list_extend(argv, args)
  return argv
end

--- 依設定順序執行外部 Formatter 並在全部成功後一次套用文字差異
---@param buf integer Buffer 編號
---@param names string[] 依序執行的 Formatter 名稱
---@param timeout_ms integer 每次外部程序逾時時間（毫秒）
function M.format(buf, names, timeout_ms)
  local filename = vim.api.nvim_buf_get_name(buf)
  local custom = config.get().formatters
  local opt = vim.bo[buf]
  local original = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local content = table.concat(original, "\n")
  local changedtick = vim.api.nvim_buf_get_changedtick(buf)
  local fileencoding = opt.fileencoding
  local input = content .. (opt.endofline and "\n" or "")

  -- 先檢查整條串接的執行檔，避免中途才發現工具不存在
  ---@type autosave.FormatterDefinition[]
  local selected = {}
  for i, name in ipairs(names) do
    local definition = assert(definitions.get(name, custom))
    if vim.fn.executable(definition.command) ~= 1 then
      warn(name, "executable not found")
      return
    end
    selected[i] = definition
  end

  if opt.binary or content:find("\0", 1, true) then
    warn(table.concat(names, " -> "), "binary content is not supported")
    return
  end
  -- 空白輸入不需進行格式化
  if not content:find("%S") then
    return
  end

  -- 執行任何工具前完成參數建立與驗證
  ---@type string[][]
  local commands = {}
  for i, name in ipairs(names) do
    local argv = build_argv(name, selected[i], filename, custom[name] ~= nil)
    if not argv then
      return
    end
    local valid, reason = can_apply(buf, changedtick, filename)
    if not valid then
      warn(name, assert(reason))
      return
    end
    commands[i] = argv
  end

  -- 中間結果只保留在記憶體內，任何一步失敗都不修改 Buffer
  for i, name in ipairs(names) do
    local input_error = definitions.input_error(selected[i], input, fileencoding)
    if input_error then
      warn(name, input_error)
      return
    end

    local output = run(name, commands[i], input, timeout_ms)
    if not output then
      return
    end

    local valid, reason = can_apply(buf, changedtick, filename)
    if not valid then
      warn(name, assert(reason))
      return
    end

    input = output
  end

  -- 只移除最終 stdout 的最後一個換行，保留 Buffer 的 endofline 與 fileformat
  local formatted = vim.split((input:gsub("\n$", "")), "\n", { plain = true })
  local edits = diff.compute(original, formatted)
  if #edits > 0 then
    vim.lsp.util.apply_text_edits(edits, buf, "utf-8") -- 共用 Neovim 內建的文字更新機制, 保護Extmarks(小寫標籤)與高亮等等
  end
  log.notify(string.format("[%s] format done", table.concat(names, " -> ")), vim.log.levels.INFO)
end

return M
