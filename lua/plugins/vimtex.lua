-- vimtex: the LaTeX layer — compile-on-write via latexmk, forward/inverse
-- search into a PDF viewer, and the text objects/motions that make editing
-- TeX bearable ("cse" change surrounding environment, "dsm" delete surrounding
-- math, "]]" next section, and so on). Everything hangs off <localleader>,
-- which is "\" here (see config/lazy.lua): \ll toggles compilation, \lv jumps
-- the viewer to the cursor, \lc cleans aux files, \li shows the info panel.
--
-- NOT lazy-loaded, deliberately. vimtex is Vimscript and ships its own
-- ftdetect + ftplugin; the eager part is a few hundred lines that register
-- autocommands and nothing else (<1 ms). Loading it on `ft = "tex"` is the
-- classic mistake: vimtex's own ftdetect is what teaches Neovim to tell a
-- LaTeX .tex from a plain/Con.tex file in the first place, so gating the
-- plugin on the filetype it defines makes the first .tex of a session open
-- with the wrong (or no) filetype, and inverse search from the viewer — which
-- must work before any buffer exists — never registers. Upstream says so too.
--
-- All options are vim.g.vimtex_* and must be set *before* plugin/vimtex.vim
-- runs, hence `init` rather than `config`.
return {
	"lervag/vimtex",
	lazy = false,
	init = function()
		-- latexmk is the only compiler backend worth using: it works out the
		-- number of passes, reruns bibtex/biber when the .bbl is stale, and
		-- supports -pvc continuous mode, which is what \ll drives.
		vim.g.vimtex_compiler_method = "latexmk"
		vim.g.vimtex_compiler_latexmk = {
			-- Keep the build litter out of the source tree.
			aux_dir = "build",
			out_dir = "build",
			callback = 1,
			continuous = 1,
			options = {
				"-verbose",
				"-file-line-error", -- errors as file:line:, which the quickfix parser prefers
				"-synctex=1",       -- required for forward/inverse search
				"-interaction=nonstopmode",
			},
		}

		-- Viewer. zathura is the one with real SyncTeX support (forward search
		-- highlights the line, and clicking in the PDF jumps the editor back),
		-- but nothing TeX-related is installed on this machine yet — see the
		-- pacman line at the bottom of this file. Until zathura exists, fall
		-- back to the desktop handler so \lv opens *something* instead of
		-- erroring; general/xdg-open is one-way, no inverse search.
		vim.g.vimtex_view_method = vim.fn.executable("zathura") == 1 and "zathura" or "general"

		-- Quickfix. The default opens the window on every warning, and LaTeX
		-- emits warnings the way other compilers emit newlines. Only surface
		-- it when the build actually failed; \le opens it on demand.
		vim.g.vimtex_quickfix_mode = 2 -- open, but do not steal the cursor
		vim.g.vimtex_quickfix_open_on_warning = 0
		vim.g.vimtex_quickfix_ignore_filters = {
			"Underfull \\\\hbox",
			"Overfull \\\\hbox",
			"LaTeX Warning: .\\+ float specifier changed to",
			"Package hyperref Warning: Token not allowed in a PDF string",
		}

		-- Conceal: hide the markup for things that have a glyph ($\alpha$ ->
		-- α, \item -> •) but keep it visible on the line the cursor is on, so
		-- editing never fights the display. Requires `set conceallevel=2`,
		-- which the ftplugin below sets per-buffer rather than globally.
		vim.g.vimtex_syntax_conceal = {
			accents = 1,
			ligatures = 1,
			cites = 1,
			fancy = 1,
			greek = 1,
			math_bounds = 0, -- keep the $…$ delimiters; useful when writing
			math_symbols = 1,
			math_fracs = 1,
			math_super_sub = 1,
			sections = 0,
			styles = 1,
		}

		-- The bundled indentexpr disagrees with latexindent and with the
		-- 4-space rule in config/indent.lua; let the filetype/formatter own it.
		vim.g.vimtex_indent_enabled = 0

		-- vimtex ships a large snippet-ish imap set (`"` -> ``…'', etc.) that
		-- collides with autopair.nvim. Ours wins.
		vim.g.vimtex_imaps_enabled = 0

		-- No mappings for the toc/table-of-contents split beyond the defaults,
		-- but do let it close after jumping — it is a picker, not a sidebar.
		vim.g.vimtex_toc_config = { split_pos = "vert topleft", split_width = 40 }
	end,
	config = function()
		vim.api.nvim_create_autocmd("FileType", {
			group = vim.api.nvim_create_augroup("vimtex_local", { clear = true }),
			pattern = { "tex", "plaintex", "bib" },
			callback = function(args)
				vim.opt_local.conceallevel = 2
				-- Prose, not code: wrap on words and move by screen line.
				vim.opt_local.wrap = true
				vim.opt_local.linebreak = true
				vim.opt_local.spell = true
				vim.opt_local.spelllang = "en_us"
				vim.keymap.set(
					"n",
					"<localleader>lt",
					"<cmd>VimtexTocToggle<cr>",
					{ buffer = args.buf, desc = "VimTeX: table of contents" }
				)
			end,
		})
	end,
}

-- Toolchain (none of this is on the machine as of writing — vimtex is only the
-- editor half):
--
--   sudo pacman -S texlive-basic texlive-latex texlive-latexrecommended \
--                  texlive-bin texlive-binextra zathura zathura-pdf-mupdf
--
-- texlive-binextra is where latexmk and latexindent live; texlive-bin has
-- pdflatex/lualatex. For a fuller set, texlive-meta pulls everything (~5 GB).
-- If a language server is wanted on top (completion for \ref/\cite from the
-- project, rename-across-files), add "texlab" to ensure_installed in
-- plugins/lsp.lua — vimtex covers everything else on its own.
