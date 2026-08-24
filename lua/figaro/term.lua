-- Terminal panes that attend the same aria the editor does.
--
-- Two shapes:
--   listener   -- a side vsplit running `figaro attend <id>; figaro listen <id>`
--                 so the pane follows the live stream AND, once you Ctrl-D out
--                 of listen, leaves you in a pwsh that is bound to that aria.
--   transcript -- a whole tab running listen, then Ctrl-T'd into the
--                 full-screen transcript pager.
--
-- The pane is deliberately a real `figaro` process, not a reimplementation of
-- its renderer: whatever the CLI learns to draw, the pane draws too.
--
-- How the pane gets ATTENDED, and why not the obvious ways (measured
-- 2026-08-24, both dead ends):
--   * `pwsh -Command "figaro attend <id>; figaro listen <id>"` -- `-Command` is
--     a non-interactive session even on a real pty, and figaro refuses to bind
--     one: "binding disabled ... or non-interactive shell". Silent no-op.
--   * typing `figaro attend <id>` into an interactive pwsh via chan_send --
--     PSReadLine discards type-ahead that arrives before its prompt is up, so
--     the line vanishes and the pane looks fine while being bound to nothing.
-- What works is FIGARO_ARIA in the pane's environment: it STATICALLY attends
-- that shell, needs no prompt, no timing and no interactivity. `figaro ls` in
-- the pane then reports "attending <id>", and a bare `figaro -- <prompt>`
-- typed there goes to the same aria the editor is talking to.

local M = {}

local listener = { buf = nil, job = nil, id = nil }
local name_seq = 0

-- LINUX PORT: the Windows original spawned pwsh here. The requirement is an
-- INTERACTIVE shell that runs `figaro listen <id>` on startup and then stays
-- alive as a shell, so Ctrl-D out of listen drops you into a shell that is
-- still attended to the aria (via FIGARO_ARIA, see the note above).
--   fish: -C runs a command after config and stays interactive -- the exact
--         analogue of pwsh -NoExit -Command.
--   bash: no -C equivalent, so run the command and then exec a fresh
--         interactive shell in its place.
local function shell()
  local f = vim.fn.exepath("fish")
  if f ~= "" then return f, "fish" end
  local b = vim.fn.exepath("bash")
  if b == "" then b = vim.env.SHELL or "/bin/sh" end
  return b, "posix"
end

--- @param job integer|nil
--- @return boolean
local function alive(job)
  return job ~= nil and job > 0 and vim.fn.jobwait({ job }, 0)[1] == -1
end

--- The pane's command line: an interactive shell that opens on the live stream
--- and, once you Ctrl-D out of listen, stays as a shell attended to the aria.
--- @param id string
--- @return string[]
local function listen_cmd(id)
  -- Single-quote for POSIX/fish: escape by closing, inserting a literal
  -- quote, and reopening.
  local exe = require("figaro").exe():gsub("'", [['\'']])
  local sh, kind = shell()
  local listen = ("'%s' listen %s"):format(exe, id)

  if kind == "fish" then
    return { sh, "-C", listen }
  end
  return { sh, "-i", "-c", ("%s; exec %s -i"):format(listen, sh) }
end

--- Window currently showing a buffer, or nil.
--- @param buf integer|nil
--- @return integer|nil
local function win_of(buf)
  if not buf or not vim.api.nvim_buf_is_valid(buf) then return nil end
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    if vim.api.nvim_win_get_buf(win) == buf then return win end
  end
  return nil
end

local function decorate(buf, title)
  vim.bo[buf].buflisted = false
  vim.wo.number = false
  vim.wo.relativenumber = false
  vim.wo.signcolumn = "no"
  vim.wo.spell = false
  vim.wo.winbar = title
  vim.keymap.set("t", "<C-q>", [[<C-\><C-n>:close<CR>]],
    { buffer = buf, noremap = true, silent = true, desc = "figaro: close pane" })
  vim.keymap.set("n", "<C-q>", ":close<CR>",
    { buffer = buf, noremap = true, silent = true, desc = "figaro: close pane" })
