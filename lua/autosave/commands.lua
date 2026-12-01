local log = require("autosave.log")

local M = {}

--- 註冊指定功能的啟用、停用與切換指令
---@param name string 指令名稱前綴
---@param set_enabled fun(enabled: boolean): boolean 設定並回傳開關狀態
---@param toggle fun(): boolean 切換並回傳開關狀態
local function register_switch(name, set_enabled, toggle)
  --- 顯示指令執行後的功能狀態
  ---@param enabled boolean 是否啟用功能
  local function notify(enabled)
    log.notify(string.format("%s %s", name, enabled and "enabled" or "disabled"), vim.log.levels.INFO)
  end

  vim.api.nvim_create_user_command(name .. "Enable", function()
    notify(set_enabled(true))
  end, { desc = "Enable " .. name, force = true })

  vim.api.nvim_create_user_command(name .. "Disable", function()
    notify(set_enabled(false))
  end, { desc = "Disable " .. name, force = true })

  vim.api.nvim_create_user_command(name .. "Toggle", function()
    notify(toggle())
  end, { desc = "Toggle " .. name, force = true })
end

--- 註冊自動儲存與存檔前格式化的全域指令
---@param autosave autosave.API 插件公開 API
function M.setup(autosave)
  register_switch("AutoSave", autosave.set_autosave, autosave.toggle_autosave)
  register_switch("AutoFormat", autosave.set_autoformat, autosave.toggle_autoformat)
end

return M
