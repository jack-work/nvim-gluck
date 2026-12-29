local M = {}

local function root()
	return vim.fs.normalize(vim.env.CL_INSTANCE or "~/.captains-log")
end

local function parse_index(path, items)
	local dir, tag = vim.fs.dirname(path), nil
	for line in io.lines(path) do
		if line == "[[tag]]" then
			tag = {}
			items[#items + 1] = { dir = dir, tag = tag }
		elseif line:sub(1, 1) == "[" then
			tag = nil
		elseif tag then
			local key, raw = line:match('^([%w_]+) = (".*")%s*$')
			if key then
				local ok, value = pcall(vim.json.decode, raw)
				tag[key] = ok and value or raw:sub(2, -2)
			elseif line:match("^stale = true") then
				tag.stale = true
			end
		end
	end
end

function M.items(dir)
	local found = {}
	for name, kind in vim.fs.dir(dir, { depth = 8, skip = function(d) return vim.fs.basename(d) ~= ".git" end }) do
		if kind == "file" and vim.fs.basename(name) == ".index.toml" then
			parse_index(dir .. "/" .. name, found)
		end
	end
	local items = {}
	for _, f in ipairs(found) do
		local t = f.tag
		if t.path and t.handle then
			local file = vim.fs.normalize(f.dir .. "/" .. t.path)
			local first, last = (t.lines or ""):match("^(%d+)%-?(%d*)$")
			items[#items + 1] = {
				file = file,
				where = file:sub(#dir + 2),
				pos = first and { tonumber(first), 0 } or nil,
				end_pos = first and { tonumber(last ~= "" and last or first), 0 } or nil,
				handle = t.handle,
				kind = t.kind or "",
				note = t.note or "",
				stale = t.stale,
				at = t.tagged_at or "",
				text = table.concat({ t.handle, t.kind or "", t.note or "", t.path }, " "),
			}
		end
	end
	table.sort(items, function(a, b)
		if a.at ~= b.at then
			return a.at > b.at
		end
		return a.text < b.text
	end)
	return items
end

function M.pattern(text)
	local words = {}
	for word in (text or ""):gsub("[:|]", " "):gmatch("%S+") do
		word = word:gsub("^[!'^\"`(%[{<*]+", ""):gsub("['$\"`)%]}>.,;!?*]+$", "")
		if word ~= "" then
			words[#words + 1] = word
		end
	end
	return table.concat(words, " ")
end

local function format(item)
	return {
		{ item.handle, "SnacksPickerLabel" },
		{ "  " },
		{ item.kind, "SnacksPickerComment" },
		{ item.stale and " stale" or "", "DiagnosticWarn" },
		{ "  " },
		{ item.note ~= "" and item.note or item.where },
	}
end

function M.open(text)
	local dir = root()
	local items = M.items(dir)
	if #items == 0 then
		vim.notify("no index files under " .. dir, vim.log.levels.WARN)
		return
	end
	Snacks.picker.pick({
		source = "captains_log",
		title = "Captain's log",
		items = items,
		pattern = M.pattern(text),
		format = format,
		preview = "file",
		confirm = "jump",
		sort = { fields = { "score:desc", "idx" } },
		actions = {
			full_text = function(picker)
				local typed = picker.input:get()
				picker:close()
				Snacks.picker.grep({ cwd = dir, search = typed, title = "Captain's log, full text" })
			end,
		},
		win = { input = { keys = { ["<c-g>"] = { "full_text", mode = { "n", "i" } } } } },
	})
end

function M.setup()
	vim.api.nvim_create_user_command("LogFind", function(cmd)
		M.open(cmd.args ~= "" and cmd.args or vim.env.FIGARO_SELECTION)
	end, { nargs = "*", desc = "Search the captain's log index" })
end

return M
