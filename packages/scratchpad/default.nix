{ callPackage, inputs, ... }:
(callPackage "${inputs.hyprwm-contrib}/scratchpad" { hyprland = null; }).overrideAttrs (old: {
  patches = (old.patches or [ ]) ++ [
    ./better-notifications.patch
    ./fix-grammar.patch
    ./hide-rofi-icons.patch
    ./hyprland-lua-dispatch.patch
  ];
})
