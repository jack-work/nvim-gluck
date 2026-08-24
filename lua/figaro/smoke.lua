-- Smoke test for figaro.nvim. Run it after touching lua/figaro/:
--
--   nvim --headless -c "luafile $env:LOCALAPPDATA/nvim/lua/figaro/smoke.lua" -c "qa!"
--
-- It talks to the real daemon (read-only: ls/status) and never sends a prompt.
-- Set FIGARO_SMOKE_PANE=<aria-id> to also bring up a listener pane for that
-- aria; note that a headless terminal buffer renders blank, so the pane check
-- only asserts the job is alive, not its contents.

local failed = false
local function check(name, cond, extra)
  print((cond and "PASS  " or "FAIL  ") .. name .. (extra and extra ~= "" and ("  " .. extra) or ""))
  if not cond then failed = true end
end

local figaro = require("figaro")
figaro.setup({ persist = false })
local tree = require("figaro.tree")

-- ---- binary -------------------------------------------------------------
local exe = figaro.exe()
check("figaro binary is executable", vim.fn.executable(exe) == 1, exe)

-- ---- listing ------------------------------------------------------------
local home = figaro.list("home")
check("ls home is non-empty", #home > 0, "#" .. #home)
local only_convos = true
for _, r in ipairs(home) do if r.kind ~= "conversation" then only_convos = false end end
check("ls home holds conversations only", only_convos)

local global = figaro.list("global")
check("ls -g is a superset of home", #global > #home, ("%d > %d"):format(#global, #home))

-- ---- tree ---------------------------------------------------------------
local hn, gn = tree.build(home), tree.build(global)
check("tree keeps every home record", #hn == #home, ("%d/%d"):format(#hn, #home))
check("tree keeps every global record", #gn == #global, ("%d/%d"):format(#gn, #global))

local roots = 0
for _, n in ipairs(gn) do if n.depth == 0 then roots = roots + 1 end end
check("global tree has exactly one root (the null anchor)", roots == 1, "roots=" .. roots)

local labelled = true
for _, n in ipairs(gn) do
  if type(tree.label(n.rec)) ~= "string" or tree.label(n.rec) == "" then labelled = false end
end
check("every node renders a label", labelled)

-- ---- attendance ---------------------------------------------------------
check("statusline is empty when detached", figaro.statusline() == "")
figaro.attend(home[1].id, home[1])
check("attend sets module state", figaro.attended() == home[1].id, figaro.attended())
check("attend sets vim.g.figaro_aria", vim.g.figaro_aria == home[1].id)
check("statusline names the aria", figaro.statusline():find(home[1].id, 1, true) ~= nil,
  figaro.statusline())
figaro.detach()
check("detach clears state", figaro.attended() == nil and vim.g.figaro_aria == nil)

-- ---- commands and keymaps ----------------------------------------------
local cmds = vim.api.nvim_get_commands({})
for _, name in ipairs({ "Figaro", "FigaroGlobal", "FigaroAttend", "FigaroDetach", "FigaroSend",
  "FigaroCompose", "FigaroListen", "FigaroTranscript", "FigaroWho" }) do
  check("command :" .. name, cmds[name] ~= nil)
end

local maps = {}
for _, m in ipairs(vim.api.nvim_get_keymap("n")) do maps[m.lhs] = m.desc or "" end
for _, m in ipairs(vim.api.nvim_get_keymap("v")) do maps[m.lhs .. "\1v"] = m.desc or "" end
local leader = vim.g.mapleader or "\\"
for _, key in ipairs({ "Ff", "Fg", "Fs", "FS", "Fl", "Fc", "Fw", "Fy", "Fd" }) do
  check("keymap " .. vim.fn.keytrans(leader .. key), maps[leader .. key] ~= nil, maps[leader .. key])
end
check("visual keymap " .. vim.fn.keytrans(leader .. "Fs"), maps[leader .. "Fs\1v"] ~= nil)

-- ---- statusline in lualine ---------------------------------------------
local ok_line, err = pcall(function() return require("lualine").statusline() end)
check("lualine renders with the figaro component", ok_line, ok_line and "" or tostring(err))

-- ---- optional pane ------------------------------------------------------
local pane_aria = vim.env.FIGARO_SMOKE_PANE
if pane_aria and pane_aria ~= "" then
  local term = require("figaro.term")
  figaro.attend(pane_aria)
  term.listen(pane_aria, { focus = true })
  vim.wait(4000, function() return false end, 250)
  check("listener pane is open", term.listener_open())
  local found
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_get_name(b):find("figaro://listen/" .. pane_aria, 1, true) then found = b end
  end
  check("listener buffer is a terminal", found ~= nil and vim.bo[found].buftype == "terminal")
end

print(failed and "RESULT: FAILURES" or "RESULT: ALL PASS")
