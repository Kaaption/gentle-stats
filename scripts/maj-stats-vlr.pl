#!/usr/bin/perl
# Additionne les kills et assists des joueuses de Gentle Mates GC sur VLR.gg, match par match,
# et calcule leur taux de headshots, pour les tournois officiels (VCT Game Changers) uniquement.
# Seuls les matchs joués sous le maillot de Gentle Mates GC sont comptés.
#
# Utilisation : perl scripts/maj-stats-vlr.pl
#   - lit la liste des matchs terminés de l'équipe sur VLR.gg
#   - garde en mémoire les matchs déjà comptés dans data/vlr-matchs.json
#   - écrit les totaux dans js/stats-valorant-gc.js
use strict;
use warnings;
use JSON::PP;

# ---------- Réglages ----------
my $EQUIPE  = 'https://www.vlr.gg/team/matches/21093/gentle-mates-gc/?group=completed';
my $TAG     = 'M8GC';               # sigle de l'équipe sur les pages de match
my %JOUEUSES = (                    # identifiant VLR.gg => identifiant du site
  39057 => 'safiaa',
  30186 => 'nami',
  47911 => 'berryx',
  21158 => 'marti',
  29442 => 'wens',
);

# Tournois comptés : les compétitions officielles VCT Game Changers
sub tournoi_retenu { return $_[0] =~ /Game Changers/i }

my $CACHE  = 'data/vlr-matchs.json';
my $SORTIE = 'js/stats-valorant-gc.js';
my $DEPOT  = $ENV{GITHUB_REPOSITORY} || 'Kaaption/gentle-stats';
my $UA     = "gentle-stats/1.0 (https://github.com/$DEPOT)";

# ---------- Outils ----------
my $json = JSON::PP->new->utf8->canonical->pretty;

sub telecharger {
  my $url = shift;
  sleep 2;  # on reste poli avec le serveur
  my $contenu = `curl -sSfL --compressed -A "$UA" "$url"`;
  die "Échec du téléchargement de $url\n" if $? != 0;
  return $contenu;
}

sub valeur {  # valeur "les deux côtés" d'une case de stats
  my ($ligne, $col) = @_;
  my ($v) = $ligne =~ /data-col="$col"[^>]*>(?:<span[^>]*>)*?<span class="side mod-both[^"]*">\s*([^<]*)</s;
  return $v;
}

# Lit une page de match : tournoi, date et stats des joueuses sur toute la série
sub lire_match {
  my $html = shift;

  my ($evt) = $html =~ /class="match-header-event[^"]*".*?<div[^>]*>(.*?)<\/div>/s;
  my ($date) = $html =~ /data-utc-ts="(\d{4}-\d\d-\d\d)/;
  return unless defined $evt && $date;
  $evt =~ s/<[^>]+>/ /g;
  $evt =~ s/\s+/ /g;
  $evt =~ s/^ | $//g;

  # Tableau "All Maps" (toute la série)
  my ($bloc) = $html =~ /class="vm-stats-game[^"]*" data-game-id="all">(.*?)(?:class="vm-stats-game[^"]*" data-game-id=|\z)/s;
  my %stats;
  if (defined $bloc) {
    for my $ligne (split /<div class="ovw-row">/, $bloc) {
      my ($id) = $ligne =~ /href="\/player\/(\d+)\// or next;
      next unless $ligne =~ /ovw-player-tag[^>]*>\s*\Q$TAG\E\s*</;
      my ($k, $a, $hs) = (valeur($ligne, 'kills'), valeur($ligne, 'assists'), valeur($ligne, 'hsp'));
      next unless defined $k && $k =~ /^\d+$/;
      $hs = defined $hs && $hs =~ /(\d+)/ ? $1 : undef;
      $stats{$id} = { kills => $k + 0, assists => ($a // 0) + 0, hs => $hs };
    }
  }
  # Agents joués : un agent par joueuse sur chaque map de la série
  while ($html =~ /class="vm-stats-game[^"]*" data-game-id="\d+">(.*?)(?=class="vm-stats-game[^"]*" data-game-id=|\z)/gs) {
    my $map = $1;
    for my $ligne (split /<div class="ovw-row">/, $map) {
      my ($id) = $ligne =~ /href="\/player\/(\d+)\// or next;
      next unless $ligne =~ /ovw-player-tag[^>]*>\s*\Q$TAG\E\s*</;
      my ($agent) = $ligne =~ /mod-agent[^>]*><img[^>]*title="([^"]+)"/ or next;
      $stats{$id}{agents}{$agent}++ if $stats{$id};
    }
  }

  # Totaux de toute l'équipe sur la série (toutes les joueuses de Gentle Mates GC, remplaçantes comprises)
  my %equipe = (kills => 0, assists => 0);
  for my $s (values %stats) {
    $equipe{kills}   += $s->{kills};
    $equipe{assists} += $s->{assists};
  }
  return { tournoi => $evt, date => $date, stats => \%stats, equipe => \%equipe };
}

# ---------- Matchs déjà connus ----------
my $cache = {};
if (-e $CACHE) {
  open my $fh, '<:raw', $CACHE or die "$CACHE : $!\n";
  $cache = $json->decode(do { local $/; <$fh> });
}

# ---------- Liste des matchs terminés de l'équipe ----------
my $liste = telecharger($EQUIPE);
my %trouves;
while ($liste =~ m{<a href="(/(\d+)/[a-z0-9-]+)"[^>]*class="wf-card fc-flex m-item"}g) {
  $trouves{$2} = "https://www.vlr.gg$1";
}
die "Aucun match trouvé sur la page de l'équipe : VLR.gg a peut-être changé de format\n" unless %trouves;

