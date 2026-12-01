local config = require("autosave.config")
local log = require("autosave.log")

local M = {}

--- 使用已連接的 LSP client 同步格式化符合條件的 buffer
---@param buf integer Buffer 編號
function M.format(buf)
  if not config.get().autoformat_enabled or not vim.api.nvim_buf_is_loaded(buf) then
    return
  end

  local opt = vim.bo[buf]

  if opt.buftype ~= "" or opt.readonly or not opt.modifiable then
    return
  end

  if vim.api.nvim_buf_get_name(buf) == "" then
    return
  end

  local clients = vim.lsp.get_clients({
    bufnr = buf,
    method = "textDocument/formatting",
  })

  if #clients == 0 then
    return
  end

  vim.lsp.buf.format({
    bufnr = buf,
    async = false,
    timeout_ms = config.get().format_timeout_ms,
  })
  log.notify(string.format("[%s] format done", clients[1].name), vim.log.levels.INFO)
end

return M
