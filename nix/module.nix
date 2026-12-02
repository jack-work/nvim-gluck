inputs:
{
  config,
  lib,
  pkgs,
  wlib,
  ...
}:
let
  vp = pkgs.vimPlugins;
  mkPlugin = config.nvim-lib.mkPlugin;

  lazyPlugins = {
    "lazy.nvim" = vp.lazy-nvim;
    "LuaSnip" = vp.luasnip;
    "blink.cmp" = vp.blink-cmp;
    "blink.lib" = vp.blink-lib;
    "ccc.nvim" = vp.ccc-nvim;
    "conform.nvim" = vp.conform-nvim;
    "crates.nvim" = vp.crates-nvim;
    "diffview.nvim" = vp.diffview-nvim;
    "flash.nvim" = vp.flash-nvim;
    "friendly-snippets" = vp.friendly-snippets;
    "grapple.nvim" = vp.grapple-nvim;
    "kanagawa.nvim" = vp.kanagawa-nvim;
    "kulala.nvim" = vp.kulala-nvim;
    "lazydev.nvim" = vp.lazydev-nvim;
    "lualine.nvim" = vp.lualine-nvim;
    "mini.icons" = vp.mini-icons;
    "neorepl.nvim" = vp.neorepl-nvim;
    "nvim-autopairs" = vp.nvim-autopairs;
    "nvim-lspconfig" = vp.nvim-lspconfig;
    "nvim-treesitter" = vp.nvim-treesitter;
    "nvim-treesitter-textobjects" = vp.nvim-treesitter-textobjects;
    "nvim-web-devicons" = vp.nvim-web-devicons;
    "oil.nvim" = vp.oil-nvim;
    "plenary.nvim" = vp.plenary-nvim;
    "rustaceanvim" = vp.rustaceanvim;
    "smart-splits.nvim" = vp.smart-splits-nvim;
    "snacks.nvim" = vp.snacks-nvim;
    "toggleterm.nvim" = vp.toggleterm-nvim;
    "tree-bear.nvim" = mkPlugin "tree-bear.nvim" inputs.plugins-tree-bear;
    "trouble.nvim" = vp.trouble-nvim;
    "vim-fugitive" = vp.vim-fugitive;
    "vimaro" = mkPlugin "vimaro" inputs.plugins-vimaro;
    "vimtex" = vp.vimtex;
    "which-key.nvim" = vp.which-key-nvim;
  };

  treesitter = vp.nvim-treesitter.withPlugins (
    p: with p; [
      bash
      c
      diff
      dockerfile
      git_config
      gitcommit
      gitignore
      go
      gomod
      gosum
      gotmpl
      gowork
      hcl
      html
      javascript
      json
      lua
      luadoc
      luap
      make
      markdown
      markdown_inline
      nix
      python
      query
      regex
      ron
      rust
      terraform
      toml
      tsx
      typescript
      vim
      vimdoc
      yaml
      zig
    ]
  );

  lspServers = with pkgs; {
    bashls = bash-language-server;
    gopls = gopls;
    jsonls = vscode-langservers-extracted;
    lua_ls = lua-language-server;
    pyright = pyright;
    taplo = taplo;
    terraformls = terraform-ls;
  };
in
{
  imports = [ wlib.wrapperModules.neovim ];

  settings.config_directory = "${lib.fileset.toSource {
    root = ../.;
    fileset = lib.fileset.difference ../. (
      lib.fileset.unions [
        ../flake.nix
        ../flake.lock
        ../nix
        (lib.fileset.fileFilter (f: f.hasExt "md") ../.)
      ]
    );
  }}";

  hosts = {
    python3.nvim-host.enable = false;
    node.nvim-host.enable = false;
    ruby.nvim-host.enable = false;
    perl.nvim-host.enable = false;
  };

  specs.lazy = {
    lazy = true;
    pluginDeps = false;
    data = lib.attrValues lazyPlugins;
  };

  specs.grammars = {
    data = treesitter.dependencies ++ vp.kulala-nvim.dependencies;
  };

  info.lazy_plugins = lib.mapAttrs (_: p: "${p}") lazyPlugins;

  info.lsp_servers = lib.attrNames lspServers;

  runtimePkgs =
    lib.attrValues lspServers
    ++ (with pkgs; [
      nixd
      rust-analyzer
      rustfmt
      clippy

      stylua
      ruff
      black
      mdformat
      sql-formatter
      nixfmt
      shfmt
      prettierd
      jq

      git
      ripgrep
      fd
      lazygit
      curl
    ]);
}
