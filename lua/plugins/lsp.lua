---@diagnostic disable: undefined-field, undefined-global: vim
--
-- LSP for NixOS.
--
-- The Windows config drives LSP through mason + mason-lspconfig. That does not
-- work here: Mason ships prebuilt, dynamically linked binaries which will not
-- execute on NixOS (no /lib64/ld-linux, no FHS). So Mason is GONE from this
-- config entirely, and servers come from Nix instead.
--
-- Servers are declared in ~/flake/home/neovim.nix under
-- programs.neovim.extraPackages. Those are NOT on your interactive PATH --
-- home-manager wraps them into the nvim binary's own PATH -- so
-- `command -v gopls` failing in a shell does not mean nvim cannot see it.
-- Currently provided: lua-language-server, gopls, nil, stylua, black,
-- ripgrep, fd, luarocks, gcc, gnumake, nodejs, python3.
--
-- To add a server: add the package in neovim.nix, rebuild, then add an entry to
-- `servers` below. Every server is gated on its executable actually existing,
-- so a half-applied nix generation degrades to "no LSP" rather than to an error
-- popup on every buffer.

return {
  {
    "neovim/nvim-lspconfig",
    event = { "BufReadPre", "BufNewFile" },
    config = function()
      ------------------------------------------------------------------
      -- Diagnostics presentation
      ------------------------------------------------------------------
      vim.diagnostic.config({
        underline = true,
        update_in_insert = false,
        severity_sort = true,
        virtual_text = {
          spacing = 4,
          source = "if_many",
          prefix = "●",
        },
        signs = {
          text = {
            [vim.diagnostic.severity.ERROR] = "✘",
            [vim.diagnostic.severity.WARN] = "▲",
            [vim.diagnostic.severity.HINT] = "⚑",
            [vim.diagnostic.severity.INFO] = "»",
          },
        },
      })

      ------------------------------------------------------------------
      -- Capabilities (completion) applied to every server
      ------------------------------------------------------------------
      local capabilities = vim.lsp.protocol.make_client_capabilities()
      local ok_cmp, cmp_lsp = pcall(require, "cmp_nvim_lsp")
      if ok_cmp then
        capabilities = vim.tbl_deep_extend("force", capabilities, cmp_lsp.default_capabilities())
      end

      vim.lsp.config("*", { capabilities = capabilities })

      ------------------------------------------------------------------
      -- Server definitions
      -- key   = lspconfig server name
      -- cmd   = executable that must exist for it to be enabled
      -- opts  = per-server settings
      ------------------------------------------------------------------
      local servers = {
        lua_ls = {
          cmd = "lua-language-server",
          opts = {
            settings = {
              Lua = {
                workspace = { checkThirdParty = false },
                codeLens = { enable = true },
                completion = { callSnippet = "Replace" },
                diagnostics = { globals = { "vim", "Snacks" } },
                hint = { enable = true },
              },
            },
          },
        },

        gopls = {
          cmd = "gopls",
          opts = {
            settings = {
              gopls = {
                hints = {
                  assignVariableTypes = true,
                  compositeLiteralFields = true,
                  constantValues = true,
                  functionTypeParameters = true,
                  parameterNames = true,
                  rangeVariableTypes = true,
                },
              },
            },
          },
        },

        -- Nix
        nil_ls = { cmd = "nil", opts = {} },

        -- Python. Not installed yet -- see the note at the bottom of this file.
        -- Declared now so that adding the package to neovim.nix is the only
        -- step required to turn it on.
        basedpyright = {
          cmd = "basedpyright-langserver",
          opts = {
            settings = {
              basedpyright = {
                analysis = {
                  -- The aether monorepo has no venv and 8+ package roots; strict
                  -- mode there is pure noise. mypy is the repo's real gate.
                  typeCheckingMode = "basic",
                  diagnosticMode = "openFilesOnly",
                  useLibraryCodeForTypes = true,
                },
              },
            },
          },
        },

        ruff = { cmd = "ruff", opts = {} },
      }

      ------------------------------------------------------------------
      -- Enable only what actually exists on nvim's PATH
      ------------------------------------------------------------------
      local enabled, missing = {}, {}
      for name, def in pairs(servers) do
        if vim.fn.executable(def.cmd) == 1 then
          vim.lsp.config(name, def.opts or {})
          table.insert(enabled, name)
        else
          table.insert(missing, name)
        end
      end

      if #enabled > 0 then
        vim.lsp.enable(enabled)
      end

      -- :LspMissing tells you which declared servers had no binary, so a
      -- silently absent language server is a question you can ask rather than
      -- something you discover by noticing completion is dead.
      vim.api.nvim_create_user_command("LspMissing", function()
        if #missing == 0 then
          vim.notify("All declared LSP servers are present.")
        else
          vim.notify(
            "Declared but no binary on nvim's PATH:\n  " .. table.concat(missing, "\n  ")
            .. "\n\nAdd them to programs.neovim.extraPackages in ~/flake/home/neovim.nix.",
            vim.log.levels.WARN
          )
        end
      end, { desc = "List declared LSP servers with no binary" })

      ------------------------------------------------------------------
      -- Buffer-local keymaps on attach
      -- (the global gd/gr/K/etc. live in init.lua; these are the extras)
      ------------------------------------------------------------------
      vim.api.nvim_create_autocmd("LspAttach", {
        group = vim.api.nvim_create_augroup("UserLspConfig", { clear = true }),
        callback = function(ev)
          local opts = { buffer = ev.buf, silent = true }

          vim.keymap.set("n", "gt", vim.lsp.buf.type_definition,
            vim.tbl_extend("force", opts, { desc = "Go to type definition" }))
          vim.keymap.set("n", "<C-k>", vim.lsp.buf.signature_help,
            vim.tbl_extend("force", opts, { desc = "Signature help" }))

          if vim.lsp.inlay_hint then
            vim.keymap.set("n", "<leader>ih", function()
              vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled({ bufnr = ev.buf }),
                { bufnr = ev.buf })
            end, vim.tbl_extend("force", opts, { desc = "Toggle inlay hints" }))
          end
        end,
      })

      -- NOTE: the old Linux config had a BufWritePre autocmd that ran
      -- vim.lsp.buf.format() on every *.lua/*.py/*.js/*.ts/*.rs write, which
      -- fought with conform.nvim doing the same job. Formatting on save is now
      -- owned solely by conform (lua/plugins/conform.lua).
    end,
  },
}
