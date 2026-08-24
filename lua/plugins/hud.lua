---@diagnostic disable: undefined-field, undefined-global: vim
--
-- lualine + winbar, ported from the Windows `hud.lua`.
-- The cwd component prefers HOME here (Windows preferred USERPROFILE) and the
-- backslash normalisation is gone.

return {
  {
    "nvim-lualine/lualine.nvim",
    event = "VeryLazy",
    dependencies = { "nvim-tree/nvim-web-devicons" },
    opts = {
      options = {
        icons_enabled = true,
        theme = "auto",
        component_separators = { left = "", right = "" },
        section_separators = { left = "", right = "" },
        disabled_filetypes = { statusline = {}, winbar = {} },
        ignore_focus = {},
        always_divide_middle = true,
        always_show_tabline = true,
        globalstatus = false,
        refresh = { statusline = 100, tabline = 100, winbar = 100 },
      },
      sections = {
        lualine_a = { "mode" },
        lualine_b = { "branch", "diff", "diagnostics" },
        lualine_c = {
          {
            function()
              -- In terminal buffers prefer the OSC 7 cwd reported by the shell
              -- prompt (captured by the TermRequest autocmd in init.lua).
              local cwd
              if vim.bo.buftype == "terminal" then
                cwd = vim.b.osc7_dir or vim.fn.getcwd()
              else
                cwd = vim.fn.getcwd()
              end

              local home = vim.env.HOME or ""
              if home ~= "" and cwd:sub(1, #home) == home then
                cwd = "~" .. cwd:sub(#home + 1)
              end
              return cwd
            end,
            icon = "",
            color = { fg = "#7aa2f7" },
          },
          { "filename", path = 1 },
        },
        lualine_x = {
          {
            -- Which figaro aria this nvim is attending (see lua/figaro/).
            function()
              local ok, figaro = pcall(require, "figaro")
              return ok and figaro.statusline() or ""
            end,
            cond = function()
              local ok, figaro = pcall(require, "figaro")
              return ok and figaro.attended() ~= nil
            end,
            color = { fg = "#bb9af7" },
          },
          "filetype",
        },
        lualine_y = { "progress" },
        lualine_z = { "location" },
      },
      inactive_sections = {
        lualine_a = {},
        lualine_b = {},
        lualine_c = { { "filename", path = 1 } },
        lualine_x = { "location" },
        lualine_y = {},
        lualine_z = {},
      },
      tabline = {},
      winbar = {},
      inactive_winbar = {},
      extensions = { "oil", "toggleterm", "lazy" },
    },
  },

  {
    "fgheng/winbar.nvim",
    event = "VeryLazy",
    config = function()
      require("winbar").setup({
        enabled = true,
        show_file_path = true,
        show_symbols = true,
        colors = { path = "", file_name = "", symbols = "" },
        icons = {
          file_icon_default = "",
          seperator = ">",
          editor_state = "●",
        },
        exclude_filetype = {
          "",
          "help",
          "startify",
          "dashboard",
          "packer",
          "neogitstatus",
          "NvimTree",
          "Trouble",
          "alpha",
          "lir",
          "Outline",
          "spectre_panel",
          "toggleterm",
          "qf",
          "snacks_dashboard",
        },
      })
    end,
  },
}
