---@diagnostic disable: undefined-field, undefined-global: vim
--
-- tree-bear: worktree management and per-worktree exrc sourcing.
-- LINUX: the Windows spec used `dev = true`, which resolves to a local clone
-- under ~/dev. That clone does not exist here, so this fetches from GitHub.
-- If you later clone it to ~/dev/tree-bear.nvim, add `dev = true` back.

return {
  "jack-work/tree-bear.nvim",
  dependencies = {
    "folke/snacks.nvim",
    "ibhagwan/fzf-lua",
  },
  event = "VeryLazy",
  config = function()
    require("tree-bear").setup()
  end,
  keys = {
    { "<leader>gw",  function() require("tree-bear").lazygit_worktree() end, desc = "Lazygit (worktree picker)" },
    { "<leader>Wt",  function() require("tree-bear").track_worktree() end,   desc = "Worktree: track remote branch" },
    { "<leader>Wn",  function() require("tree-bear").new_worktree() end,     desc = "Worktree: new branch from remote" },
    { "<leader>Wc",  function() require("tree-bear").cleanup_worktree() end, desc = "Worktree: cleanup" },
  },
}
