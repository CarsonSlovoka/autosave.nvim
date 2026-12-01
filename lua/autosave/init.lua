local M = {}

local function save(buf)
  local opt = vim.bo[buf]

  if opt.buftype ~= "" or not opt.modified or opt.readonly or not opt.modifiable then
    return
  end

  if vim.api.nvim_buf_get_name(buf) == "" then
    return
  end

  local ok, err = pcall(vim.api.nvim_buf_call, buf, function()
    vim.cmd("silent update")
    print("silent update done")
  end)

  if not ok then
    vim.notify(tostring(err), vim.log.levels.ERROR)
  end
end

function M.setup()
  local group = vim.api.nvim_create_augroup("AutoSave", { clear = true })

  vim.api.nvim_create_autocmd("InsertLeave", {
    group = group,
    callback = function(args)
      save(args.buf)
    end,
  })
end

return M
