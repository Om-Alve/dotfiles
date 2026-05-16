-- AstroCore provides a central place to modify mappings, vim options, autocommands, and more!
-- Configuration documentation can be found with `:h astrocore`
-- NOTE: We highly recommend setting up the Lua Language Server (`:LspInstall lua_ls`)
--       as this provides autocomplete and documentation while editing

---@type LazySpec
return {
  "AstroNvim/astrocore",
  ---@type AstroCoreOpts
  opts = {
    -- Configure core features of AstroNvim
    features = {
      -- Avoid flagging ordinary files with a few very long lines as "large".
      large_buf = { size = 1024 * 1024 * 2, lines = 20000, line_length = false },
      autopairs = true, -- enable autopairs at start
      cmp = true, -- enable completion at start
      diagnostics = { virtual_text = true, virtual_lines = false }, -- diagnostic settings on startup
      highlighturl = true, -- highlight URLs at start
      notifications = true, -- enable notifications at start
    },
    -- Diagnostics configuration (for vim.diagnostics.config({...})) when diagnostics are on
    diagnostics = {
      update_in_insert = false,
      virtual_text = {
        prefix = " ",
      },
      underline = true,
    },
    -- vim options can be configured here
    options = {
      opt = { -- vim.opt.<key>
        relativenumber = true, -- sets vim.opt.relativenumber
        number = true, -- sets vim.opt.number
        spell = false, -- sets vim.opt.spell
        signcolumn = "auto", -- sets vim.opt.signcolumn to yes
        wrap = false, -- sets vim.opt.wrap
        conceallevel = 0, -- disable conceal
        linebreak = true, -- linebreak soft wrap at words
        list = true, -- show whitespace characters
        mouse = "a",
        guicursor = "n-v-i-c:block-Cursor",
        showbreak = "󱞩 ",
        listchars = { tab = "󰌒 ", extends = "⟩", precedes = "⟨", trail = "·", nbsp = "␣" },
      },
      g = { -- vim.g.<key>
        -- configure global vim variables (vim.g)
        -- NOTE: `mapleader` and `maplocalleader` must be set in the AstroNvim opts or before `lazy.setup`
        -- This can be found in the `lua/lazy_setup.lua` file
      },
    },
    autocmds = {
      auto_spell = {
        {
          event = "FileType",
          desc = "Enable wrap and spell for text like documents",
          pattern = { "gitcommit", "markdown", "text", "plaintex" },
          callback = function()
            vim.opt_local.wrap = true
            vim.opt_local.spell = true
            vim.opt_local.conceallevel = 2
          end,
        },
      },
      large_buf_syntax = {
        {
          event = "User",
          desc = "Enable regex syntax highlighting for large buffers without Treesitter",
          pattern = "AstroLargeBuf",
          callback = function(args)
            vim.schedule(function()
              if not vim.api.nvim_buf_is_valid(args.buf) then return end
              if vim.bo[args.buf].filetype ~= "" and vim.bo[args.buf].syntax == "" then
                vim.bo[args.buf].syntax = vim.bo[args.buf].filetype
              end
            end)
          end,
        },
      },
    },

    -- Mappings can be configured through AstroCore as well.
    -- NOTE: keycodes follow the casing in the vimdocs. For example, `<Leader>` must be capitalized
    mappings = {
      -- first key is the mode
      n = {
        -- second key is the lefthand side of the map

        -- navigate buffer tabs
        ["L"] = { function() require("astrocore.buffer").nav(vim.v.count1) end, desc = "Next buffer" },
        ["H"] = { function() require("astrocore.buffer").nav(-vim.v.count1) end, desc = "Previous buffer" },
        -- preview git hunks
        ["<Leader>gp"] = { function() require("gitsigns").preview_hunk() end, desc = "Preview Git hunk" },
        ["<Leader>gi"] = { function() require("gitsigns").preview_hunk_inline() end, desc = "Inline Git hunk" },
        -- better increment/decrement
        ["-"] = { "<C-x>", desc = "Descrement number" },
        ["+"] = { "<C-a>", desc = "Increment number" },

        -- create new tab
        ["<Leader>N"] = { "<Cmd>tabnew<CR>", desc = "New Tab" },

        -- mappings seen under group name "Buffer"
        ["<Leader>bd"] = {
          function()
            require("astroui.status.heirline").buffer_picker(
              function(bufnr) require("astrocore.buffer").close(bufnr) end
            )
          end,
          desc = "Close buffer from tabline",
        },

        -- find highlight groups
        ["<Leader>fH"] = {
          function() require("snacks").picker.highlights() end,
          desc = "Find Highlights",
        },

        ["<Leader>d"] = {
          function() vim.lsp.buf.definition() end,
          desc = "Go to definition",
        },

        ["<C-c>"] = { "<Cmd>%y+<cr>" },

        -- tables with just a `desc` key will be registered with which-key if it's installed
        -- this is useful for naming menus
        -- ["<Leader>b"] = { desc = "Buffers" },

        -- setting a mapping to false will disable it
        -- ["<C-S>"] = false,
      },
    },
  },
}
