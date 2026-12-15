{
  lib,
  stdenv,
  self,
  ...
}:
stdenv.mkDerivation rec {
  pname = "pagein";
  version = "unstable-${lib.substring 0 8 src.revision}";

  src = self.pins.pagein;

  strictDeps = true;

  makeFlags = [
    "BASHDIR=/share/bash-completion/completions"
    "BINDIR=/bin"
    "DESTDIR=$(out)"
    "MANDIR=/share/man/man1"
  ];

  meta = with lib; {
    description = "Force swapped out pages of a process back into memory";
    homepage = "https://github.com/ColinIanKing/pagein";
    license = licenses.gpl2Plus;
    platforms = platforms.linux;
    mainProgram = "pagein";
  };
}
