local M = {}

local definitions = {
  hello = "a greeting",
  world = "the earth, together with all of its countries and peoples",
  lua = "a powerful, efficient, lightweight, embeddable scripting language",
  nvim = "a free and open source, highly configurable, cross-platform terminal text editor",
}

function M.show_definition()
  local word = vim.fn.expand "<cword>"
  local definition = definitions[word:lower()] or "No available definition"

  local width = 50
  local height = 5
  local screen_width = vim.o.columns
  local screen_height = vim.o.lines
  local row = math.floor((screen_height - height) / 2)
  local col = math.floor((screen_width - width) / 2)

  local buf = vim.api.nvim_create_buf(false, true)
  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    width = width,
    height = height,
    row = row,
    col = col,
    border = "rounded",
    style = "minimal",
  })

  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "Definition " .. word, "", definition })

  vim.api.nvim_buf_set_keymap(buf, "n", "q", "<cmd>close<cr>", {
    noremap = true,
    silent = true,
  })
end

function M.setup() vim.api.nvim_create_user_command("Definition", M.show_definition, {}) end

return M
