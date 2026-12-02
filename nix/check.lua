local failures = {}
local function fail(msg)
	table.insert(failures, msg)
end

local ok, err = pcall(function()
	local nix = require("config.nix")
	if not nix.active then
		fail("nix info plugin not loaded")
	end

	for _, p in ipairs(require("lazy").plugins()) do
		local enabled = p.cond == nil or p.cond == true or (type(p.cond) == "function" and p.cond(p))
		if enabled and not p.dir:match("^/nix/store/") and not p.virtual then
			fail("plugin " .. p.name .. " not from the store: " .. p.dir)
		elseif enabled and not p.virtual and vim.fn.isdirectory(p.dir) == 0 then
			fail("plugin " .. p.name .. " missing: " .. p.dir)
		end
	end

	require("lazy").load({ plugins = { "blink.cmp", "LuaSnip", "nvim-treesitter", "nvim-lspconfig", "conform.nvim", "rustaceanvim" } })

	local blink_ok, blink_err = pcall(function()
		require("blink.cmp.fuzzy").set_implementation("rust")
	end)
	if not blink_ok then
		fail("blink.cmp rust fuzzy matcher: " .. tostring(blink_err))
	end

	if not require("luasnip.util.jsregexp") then
		fail("luasnip without jsregexp")
	end

	for _, lang in ipairs({ "lua", "nix", "go", "rust", "python", "bash", "zig", "markdown", "tsx", "kulala_http" }) do
		if not pcall(vim.treesitter.language.add, lang) then
			fail("treesitter parser " .. lang)
		end
		if lang ~= "kulala_http" and not vim.treesitter.query.get(lang, "highlights") then
			fail("treesitter highlights " .. lang)
		end
	end

	for _, server in ipairs(nix.get({}, "info", "lsp_servers")) do
		local cmd = vim.lsp.config[server] and vim.lsp.config[server].cmd
		if type(cmd) == "table" and vim.fn.executable(cmd[1]) == 0 then
			fail("lsp " .. server .. " binary " .. cmd[1])
		end
	end

	for _, bin in ipairs({ "nixd", "rust-analyzer", "stylua", "ruff", "nixfmt", "shfmt", "prettierd", "rg", "fd" }) do
		if vim.fn.executable(bin) == 0 then
			fail("executable " .. bin)
		end
	end

	local errors = vim.tbl_filter(function(m)
		return m:match("E%d+:") or m:match("Error")
	end, vim.split(vim.api.nvim_exec2("messages", { output = true }).output, "\n"))
	for _, m in ipairs(errors) do
		fail("message: " .. m)
	end
end)
if not ok then
	fail("check raised: " .. tostring(err))
end

if #failures > 0 then
	io.stderr:write(table.concat(failures, "\n") .. "\n")
	vim.cmd("cquit 1")
end
io.stdout:write("ok\n")
vim.cmd("qall!")
