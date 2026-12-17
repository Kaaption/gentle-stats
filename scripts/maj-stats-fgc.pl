#!/usr/bin/perl
# Stats FGC depuis Liquipedia : matchs gagnés et perdus (les manches de chaque BO) et BO gagnés et perdus,
# par joueur et par jeu, sur les tournois joués chez Gentle Mates.
# Les tournois viennent de scripts/maj-palmares-fgc.pl (fichier participations.json) ;
# les scores sont lus dans les brackets du tournoi et de ses sous-pages ({{Match|opponent1=...|score=N}}).
# Liquipedia ne note souvent que la phase finale des gros tournois : les premières poules peuvent manquer.
#
# Utilisation : perl scripts/maj-stats-fgc.pl participations.json
use strict;
use warnings;
use JSON::PP;

my $DEPOT  = $ENV{GITHUB_REPOSITORY} || 'Kaaption/gentle-stats';
my $UA     = "gentle-stats/1.0 (https://github.com/$DEPOT)";
my $API    = 'https://liquipedia.net/fighters/api.php';
my $CACHE  = 'data/fgc-tournois.json';
my $SORTIE = 'js/stats-fgc.js';

my $json  = JSON::PP->new->utf8->canonical->pretty;
my $court = JSON::PP->new->utf8->canonical;

sub lire_json {
  my $f = shift;
  open my $fh, '<:raw', $f or die "$f : $!\n";
  return decode_json(do { local $/; <$fh> });
}

sub encoder { (my $t = shift) =~ s/([^A-Za-z0-9_.~\/:-])/sprintf '%%%02X', ord $1/ge; $t }

# Contenu du tournoi et de ses sous-pages (Bracket, Pools...) : API "query", 2 s entre deux requêtes
sub pages_tournoi {
  my $page = shift;
  sleep 2;
  my $url = "$API?action=query&generator=allpages&gapnamespace=0&gapprefix=" . encoder($page)
          . "&gaplimit=50&prop=revisions&rvprop=content&rvslots=main&format=json&formatversion=2";
  my $brut = `curl -sSf --compressed -A "$UA" "$url"`;
  die "Échec du téléchargement de $page\n" if $? != 0;
  (my $titre = $page) =~ tr/_/ /;
  return map { $_->{revisions}[0]{slots}{main}{content} // '' }
         grep { $_->{title} =~ m{^\Q$titre\E(/|$)} } @{ decode_json($brut)->{query}{pages} || [] };
}

# Manches et BO gagnés et perdus par un joueur dans les {{Match}} d'une page (seul ou en duo)
sub manches {
  my ($texte, $joueur) = @_;
  my ($gagnees, $perdues, $bo_gagnes, $bo_perdus) = (0, 0, 0, 0);
  for my $match ($texte =~ /(\{\{Match\b.*?\n\s*\}\})/sg) {
    my @adv = $match =~ /\bopponent\d\s*=\s*(\{\{[^\n]*)/g;
    next unless @adv == 2;
    my ($i) = grep { $adv[$_] =~ /[|=]\s*\Q$joueur\E\s*[|}]/ } 0, 1;
    next unless defined $i;
    my @score = map { /\|\s*score\s*=\s*(\d+)/ ? $1 : undef } @adv;
    next unless defined $score[0] && defined $score[1];   # forfaits et matchs pas encore joués
    $gagnees += $score[$i];
    $perdues += $score[1 - $i];
    if    ($score[$i] > $score[1 - $i]) { $bo_gagnes++ }
    elsif ($score[$i] < $score[1 - $i]) { $bo_perdus++ }
  }
  return ($gagnees, $perdues, $bo_gagnes, $bo_perdus);
}

my $fichier = shift or die "Indique le fichier participations.json de scripts/maj-palmares-fgc.pl\n";
my $participations = lire_json($fichier);

my $cache = -e $CACHE ? lire_json($CACHE) : {};
my $limite = do { my @t = gmtime(time - 7 * 86400); sprintf '%04d-%02d-%02d', $t[5] + 1900, $t[4] + 1, $t[3] };
my $erreurs = 0;

for my $p (@$participations) {
  my $cle = "$p->{page}|$p->{joueur}";
  next if $cache->{$cle} && defined $cache->{$cle}{bo_gagnes} && $p->{iso} lt $limite;   # tournoi terminé depuis une semaine, déjà lu
  my ($g, $d, $bg, $bp) = (0, 0, 0, 0);
  my $ok = eval {
    for my $texte (pages_tournoi($p->{page})) {
      my @m = manches($texte, $p->{joueur});
      $g += $m[0]; $d += $m[1]; $bg += $m[2]; $bp += $m[3];
    }
    1;
  };
  unless ($ok) { warn $@; $erreurs++; next }
  $cache->{$cle} = { %$p, gagnees => $g, perdues => $d, bo_gagnes => $bg, bo_perdus => $bp };
  print "  $p->{iso} $p->{tournoi} ($p->{joueur}, $p->{jeu}) : BO $bg-$bp, matchs $g-$d\n";
}

# Seuls les tournois encore retenus comptent : les autres sortent aussi du cache
my %retenus = map { ("$_->{page}|$_->{joueur}") => 1 } @$participations;
delete $cache->{$_} for grep { !$retenus{$_} } keys %$cache;

# ---------- Totaux par joueur et par jeu ----------
my %stats;
for my $t (values %$cache) {
  next unless $t->{jeu};
  my $s = $stats{ lc $t->{joueur} }{ $t->{jeu} } //= { gagnees => 0, perdues => 0, bo_gagnes => 0, bo_perdus => 0, tournois => 0 };
  $s->{$_} += $t->{$_} // 0 for qw(gagnees perdues bo_gagnes bo_perdus);
  $s->{tournois}++ if ($t->{bo_gagnes} // 0) + ($t->{bo_perdus} // 0);
}
for my $s (map { values %$_ } values %stats) {
  my $total = $s->{gagnees} + $s->{perdues};
  $s->{taux} = $total ? 0 + sprintf('%.1f', 100 * $s->{gagnees} / $total) : 0;
  my $bo = $s->{bo_gagnes} + $s->{bo_perdus};
  $s->{taux_bo} = $bo ? 0 + sprintf('%.1f', 100 * $s->{bo_gagnes} / $bo) : 0;
}

# ---------- Écriture ----------
mkdir 'data' unless -d 'data';
open my $fc, '>:raw', $CACHE or die "$CACHE : $!\n";
print $fc $json->encode($cache);
close $fc;

open my $fs, '>:raw', $SORTIE or die "$SORTIE : $!\n";
print $fs "// Fichier généré automatiquement depuis Liquipedia : ne pas modifier à la main.\n";
print $fs "// Réglages : scripts/maj-stats-fgc.pl (joueurs : scripts/maj-palmares-fgc.pl)\n";
print $fs "const STATS = {\n";
print $fs "  $_: ", $court->encode($stats{$_}), ",\n" for sort keys %stats;
print $fs "};\n";
close $fs;

exit($erreurs ? 1 : 0);
