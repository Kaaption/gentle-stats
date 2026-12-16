#!/usr/bin/perl
# Additionne les buts, saves et démos des joueurs de Gentle Mates sur sarpbc.org,
# match par match, pour les tournois RLCS et Coupe de France Slash (3v3 uniquement).
#
# Utilisation : perl scripts/maj-stats.pl [pages sarpbc supplémentaires à parcourir]
#   - lit la liste des derniers matchs de l'équipe sur sarpbc.org
#   - garde en mémoire les matchs déjà comptés dans data/sarpbc-matchs.json
#   - écrit les totaux dans js/stats-rocket-league.js
use strict;
use warnings;
use JSON::PP;

# ---------- Réglages ----------
my $DEPUIS  = '2026-10-28';           # arrivée de Zen chez Gentle Mates (année-mois-jour)
my %COACHS  = (                        # identifiant du site => arrivée comme coach (année-mois-jour)
  ferra => '2026-11-25',
);
my $EQUIPE  = 'gentle-mates-alpine';  # identifiant de l'équipe sur sarpbc.org
my %JOUEURS = (                       # identifiant sarpbc => identifiant du site
  'zen-aidan-hui' => 'zen',
  'atow'          => 'atow',
  'vatira'        => 'vatira',
);

# Tournois comptés : RLCS (dont le "Club Championship") et Coupe de France Slash, pas de 2v2 ni 1v1
sub tournoi_retenu {
  my $nom = shift;
  return 0 if $nom =~ /\b[12]v[12]\b/i;
  return $nom =~ /RLCS|Club Championship|Coupe de France Slash/i;
}

my $CACHE  = 'data/sarpbc-matchs.json';
my $SORTIE = 'js/stats-rocket-league.js';
my $DEPOT  = $ENV{GITHUB_REPOSITORY} || 'Kaaption/gentle-stats';
my $UA     = "gentle-stats/1.0 (https://github.com/$DEPOT)";

# ---------- Outils ----------
my $json = JSON::PP->new->utf8->canonical->pretty;

sub telecharger {
  my $url = shift;
  sleep 1;  # on reste poli avec le serveur
  my $contenu = `curl -sSfL --compressed -A "$UA" -H "Accept: text/markdown" "$url"`;
  die "Échec du téléchargement de $url\n" if $? != 0;
  return $contenu;
}

my %MOIS = (Jan=>1, Feb=>2, Mar=>3, Apr=>4, May=>5, Jun=>6, Jul=>7, Aug=>8, Sep=>9, Oct=>10, Nov=>11, Dec=>12);

# Lit une page de match : tournoi, date et stats de Gentle Mates sur toute la série
sub lire_match {
  my $md = shift;

  my ($tournoi) = $md =~ /\[([^\]]+)\]\(https:\/\/sarpbc\.org\/tournaments\//;
  my ($m, $j, $a) = $md =~ /^(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec) (\d{1,2}), (\d{4}),/m;
  return unless $tournoi && $a;
  my $date = sprintf '%04d-%02d-%02d', $a, $MOIS{$m}, $j;

  # Tableau "Player stats across the series" de Gentle Mates
  my %stats;
  my @lignes = split /\r?\n/, $md;
  for my $i (0 .. $#lignes) {
    # en-tête du tableau : | [Gentle Mates](.../team/gentle-mates-alpine) | G | A | Sv | Sh | D |
    next unless $lignes[$i] =~ /^\|.*\/team\/\Q$EQUIPE\E\).*\|\s*G\s*\|/;
    my @cols = map { s/^\s+|\s+$//gr } split /\|/, $lignes[$i];
    my %index = map { $cols[$_] => $_ } 0 .. $#cols;
    for my $ligne (@lignes[$i + 2 .. $#lignes]) {
      last unless $ligne =~ /^\|/;
      my ($slug) = $ligne =~ /\/player\/([a-z0-9-]+)\)/ or next;
      my @cases = map { s/^\s+|\s+$//gr } split /\|/, $ligne;
      $stats{$slug} = {
        buts  => $cases[$index{G}]  + 0,
        saves => $cases[$index{Sv}] + 0,
        demos => $cases[$index{D}]  + 0,
      };
    }
    last;  # le premier tableau est celui de toute la série
  }
  # Score de chaque manche ("Game") : gagnée ou perdue par Gentle Mates
  my %manches = (gagnees => 0, perdues => 0);
  for my $ligne (@lignes) {
    next unless $ligne =~ /^\d+\. Game \d+ /;
    my @equipes = $ligne =~ /\]\(https:\/\/sarpbc\.org\/team\/([a-z0-9-]+)\)/g;
    my ($s1, $s2) = $ligne =~ /\)(\d+)\x{e2}\x{80}\x{93}(\d+) \[/ or next;
    next unless @equipes == 2 && $s1 != $s2;
    my $nous_premiers = $equipes[0] eq $EQUIPE;
    next unless $nous_premiers || $equipes[1] eq $EQUIPE;
    my $gagne = $nous_premiers ? $s1 > $s2 : $s2 > $s1;
    $manches{ $gagne ? 'gagnees' : 'perdues' }++;
  }
  return { tournoi => $tournoi, date => $date, stats => \%stats, manches => \%manches };
}

