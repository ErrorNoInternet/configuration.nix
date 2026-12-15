{
  lib,
  osConfig,
  ...
}:
let
  inherit (lib) mkIf;
  theme = osConfig.graphical.gtkTheme;
in
{
  rum.misc.gtk = {
    inherit (osConfig.graphical) enable;

    inherit (theme) packages;

    settings = {
      application-prefer-dark-theme = true;
      button-images = true;
      font-name = "${osConfig.fonts.preferredName} ${
        builtins.toString (osConfig.fonts.preferredSize + 1)
      }";
      icon-theme-name = theme.iconName;
      menu-images = true;
      theme-name = theme.name;
    };
  };

  environment.sessionVariables = mkIf osConfig.graphical.enable {
    GTK_THEME = theme.name;
  };
}
