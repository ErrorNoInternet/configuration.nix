{
  inputs,
  pkgs,
  self,
}:
builtins.listToAttrs (
  map (src: {
    name = baseNameOf src;
    value = pkgs.callPackage src { inherit inputs self; };
  }) (import ./list.nix)
)
