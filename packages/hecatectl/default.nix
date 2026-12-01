{
  lib,
  rustPlatform,
  self,
  ...
}:
rustPlatform.buildRustPackage rec {
  pname = "hecatectl";
  version = "unstable-${lib.substring 0 8 src.revision}";

  src = self.pins.hecatectl;

  cargoHash = "sha256-DZNCaUD00Xl76a6U6J0/Fv50IpgZGe8+ey2GCh2GACw=";

  buildAndTestSubdir = "crates/hecatectl";

  meta = with lib; {
    license = licenses.mit;
    platforms = platforms.linux;
    mainProgram = "hecatectl";
  };
}
