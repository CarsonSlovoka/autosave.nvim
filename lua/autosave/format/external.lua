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

--- 同步執行外部 Formatter 並在確認成功後套用文字差異
---@param buf integer Buffer 編號
---@param name string 內建 Formatter 名稱
---@param timeout_ms integer 外部程序逾時時間（毫秒）
function M.format(buf, name, timeout_ms)
  local definition = assert(definitions.get(name))
  if vim.fn.executable(definition.command) ~= 1 then
    warn(name, "executable not found")
    return
  end

  local opt = vim.bo[buf]
  local original = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local content = table.concat(original, "\n")
  if opt.binary or content:find("\0", 1, true) then
    warn(name, "binary content is not supported")
    return
  end
  -- jq 對空白輸入可能成功返回空輸出，無須進行格式化
  if not content:find("%S") then
    return
  end

  local changedtick = vim.api.nvim_buf_get_changedtick(buf)
  local filename = vim.api.nvim_buf_get_name(buf)
  local argv = { definition.command }
  vim.list_extend(argv, definition.args)
  local input = content .. (opt.endofline and "\n" or "")

  -- executable 檢查無法排除程序啟動失敗，僅在此邊界捕捉例外
  local ok, process = pcall(vim.system, argv, { stdin = input, text = true })
  if not ok then
    warn(name, "failed to start: " .. tostring(process))
    return
  end

  ---@cast process vim.SystemObj
  local result = process:wait(timeout_ms)
  if result.code ~= 0 or result.signal ~= 0 then
    local reason = result.code == 124 and "format timeout" or
        string.format("format failed (exit %d, signal %d)", result.code, result.signal)
    local stderr = vim.trim(result.stderr or "")
    warn(name, reason .. (stderr ~= "" and ": " .. stderr or ""))
    return
  end

  local output = result.stdout
  if not output or not output:find("%S") or output:find("\0", 1, true) then
    warn(name, "invalid or empty formatter output")
    return
  end

  -- 等待外部程序時 Buffer 可能已被其他事件修改，不套用過期的結果
  if not vim.api.nvim_buf_is_loaded(buf) or vim.api.nvim_buf_get_changedtick(buf) ~= changedtick
      or vim.api.nvim_buf_get_name(buf) ~= filename then
    warn(name, "buffer changed during formatting")
    return
  end
  if opt.readonly or not opt.modifiable or opt.buftype ~= "" or opt.binary then
    warn(name, "buffer is no longer eligible for formatting")
    return
  end

  -- 只移除 stdout 的最後一個換行，保留 Buffer 的 endofline 與 fileformat
  local formatted = vim.split((output:gsub("\n$", "")), "\n", { plain = true })
  local edits = diff.compute(original, formatted)
  if #edits > 0 then
    vim.lsp.util.apply_text_edits(edits, buf, "utf-8") -- 共用 Neovim 內建的文字更新機制, 保護Extmarks(小寫標籤)與高亮等等
  end
  log.notify(string.format("[%s] format done", name), vim.log.levels.INFO)
end

return M
