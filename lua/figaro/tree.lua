-- Rebuild figaro's `ls` tree from the flat `ls -j` dump.
--
-- Every node carries `parent`; a node whose parent is not in the set is a root.
-- In "home" scope the parents of top-level conversations are outfit/form
-- anchors that were filtered out, so those conversations become roots -- which
-- is exactly what `figaro ls -H` draws. In "global" scope the null anchor is
-- the single root and the whole forest hangs off it, like `figaro ls -g`.

local M = {}

--- @param ms integer|nil unix milliseconds
--- @return string
function M.age(ms)
  if not ms or ms == 0 then return "-" end
  local secs = os.time() - math.floor(ms / 1000)
  if secs < 0 then secs = 0 end
  if secs < 60 then return secs .. "s" end
  if secs < 3600 then return math.floor(secs / 60) .. "m" end
  if secs < 86400 then return math.floor(secs / 3600) .. "h" end
  return math.floor(secs / 86400) .. "d"
end

--- Context tokens, compact.
--- @param r table
--- @return string
function M.ctx(r)
  local n = r.context_tokens or 0
  if n == 0 then return "" end
  local approx = (r.context_exact == false) and "~" or ""
  if n >= 1000000 then return ("%s%.1fm"):format(approx, n / 1e6) end
  if n >= 1000 then return ("%s%dk"):format(approx, math.floor(n / 1000)) end
  return approx .. tostring(n)
end

--- Home-relative, tail-truncated cwd.
--- @param cwd string|nil
--- @return string
function M.cwd(cwd)
  if not cwd or cwd == "" then return "" end
  local s = cwd:gsub("\\", "/")
  local home = (vim.env.USERPROFILE or vim.env.HOME or ""):gsub("\\", "/")
  if home ~= "" and s:sub(1, #home) == home then s = "~" .. s:sub(#home + 1) end
  if #s > 28 then s = "…" .. s:sub(-27) end
  return s
end

--- Glyph for an aria's run state.
--- @param r table
--- @param attended string|nil
--- @return string
function M.glyph(r, attended)
  if attended and r.id == attended then return "●" end
  if r.state == "active" then return "▸" end
  if r.state == "idle" then return "○" end
  if r.state == "form" then return "◇" end
  if r.state == "anchor" then return "◈" end
  return "·" -- dormant
end

--- Display label for any node kind.
--- @param r table
--- @return string
function M.label(r)
  if r.kind == "conversation" then
    local m = r.mantra
    if m and m ~= "" then return m end
    return "(no mantra)"
  end
  local name = r.name
  if name and name ~= "" then
    if r.target_aria and r.target_aria ~= "" then
      return ("%s  → %s"):format(name, r.target_aria)
    end
    return name
  end
  if r.target_aria and r.target_aria ~= "" then
    return ("role → %s"):format(r.target_aria)
  end
  return r.id
end

--- Build a display-ordered, prefixed flat list from records.
--- @param records table[]
--- @return { rec: table, prefix: string, depth: integer }[]
function M.build(records)
  local byid, children, roots = {}, {}, {}
  for _, r in ipairs(records) do byid[r.id] = r end
  for _, r in ipairs(records) do
    local p = r.parent
    if p and byid[p] and p ~= r.id then
      children[p] = children[p] or {}
      table.insert(children[p], r)
    else
      table.insert(roots, r)
    end
  end

  -- Recency of a subtree = newest activity anywhere inside it. Memoised: the
  -- naive recursion is quadratic on deep fork chains, and there are hundreds.
  local memo = {}
  local function recency(r)
    if memo[r.id] then return memo[r.id] end
    memo[r.id] = 0 -- cycle guard
    local t = math.max(r.last_active or 0, r.created_at or 0)
    for _, c in ipairs(children[r.id] or {}) do
      t = math.max(t, recency(c))
    end
    memo[r.id] = t
    return t
  end

  local function sort(list)
    table.sort(list, function(a, b)
      local ra, rb = recency(a), recency(b)
      if ra ~= rb then return ra > rb end
      return a.id < b.id
    end)
  end

  sort(roots)

  local out = {}
  local function walk(node, prefix, is_last, depth)
    local branch = ""
    if depth > 0 then
      branch = prefix .. (is_last and "└─" or "├─")
    end
    table.insert(out, { rec = node, prefix = branch, depth = depth })
    local kids = children[node.id]
    if not kids then return end
    sort(kids)
    local child_prefix = depth > 0 and (prefix .. (is_last and "  " or "│ ")) or ""
    for i, kid in ipairs(kids) do
      walk(kid, child_prefix, i == #kids, depth + 1)
    end
  end

  for _, root in ipairs(roots) do
    walk(root, "", true, 0)
  end
  return out
end

return M
