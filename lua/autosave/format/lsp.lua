local config = require("autosave.config")
local log = require("autosave.log")

local M = {}

--- 使用已連接的 LSP client 同步格式化 buffer
---@param buf integer Buffer 編號
function M.format(buf)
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
