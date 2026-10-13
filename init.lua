---@diagnostic disable: undefined-field, undefined-global: vim
-- Ported from the Windows config (jack-work/neovim-configuration-windows).
-- Linux/NixOS-WSL adaptations are marked LINUX: throughout.
vim.loader.enable()

require("config.lazy")

--------------------------------------------------------------------------------
-- Options
--------------------------------------------------------------------------------

vim.wo.number = true
vim.wo.relativenumber = true
vim.wo.wrap = false

vim.opt.tabstop = 2      -- Width of tab character
vim.opt.softtabstop = 2  -- Fine tunes amount of whitespace
vim.opt.shiftwidth = 2   -- Width of indentation
vim.opt.expandtab = true -- Convert tabs to spaces

vim.opt.smartcase = true
vim.opt.ignorecase = true
vim.opt.cursorline = true

-- LINUX: the Windows config gets the system clipboard for free; here it needs
-- unnamedplus AND an explicit provider.
vim.opt.clipboard = "unnamedplus"

-- WHY g:clipboard IS PINNED RATHER THAN AUTODETECTED.
--
-- WSLg sets WAYLAND_DISPLAY and the nvim wrapper carries wl-clipboard, so
-- nvim's autodetection picks wl-copy -- and then every single copy fails with:
--
--     clipboard: error invoking wl-copy: This seat has no keyboard
--
-- Wayland ties clipboard ownership to keyboard focus, and WSLg's seat exposes
-- no keyboard to a process running in a terminal rather than as a WSLg GUI app.
-- So the autodetected provider is not merely slow here, it CANNOT work. The
-- failure is also easy to misread: `:lua vim.fn.setreg('+', x)` followed by
-- getreg('+') round-trips fine, because that never leaves nvim's own register.
--
-- Windows interop is enabled and /mnt/c/.../clip.exe exists, so route through
-- Windows instead. win32yank is preferred when present (one fast binary, both
-- directions); otherwise clip.exe copies and PowerShell pastes.
if vim.fn.has("wsl") == 1 then
  -- MEASURED ON THIS BOX, steady state over 10 runs after a warm-up:
  --   powershell Get-Clipboard   684 ms   <- the old paste path, brutal
  --   win32yank -o               220 ms   <- the new one
  --   clip.exe                   101 ms   <- old copy path, BUT SEE BELOW
  --   OSC 52 copy                  0 ms   <- no process spawned at all
  --
  -- clip.exe is NOT used even though it is the fastest of the three, because
  -- it does not round-trip correctly with win32yank: writing "x\n" with
  -- clip.exe and reading it back yielded U+0A78, i.e. the bytes 0x78 0x0A
  -- reinterpreted as UTF-16LE. win32yank paired with itself is byte-correct.
  -- A fast clipboard that corrupts non-ASCII is not a fast clipboard.
  --
  -- OSC 52 would make copy free, and Windows Terminal is set (WT_SESSION), so
  -- it very likely works. It is NOT the default because it cannot be verified
  -- without a real terminal: the escape sequence goes to the terminal
  -- emulator, so any headless or script-driven test silently proves nothing.
  -- To try it, set this to true, restart nvim, yank a line, and paste it into
  -- a Windows app. If it lands, keep it -- copy becomes free. If not, set it
  -- back. Inside tmux it also needs `set -g set-clipboard on`.
  --
  -- OVER SSH, OSC 52 IS NOT AN OPTIMISATION, IT IS THE ONLY THING THAT WORKS.
  -- win32yank runs on THIS box through Windows interop, so it reads and writes
  -- the clipboard of the machine nvim is running on. Sitting at that machine
  -- that is the right clipboard. Connected from a laptop over ssh it is the
  -- WRONG ONE: a yank lands in the devbox's clipboard, nothing visibly fails,
  -- and the text never reaches the laptop you are trying to paste into. That
  -- is the "copy does not work" symptom, and it is not a broken clipboard --
  -- it is a clipboard on the wrong computer. OSC 52 escapes travel back up the
  -- ssh stream to the terminal emulator that is actually in front of you, so
  -- they land on the laptop. Hence: ssh implies OSC 52, unconditionally.
  local over_ssh = (vim.env.SSH_TTY or vim.env.SSH_CONNECTION) ~= nil
  local use_osc52_copy = over_ssh

  local yank = vim.fn.exepath("win32yank.exe")
  if yank ~= "" then
    local copy_cmd, paste_cmd
    paste_cmd = { yank, "-o", "--lf" }

    if use_osc52_copy then
      local ok, osc52 = pcall(require, "vim.ui.clipboard.osc52")
      if ok then copy_cmd = osc52.copy("+") end
    end
    copy_cmd = copy_cmd or { yank, "-i", "--crlf" }

    -- PASTE OVER SSH IS DELIBERATELY NOT win32yank, for the same reason copy
    -- is not: it would serve the devbox's clipboard. There is no remote paste
    -- to replace it with -- OSC 52 *reads* are a documented security hazard
    -- (any process writing to your tty could exfiltrate the clipboard) and
    -- Windows Terminal does not answer them, so osc52.paste would simply hang.
    -- So "+p and "*p return nvim's own register, which is what you want for
    -- text yanked inside nvim, and pasting FROM the laptop is the terminal's
    -- job: Ctrl+Shift+V. nvim 0.11 handles bracketed paste natively, so that
    -- arrives correctly indented in insert mode without :set paste.
    if over_ssh then
      paste_cmd = function()
        return vim.split(vim.fn.getreg('"'), "\n", { plain = true })
      end
    end

    vim.g.clipboard = {
      name = use_osc52_copy and "ssh-osc52-copy/register-paste" or "wsl-win32yank",
      copy = { ["+"] = copy_cmd, ["*"] = copy_cmd },
      paste = { ["+"] = paste_cmd, ["*"] = paste_cmd },
      -- Deliberately 0. Caching would make paste instant, but nvim would then
      -- serve its own stale value after you copy something in Windows --
      -- trading a correctness bug for latency. win32yank is the latency fix.
      cache_enabled = 0,
    }
  end
  -- If win32yank is absent (nix generation not switched yet), fall through to
  -- nvim's autodetection rather than wiring a path known to be broken here:
  -- autodetect picks wl-copy, which fails loudly with "This seat has no
  -- keyboard" instead of silently corrupting the clipboard.
