{
  inputs,
  lib,
  rustPlatform,
  ...
}:
rustPlatform.buildRustPackage {
  pname = "zmem";
  inherit ((lib.importTOML "${inputs.zmem}/Cargo.toml").package) version;

  src = inputs.zmem;

  cargoLock.lockFile = "${inputs.zmem}/Cargo.lock";

  ZMEM_GIT_HASH = inputs.zmem.shortRev;

  meta = with lib; {
    license = licenses.gpl3Only;
    platforms = platforms.linux;
    mainProgram = "zmem";
  };
}
