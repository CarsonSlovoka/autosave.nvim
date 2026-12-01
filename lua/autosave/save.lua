local config = require("autosave.config")
local log = require("autosave.log")

local M = {}

---@class autosave.PendingSave
---@field timer uv.uv_timer_t 延遲儲存計時器
---@field changedtick integer 啟動計時時的 Buffer 版本

---@type table<integer, autosave.PendingSave>
local pending = {}

--- 判斷 buffer 是否符合自動儲存條件
---@param buf integer Buffer 編號
---@return boolean eligible 是否符合自動儲存條件
local function can_save(buf)
  if not config.get().autosave_enabled or not vim.api.nvim_buf_is_loaded(buf) or not vim.o.write then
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
    log.notify("silent update done", vim.log.levels.INFO)
  end)
end

--- 取消指定 buffer 的延遲儲存並釋放計時器
---@param buf integer Buffer 編號
function M.cancel(buf)
  local state = pending[buf]

  if not state then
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
function M.schedule(buf)
  M.cancel(buf)

  if not can_save(buf) then
    return
  end

  local changedtick = vim.api.nvim_buf_get_changedtick(buf)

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
      M.schedule(buf)
      return
    end

    save(buf)
  end, config.get().save_delay_ms)

  pending[buf] = { timer = timer, changedtick = changedtick }
end

--- 取消所有 buffer 的延遲儲存排程
function M.cancel_all()
  for buf in pairs(pending) do
    M.cancel(buf)
  end
end

--- 內容版本改變時重設既有排程
---@param buf integer Buffer 編號
function M.on_text_changed(buf)
  local state = pending[buf]

  -- 僅重設既有排程，不因 Normal mode 修改而啟動新排程
  if state and vim.api.nvim_buf_get_changedtick(buf) ~= state.changedtick then
    M.schedule(buf)
  end
end

--- 儲存完成且 buffer 未修改時取消既有排程
---@param buf integer Buffer 編號
function M.on_write_post(buf)
  if vim.api.nvim_buf_is_loaded(buf) and not vim.bo[buf].modified then
    M.cancel(buf)
  end
end

return M
