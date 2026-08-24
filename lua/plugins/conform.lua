---@diagnostic disable: undefined-field, undefined-global: vim
--
-- conform.nvim. Ported from Windows, with the formatter list corrected for what
-- Nix actually provides.
--
-- Available via programs.neovim.extraPackages today: stylua, black, gofmt (with
-- go). NOT available: prettier, ruff -- add `nodePackages.prettier` and `ruff`
-- to neovim.nix to turn those on. Anything missing simply falls back to the LSP
-- formatter rather than erroring.
--
-- THE RUFF CWD TRAP, worth reading before you change anything here:
-- ruff resolves its configuration from the directory it is run in. Run it from
-- a subdirectory or a temp dir and it silently falls back to the DEFAULT line
-- length of 88 instead of the aether repo's 100, and manufactures a formatting
-- diff that is not a real regression. So the Python formatters below are pinned
-- to the project root via `cwd` instead of defaulting to the buffer's dir.

return {
  "stevearc/conform.nvim",
  event = { "BufWritePre" },
  cmd = { "ConformInfo" },
  keys = {
    {
      "<leader>f",
      function()
        require("conform").format({ async = true, lsp_format = "fallback" })
      end,
      mode = { "n", "v" },
      desc = "Format buffer",
    },
  },
  -- opts as a FUNCTION: it is evaluated after conform is on the runtimepath,
  -- so require("conform.util") here is safe. At file scope it would run during
  -- spec collection, before the plugin exists.
  opts = function()
    local util = require("conform.util")

    -- Nearest ancestor directory holding a project marker.
    local project_root = util.root_file({
      "pyproject.toml",
      "setup.cfg",
      "ruff.toml",
      ".ruff.toml",
      "mypy.ini",
      ".git",
    })

    -- Prefer ruff when it exists, otherwise black. Listing both would run both.
    local python_formatters = vim.fn.executable("ruff") == 1
        and { "ruff_organize_imports", "ruff_format" }
        or { "black" }

    return {
      formatters = {
        ruff_format = { cwd = project_root },
        ruff_organize_imports = { cwd = project_root },
        black = { cwd = project_root },
      },

      formatters_by_ft = {
        lua = { "stylua" },
        python = python_formatters,
        go = { "gofmt" },
        -- These need prettier; without it they fall back to the LSP formatter.
        javascript = { "prettier" },
        typescript = { "prettier" },
        javascriptreact = { "prettier" },
        typescriptreact = { "prettier" },
        json = { "prettier" },
        jsonc = { "prettier" },
        html = { "prettier" },
        css = { "prettier" },
        scss = { "prettier" },
        markdown = { "prettier" },
        yaml = { "prettier" },
      },

      -- Matches the Windows behaviour: format on save everywhere except
      -- TypeScript, where it fought with typescript-tools.
      format_on_save = function(bufnr)
        local ft = vim.bo[bufnr].filetype
        if ft == "typescript" or ft == "typescriptreact" then
          return false
        end
        return { timeout_ms = 1000, lsp_format = "fallback" }
      end,
    }
  end,
}
