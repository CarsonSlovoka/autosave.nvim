local config = require("autosave.config")
local external = require("autosave.format.external")
local lsp = require("autosave.format.lsp")

local M = {}

--- 根據 filetype 選擇外部 Formatter 或 LSP
---@param buf integer Buffer 編號
function M.format(buf)
  local opts = config.get()

  if not opts.autoformat_enabled or not vim.api.nvim_buf_is_loaded(buf) then
    return
  end

  local opt = vim.bo[buf]

  if opt.buftype ~= "" or opt.readonly or not opt.modifiable then
    return
  end

  if vim.api.nvim_buf_get_name(buf) == "" then
    return
  end

  local names = opts.formatters_by_ft[opt.filetype]

  -- 優先使用外部工具來格式化, 其次才考量lsp
  if names and #names > 0 then
    external.format(buf, names[1], opts.format_timeout_ms)
  elseif opts.lsp_fallback then
    lsp.format(buf)
  end
end

return M
