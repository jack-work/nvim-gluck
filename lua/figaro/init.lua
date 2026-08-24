-- figaro.nvim -- attend an aria from nvim, message it, watch it stream.
--
-- Core module: process plumbing + the one piece of global state that matters,
-- the ATTENDED aria. Everything else (picker, panes) is layered on this.
--
-- Design notes worth keeping:
--   * All figaro calls go through vim.system with an ARGV LIST. Never a shell
--     string: a prompt containing backticks, quotes or newlines would otherwise
--     be mangled (or executed) on its way to the daemon.
--   * `figaro ls -j` takes no other flags -- it always dumps every node,
--     conversations plus null/outfit/form anchors. Scoping is done here.

local M = {}

M.config = {
  exe = nil,          -- resolved lazily; override to pin a path
  persist = true,     -- remember the attended aria across nvim restarts
  pane = {
    width = 88,       -- columns for the side listener pane
    position = "botright vsplit",
    transcript_delay_ms = 1500, -- how long to let listen connect before Ctrl-T
  },
  open_pane_on_send = true, -- ensure a listener pane exists before sending
}

-- ---------------------------------------------------------------- state ----

local state = {
  id = nil,   -- attended aria id
  rec = nil,  -- last known record for it
}

local function state_file()
  return vim.fs.joinpath(vim.fn.stdpath("state"), "figaro-attend.json")
end

local function persist()
  if not M.config.persist then return end
  local ok, encoded = pcall(vim.json.encode, { id = state.id, mantra = state.rec and state.rec.mantra })
  if ok then pcall(vim.fn.writefile, { encoded }, state_file()) end
end

local function restore()
  if not M.config.persist then return end
  local f = state_file()
  if vim.fn.filereadable(f) == 0 then return end
  local ok, lines = pcall(vim.fn.readfile, f)
  if not ok or not lines[1] then return end
  local decoded
  ok, decoded = pcall(vim.json.decode, lines[1])
  if ok and type(decoded) == "table" and decoded.id then
    state.id = decoded.id
    state.rec = { id = decoded.id, mantra = decoded.mantra }
    vim.g.figaro_aria = decoded.id
  end
end

-- --------------------------------------------------------------- binary ----

--- Absolute path to the figaro binary.
--- @return string
function M.exe()
  if M.config.exe then return M.config.exe end
  local found = vim.fn.exepath("figaro")
  if found == "" then
    -- LINUX PORT: the Windows fallback was USERPROFILE/go/bin/figaro.exe.
    -- On this box figaro is at ~/.nix-profile/bin/figaro; try the usual spots.
    for _, candidate in ipairs({
      "~/.nix-profile/bin/figaro",
      "~/go/bin/figaro",
      "/usr/local/bin/figaro",
    }) do
      local p = vim.fn.expand(candidate)
      if vim.fn.executable(p) == 1 then
        found = p
        break
      end
    end
    if found == "" then found = "figaro" end
  end
  M.config.exe = found
  return found
end

--- Run figaro synchronously. Returns stdout on success, nil + stderr on failure.
--- @param args string[]
--- @return string|nil, string|nil
local function run(args)
  local cmd = { M.exe() }
  vim.list_extend(cmd, args)
  local res = vim.system(cmd, { text = true }):wait()
  if res.code ~= 0 then
    return nil, (res.stderr ~= "" and res.stderr or res.stdout) or ("exit " .. res.code)
  end
  return res.stdout, nil
end

-- ----------------------------------------------------------------- list ----

--- List arias.
--- @param scope? "home"|"global"  home = conversations only (default);
---                                global = plus null/outfit/form anchors.
--- @return table[] records
function M.list(scope)
  local out, err = run({ "ls", "-j" })
  if not out then
    error("figaro ls -j failed: " .. tostring(err))
  end
  local ok, data = pcall(vim.json.decode, out)
  if not ok or type(data) ~= "table" then
    error("figaro ls -j returned unparseable JSON")
  end
  if scope == "global" then return data end

  local convos = {}
  for _, r in ipairs(data) do
    if r.kind == "conversation" then table.insert(convos, r) end
  end
  return convos