# ---------- Lecture des nouveaux matchs ----------
for my $id (sort { $a <=> $b } keys %trouves) {
  # déjà connu (les anciens matchs sans agents sont relus une fois)
  next if $cache->{$id} && (!$cache->{$id}{compte} || $cache->{$id}{agents_lus});
  my $match = lire_match(telecharger($trouves{$id}));
  unless ($match) {
    warn "Match $id : page illisible, ignoré pour aujourd'hui\n";
    next;
  }

  unless (tournoi_retenu($match->{tournoi})) {
    $cache->{$id} = { date => $match->{date}, tournoi => $match->{tournoi}, compte => JSON::PP::false };
    print "  ignoré : $match->{date} $match->{tournoi} ($id)\n";
    next;
  }

  my %nos_stats = map { $JOUEUSES{$_} => $match->{stats}{$_} } grep { $JOUEUSES{$_} } keys %{ $match->{stats} };
  unless (%nos_stats) {
    print "  sans stats pour l'instant : $match->{date} $match->{tournoi} ($id)\n";
    next;
  }

  $cache->{$id} = {
    date    => $match->{date},
    tournoi => $match->{tournoi},
    compte  => JSON::PP::true,
    joueuses => \%nos_stats,
    equipe  => $match->{equipe},
    agents_lus => JSON::PP::true,
  };
  print "  compté : $match->{date} $match->{tournoi} ($id)\n";
}

# ---------- Totaux ----------
# Agents : nombre de maps jouées avec chaque agent.
# Taux de headshots : moyenne simple des taux donnés par VLR.gg pour chaque match.
# Part de l'équipe : kills (ou assists) de la joueuse / kills (ou assists) de toute l'équipe,
# sur les seuls matchs qu'elle a joués. Une joueuse arrivée plus tard n'est donc pas pénalisée.
my %totaux = map { $_ => { matchs => 0, kills => 0, assists => 0, hs_somme => 0, hs_matchs => 0,
                           kills_equipe => 0, assists_equipe => 0 } } values %JOUEUSES;
my $nb_matchs = 0;
for my $match (values %$cache) {
  next unless $match->{compte};
  $nb_matchs++;
  for my $j (keys %{ $match->{joueuses} }) {
    my $s = $match->{joueuses}{$j};
    $totaux{$j}{matchs}++;
    $totaux{$j}{kills}   += $s->{kills};
    $totaux{$j}{assists} += $s->{assists};
    $totaux{$j}{kills_equipe}   += $match->{equipe}{kills};
    $totaux{$j}{assists_equipe} += $match->{equipe}{assists};
    $totaux{$j}{agents}{$_} += $s->{agents}{$_} for keys %{ $s->{agents} || {} };
    if (defined $s->{hs}) {
      $totaux{$j}{hs_somme}  += $s->{hs};
      $totaux{$j}{hs_matchs}++;
    }
  }
}
die "Aucun match compté : la page VLR.gg a peut-être changé de format\n" unless $nb_matchs;

my %stats;
for my $j (keys %totaux) {
  my $t = $totaux{$j};
  $stats{$j} = {
    matchs  => $t->{matchs},
    kills   => $t->{kills},
    assists => $t->{assists},
    hs      => $t->{hs_matchs} ? 0 + sprintf('%.1f', $t->{hs_somme} / $t->{hs_matchs}) : 0,
    part_kills   => $t->{kills_equipe}   ? 0 + sprintf('%.1f', 100 * $t->{kills}   / $t->{kills_equipe})   : 0,
    part_assists => $t->{assists_equipe} ? 0 + sprintf('%.1f', 100 * $t->{assists} / $t->{assists_equipe}) : 0,
    agents       => $t->{agents} || {},
  };
}

# ---------- Images des agents ----------
# Une image par agent dans img/agents/<nom>.png ; celle d'un nouvel agent est copiée depuis VLR.gg.
mkdir 'img/agents' unless -d 'img/agents';
my %agents = map { %{ $_->{agents} } } values %stats;
for my $agent (sort keys %agents) {
  my $fichier = 'img/agents/' . (lc($agent) =~ s/[^a-z0-9]//gr) . '.png';
  next if -e $fichier;
  my $url = 'https://www.vlr.gg/img/vlr/game/agents/' . (lc($agent) =~ s/[^a-z0-9]//gr) . '.png';
  sleep 2;
  system('curl', '-sSfL', '-A', $UA, '-o', $fichier, $url) == 0
    ? print "  image ajoutée : $fichier\n"
    : do { unlink $fichier; warn "Image introuvable pour l'agent $agent ($url)\n" };
}

# ---------- Écriture des fichiers ----------
mkdir 'data' unless -d 'data';
open my $fc, '>:raw', $CACHE or die "$CACHE : $!\n";
print $fc $json->encode($cache);
close $fc;

my $court = JSON::PP->new->utf8->canonical;
open my $fs, '>:raw', $SORTIE or die "$SORTIE : $!\n";
print $fs "// Fichier généré automatiquement depuis VLR.gg : ne pas modifier à la main.\n";
print $fs "// Réglages (joueuses, tournois comptés) : scripts/maj-stats-vlr.pl\n";
print $fs "const STATS = {\n";
print $fs "  $_: ", $court->encode($stats{$_}), ",\n" for sort keys %stats;
print $fs "};\n";
print $fs "const STATS_SOURCE = ", $court->encode({ matchs => $nb_matchs }), ";\n";
close $fs;

print "$nb_matchs matchs comptés.\n";
