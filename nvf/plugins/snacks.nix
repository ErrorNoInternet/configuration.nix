{
  pkgs,
  ...
}:
{
  config.vim = {
    extraPackages = [ pkgs.imagemagick ];

    utility.snacks-nvim = {
      enable = true;

      setupOpts = {
        bigfile.enable = true;
        image.enabled = true;
        input.enable = true;
      };
    };
  };
}
