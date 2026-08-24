---@diagnostic disable: undefined-field, undefined-global: vim
--
-- figaro.nvim -- talk to a figaro aria without leaving the editor.
--
--   <leader>Ff  pick an aria (figaro ls)        -> sets global attendance
--   <leader>Fg  pick anything (figaro ls -g)
--   <leader>Fs  send a message (send -f), reply lands in the listener pane
--   <leader>FS  transcript pager in its own tab
--
-- All config lives here; lua/figaro/ is the library.
-- figaro is present on this box at ~/.nix-profile/bin/figaro.

return {
  dir = vim.fn.stdpath("config") .. "/lua/figaro",
  name = "figaro.nvim",
  dependencies = { "ibhagwan/fzf-lua" },
  -- VeryLazy rather than keys-only: attendance is restored from disk at
  -- startup so the statusline knows who you were talking to.
  event = "VeryLazy",

  opts = {
    pane = {
      width = 88,
      position = "botright vsplit",
      transcript_delay_ms = 1500,
    },
    open_pane_on_send = true,
    persist = true,
  },

  config = function(_, opts)
    require("figaro").setup(opts)

    local ok, wk = pcall(require, "which-key")
    if ok and wk.add then
      wk.add({ { "<leader>F", group = "figaro" } })
    end
  end,

  keys = {
    { "<leader>Ff", function() require("figaro.picker").pick({ scope = "home" }) end,   desc = "Figaro: pick aria (ls)" },
    { "<leader>Fg", function() require("figaro.picker").pick({ scope = "global" }) end, desc = "Figaro: pick aria (ls -g)" },

    { "<leader>Fs", function() require("figaro").prompt() end,                          desc = "Figaro: send message (-f)" },
    { "<leader>Fs", function() require("figaro").send_selection() end,                  mode = "v", desc = "Figaro: send selection (-f)" },
    { "<leader>Fc", function() require("figaro").compose() end,                         desc = "Figaro: compose multi-line prompt" },

    { "<leader>FS", function() require("figaro.term").transcript() end,                 desc = "Figaro: transcript tab" },
    { "<leader>Fl", function() require("figaro.term").toggle_listener() end,            desc = "Figaro: toggle listener pane" },

    { "<leader>Fw", "<cmd>FigaroWho<cr>",                                               desc = "Figaro: who am I attending" },
    {
      "<leader>Fy",
      function()
        local id = require("figaro").attended()
        if id then
          vim.fn.setreg("+", id)
          vim.notify("figaro: yanked " .. id)
        end
      end,
      desc = "Figaro: yank attended id",
    },
    { "<leader>Fd", function() require("figaro").detach() end, desc = "Figaro: detach" },
  },
}
