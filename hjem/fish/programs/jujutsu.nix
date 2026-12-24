{
  rum.programs.fish = {
    abbrs = {
      "je+" = "jj edit @+";
      "jR." = "jj restore .";
      "js+" = "jj show @+";
      j = "jj";
      ja = "jj abandon";
      jA = "jj arrange";
      ja- = "jj abandon @-";
      ja--I = "jj abandon @- --ignore-immutable";
      ja-I = "jj abandon @- --ignore-immutable";
      jab = "jj absorb";
      jabi = "jj absorb -i";
      jb = "jj bookmark";
      jbd = "jj bookmark delete";
      jbm = "jj bookmark move";
      jbt = "jj bookmark track";
      jbu = "jj bookmark untrack";
      jC = "jj commit";
      jci = "jj commit -i";
      jD = "jj diff";
      jde = "jj desc --editor";
      jde- = "jj desc --editor @-";
      jde-- = "jj desc --editor @--";
      jde--I = "jj desc --editor @-- --ignore-immutable";
      jde-I = "jj desc --editor @- --ignore-immutable";
      jDs = "jj diff | delta --side-by-side";
      je = "jj edit";
      jE = "jj evolog";
      je- = "jj edit @-";
      je-- = "jj edit @--";
      je--I = "jj edit @-- --ignore-immutable";
      je-I = "jj edit @- --ignore-immutable";
      jel = "jj edit \"latest(@::)\"";
      jev = "jj evolog -p";
      jf = "jj git fetch";
      jfa = "jj file annotate";
      jl = "jj log -r :: -n 10";
      jll = "jj log -r ::";
      jllp = "jj log -r :: -p";
      jlls = "jj log -r :: --stat";
      jlp = "jj log -r :: -n 10 -p";
      jls = "jj log -r :: -n 10 --stat";
      jn = "jj new";
      jnl = "jj new \"latest(@::)\"";
      jo = "jj op";
      jol = "jj op log";
      jos = "jj op show";
      josp = "jj op show --patch";
      joss = "jj op show --stat";
      jp = "jj git push";
      jpb = "jj git push -b";
      jpg = "jj git push --remote gitea";
      jpl = "jj fetch && jj rebase -d main";
      jpn = "jj git push --allow-new";
      jr = "jj rebase";
      jrd = "jj rebase -d";
      jre = "jj restore";
      jrei = "jj restore -i";
      jrer = "jj restore -f@ -t@-";
      jrv = "jj revert -r";
      js = "jj show";
      jS = "jj split";
      js- = "jj show @-";
      js-- = "jj show @--";
      js--- = "jj show @---";
      jsq = "jj squash";
      jsqI = "jj squash --ignore-immutable";
      jsqi = "jj squash -i";
      jsqii = "jj squash -i --into";
      jss = "jj show --stat";
      jsS = "jj show -s";
      jss- = "jj show --stat @-";
      jsS- = "jj show -s @-";
      jss-- = "jj show --stat @--";
      jsS-- = "jj show -s @--";
      jst = "jj status";
      jt = "jj tug";
      jtp = "jj tug && jj git push";
      ju = "jj undo";
      lj = "lazyjj";
      ljl = "lazyjj -r ::";
    };

    config = /* fish */ ''
      abbr -a --set-cursor -- jc 'jj commit -m "%"'
      abbr -a --set-cursor -- jd 'jj desc -m "%"'
      abbr -a --set-cursor -- jd- 'jj desc -m "%"' @-
    '';
  };
}
