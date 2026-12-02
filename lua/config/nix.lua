local M = {}

local name = vim.g.nix_info_plugin_name
local ok, info = false, nil
if name then
	ok, info = pcall(require, name)
end

M.active = ok and info ~= nil

function M.get(default, ...)
	if not M.active then
		return default
	end
	return info(default, ...)
end

M.config_dir = M.get(vim.fn.stdpath("config"), "settings", "config_directory")

return M
