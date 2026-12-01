local M = {}

--- 顯示包含時間戳的通知訊息
---@param msg string 通知內容
---@param level vim.log.levels 通知等級
function M.notify(msg, level)
  vim.notify(string.format("%s %s", os.date("%Y-%m-%d %H:%M:%S"), msg), level)
end

return M
