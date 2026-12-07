{
  rum.programs.fish = {
    aliases.C = "claude";

    abbrs = {
      Cl = "claude plugin list";
      Cm = "claude --model";
      Cr = "claude -r";
      Crc = "claude rc";
    };

    config = /* fish */ ''
      abbr -a --set-cursor -- Cp 'claude -p "%"'
    '';
  };
}
