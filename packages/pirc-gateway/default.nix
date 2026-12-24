{
  buildGoModule,
  lib,
  self,
  ...
}:
buildGoModule {
  pname = "pirc-gateway";
  version = lib.removePrefix "v" self.pins.pirc.version;

  src = self.pins.pirc;

  patches = [ ./unifiedpush.patch ];

  modRoot = "relay";
  subPackages = [ "cmd/pirc-gateway" ];
  proxyVendor = true;
  vendorHash = "sha256-Zy+EfNKkTHeJvazQy2vEzSr4swpObITsR8RLliidSYY=";

  env.CGO_ENABLED = 0;

  checkPhase = ''
    runHook preCheck
    go test ./internal/gateway
    runHook postCheck
  '';
}
