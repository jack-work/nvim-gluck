---@diagnostic disable: undefined-field, undefined-global: vim
--
-- Terminals.
--
-- The Windows config drives this through a local `terminal/` library plus a
-- long list of Windows-only processes (tomb.exe, yipyap, aichat, agency, jut,
-- the Orchard dotnet service, pwsh). None of those binaries exist on this box,
-- so that whole list is gone and this is a plain toggleterm setup.
--
-- What IS carried over are the two keymaps that actually get used every day:
--   <leader>th  terminal in the current file's directory
--   <leader>tm  terminal here, Oil-aware (uses the Oil dir when in an Oil buffer)
--
-- Interactive terminals run fish. Note that &shell is deliberately left as bash
-- (see init.lua) -- fish is not POSIX and breaks anything that shells out.

local function interactive_shell()
  return vim.fn.exepath("fish") ~= "" and "fish" or (vim.env.SHELL or "bash")
end

local function open_term_in(dir)
  vim.cmd.enew()
  vim.fn.jobstart(interactive_shell(), { cwd = dir, term = true })
  vim.cmd.startinsert()
end

return {
  "akinsho/toggleterm.nvim",
  event = "VeryLazy",
  opts = {
    size = 10,
    open_mapping = [[<C-3>]],
    hide_numbers = true,
    shade_filetypes = {},
    shade_terminals = true,
    shading_factor = 2,
    start_in_insert = true,
    insert_mappings = true,
    persist_size = true,
    close_on_exit = true,
    direction = "float",
    shell = interactive_shell(),
    float_opts = {
      border = "curved",
      winblend = 0,
      highlights = {
        border = "Normal",
        background = "Normal",
      },
    },
  },
  keys = {
    {
      "<leader>th",
      function() open_term_in(vim.fn.expand("%:p:h")) end,
      desc = "Terminal in current file's directory",
    },
    {
      "<leader>tm",
      function()
        local ok, oil = pcall(require, "oil")
        local dir
        if ok and oil.get_current_dir then
          dir = oil.get_current_dir()
        end
        open_term_in(dir or vim.fn.expand("%:p:h"))
      end,
      desc = "Terminal here (Oil-aware)",
    },
    { "<leader>tt", "<cmd>ToggleTerm<cr>", desc = "Toggle floating terminal" },
  },
}
