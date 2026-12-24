{
  config,
  lib,
  self,
  ...
}:
let
  cfg = config.programs.dash;
  inherit (lib)
    mkEnableOption
    mkIf
    ;
in
{
  options.programs.dash = {
    enable = mkEnableOption "";
  };

  config = mkIf cfg.enable {
    age.secrets.dash = {
      file = "${self}/agenix/dash.age";
      owner = "error";
      group = "users";
    };
  };
}
