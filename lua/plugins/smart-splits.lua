---@diagnostic disable: undefined-field, undefined-global: vim
--
-- smart-splits: the Linux analogue of the Windows psmux plugin.
--
-- Both solve the same problem: C-h/j/k/l should move between nvim splits and
-- then fall through to the terminal multiplexer's panes at the edge. On Windows
-- that multiplexer is psmux; here it is tmux, and smart-splits speaks tmux
-- natively (see ~/flake/home/tmux.nix, which already has the matching
-- vim-aware pane-switching bindings on the tmux side).

return {
  "mrjones2014/smart-splits.nvim",
  lazy = false, -- IMPORTANT: must not be lazy loaded
  opts = {
    ignored_filetypes = { "nofile", "quickfix", "prompt" },
    ignored_buftypes = { "nofile" },
  },
  keys = {
    -- Navigation
    { "<C-h>",  function() require("smart-splits").move_cursor_left() end,     desc = "Move to left split" },
    { "<C-j>",  function() require("smart-splits").move_cursor_down() end,     desc = "Move to below split" },
    { "<C-k>",  function() require("smart-splits").move_cursor_up() end,       desc = "Move to above split" },
    { "<C-l>",  function() require("smart-splits").move_cursor_right() end,    desc = "Move to right split" },
    { "<C-\\>", function() require("smart-splits").move_cursor_previous() end, desc = "Move to previous split" },

    -- Resizing. Matches the Windows config, where M-hjkl resizes.
    { "<M-h>",  function() require("smart-splits").resize_left() end,          desc = "Resize split left" },
    { "<M-j>",  function() require("smart-splits").resize_down() end,          desc = "Resize split down" },
    { "<M-k>",  function() require("smart-splits").resize_up() end,            desc = "Resize split up" },
    { "<M-l>",  function() require("smart-splits").resize_right() end,         desc = "Resize split right" },
  },
}
