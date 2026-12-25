{
  config,
  lib,
  osConfig,
  ...
}:
let
  inherit (lib)
    concatMapStringsSep
    head
    optionalString
    splitString
    ;

  position =
    value:
    let
      parts = splitString "x" value;
    in
    "x=${head parts} y=${lib.last parts}";

  outputs = concatMapStringsSep "\n" (monitor: ''
    output "${monitor.output}" {
        mode "${head (splitString "@" monitor.mode)}"
        ${optionalString (monitor.position != "auto") "position ${position monitor.position}"}
        ${optionalString (monitor.scale != 1) "scale ${toString monitor.scale}"}
    }
  '') (lib.filter (monitor: monitor.output != "") osConfig.graphical.monitors);
in
{
  rum.desktops.niri = {
    inherit (osConfig.niri) enable;

    includes = [
      ./binds.kdl
      ./rules.kdl
    ];

    config = with osConfig.scheme; /* kdl */ ''
      ${outputs}

      prefer-no-csd

      screenshot-path null

      hotkey-overlay {
          skip-at-startup
      }

      cursor {
          xcursor-theme "${config.environment.sessionVariables.XCURSOR_THEME}"
          xcursor-size ${toString config.environment.sessionVariables.XCURSOR_SIZE}
      }

      input {
          keyboard {
              repeat-delay ${toString osConfig.graphical.repeatDelay}
              repeat-rate ${toString osConfig.graphical.repeatRate}
              numlock
          }

          touchpad {
              tap
              natural-scroll
              accel-profile "flat"
          }

          mouse {
              accel-profile "flat"
          }
      }

      layout {
          gaps 8

          focus-ring {
              width 1
              active-color "#${base05}"
              inactive-color "#${base03}"
          }

          tab-indicator {
              active-color "#${base05}"
              inactive-color "#${base03}"
          }

          shadow {
              on
              color "#${base00}"
          }

          struts {
              left 32
              right 32
          }
      }

      switch-events {
          lid-close { spawn "loginctl" "lock-session"; }
          lid-open { spawn "loginctl" "lock-session"; }
      }
    '';
  };
}
