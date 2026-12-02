{
  description = "Neovim wrapped with this config, its plugins and its tools";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    wrappers = {
      url = "github:nix-community/nix-wrapper-modules";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    plugins-tree-bear = {
      url = "github:jack-work/tree-bear.nvim";
      flake = false;
    };

    plugins-vimaro = {
      url = "github:jack-work/vimaro";
      flake = false;
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      wrappers,
      ...
    }@inputs:
    let
      inherit (nixpkgs) lib;
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems = f: lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
      module = lib.modules.importApply ./nix/module.nix inputs;
      wrapper = wrappers.lib.evalModule module;
    in
    {
      wrapperModules.default = module;

      wrappers.default = wrapper.config;

      lib.wrap = pkgs: wrapper.config.wrap { inherit pkgs; };

      packages = forAllSystems (pkgs: {
        default = self.lib.wrap pkgs;
      });

      checks = forAllSystems (
        pkgs:
        import ./nix/check.nix {
          inherit pkgs;
          nvim = self.packages.${pkgs.stdenv.hostPlatform.system}.default;
        }
      );

      formatter = forAllSystems (pkgs: pkgs.nixfmt);
    };
}
