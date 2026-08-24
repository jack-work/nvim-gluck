---@diagnostic disable: undefined-field, undefined-global: vim
return {
  -- Completion stack. One spec that wakes on the first insert, matching the
  -- Windows config's structure.
  {
    "hrsh7th/nvim-cmp",
    event = "InsertEnter",
    dependencies = {
      "hrsh7th/cmp-nvim-lsp",
      "hrsh7th/cmp-buffer",
      "hrsh7th/cmp-path",
      "L3MON4D3/LuaSnip",
      "saadparwaiz1/cmp_luasnip",
      "rafamadriz/friendly-snippets",
    },
    config = function()
      local cmp = require("cmp")

      require("luasnip.loaders.from_vscode").lazy_load()

      cmp.setup({
        snippet = {
          expand = function(args)
            require("luasnip").lsp_expand(args.body)
          end,
        },
        mapping = {
          ["<C-p>"] = cmp.mapping.select_prev_item(),
          ["<C-n>"] = cmp.mapping.select_next_item(),
          ["<C-d>"] = cmp.mapping.scroll_docs(-4),
          ["<C-f>"] = cmp.mapping.scroll_docs(4),
          ["<C-Space>"] = cmp.mapping.complete(),
          ["<CR>"] = cmp.mapping.confirm({
            behavior = cmp.ConfirmBehavior.Replace,
            select = true,
          }),
        },
        sources = {
          { name = "nvim_lsp" },
          { name = "luasnip" },
          { name = "buffer" },
          { name = "path" },
        },
      })
    end,
  },

  -- cmp_nvim_lsp is required by lua/plugins/lsp.lua at BufReadPre, which is
  -- earlier than InsertEnter, so it must be loadable independently of the
  -- nvim-cmp spec above.
  { "hrsh7th/cmp-nvim-lsp", lazy = true },

  -- Colorscheme must be eager.
  -- The old Linux config loaded BOTH kanagawa (priority 999) and tokyonight
  -- (priority 1000), so tokyonight silently won and kanagawa's config never
  -- showed. Windows uses kanagawa dragon; tokyonight is dropped.
  {
    "rebelot/kanagawa.nvim",
    lazy = false,
    priority = 1000,
    config = function()
      require("kanagawa").setup({
        transparent = true,
        terminalColors = true,
        theme = "dragon",
        undercurl = true,
        keywordStyle = { italic = true },
      })
      vim.cmd.colorscheme("kanagawa")
    end,
  },

  -- Git
  {
    "tpope/vim-fugitive",
    dependencies = { "tpope/vim-rhubarb" },
    cmd = { "Git", "G", "Gdiff", "Gvdiffsplit", "Gread", "Gwrite", "Gedit", "GBrowse", "Gclog" },
    keys = {
      { "<leader>gs", ":Git<CR>",              desc = "Git status" },
      { "<leader>gd", ":Gdiff<CR>",            desc = "Git diff" },
      { "<leader>rb", ":Git rebase -i HEAD~",  desc = "Interactive rebase" },
    },
  },
  { "tpope/vim-rhubarb", lazy = true },

  -- Small quality-of-life plugins, ported as-is from Windows.
  {
    "kylechui/nvim-surround",
    event = "VeryLazy",
    opts = {},
  },
  {
    "mizlan/iswap.nvim",
    event = "VeryLazy",
  },
  {
    "dstein64/vim-startuptime",
    cmd = "StartupTime",
  },
  {
    "willothy/flatten.nvim",
    lazy = false,
    priority = 1001,
    opts = {
      window = { open = "alternate" },
    },
  },
  {
    "windwp/nvim-autopairs",
    event = "InsertEnter",
    opts = {},
  },

  -- Lua development support for editing this config.
  {
    "folke/lazydev.nvim",
    ft = "lua",
    opts = {
      library = {
        { path = "${3rd}/luv/library", words = { "vim%.uv" } },
        { path = "snacks.nvim",        words = { "Snacks" } },
      },
    },
  },
}
