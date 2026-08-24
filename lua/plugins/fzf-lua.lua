---@diagnostic disable: undefined-field, undefined-global: vim
--
-- fzf-lua. Ported from Windows unchanged except where noted.
--
-- NOTE on <leader>fg: the --pcre2 flag is deliberate, it is what makes
-- lookarounds work in the grep prompt.
--
-- NOTE on huge repos: ripgrep is pathologically slow on some trees (measured on
-- the aether monorepo: a tree-wide rg ran past two minutes where git grep
-- answered in 2.8 seconds). <leader>fG below is the git-grep escape hatch for
-- exactly that case.

return {
  "ibhagwan/fzf-lua",
  -- `cmd` covers the many <cmd>FzfLua lsp_*<CR> mappings defined in init.lua;
  -- `keys` covers the pickers below. Nothing loads fzf-lua at startup.
  cmd = "FzfLua",
  dependencies = { "nvim-tree/nvim-web-devicons" },
  opts = {
    winopts = {
      split = "belowright 15new",
      border = "single",
      preview = {
        hidden = "hidden",
        border = "border",
        title = false,
        layout = "horizontal",
        horizontal = "right:50%",
      },
    },
    file_ignore_patterns = {
      "node_modules/",
      "dist/",
      ".next/",
      ".git/",
      "%.git/",
      ".gitlab/",
      "build/",
      "target/",
      ".*bin/",
      ".*obj/",
      ".*exe/",
      "%.cache",
      "%.DS_Store",
      "%.env",
      "package-lock.json",
      "pnpm-lock.yaml",
      "yarn.lock",
    },
  },
  keys = {
    { "<leader>ff", function() require("fzf-lua").files() end, desc = "Files" },
    {
      "<leader>fif",
      function() require("fzf-lua").files({ cwd = vim.fn.expand("%:p:h") }) end,
      desc = "Files in current file's directory",
    },

    { "<leader>flg", function() require("fzf-lua").live_grep() end, desc = "Live grep" },
    {
      "<leader>fig",
      function() require("fzf-lua").grep({ cwd = vim.fn.expand("%:p:h") }) end,
      desc = "Grep in current file's directory",
    },
    {
      "<leader>fg",
      function()
        require("fzf-lua").grep({
          rg_opts =
          "--column --line-number --no-heading --color=always --smart-case --max-columns=4096 --pcre2 -e",
        })
      end,
      desc = "Grep (pcre2)",
    },
    {
      -- Escape hatch for repos where ripgrep is unusably slow.
      "<leader>fG",
      function() require("fzf-lua").git_grep() end,
      desc = "Grep via git grep (fast on huge repos)",
    },
    {
      "<leader>flt",
      function()
        vim.ui.input({ prompt = "Glob?" }, function(glob)
          if not glob then return end
          vim.ui.input({ prompt = "Grep for what?" }, function(input)
            if not input then return end
            require("fzf-lua").grep({
              rg_glob = true,
              search = input .. " -- " .. glob,
            })
          end)
        end)
      end,
      desc = "Grep with glob filter",
    },

    -- <leader>fb is handled by gym.nvim (gym-scoped buffer picker).
    { "<leader>fl", function() require("fzf-lua").lines() end,   desc = "Search all open buffers" },
    { "<leader>f/", function() require("fzf-lua").blines() end,  desc = "Search current buffer" },
    { "<leader>fk", function() require("fzf-lua").keymaps() end, desc = "Search keymaps" },
    { "<leader>fh", function() require("fzf-lua").helptags() end, desc = "Help tags" },
    { "<leader>fr", function() require("fzf-lua").resume() end,  desc = "Resume last picker" },
  },
}
