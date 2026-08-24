---@diagnostic disable: undefined-field, undefined-global: vim
--
-- gym.nvim -- workspace/session buffer grouping. Local module in lua/gym/.
-- Ported from Windows verbatim; the module contains no Windows-specific code
-- (checked: no pwsh, no .exe, no USERPROFILE, no drive letters).
--
-- NOTE on the keys block: gym registers <leader>fb and <leader>gyl inside its
-- own setup(), which only runs once the plugin has been loaded. That makes the
-- two most-used mappings silently absent until something else happens to pull
-- gym in -- observed on this box, where the spec was present but unloaded and
-- <leader>fb did nothing. Declaring them here gives lazy.nvim real stub
-- mappings at startup that load gym on first press, so the keys work whether or
-- not the VeryLazy event has fired yet. setup() re-registers the same two
-- mappings afterwards, which is harmless.

return {
  dir = vim.fn.stdpath("config") .. "/lua/gym",
  name = "gym.nvim",
  event = "VeryLazy",
  config = function()
    require("gym").setup()
  end,
  keys = {
    { "<leader>fb",  function() require("gym.picker").buffers() end,    desc = "Gym-scoped buffer picker" },
    { "<leader>gyl", function() require("gym.picker").gym_picker() end, desc = "Gym picker (fzf-lua)" },
  },
  cmd = { "GymNew", "GymSwitch", "GymList", "GymRename", "GymDelete", "GymLog", "GymAudit", "GymMoveBuffer" },
}
