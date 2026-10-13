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
-- Nix uses nixd; nixfmt, statix and deadnix are supplied by the same module.
-- See neovim.nix for the complete package list.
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
      -- The NixOS wrapper selects the actual integrated system/HM evaluation.
      -- Project .nvim.lua files may add their own options (e.g. flake-parts).
      local nixd_options = {}
      if vim.env.NIXD_NIXOS_FLAKE and vim.env.NIXD_NIXOS_HOST then
        local system = ("(builtins.getFlake %q).nixosConfigurations.%q")
            :format(vim.env.NIXD_NIXOS_FLAKE, vim.env.NIXD_NIXOS_HOST)
        nixd_options = {
          nixos = { expr = system .. ".options" },
          home_manager = { expr = system .. ".options.home-manager.users.type.getSubOptions []" },
        }
      end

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
        nixd = {
          cmd = "nixd",
          opts = {
            settings = {
              nixd = {
                formatting = { command = { "nixfmt" } },
                options = nixd_options,
              },
            },
          },
        },

        -- Rust. The binary comes from nixpkgs via neovim.nix, NOT from rustup:
        -- rustup's `rust-analyzer` shim is on PATH and passes the executable()
        -- gate below, then fails on every call with "Unknown binary
        -- 'rust-analyzer' in official toolchain". If goto-definition stops
        -- working, check which one is winning: `rust-analyzer --version`
        -- should print a version, not an error.
        rust_analyzer = {
          cmd = "rust-analyzer",
          opts = {
            settings = {
              ["rust-analyzer"] = {
                cargo = { allFeatures = true, buildScripts = { enable = true } },
                procMacro = { enable = true },
                check = { command = "clippy" },
                inlayHints = {
                  bindingModeHints = { enable = true },
                  closureReturnTypeHints = { enable = "always" },
                  parameterHints = { enable = true },
                  typeHints = { enable = true },
                },
              },
            },
          },
        },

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
          local opts = def.opts or {}
          if name == "nixd" then
            -- exrc may run before this lazy plugin: project settings win over defaults.
            opts = vim.tbl_deep_extend("force", opts, vim.lsp.config.nixd or {})
          end
          vim.lsp.config(name, opts)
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
          -- NOTE: no <C-k> here. A buffer-local map wins over a global one, so
          -- mapping signature help to <C-k> on LspAttach silently killed
          -- smart-splits' "move to the split above" (lua/plugins/smart-splits.lua)
          -- in exactly the buffers you edit code in. Signature help is still
          -- reachable: nvim 0.11 binds it to i_CTRL-S by default (:h
          -- lsp-defaults), and K gives hover.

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
