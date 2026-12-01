local config = require("autosave.config")
local save = require("autosave.save")
local format = require("autosave.format")
local commands = require("autosave.commands")

---@class autosave.API
local M = {}

--- 取得目前是否啟用自動儲存
---@return boolean enabled 是否啟用自動儲存
function M.is_autosave_enabled()
  return config.get().autosave_enabled
end

--- 設定自動儲存開關並在停用時取消所有既有排程
---@param enabled boolean 是否啟用自動儲存
---@return boolean enabled 更新後的開關狀態
function M.set_autosave(enabled)
  config.set_autosave(enabled)

  if not enabled then
    save.cancel_all()
  end

  return enabled
end

--- 切換自動儲存開關
---@return boolean enabled 切換後的開關狀態
function M.toggle_autosave()
  return M.set_autosave(not M.is_autosave_enabled())
end

--- 取得目前是否啟用存檔前格式化
---@return boolean enabled 是否啟用存檔前格式化
function M.is_autoformat_enabled()
  return config.get().autoformat_enabled
end

--- 設定存檔前格式化開關
---@param enabled boolean 是否啟用存檔前格式化
---@return boolean enabled 更新後的開關狀態
function M.set_autoformat(enabled)
  config.set_autoformat(enabled)
  return enabled
end

--- 切換存檔前格式化開關
---@return boolean enabled 切換後的開關狀態
function M.toggle_autoformat()
  return M.set_autoformat(not M.is_autoformat_enabled())
end

--- 套用設定並註冊延遲自動儲存與存檔前格式化事件
---@param opts? autosave.Options 使用者設定
function M.setup(opts)
  config.setup(opts)

  -- 重複 setup 時取消舊排程
  save.cancel_all()

  local group = vim.api.nvim_create_augroup("AutoSave", { clear = true })

  vim.api.nvim_create_autocmd("BufWritePre", {
    group = group,
    ---@param args {buf: integer} Autocmd 事件參數
    callback = function(args)
      format.format(args.buf)
    end,
  })

  vim.api.nvim_create_autocmd("InsertLeave", {
    group = group,
    -- nested = true, -- ~~💡 這樣也才會觸發其它的autocmd, 例如: BufWritePre~~ 改成排程判斷
    ---@param args {buf: integer} Autocmd 事件參數
    callback = function(args)
      save.schedule(args.buf)
    end,
  })

  vim.api.nvim_create_autocmd("TextChanged", {
    group = group,
    ---@param args {buf: integer} Autocmd 事件參數
    callback = function(args)
      save.on_text_changed(args.buf)
    end,
  })

  vim.api.nvim_create_autocmd({
    "InsertEnter",
    "BufUnload" -- (:bd) 放棄修改並卸載 buffer 後不會誤觸發儲存.
  }, {
    group = group,
    ---@param args {buf: integer} Autocmd 事件參數
    callback = function(args)
      save.cancel(args.buf)
    end,
  })

  vim.api.nvim_create_autocmd("BufWritePost", {
    group = group,
    ---@param args {buf: integer} Autocmd 事件參數
    callback = function(args)
      save.on_write_post(args.buf)
    end,
  })

  commands.setup(M)
end

return M
