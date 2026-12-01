{ pkgs, ... }:
{
  rum.programs.fish = {
    aliases = {
      batp = "bat -pp";
      C = "claude";
      fd = "LS_COLORS=1 command fd";
      gcal = "gcal -H '\\x1b[34m:\\x1b[0m:\\x1b[32m:\\x1b[0m'";
      grep = "grep --color";
      ip = "ip --color";
      lowfi = "lowfi -w8";
      lsimg = "timg --grid=6 --upscale --title --center --frames=1";
      objdump = "objdump -Mintel --disassembler-color=on";
      peaclock = "peaclock --config-dir ~/.config/peaclock";
      q = "exit";
      rdg = "ripdrag -xa";
      rgi = "rg -i";
      timg = "timg -pk";
      tree = "tree -C";
      tz = "tz -m -w";
      tzq = "tz -q";
      vg = "vgrep";
      zrg = "rg -z";
      zrgi = "rg -zi";
    };

    config = /* fish */ ''
      function ggr -d "fancy git history graph"
        ${pkgs.git-graph}/bin/git-graph --color always -s ascii $argv 2>/dev/null | less -R
      end
    '';
  };
}
