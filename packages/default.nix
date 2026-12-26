{ inputs, self, ... }:
{
  perSystem =
    { pkgs, ... }:
    {
      packages = import ./all.nix { inherit inputs pkgs self; };
    };
}
