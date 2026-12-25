{ pkgs, ... }:
{
  services = {
    mullvad-vpn.enable = false;
    smartd.enable = true;
    sysstat.enable = true;
  };

  environment.systemPackages = [ pkgs.ioztat ];
}
