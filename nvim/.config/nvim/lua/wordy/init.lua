local M = {}

M.opts = {
  detailed = false,
}

function M.count_words()
  local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
  local content = table.concat(lines, " ")
  local charCount = #content
  local lineCount = #lines
  local _, wordCount = content:gsub("%S+", "")
  return { words = wordCount, chars = charCount, lines = lineCount }
end

function M.setup(opts)
  M.opts = vim.tbl_deep_extend("force", M.opts, opts or {})
  vim.api.nvim_create_user_command("WordCount", function()
    local count = M.count_words()
    if M.opts.detailed then
      vim.notify(
        "Buffer has " .. count.lines .. " lines, " .. count.words .. " words, " .. count.chars .. " characters.",
        vim.log.levels.INFO,
        { title = "Wordy" }
      )
    else
      vim.notify("Buffer has " .. count.words .. " words", vim.log.levels.INFO, { title = "Wordy" })
    end
  end, {})
end

return M
