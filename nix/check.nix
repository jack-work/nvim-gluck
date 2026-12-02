{ pkgs, nvim }:
{
  nvim-starts-from-the-store =
    pkgs.runCommand "nvim-gluck-check"
      {
        nativeBuildInputs = [ nvim ];
      }
      ''
        export HOME=$TMPDIR/home XDG_CONFIG_HOME=$TMPDIR/config
        mkdir -p $HOME $XDG_CONFIG_HOME
        timeout 120 nvim --headless -c "luafile ${./check.lua}" 2>&1 | tee $out
        grep -qx ok $out
      '';
}