end

--- Start the pane process in the current window.
--- @param id string
--- @param title string
--- @return integer buf, integer job
local function spawn(id, title)
  vim.cmd("enew")
  local job = vim.fn.jobstart(listen_cmd(id), {
    term = true,
    -- Extends (does not replace) the environment: this is the static attend.
    env = { FIGARO_ARIA = id },
    on_exit = function()
      if listener.id == id then listener.job = nil end
    end,
  })
  local buf = vim.api.nvim_get_current_buf()
  name_seq = name_seq + 1
  pcall(vim.api.nvim_buf_set_name, buf, ("figaro://%s/%s#%d"):format(title, id, name_seq))
  decorate(buf, ("  figaro %s   Ctrl-T transcript · Ctrl-D detach · Ctrl-Q close"):format(id))
  return buf, job
end

--- True when the listener pane has a visible window.
--- @return boolean
function M.listener_open()
  return win_of(listener.buf) ~= nil
end

--- Open (or re-point) the listener pane on `id`.
--- @param id? string defaults to the attended aria
--- @param opts? { focus?: boolean }
function M.listen(id, opts)
  opts = opts or {}
  local figaro = require("figaro")
  id = id or figaro.attended()
  if not id then
    vim.notify("figaro: no aria attended -- <leader>Ff to pick one", vim.log.levels.ERROR)
    return
  end

  local prev_win = vim.api.nvim_get_current_win()
  local existing = win_of(listener.buf)

  if existing and listener.id == id and alive(listener.job) then
    if opts.focus ~= false then vim.api.nvim_set_current_win(existing) end
    return
  end

  if existing then
    -- Re-point: kill the old follower, reuse its window, drop its buffer so
    -- stale panes do not pile up in the buffer list.
    vim.api.nvim_set_current_win(existing)
    local stale = listener.buf
    if listener.job then pcall(vim.fn.jobstop, listener.job) end
    vim.schedule(function()
      if stale and vim.api.nvim_buf_is_valid(stale) and stale ~= listener.buf then
        pcall(vim.api.nvim_buf_delete, stale, { force = true })
      end
    end)
  else
    vim.cmd(figaro.config.pane.position)
    vim.api.nvim_win_set_width(0, figaro.config.pane.width)
  end

  local buf, job = spawn(id, "listen")
  listener.buf, listener.job, listener.id = buf, job, id

  if opts.focus == false and vim.api.nvim_win_is_valid(prev_win) then
    vim.api.nvim_set_current_win(prev_win)
  else
    vim.cmd("startinsert")
  end
end

--- Make sure a listener exists for `id` without stealing focus.
--- @param id string
function M.ensure_listener(id)
  if M.listener_open() and listener.id == id and alive(listener.job) then return end
  M.listen(id, { focus = false })
end

--- Toggle the listener pane for the attended aria.
function M.toggle_listener()
  local win = win_of(listener.buf)
  if win then
    vim.api.nvim_win_close(win, false)
    return
  end
  M.listen(nil, { focus = true })
end

--- Open the transcript pager for an aria in its own tab.
--- Runs `listen` and then presses Ctrl-T for you.
--- @param id? string
function M.transcript(id)
  local figaro = require("figaro")
  id = id or figaro.attended()
  if not id then
    vim.notify("figaro: no aria attended -- <leader>Ff to pick one", vim.log.levels.ERROR)
    return
  end
  vim.cmd("tabnew")
  local _, job = spawn(id, "transcript")
  vim.cmd("startinsert")
  -- listen has to connect before it will honour a keypress; 0x14 is Ctrl-T.
  vim.defer_fn(function()
    if alive(job) then pcall(vim.api.nvim_chan_send, job, "\20") end
  end, figaro.config.pane.transcript_delay_ms or 1500)
end

return M
