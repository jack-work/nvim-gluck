local nix = require("config.nix")
local nix_plugins = nix.get(nil, "info", "lazy_plugins")

-- Bootstrap lazy.nvim
local lazypath = nix_plugins and nix_plugins["lazy.nvim"] or vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not nix_plugins and not (vim.uv or vim.loop).fs_stat(lazypath) then
	local lazyrepo = "https://github.com/folke/lazy.nvim.git"
	local out = vim.fn.system({ "git", "clone", "--filter=blob:none", "--branch=stable", lazyrepo, lazypath })
	if vim.v.shell_error ~= 0 then
		vim.api.nvim_echo({
			{ "Failed to clone lazy.nvim:\n", "ErrorMsg" },
			{ out,                            "WarningMsg" },
			{ "\nPress any key to exit..." },
		}, true, {})
		vim.fn.getchar()
		os.exit(1)
	end
end
vim.opt.rtp:prepend(lazypath)

-- Make sure to setup `mapleader` and `maplocalleader` before
-- loading lazy.nvim so that mappings are correct.
-- This is also a good place to setup other settings (vim.opt)
vim.g.mapleader = " "
vim.g.maplocalleader = "\\"

local opts = {
	spec = {
		-- import your plugins
		{ import = "plugins" },
	},
	-- Configure any other settings here. See the documentation for more details.
	-- colorscheme that will be used when installing plugins.
	install = { colorscheme = { "habamax" } },
	-- automatically check for plugin updates
	checker = { enabled = true },
}

if nix_plugins then
	local missing = vim.fn.stdpath("data") .. "/nix-missing/"
	opts = vim.tbl_deep_extend("force", opts, {
		dev = {
			path = function(plugin)
				return nix_plugins[plugin.name] or missing .. plugin.name
			end,
			patterns = { "" },
			fallback = false,
		},
		install = { missing = false },
		checker = { enabled = false },
		change_detection = { enabled = false },
		rocks = { enabled = false },
		lockfile = vim.fn.stdpath("state") .. "/nix-lazy-lock.json",
		performance = {
			reset_packpath = false,
			rtp = { reset = false },
		},
	})
end

require("lazy").setup(opts)
