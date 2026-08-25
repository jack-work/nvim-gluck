---@diagnostic disable: undefined-field, undefined-global: vim
--
-- Treesitter. Ported from Windows, with the language list retargeted at what
-- this box actually edits.
--
-- Dropped from the Windows version: the custom `kusto` parser and the
-- kql/csl/kusto filetype mapping. That parser is built from source off a GitHub
-- clone and exists for Microsoft telemetry work that happens on the Windows
-- box. Nothing here reads Kusto; if that changes, the Windows config has it.
--
-- Added: python (the aether monorepo), rust, nix, toml, bash, markdown, json,
-- yaml, dockerfile.

return {
  "nvim-treesitter/nvim-treesitter",
  -- PIN TO master. The default branch is now `main`, a rewrite with a different
  -- API: it has no `nvim-treesitter.configs` module at all, so the
  -- `require("nvim-treesitter.configs").setup{...}` call below fails with
  -- "module 'nvim-treesitter.configs' not found" and the whole config block
  -- aborts (taking highlighting and the textobject motions with it).
  --
  -- master is the API this config -- and the Windows config it was ported from
  -- -- is written against. Pinning keeps the two boxes behaving identically.
  -- Migrating to main is a separate job: it needs
  -- require("nvim-treesitter").setup/install plus vim.treesitter.start() on a
  -- FileType autocmd, and a matching main-branch textobjects plugin.
  branch = "master",
  build = ":TSUpdate",
  event = { "BufReadPost", "BufNewFile" },
  cmd = { "TSUpdate", "TSInstall", "TSInstallSync", "TSInstallInfo", "TSModuleInfo", "TSBufToggle" },
  dependencies = {
    { "nvim-treesitter/nvim-treesitter-textobjects", branch = "master" },
  },
  config = function()
    require("nvim-treesitter.configs").setup({
      ensure_installed = {
        "bash",
        "c",
        "c_sharp",
        "dockerfile",
        "go",
        "gomod",
        "gosum",
        "gowork",
        "html",
        "javascript",
        "json",
        "jsonc",
        "lua",
        "luadoc",
        "markdown",
        "markdown_inline",
        "nix",
        "python",
        "query",
        "regex",
        "rust",
        "toml",
        "tsx",
        "typescript",
        "vim",
        "vimdoc",
        "yaml",
      },
      highlight = { enable = true },
      indent = { enable = true },
      incremental_selection = {
        enable = true,
        keymaps = {
          init_selection = "<C-space>",
          node_incremental = "<C-space>",
          scope_incremental = false,
          node_decremental = "<bs>",
        },
      },
      textobjects = {
        move = {
          enable = true,
          goto_next_start = { ["]f"] = "@function.outer", ["]c"] = "@class.outer" },
          goto_next_end = { ["]F"] = "@function.outer", ["]C"] = "@class.outer" },
          goto_previous_start = { ["[f"] = "@function.outer", ["[c"] = "@class.outer" },
          goto_previous_end = { ["[F"] = "@function.outer", ["[C"] = "@class.outer" },
        },
      },
    })
  end,
}
