return {
  dir = vim.fn.stdpath "config" .. "/lua/define",
  name = "define.nvim",
  config = function() require("define").setup() end,
}
