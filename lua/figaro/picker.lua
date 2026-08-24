-- fzf-lua picker over `figaro ls` (home) and `figaro ls -g` (global).
-- Enter sets nvim's global attendance; everything else in the plugin follows.

local M = {}

local tree = require("figaro.tree")

--- Display-width-aware left pad. `%-40s` counts BYTES, and mantras are full of
--- em-dashes and box-drawing glyphs, so the naive version misaligns the table.
--- @param s string
--- @param w integer
--- @return string
local function pad(s, w)
  local width = vim.fn.strdisplaywidth(s)
  if width >= w then return s end
  return s .. string.rep(" ", w - width)
end

--- Truncate to a display width.
local function clip(s, w)
  s = (s or ""):gsub("[\t\r\n]", " ")
  if vim.fn.strdisplaywidth(s) <= w then return s end
  local out = s
  while vim.fn.strdisplaywidth(out) > w - 1 and vim.fn.strchars(out) > 0 do
    out = vim.fn.strcharpart(out, 0, vim.fn.strchars(out) - 1)
  end
  return out .. "…"
end

local function format(node, attended, ansi)
  local r = node.rec
  local glyph = tree.glyph(r, attended)

  local color = ansi.grey
  if r.id == attended then
    color = ansi.magenta
  elseif r.state == "active" then
    color = ansi.green
  elseif r.state == "idle" then
    color = ansi.blue
  elseif r.kind ~= "conversation" then
    color = ansi.yellow
  end

  local label = node.prefix .. glyph .. " " .. tree.label(r)
  local msgs = r.message_count and r.message_count > 0 and tostring(r.message_count) or ""

  local display = table.concat({
    color(pad(clip(label, 58), 58)),
    ansi.yellow(pad(r.id, 10)),
    pad(tree.age(math.max(r.last_active or 0, r.created_at or 0)), 5),
    pad(msgs, 5),
    pad(tree.ctx(r), 6),
    ansi.grey(tree.cwd(r.cwd)),
  }, " ")

  return ("%s\t%s"):format(r.id, display)
end

--- Open the aria picker.
--- @param opts? { scope?: "home"|"global" }
function M.pick(opts)
  opts = opts or {}
  local scope = opts.scope or "home"
  local figaro = require("figaro")
  local fzf = require("fzf-lua")
  local ansi = fzf.utils.ansi_codes

  local ok, records = pcall(figaro.list, scope)
  if not ok then
    vim.notify(tostring(records), vim.log.levels.ERROR)
    return
  end

  local attended = figaro.attended()
  local nodes = tree.build(records)
  local entries, by_id = {}, {}
  for _, node in ipairs(nodes) do
    table.insert(entries, format(node, attended, ansi))
    by_id[node.rec.id] = node.rec
  end

  local function picked(selected)
    local line = selected and selected[1]
    if not line then return nil end
    local id = line:match("^([^\t]+)\t")
    return id and by_id[id] or nil
  end

  --- Roles/forms are not conversations: attend what they point AT.
  local function resolve(rec)
    if not rec then return nil end
    if rec.kind == "conversation" then return rec.id, rec end
    if rec.target_aria and rec.target_aria ~= "" then
      vim.notify(("figaro: %s is a role → attending %s"):format(rec.id, rec.target_aria),
        vim.log.levels.INFO)
      return rec.target_aria, nil
    end
    vim.notify(("figaro: %s is a %s, not a conversation"):format(rec.id, rec.kind or "node"),
      vim.log.levels.WARN)
    return nil
  end

  local header = table.concat({
    ansi.blue(scope == "global" and "ls -g" or "ls"),
    ("%d nodes"):format(#entries),
    attended and (ansi.magenta("● " .. attended)) or ansi.grey("detached"),
    ansi.grey("enter=attend  ctrl-t=attend+pane  ctrl-s=attend+send  ctrl-v=transcript  ctrl-g=scope  ctrl-y=yank  ctrl-r=reload"),
  }, "  ·  ")

  fzf.fzf_exec(entries, {
    prompt = (scope == "global" and "figaro -g> " or "figaro> "),
    fzf_opts = {
      ["--with-nth"]   = "2..",
      ["--delimiter"]  = "\t",
      ["--ansi"]       = true,
      ["--no-sort"]    = true,
      ["--header"]     = header,
      ["--info"]       = "inline",
    },
    actions = {
      ["default"] = function(selected)
        local id, rec = resolve(picked(selected))
        if id then figaro.attend(id, rec) end
      end,

      ["ctrl-t"] = function(selected)
        local id, rec = resolve(picked(selected))
        if id then
          figaro.attend(id, rec)
          require("figaro.term").listen(id, { focus = true })
        end
      end,

      ["ctrl-s"] = function(selected)
        local id, rec = resolve(picked(selected))
        if id then
          figaro.attend(id, rec)
          figaro.prompt()
        end
      end,

      ["ctrl-v"] = function(selected)
        local id = resolve(picked(selected))
        if id then require("figaro.term").transcript(id) end
      end,

      ["ctrl-y"] = function(selected)
        local id = selected and selected[1] and selected[1]:match("^([^\t]+)\t")
        if id then
          vim.fn.setreg("+", id)
          vim.notify("figaro: yanked " .. id, vim.log.levels.INFO)
        end
      end,

      ["ctrl-g"] = function()
        M.pick({ scope = scope == "global" and "home" or "global" })
      end,

      ["ctrl-r"] = function()
        M.pick(opts)
      end,
    },
  })
end

return M
