{
  environment.persistence."/persist".directories = [ "/var/lib/samba" ];

  services.samba = {
    enable = true;
    openFirewall = true;
    nmbd.enable = false;
    winbindd.enable = false;

    settings = {
      global = {
        "create mask" = "644";
        "directory mask" = "755";
        "force user" = "error";
        "valid users" = "error";
      };

      drive1 = {
        path = "/mnt/drive1";
        writeable = "yes";
      };

      drive3 = {
        path = "/mnt/drive3";
        writeable = "yes";
      };
    };
  };
}
