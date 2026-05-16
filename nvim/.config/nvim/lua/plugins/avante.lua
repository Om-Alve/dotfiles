return {
  "yetone/avante.nvim",
  -- if you want to build from source then do `make BUILD_FROM_SOURCE=true`
  -- ⚠️ must add this setting! ! !
  build = vim.fn.has "win32" ~= 0 and "powershell -ExecutionPolicy Bypass -File Build.ps1 -BuildFromSource false"
    or "make",
  event = "VeryLazy",
  version = false, -- Never set this value to "*"! Never!
  ---@module 'avante'
  ---@type avante.Config
  opts = {
    -- add any opts here
    -- for example
    provider = "openai",
    providers = {
      openai = {
        endpoint = "https://api.z.ai/api/coding/paas/v4",
        model = "glm-4.7",
      },
    },
  },
  dependencies = {
    "nvim-lua/plenary.nvim",
    "MunifTanjim/nui.nvim",
    "folke/snacks.nvim",
    "nvim-tree/nvim-web-devicons",
    { "echasnovski/mini.pick", optional = true },
    { "nvim-telescope/telescope.nvim", optional = true },
    { "hrsh7th/nvim-cmp", optional = true },
    { "ibhagwan/fzf-lua", optional = true },
    { "stevearc/dressing.nvim", optional = true },
    { "zbirenbaum/copilot.lua", optional = true },
    { "MeanderingProgrammer/render-markdown.nvim", optional = true },
    {
      "HakonHarnes/img-clip.nvim",
      event = "VeryLazy",
      opts = {
        default = {
          embed_image_as_base64 = false,
          prompt_for_file_name = false,
          drag_and_drop = { insert_mode = true },
          use_absolute_path = true,
        },
      },
    },
  },
}