end

vim.opt.termguicolors = true
vim.env.COLORTERM = "truecolor"
vim.o.ambiwidth = "single"

vim.g.netrw_bufsettings = "noma nomod nu nowrap ro nobl"

-- Project-local config: source .nvim.lua from the directory nvim was started
-- in. tree-bear already sources a repo's .nvim.lua, but ONLY for worktrees of a
-- BARE repo -- a plain clone (aether, for instance) gets nothing from it. exrc
-- covers the plain-clone case.
--
-- This is guarded by vim.secure: the first time a given .nvim.lua is seen you
-- are asked whether to trust it, and the answer is remembered per file hash. A
-- file that changes is re-prompted. So this is not "execute arbitrary code from
-- any directory you cd into".
vim.o.exrc = true

-- LINUX: the Windows config repoints &shell at pwsh here.
--
-- We deliberately do NOT let &shell be fish. This box's login shell IS fish, and
-- nvim defaults &shell to $SHELL, so without this line &shell comes out as
-- /run/current-system/sw/bin/fish. fish is not POSIX, and everything that shells
-- out (:!, :grep, fugitive, plugin build steps, conform's formatters) assumes
-- POSIX syntax. So bash is pinned as the scripting shell; fish is used only for
-- interactive terminal buffers, which lua/plugins/term.lua handles.
local bash = vim.fn.exepath("bash")
if bash ~= "" then
  vim.o.shell = bash
end

--------------------------------------------------------------------------------
-- Autocommands
--------------------------------------------------------------------------------

vim.api.nvim_create_autocmd("FileType", {
  pattern = "markdown",
  callback = function()
    vim.opt_local.wrap = true
    vim.opt_local.linebreak = true
  end,
})

vim.api.nvim_create_autocmd("TermOpen", {
  callback = function()
    vim.opt_local.number = false
    vim.opt_local.relativenumber = false
    vim.opt_local.signcolumn = "no"
    vim.opt_local.foldcolumn = "0"
  end,
})

-- OSC 7: capture terminal cwd reported by the shell prompt.
-- Shell sends: ESC]7;file://hostname/path ESC\ ; stored in vim.b.osc7_dir so
-- lualine can show the terminal's real directory.
-- LINUX: the Windows version also rewrote /C:/path -> C:/path. Not needed here.
vim.api.nvim_create_autocmd("TermRequest", {
  callback = function(args)
    local payload = args.data and args.data.sequence or ""
    local dir = payload:match("^\027%]7;file://[^/]*(/.+)")
    if dir then
      vim.b[args.buf].osc7_dir = dir
    end
  end,
})

