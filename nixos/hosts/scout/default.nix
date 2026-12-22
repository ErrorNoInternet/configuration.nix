{
  imports = [
    ./acme.nix
    ./couchdb.nix
    ./freshrss.nix
    ./hardware.nix
    ./hermes.nix
    ./nginx.nix
    ./pirc.nix
    ./programs.nix
    ./storage.nix
    ./subsidy-index.nix
    ./website.nix
  ];

  nix.settings = {
    min-free = 10 * 1024 * 1024 * 1024;
    max-free = 20 * 1024 * 1024 * 1024;
  };

  services.resolved.settings.Resolve = {
    DNSOverTLS = false;
    DNSSEC = false;
  };

  time.timeZone = "America/New_York";
}
