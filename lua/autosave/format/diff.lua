local M = {}

--- 計算各行在不含最末換行的文字中的位元組偏移量
---@param lines string[] Buffer 文字行
---@return integer[] offsets 每行的 0-based 起始偏移量
local function line_offsets(lines)
  local offsets = { 0 }
  for i = 2, #lines do
    offsets[i] = offsets[i - 1] + #lines[i - 1] + 1
  end
  return offsets
end

--- 將位元組偏移量轉換為 UTF-8 LSP 座標
---@param offsets integer[] 每行起始偏移量
---@param offset integer 0-based 位元組偏移量
---@return lsp.Position position 0-based 行列座標
local function position_at(offsets, offset)
  local low, high = 1, #offsets
  while low < high do
    local mid = math.floor((low + high + 1) / 2)
    if offsets[mid] <= offset then
      low = mid
    else
      high = mid - 1
    end
  end
  return { line = low - 1, character = offset - offsets[low] }
end

--- 判斷位元組是否為 UTF-8 字元的接續位元組
---@param byte? integer 位元組值
---@return boolean continuation 是否位於多位元組字元內
local function is_continuation(byte)
  return byte ~= nil and byte >= 128 and byte <= 191
end

--- 縮小替換範圍並避免從 UTF-8 字元中間切割
---@param old string 原始片段
---@param new string 新片段
---@return integer prefix 相同前綴位元組數
---@return integer suffix 相同後綴位元組數
local function common_edges(old, new)
  local prefix, suffix = 0, 0
  local limit = math.min(#old, #new)
  while prefix < limit and old:byte(prefix + 1) == new:byte(prefix + 1) do
    prefix = prefix + 1
  end
  while prefix > 0 and (is_continuation(old:byte(prefix + 1)) or is_continuation(new:byte(prefix + 1))) do
    prefix = prefix - 1
  end

  while suffix < limit - prefix and old:byte(#old - suffix) == new:byte(#new - suffix) do
    suffix = suffix + 1
  end
  while suffix > 0 and (is_continuation(old:byte(#old - suffix + 1)) or is_continuation(new:byte(#new - suffix + 1))) do
    suffix = suffix - 1
  end
  return prefix, suffix
end

--- 將行級差異轉換為不超出 Buffer 範圍的 UTF-8 TextEdit
---@param old_lines string[] 原始 Buffer 文字行
---@param new_lines string[] 格式化結果文字行
---@return lsp.TextEdit[] edits 依照原始 Buffer 座標產生的文字修改
function M.compute(old_lines, new_lines)
  local old = table.concat(old_lines, "\n")
  local new = table.concat(new_lines, "\n")
  if old == new then
    return {}
  end

  -- 為每行補上虛擬換行供行級 diff 使用，不改變實際的 endofline 選項
  local hunks = vim.text.diff(old .. "\n", new .. "\n", { result_type = "indices" }) --[[@as integer[][] ]]
  local offsets = line_offsets(old_lines)
  ---@type lsp.TextEdit[]
  local edits = {}

  for _, hunk in ipairs(hunks) do
    local a, ac, b, bc = unpack(hunk)
    -- 零行的 hunk 以插入點前一行為起點
    local first = ac == 0 and a + 1 or a
    local first_new = bc == 0 and b + 1 or b
    local next_line = first + ac
    local start_offset = offsets[first] or #old
    local end_offset = offsets[next_line] or #old
    local replacement = table.concat(new_lines, "\n", first_new, first_new + bc - 1)

    if next_line <= #old_lines then
      if bc > 0 then
        replacement = replacement .. "\n"
      end
    elseif ac == 0 then
      -- 在檔尾插入時使用最後一行行尾的合法座標
      replacement = "\n" .. replacement
    elseif bc == 0 and first > 1 then
      -- 刪除檔尾文字行時包含前面的換行
      start_offset = start_offset - 1
    end

    local original = old:sub(start_offset + 1, end_offset)
    local prefix, suffix = common_edges(original, replacement)
    if prefix + suffix < #original or prefix + suffix < #replacement then
      edits[#edits + 1] = {
        range = {
          start = position_at(offsets, start_offset + prefix),
          ["end"] = position_at(offsets, end_offset - suffix),
        },
        newText = replacement:sub(prefix + 1, #replacement - suffix),
      }
    end
  end

  return edits
end

return M