--------------------------------------------------------------------------------
-- Splits and windows
--------------------------------------------------------------------------------

-- C-h/j/k/l navigation and M-h/j/k/l resizing are owned by smart-splits
-- (lua/plugins/smart-splits.lua) so they fall through to tmux panes at the edge
-- of the nvim splits. That is the Linux analogue of the Windows psmux plugin.
-- C-A-<hjkl> MOVES the split itself, matching the Windows config.
vim.keymap.set("n", "<C-A-h>", "<C-w>H", { desc = "Move split left" })
vim.keymap.set("n", "<C-A-l>", "<C-w>L", { desc = "Move split right" })
vim.keymap.set("n", "<C-A-j>", "<C-w>J", { desc = "Move split down" })
vim.keymap.set("n", "<C-A-k>", "<C-w>K", { desc = "Move split up" })

vim.keymap.set({ "n", "v" }, "<leader>m", "<C-w>|<C-w>_", { desc = "Maximize split" })
vim.keymap.set("i", "<C-S-m>", "<esc><C-w>|<C-w>_i", { desc = "Maximize split (insert)" })

vim.keymap.set("n", "<leader>vsp", function()
  vim.cmd("vsplit " .. vim.fs.joinpath(vim.fn.expand("%:p:h"), vim.fn.expand("<cfile>")))
end, { noremap = true, desc = "Vsplit file under cursor" })

-- Open a file in a bottom split, hopping out of a nested nvim via nvr if needed.
local function open_in_bottom_split(file)
  if vim.env.NVIM_LISTEN_ADDRESS then
    vim.fn.system(string.format("nvr --remote-send '<C-\\><C-N>:split %s<CR>:wincmd J<CR>'", file))
  else
    vim.cmd("split " .. file)
    vim.cmd("wincmd J")
  end
end

vim.api.nvim_create_user_command("NvrBottomSplit", function(opts)
  open_in_bottom_split(opts.args)
end, { nargs = 1, complete = "file" })

vim.keymap.set("n", "<leader>bs", ":NvrBottomSplit ", { noremap = true, desc = "Open in bottom split" })

--------------------------------------------------------------------------------
-- LSP keymaps
--------------------------------------------------------------------------------

vim.keymap.set("n", "gd", vim.lsp.buf.definition, { desc = "Go to definition" })
vim.keymap.set("n", "gD", vim.lsp.buf.declaration, { desc = "Go to declaration" })
vim.keymap.set("n", "gi", vim.lsp.buf.implementation, { desc = "Go to implementation" })
vim.keymap.set("n", "K", vim.lsp.buf.hover, { desc = "Hover" })
vim.keymap.set("n", "gl", vim.diagnostic.open_float, { desc = "Line diagnostics" })
vim.keymap.set("n", "<leader>rn", vim.lsp.buf.rename, { desc = "Rename symbol" })
vim.keymap.set({ "n", "v" }, "<leader>fo", vim.lsp.buf.format, { desc = "Format (LSP)" })
vim.keymap.set({ "n", "v" }, "<leader>.", vim.lsp.buf.code_action, { desc = "Code action" })

-- fzf-lua backed LSP pickers
vim.keymap.set({ "n", "v" }, "gr", "<cmd>FzfLua lsp_references<CR>", { noremap = true, desc = "References" })
vim.keymap.set("n", "gs", "<cmd>FzfLua lsp_implementations<CR>", { desc = "Search implementations" })
vim.keymap.set("n", "<leader>ci", "<cmd>FzfLua lsp_incoming_calls<CR>", { desc = "Incoming calls" })
vim.keymap.set("n", "<leader>co", "<cmd>FzfLua lsp_outgoing_calls<CR>", { desc = "Outgoing calls" })
vim.keymap.set("n", "<leader>ds", "<cmd>FzfLua lsp_document_symbols<CR>", { desc = "Document symbols" })
vim.keymap.set("n", "<leader>ws", "<cmd>FzfLua lsp_workspace_symbols<CR>", { desc = "Workspace symbols" })

