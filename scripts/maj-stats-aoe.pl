#!/usr/bin/perl
# Stats AoE depuis Liquipedia : matchs gagnés et perdus (les manches de chaque BO) et BO gagnés et perdus,
# seulement depuis l'arrivée du joueur chez Gentle Mates.
# Tout vient de la page "<joueur>/Matches" : une seule requête par joueur.
# Comptés : les tournois S, A et B-Tier, en 1v1 et en 2v2, comme dans le palmarès.
# Ignorés : qualifications, tournois hebdomadaires et mensuels, showmatchs, matchs par équipe et forfaits.
#
# Utilisation : perl scripts/maj-stats-aoe.pl [matchs.json]   (fichier déjà téléchargé, pour les tests)
use strict;
use warnings;
use JSON::PP;

# page Liquipedia => date d'arrivée chez M8
my %JOUEURS = (MarineLorD => '2024-03-22');
my $TIERS   = qr/^[SAB]-Tier$/;

my $DEPOT  = $ENV{GITHUB_REPOSITORY} || 'Kaaption/gentle-stats';
my $UA     = "gentle-stats/1.0 (https://github.com/$DEPOT)";
my $API    = 'https://liquipedia.net/ageofempires/api.php';
my $SORTIE = 'js/stats-aoe.js';
my $local  = shift;

sub texte {
  my $t = shift // '';
  $t =~ s/^[^>]*>//;
  $t =~ s/<[^>]+>//g;
  $t =~ s/&#160;|&nbsp;/ /g;
  $t =~ s/&#58;/:/g;
  $t =~ s/\s+/ /g;
  $t =~ s/^ | $//g;
  return $t;
}

sub taux { my ($g, $p) = @_; return $g + $p ? 0 + sprintf('%.1f', 100 * $g / ($g + $p)) : 0 }

my %stats;
for my $joueur (sort keys %JOUEURS) {
  my $brut;
  if ($local) {
    open my $fh, '<:raw', $local or die "$local : $!\n";
    $brut = do { local $/; <$fh> };
  } else {
    sleep 30;   # Liquipedia demande 30 s entre deux requêtes "parse"
    $brut = `curl -sSf --compressed -A "$UA" "$API?action=parse&page=$joueur/Matches&prop=text&format=json&formatversion=2"`;
    die "Échec du téléchargement de $joueur/Matches\n" if $? != 0;
  }
  my $html = decode_json($brut)->{parse}{text} or die "Réponse Liquipedia inattendue pour $joueur\n";

  my $s = { gagnees => 0, perdues => 0, bo_gagnes => 0, bo_perdus => 0 };
  my %tournois;
  for my $ligne (split /<tr\b/, $html) {
    next unless $ligne =~ /row--body/;
    # Date, tier, type, jeu, icône, tournoi, participant, résultat, score, résultat, adversaire, VOD
    my @c = $ligne =~ /<td(.*?)<\/td>/sg;
    die "Le tableau des matchs de $joueur a changé sur Liquipedia\n" unless @c >= 11;

    my ($ts) = $c[0] =~ /data-sort-value="(\d+)"/ or next;   # matchs sans date : anciens tournois
    my @t = gmtime $ts;
    next if sprintf('%04d-%02d-%02d', $t[5] + 1900, $t[4] + 1, $t[3]) lt $JOUEURS{$joueur};
    next unless texte($c[1]) =~ $TIERS;
    next unless $c[6] =~ />\Q$joueur\E</;                    # matchs par équipe : score de l'équipe, pas le sien
    my ($g, $p) = texte($c[8]) =~ /^(\d+) ?: ?(\d+)$/ or next;   # forfaits et matchs pas encore joués

    $s->{gagnees} += $g;
    $s->{perdues} += $p;
    if    ($g > $p) { $s->{bo_gagnes}++ }
    elsif ($g < $p) { $s->{bo_perdus}++ }
    # page du tournoi sans l'ancre de la phase (#Playoffs, #Group A...) ni la sous-page des groupes
    if ($c[5] =~ /href="([^"#]+)/) { (my $page = $1) =~ s{/Group_Stage$}{}; $tournois{$page} = 1 }
  }
  die "Aucun match trouvé pour $joueur\n" unless $s->{gagnees} + $s->{perdues};

  $s->{taux}     = taux($s->{gagnees}, $s->{perdues});
  $s->{taux_bo}  = taux($s->{bo_gagnes}, $s->{bo_perdus});
  $s->{tournois} = keys %tournois;
  $stats{ lc $joueur } = $s;
  print "  $joueur : matchs $s->{gagnees}-$s->{perdues}, BO $s->{bo_gagnes}-$s->{bo_perdus}, $s->{tournois} tournois\n";
  print "    $_\n" for sort keys %tournois;
}

my $court = JSON::PP->new->utf8->canonical;
open my $fs, '>:raw', $SORTIE or die "$SORTIE : $!\n";
print $fs "// Fichier généré automatiquement depuis Liquipedia : ne pas modifier à la main.\n";
print $fs "// Réglages : scripts/maj-stats-aoe.pl\n";
print $fs "const STATS = {\n";
print $fs "  $_: ", $court->encode($stats{$_}), ",\n" for sort keys %stats;
print $fs "};\n";
close $fs;
