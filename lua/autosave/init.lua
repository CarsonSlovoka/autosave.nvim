local M = {}

--- 顯示包含時間戳的通知訊息
---@param msg string 通知內容
---@param level vim.log.levels 通知等級
local function log(msg, level)
  vim.notify(string.format("%s %s", os.date("%Y-%m-%d %H:%M:%S"), msg), level)
end

--- 使用已連接的 LSP client 同步格式化符合條件的 buffer
---@param buf integer Buffer 編號
local function format(buf)
  if not vim.api.nvim_buf_is_loaded(buf) then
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
    timeout_ms = 3000,
  })
  log(string.format("[%s] format done", clients[1].name), vim.log.levels.INFO)
end

--- 自動儲存符合條件且已修改的 buffer
---@param buf integer Buffer 編號
local function save(buf)
  if not vim.api.nvim_buf_is_loaded(buf) or not vim.o.write then
    return
  end

  local opt = vim.bo[buf]

  if opt.buftype ~= "" or not opt.modified or opt.readonly or not opt.modifiable then
    return
  end

  if vim.api.nvim_buf_get_name(buf) == "" then
    return
  end

  vim.api.nvim_buf_call(buf, function()
    -- vim.cmd("silent update") -- ⚠️ 如果使用silent, 在事件結束前，其它的子事件的print也會都看不到，即用了: nested 中的內容用print也會看不到
    vim.cmd("update") -- for debug
    log("silent update done", vim.log.levels.INFO)
  end)
end

--- 註冊自動儲存與存檔前格式化事件
function M.setup()
  local group = vim.api.nvim_create_augroup("AutoSave", { clear = true })

  vim.api.nvim_create_autocmd("BufWritePre", {
    group = group,
    ---@param args {buf: integer} Autocmd 事件參數
    callback = function(args)
      format(args.buf)
    end,
  })

  vim.api.nvim_create_autocmd("InsertLeave", {
    group = group,
    nested = true, -- 💡 這樣也才會觸發其它的autocmd, 例如: BufWritePre
    ---@param args {buf: integer} Autocmd 事件參數
    callback = function(args)
      save(args.buf)
    end,
  })
end

return M
