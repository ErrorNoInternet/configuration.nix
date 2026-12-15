{ pkgs, ... }:
{
  config.vim.treesitter = {
    enable = true;

    context = {
      enable = true;
      setupOpts = {
        max_lines = 3;
        min_window_height = 12;
        separator = null;
      };
    };

    grammars = with pkgs.vimPlugins.nvim-treesitter.builtGrammars; [
      c_sharp
      cuda
      fish
      hyprlang
      ini
      java
      kdl
      kotlin
      perl
      regex
      typescript
    ];
  };
}