# ---------- Matchs déjà connus ----------
my $cache = {};
if (-e $CACHE) {
  open my $fh, '<:raw', $CACHE or die "$CACHE : $!\n";
  $cache = $json->decode(do { local $/; <$fh> });
}

# ---------- Recherche des matchs de l'équipe ----------
my @pages = ("https://sarpbc.org/team/$EQUIPE?tab=matches", @ARGV);
my %trouves;
for my $page (@pages) {
  my $md = telecharger($page);
  while ($md =~ m{https://sarpbc\.org/matches/(\d+)/([a-z0-9-]+)}g) {
    my ($id, $slug) = ($1, $2);
    $trouves{$id} = "https://sarpbc.org/matches/$id/$slug" if $slug =~ /\Q$EQUIPE\E|gentle-mates/;
  }
}

# ---------- Lecture des nouveaux matchs ----------
for my $id (sort { $a <=> $b } keys %trouves) {
  # déjà connu (les anciens matchs sans scores de manches sont relus une fois)
  next if $cache->{$id} && (!$cache->{$id}{compte} || $cache->{$id}{manches});
  my $match = lire_match(telecharger($trouves{$id}));
  unless ($match) {
    warn "Match $id : page illisible, ignoré pour aujourd'hui\n";
    next;
  }

  if ($match->{date} lt $DEPUIS || !tournoi_retenu($match->{tournoi})) {
    $cache->{$id} = { date => $match->{date}, tournoi => $match->{tournoi}, compte => JSON::PP::false };
    print "  ignoré : $match->{date} $match->{tournoi} ($id)\n";
    next;
  }

  my %nos_stats = map { $JOUEURS{$_} => $match->{stats}{$_} } grep { $JOUEURS{$_} } keys %{ $match->{stats} };
  unless (%nos_stats) {
    # match pas encore joué ou replays pas encore importés : on réessaiera demain
    print "  sans stats pour l'instant : $match->{date} $match->{tournoi} ($id)\n";
    next;
  }

  $cache->{$id} = {
    date    => $match->{date},
    tournoi => $match->{tournoi},
    compte  => JSON::PP::true,
    joueurs => \%nos_stats,
    manches => $match->{manches},
  };
  print "  compté : $match->{date} $match->{tournoi} ($id)\n";
}

# ---------- Totaux ----------
my %totaux = map { $_ => { buts => 0, saves => 0, demos => 0 } } values %JOUEURS;
my $nb_matchs = 0;
for my $match (values %$cache) {
  next unless $match->{compte} && $match->{date} ge $DEPUIS;
  $nb_matchs++;
  for my $joueur (keys %{ $match->{joueurs} }) {
    $totaux{$joueur}{$_} += $match->{joueurs}{$joueur}{$_} for qw(buts saves demos);
  }
}
die "Aucun match compté : la page sarpbc.org a peut-être changé de format\n" unless $nb_matchs;

# Coachs : maps (manches) gagnées et perdues, seulement depuis leur arrivée comme coach
my %coachs = map { $_ => { gagnees => 0, perdues => 0, depuis => join('/', reverse split /-/, $COACHS{$_}) } } keys %COACHS;
for my $match (values %$cache) {
  next unless $match->{compte} && $match->{manches};
  for my $c (keys %COACHS) {
    next if $match->{date} lt $COACHS{$c};
    $coachs{$c}{$_} += $match->{manches}{$_} for qw(gagnees perdues);
  }
}

# ---------- Écriture des fichiers ----------
mkdir 'data' unless -d 'data';
open my $fc, '>:raw', $CACHE or die "$CACHE : $!\n";
print $fc $json->encode($cache);
close $fc;

my ($a, $m, $j) = split /-/, $DEPUIS;
my $court = JSON::PP->new->utf8->canonical;
open my $fs, '>:raw', $SORTIE or die "$SORTIE : $!\n";
print $fs "// Fichier généré automatiquement depuis sarpbc.org : ne pas modifier à la main.\n";
print $fs "// Réglages (date de départ, tournois comptés) : scripts/maj-stats.pl\n";
print $fs "const STATS = {\n";
print $fs "  $_: ", $court->encode($totaux{$_}), ",\n" for sort keys %totaux;
print $fs "};\n";
print $fs "const STATS_SOURCE = ", $court->encode({ depuis => "$j/$m/$a", matchs => $nb_matchs }), ";\n";
print $fs "const STATS_COACHS = {\n";
print $fs "  $_: ", $court->encode($coachs{$_}), ",\n" for sort keys %coachs;
print $fs "};\n";
close $fs;

print "$nb_matchs matchs comptés.\n";
