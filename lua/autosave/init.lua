local M = {}

local SAVE_DELAY_MS = 2500

---@class autosave.PendingSave
---@field timer uv.uv_timer_t 延遲儲存計時器
---@field changedtick integer 啟動計時時的 Buffer 版本

---@type table<integer, autosave.PendingSave>
local pending = {}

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

--- 判斷 buffer 是否符合自動儲存條件
---@param buf integer Buffer 編號
---@return boolean eligible 是否符合自動儲存條件
local function can_save(buf)
  if not vim.api.nvim_buf_is_loaded(buf) or not vim.o.write then
    return false
  end

  local opt = vim.bo[buf]

  if opt.buftype ~= "" or not opt.modified or opt.readonly or not opt.modifiable then
    return false
  end

  return vim.api.nvim_buf_get_name(buf) ~= ""
end

--- 自動儲存符合條件且已修改的 buffer
---@param buf integer Buffer 編號
local function save(buf)
  if not can_save(buf) then
    return
  end

  vim.api.nvim_buf_call(buf, function()
    -- vim.cmd("silent update") -- ⚠️ 如果使用silent, 在事件結束前，其它的子事件的print也會都看不到，即用了: nested 中的內容用print也會看不到
    vim.cmd("update") -- for debug
    log("silent update done", vim.log.levels.INFO)
  end)
end


--- 取消指定 buffer 的延遲儲存並釋放計時器
---@param buf integer Buffer 編號
local function cancel_save(buf)
  local state = pending[buf]

  if not state then
    -- 尚未被指定，則不需要取消
    return
  end

  pending[buf] = nil

  if not state.timer:is_closing() then
    state.timer:stop()
    state.timer:close()
  end
end

--- 啟動或重設指定 buffer 的延遲儲存排程
---@param buf integer Buffer 編號
local function schedule_save(buf)
  cancel_save(buf)

  if not can_save(buf) then
    return
  end

  local changedtick = vim.api.nvim_buf_get_changedtick(buf) -- 用來取得指定緩衝區（Buffer）目前的「變更計數（Changedtick）」

  ---@type uv.uv_timer_t
  local timer
  timer = vim.defer_fn(function()
    local state = pending[buf]

    -- 避免已取消或已被取代的計時器執行儲存
    if not state or state.timer ~= timer then
      return
    end

    pending[buf] = nil

    if not can_save(buf) then
      return
    end

    -- Insert mode 及 Replace mode 不執行自動儲存
    if buf == vim.api.nvim_get_current_buf() then
      local mode = vim.api.nvim_get_mode().mode
      if mode:match("^[iR]") or mode:sub(1, 2) == "ni" then
        return
      end
    end

    -- TextChanged 可能尚未觸發或 buffer 已切換，重新確認內容版本
    if vim.api.nvim_buf_get_changedtick(buf) ~= changedtick then
      schedule_save(buf)
      return
    end

    save(buf)
  end, SAVE_DELAY_MS)

  pending[buf] = { timer = timer, changedtick = changedtick }
end

--- 註冊延遲自動儲存與存檔前格式化事件
function M.setup()
  -- 重複 setup 時取消舊排程
  for buf in pairs(pending) do
    cancel_save(buf)
  end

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
    -- nested = true, -- ~~💡 這樣也才會觸發其它的autocmd, 例如: BufWritePre~~ 改成排程判斷
    ---@param args {buf: integer} Autocmd 事件參數
    callback = function(args)
      schedule_save(args.buf)
    end,
  })

  vim.api.nvim_create_autocmd("TextChanged", {
    group = group,
    ---@param args {buf: integer} Autocmd 事件參數
    callback = function(args)
      local state = pending[args.buf]

      -- 僅重設既有排程，不因 Normal mode 修改而啟動新排程
      if state and vim.api.nvim_buf_get_changedtick(args.buf) ~= state.changedtick then
        schedule_save(args.buf) -- 只要buffer還在就算hidden，時間到就還是會做
      end
    end,
  })

  vim.api.nvim_create_autocmd({
    "InsertEnter",
    "BufUnload" -- (:bd) 放棄修改並卸載 buffer 後不會誤觸發儲存.
  }, {
    group = group,
    ---@param args {buf: integer} Autocmd 事件參數
    callback = function(args)
      cancel_save(args.buf)
    end,
  })

  vim.api.nvim_create_autocmd("BufWritePost", {
    group = group,
    ---@param args {buf: integer} Autocmd 事件參數
    callback = function(args)
      if vim.api.nvim_buf_is_loaded(args.buf) and not vim.bo[args.buf].modified then
        cancel_save(args.buf)
      end
    end,
  })
end

return M