end

--- Fetch one aria's record (status -j).
--- @param id string
--- @return table|nil
function M.status(id)
  local out = run({ "status", "--id", id, "-j" })
  if not out then return nil end
  local ok, data = pcall(vim.json.decode, out)
  return ok and data or nil
end

-- ----------------------------------------------------------- attendance ----

--- The attended aria id, or nil.
--- @return string|nil
function M.attended()
  return state.id
end

--- The last known record of the attended aria.
--- @return table|nil
function M.attended_record()
  return state.rec
end

--- Attend an aria. This is nvim-global: panes, sends and the statusline
--- all read it. Fires User FigaroAttend.
--- @param id string
--- @param rec? table  record from list(), if you already have it
function M.attend(id, rec)
  if not id or id == "" then return end
  state.id = id
  state.rec = rec or M.status(id) or { id = id }
  vim.g.figaro_aria = id
  vim.g.figaro_mantra = state.rec.mantra or ""
  persist()

  -- If a listener pane is open, re-point it at the newly attended aria so the
  -- pane and the editor never disagree about who we are talking to.
  local term = require("figaro.term")
  if term.listener_open() then term.listen(id, { focus = false }) end

  vim.api.nvim_exec_autocmds("User", { pattern = "FigaroAttend", data = { id = id } })
  vim.notify(("figaro: attending %s  %s"):format(id, M.short(state.rec.mantra or "", 60)),
    vim.log.levels.INFO)
end

--- Clear attendance.
function M.detach()
  state.id, state.rec = nil, nil
  vim.g.figaro_aria, vim.g.figaro_mantra = nil, nil
  persist()
  vim.notify("figaro: detached", vim.log.levels.INFO)
end

--- Statusline component: "󰭹 e97a15af" or "" when detached.
--- @return string
function M.statusline()
  if not state.id then return "" end
  return "󰭹 " .. state.id
end

-- ----------------------------------------------------------------- send ----

--- Truncate on CHARACTER boundaries (mantras carry em-dashes and box glyphs).
--- @param s string
--- @param n integer
--- @return string
function M.short(s, n)
  s = (s or ""):gsub("[\t\r\n]", " ")
  if vim.fn.strchars(s) <= n then return s end
  return vim.fn.strcharpart(s, 0, n - 1) .. "…"
end

--- Send a prompt to the attended aria, fire-and-forget (`send -f`).
--- The daemon keeps working; the reply shows up in the listener pane.
--- @param msg string
--- @param opts? { id?: string, quiet?: boolean, pane?: boolean }
function M.send(msg, opts)
  opts = opts or {}
  local id = opts.id or state.id
  if not id then
    vim.notify("figaro: no aria attended -- <leader>Ff to pick one", vim.log.levels.ERROR)
    return
  end
  if not msg or msg:match("^%s*$") then return end

  local bytes = #msg
  if bytes > 30000 then
    vim.notify(("figaro: %d-byte prompt is near the Windows argv limit; "):format(bytes)
      .. "consider writing it to a file and sending the path", vim.log.levels.WARN)
  end

  -- Open the pane FIRST: `listen` catches up to the committed cursor, but
  -- watching the turn from its first frame is the whole point.
  if opts.pane ~= false and M.config.open_pane_on_send then
    require("figaro.term").ensure_listener(id)
  end

  vim.system({ M.exe(), "send", "-f", "--id", id, "--", msg }, { text = true },
    vim.schedule_wrap(function(res)
      if res.code ~= 0 then
        vim.notify("figaro send failed: " .. ((res.stderr ~= "" and res.stderr) or res.stdout or ""),
          vim.log.levels.ERROR)
      elseif not opts.quiet then
        vim.notify(("figaro → %s: %s"):format(id, M.short(msg, 60)), vim.log.levels.INFO)
      end
    end))
end

--- Prompt for a one-line message and send it.
--- @param opts? table forwarded to send()
function M.prompt(opts)
  local id = (opts and opts.id) or state.id
  if not id then
    vim.notify("figaro: no aria attended -- <leader>Ff to pick one", vim.log.levels.ERROR)
    return
  end
  vim.ui.input({ prompt = ("figaro → %s: "):format(id) }, function(input)
    if input then M.send(input, opts) end
  end)