vim.keymap.set("n", "<leader>dq", vim.diagnostic.setqflist, { desc = "Diagnostics to quickfix" })

-- Severity-prioritised diagnostic jumps: errors before warnings before hints,
-- rather than whatever happens to be next in the buffer.
local severities = {
  vim.diagnostic.severity.ERROR,
  vim.diagnostic.severity.WARN,
  vim.diagnostic.severity.INFO,
  vim.diagnostic.severity.HINT,
}

vim.keymap.set("n", "]d", function()
  for _, severity in ipairs(severities) do
    if vim.diagnostic.get_next({ severity = severity }) then
      vim.diagnostic.jump({ count = 1, severity = severity })
      return
    end
  end
  vim.diagnostic.jump({ count = 1 })
end, { desc = "Next diagnostic (prioritized)" })

vim.keymap.set("n", "[d", function()
  for _, severity in ipairs(severities) do
    if vim.diagnostic.get_prev({ severity = severity }) then
      vim.diagnostic.jump({ count = -1, severity = severity })
      return
    end
  end
  vim.diagnostic.jump({ count = -1 })
end, { desc = "Previous diagnostic (prioritized)" })

--------------------------------------------------------------------------------
-- Editing, navigation, misc
--------------------------------------------------------------------------------

vim.keymap.set("n", "<leader><leader>", ":noh<CR>", { silent = true, desc = "Clear search highlighting" })
vim.keymap.set("t", "<esc><esc>", "<C-\\><C-n>", { desc = "Exit terminal mode" })

vim.keymap.set("n", "<leader>rr", ":so $MYVIMRC<CR>", { noremap = true, silent = true, desc = "Reload config" })
vim.keymap.set("n", "<leader>ev", ":e $MYVIMRC<CR>", { desc = "Edit config" })

vim.keymap.set("n", "<leader>cd", ":cd %:p:h<CR>", { desc = "cd to current file directory" })
vim.keymap.set("n", "<leader>c-", ":cd -<CR>", { desc = "cd to previous directory" })

vim.keymap.set({ "n", "v" }, "<leader>yp", ":let @+ = expand('%:p')<CR>",
  { desc = "Yank current file path to clipboard" })

vim.api.nvim_create_user_command("Timestamp", function()
  vim.api.nvim_put({ os.date("[%Y-%m-%d %H:%M:%S]") }, "", false, true)
end, {})

-- Kept from the old Linux config.
vim.keymap.set("n", "<leader>date", function()
  vim.api.nvim_put({ os.date() }, "l", true, true)
end, { desc = "Insert date" })

-- Generate a GUID into the clipboard.
math.randomseed(os.time() + os.clock() * 1000)

vim.api.nvim_create_user_command("GenGuid", function()
  local template = "xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx"
  local guid = template:gsub("[xy]", function(c)
    local v = (c == "x") and math.random(0, 0xf) or math.random(8, 0xb)
    return string.format("%x", v)
  end)

  vim.fn.setreg('"', guid)
  vim.fn.setreg("+", guid)
  vim.fn.setreg("*", guid)
  vim.notify("GUID copied: " .. guid)
end, {})

vim.keymap.set("n", "<leader>guid", ":GenGuid<CR>", { desc = "Generate GUID to clipboard" })

--------------------------------------------------------------------------------
-- Git
--------------------------------------------------------------------------------

-- Rebase the current branch onto a freshly pulled default branch.
vim.api.nvim_create_user_command("Bless", function()
  local main = vim.fn.system("git rev-parse --abbrev-ref origin/HEAD"):gsub("origin/", ""):gsub("\n", "")
  vim.cmd("Git stash --include-untracked")
  vim.cmd("Git checkout " .. main)
  vim.cmd("Git pull")
  vim.cmd("Git checkout -")
  vim.cmd("Git rebase " .. main)
end, {})

vim.keymap.set("n", "<leader>bl", ":Bless<CR>", { silent = true, desc = "Bless (rebase onto default)" })

-- LINUX: the Windows config had <leader>gu, which built an Azure DevOps URL for
-- the PowerApps-Client repo. Dropped here; snacks gitbrowse (<leader>gB) covers
-- the general case and works for GitHub, which is what this box uses.
