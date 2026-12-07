{
  rum.programs.fish = {
    abbrs = {
      C = "claude";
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
