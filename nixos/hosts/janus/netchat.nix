{ pkgs, ... }:
let
  directory = "/srv/netchat";

  python = pkgs.python3.withPackages (
    packages: with packages; [
      cryptography
      flask
      psutil
      python-dateutil
      pytz
      requests
      sqlitedict
    ]
  );
in
{
  virtualisation.oci-containers.containers.netchat = {
    image = "localhost/netchat:latest";
    imageStream = pkgs.dockerTools.streamLayeredImage {
      name = "localhost/netchat";
      tag = "latest";

      contents = [ pkgs.cacert ];
      config = {
        Cmd = [
          "${python}/bin/python3"
          "main.py"
        ];
        WorkingDir = "/netchat";
      };
    };

    environmentFiles = [ "${directory}/.env" ];
    ports = [ "127.0.0.1:11015:8080" ];
    volumes = [
      "${directory}:/netchat:O"
      "${directory}/db:/netchat/db"
    ];
  };
}
