local M = {}

function M.hello_world() vim.notify "hello world" end

vim.api.nvim_command 'command! Hello lua require("hello").hello_world()'

return M
