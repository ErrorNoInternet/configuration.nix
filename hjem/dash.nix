{ lib, osConfig, ... }:
lib.mkIf osConfig.programs.dash.enable {
  programs.dash = {
    enable = true;
    agent.enable = true;
  };

  systemd.services.dash-agent.restartTriggers = [ "${../agenix/dash.age}" ];

  xdg.config.files."dash/config.toml" = {
    followSymlinks = false;
    source = osConfig.age.secrets.dash.path;
  };
}
