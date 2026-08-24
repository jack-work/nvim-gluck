---@diagnostic disable: undefined-field, undefined-global: vim
--
-- Oil. Ported from Windows, with the <leader>j "jump" namespace intact.
-- The Windows version used vim.env.userprofile and backslashes; here the
-- jump targets are plain Linux paths.

local function jump(path)
  return function()
    require("oil").open(vim.fn.expand(path))
  end
end

return {
  "stevearc/oil.nvim",
  -- Load during startup so Oil can replace netrw when nvim is given a directory.
  lazy = false,
  dependencies = { "nvim-tree/nvim-web-devicons" },
  opts = {
    default_file_explorer = true,
    keymaps = {
      -- Freed so smart-splits owns C-hjkl everywhere, including inside Oil.
      ["<C-h>"] = false,
      ["<C-j>"] = false,
      ["<C-k>"] = false,
      ["<C-l>"] = false,
    },
    columns = {
      "icon",
      "permissions",
      "size",
      "mtime",
    },
    view_options = {
      show_hidden = true,
      is_hidden_file = function(name, _)
        return vim.startswith(name, ".")
      end,
      is_always_hidden = function(_, _)
        return false
      end,
    },
    preview_win = {
      update_on_cursor_moved = false,
      preview_method = "fast_scratch",
      disable_preview = function(_)
        return false
      end,
      win_options = {},
    },
  },
  keys = {
    { "<leader>-", ":Oil<CR>", desc = "Open parent directory" },

    {
      "<leader>op",
      function()
        local oil = require("oil")
        local dir = oil.get_current_dir()
        local path

        if dir then
          -- In Oil, copy the full path of the entry under the cursor.
          local entry = oil.get_cursor_entry()
          if not entry then
            vim.notify("No Oil entry under cursor", vim.log.levels.WARN)
            return
          end
          path = dir .. entry.name
        else
          -- In a normal buffer, copy the buffer's absolute file path.
          path = vim.fn.expand("%:p")
          if path == "" then
            vim.notify("Current buffer has no file path", vim.log.levels.WARN)
            return
          end
        end

        vim.fn.setreg("+", path)
        vim.notify("Copied: " .. path)
      end,
      desc = "Copy path (Oil entry or current buffer)",
    },

    -- Jump targets
    { "<leader>jdev",   jump("~/dev"),                                          desc = "Oil: ~/dev" },
    { "<leader>jdown",  jump("~/Downloads"),                                    desc = "Oil: ~/Downloads" },
    { "<leader>jconf",  jump("~/.config"),                                      desc = "Oil: ~/.config" },
    { "<leader>jh",     jump("~"),                                              desc = "Oil: home" },
    { "<leader>jflake", jump("~/flake"),                                        desc = "Oil: nix flake" },
    {
      "<leader>jp",
      function() require("oil").open(vim.fn.stdpath("config") .. "/lua/plugins") end,
      desc = "Oil: nvim plugins",
    },
  },
}
