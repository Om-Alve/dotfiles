return {
  dir = vim.fn.stdpath "config" .. "/lua/wordy",
  name = "wordy",
  cmd = "WordCount",
  opts = {
    detailed = true,
  },
  config = function(_, opts) require("wordy").setup(opts) end,
}