end

--- Current visual selection as a string.
--- @return string
function M.visual_selection()
  local mode = vim.fn.mode()
  if mode == "v" or mode == "V" or mode == "\22" then
    vim.cmd('noautocmd normal! "vy')
  else
    vim.cmd('noautocmd normal! gv"vy')
  end
  return vim.fn.getreg("v") or ""
end

--- Send the visual selection, optionally with a prefix note typed at a prompt.
function M.send_selection()
  local sel = M.visual_selection()
  if sel == "" then return end
  local file = vim.fn.expand("%:.")
  vim.ui.input({ prompt = "figaro → note (empty = selection only): " }, function(note)
    if note == nil then return end
    local body = sel
    if note ~= "" then
      body = ("%s\n\n--- %s ---\n%s"):format(note, file ~= "" and file or "selection", sel)
    end
    M.send(body)
  end)
end

--- Open a scratch buffer to compose a multi-line prompt.
--- <C-s> (or :w) sends and closes; q in normal mode aborts.
function M.compose()
  local id = state.id
  if not id then
    vim.notify("figaro: no aria attended -- <leader>Ff to pick one", vim.log.levels.ERROR)
    return
  end
  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].buftype = "acwrite"
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].filetype = "markdown"
  vim.api.nvim_buf_set_name(buf, "figaro://compose/" .. id)

  vim.cmd("botright 12split")
  vim.api.nvim_win_set_buf(0, buf)
  vim.wo.winbar = ("figaro → %s   <C-s> or :w = send · q = abort"):format(id)

  local function submit()
    local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
    local msg = table.concat(lines, "\n")
    vim.bo[buf].modified = false
    vim.api.nvim_buf_delete(buf, { force = true })
    M.send(msg, { id = id })
  end

  vim.keymap.set({ "n", "i" }, "<C-s>", submit, { buffer = buf, desc = "figaro: send" })
  vim.keymap.set("n", "q", function()
    vim.bo[buf].modified = false
    vim.api.nvim_buf_delete(buf, { force = true })
  end, { buffer = buf, desc = "figaro: abort" })
  vim.api.nvim_create_autocmd("BufWriteCmd", { buffer = buf, callback = submit })

  vim.cmd("startinsert")
end

-- ---------------------------------------------------------------- setup ----

function M.setup(opts)
  M.config = vim.tbl_deep_extend("force", M.config, opts or {})
  restore()

  local cmd = vim.api.nvim_create_user_command
  cmd("Figaro", function() require("figaro.picker").pick({ scope = "home" }) end,
    { desc = "figaro: aria picker (ls)" })
  cmd("FigaroGlobal", function() require("figaro.picker").pick({ scope = "global" }) end,
    { desc = "figaro: aria picker (ls -g)" })
  cmd("FigaroAttend", function(a) M.attend(a.args) end,
    { nargs = 1, desc = "figaro: attend an aria by id" })
  cmd("FigaroDetach", M.detach, { desc = "figaro: clear attendance" })
  cmd("FigaroSend", function(a)
    if a.args ~= "" then M.send(a.args) else M.prompt() end
  end, { nargs = "*", desc = "figaro: send -f to the attended aria" })
  cmd("FigaroCompose", M.compose, { desc = "figaro: compose a multi-line prompt" })
  cmd("FigaroListen", function() require("figaro.term").toggle_listener() end,
    { desc = "figaro: toggle the listener pane" })
  cmd("FigaroTranscript", function() require("figaro.term").transcript() end,
    { desc = "figaro: transcript pager in a new tab" })
  cmd("FigaroWho", function()
    if not state.id then
      vim.notify("figaro: detached", vim.log.levels.INFO)
      return
    end
    local rec = M.status(state.id) or state.rec
    state.rec = rec
    vim.notify(("figaro %s [%s] %s\n%s"):format(
      rec.id or state.id, rec.state or "?", rec.model or "", rec.mantra or ""), vim.log.levels.INFO)
  end, { desc = "figaro: who am I attending" })
end

return M
