#!/usr/bin/perl
# Stats Fortnite depuis Liquipedia : Majors FNCS (Grand Finals) et FNCS Global Championship,
# en trio et en duo, et FNCS Duo Reload de l'EWC (Reload Elite Series), seulement les tournois joués sous le maillot de Gentle Mates.
# Liquipedia donne la place et les kills de chaque équipe, game par game (pas les kills de chaque joueur) :
# les kills affichés sont donc ceux du trio ou du duo.
#
# Utilisation : perl scripts/maj-stats-fortnite.pl resultats.json
#   resultats.json : réponse de l'API Liquipedia pour la page "Gentle_Mates/Player_Results"
#   (déjà téléchargée pour le palmarès) ; elle dit quelles équipes ont joué quels tournois chez M8.
#   - lit la page de chaque tournoi (wikitexte, une requête toutes les 2 s)
#   - garde en mémoire les tournois terminés dans data/fortnite-tournois.json
#   - écrit js/stats-fortnite.js
use strict;
use warnings;
use JSON::PP;

# ---------- Réglages ----------
my $TOURNOIS = qr/Major [0-9]+: [^-]+ - Grand Finals|Global Championship(?! Last)/;  # Majors et Worlds FNCS
my %JOUEURS  = (                       # pseudo Liquipedia => identifiant du site
  Sky => 'sky', Scroll => 'scroll', Pollo => 'pollo', Rax => 'rax', Vanyak3kk => 'vanyak', Akiira => 'akiira',
);
my %FORMATS  = (3 => 'trio', 2 => 'duo');   # nombre de joueurs => format
# FNCS Duo Reload de l'EWC : Reload Elite Series (Championship et finales de qualification), en duo
my $RELOAD   = qr/^(?!.*Heat).*Reload Elite Series/; # finales de qualification et Championship, pas les heats

my $DEPOT  = $ENV{GITHUB_REPOSITORY} || 'Kaaption/gentle-stats';
my $UA     = "gentle-stats/1.0 (https://github.com/$DEPOT)";
my $CACHE  = 'data/fortnite-tournois.json';
my $SORTIE = 'js/stats-fortnite.js';

my $json  = JSON::PP->new->utf8->canonical->pretty;
my $court = JSON::PP->new->utf8->canonical;

sub texte {
  my $t = shift;
  $t =~ s/<[^>]+>//g;
  $t =~ s/&#160;|&nbsp;/ /g;
  $t =~ s/&amp;/&/g;
  $t =~ s/\s+/ /g;
  $t =~ s/^ | $//g;
  return $t;
}

sub wikitexte {  # contenu d'une page Liquipedia (API "query", 2 s entre deux requêtes)
  my $page = shift;
  sleep 2;
  my $url = "https://liquipedia.net/fortnite/api.php?action=query&prop=revisions&rvprop=content&rvslots=main"
          . "&format=json&formatversion=2&redirects=1&titles=$page";
  my $brut = `curl -sSf --compressed -A "$UA" "$url"`;
  die "Échec du téléchargement de $page\n" if $? != 0;
  my $p = decode_json($brut)->{query}{pages}[0];
  return $p->{revisions}[0]{slots}{main}{content} // '';
}

# Games d'une équipe sur une page :
# {{3Opponent|A|B|C|m1={{MS|place|kills}}|m2=...}} pour un trio, {{2Opponent|A|B|...}} pour un duo.
# Les noms sont à la suite (A|B|C) ou nommés (p1=A|p2=B|p3=C).
sub games_equipe {
  my ($texte, @equipe) = @_;
  my $n = @equipe;
  my %cherche = map { lc($_) => 1 } @equipe;
  my @games;
  while ($texte =~ /\{\{${n}Opponent\|([^\n]*)/g) {
    my $ligne = $1;
    my @morceaux = split /\|/, ($ligne =~ /^([^{]*)/)[0];
    my @noms = grep { length } map { /^p\d=(.*)$/ ? $1 : /=/ ? () : $_ } @morceaux;
    @noms = @noms[0 .. $n - 1] if @noms > $n;
    next unless @noms == $n && !grep { !$cherche{ lc($_ =~ s/^\s+|\s+$//gr) } } @noms;
    while ($ligne =~ /\bm\d+=\{\{MS\|(\d+)\|(\d+)\}\}/g) {
      push @games, { place => $1 + 0, kills => $2 + 0 };
    }
  }
  return @games;
}

# ---------- Tournois joués en trio ou en duo chez M8 ----------
my $fichier = shift or die "Indique le fichier JSON de Liquipedia (Gentle_Mates/Player_Results)\n";
open my $fh, '<:raw', $fichier or die "$fichier : $!\n";
my $html = decode_json(do { local $/; <$fh> })->{parse}{text} or die "Réponse Liquipedia inattendue\n";

my @participations;
for my $ligne (split /<tr\b/, $html) {
  next unless $ligne =~ /row--body/;
  my ($date) = $ligne =~ /<td[^>]*>(\d{4}-\d\d-\d\d)</ or next;
  my @liens = $ligne =~ /<td[^>]*data-sort-value="[^"]*"><a href="\/fortnite\/([^"]+)"[^>]*>([^<]+)<\/a><\/td>/g;
  next unless @liens >= 4;
  my ($page, $nom) = @liens[-2, -1];
  $nom = texte($nom);
  my $reload = $nom =~ $RELOAD;
  next unless $reload || $nom =~ $TOURNOIS;
  my ($cellule) = $ligne =~ /block-players-wrapper(.*?)<\/td>/s or next;
  my @equipe = map { texte($_) } $cellule =~ /<span class="name"[^>]*><a [^>]*>([^<]+)<\/a>/g;
  my $format = $FORMATS{ scalar @equipe } or next;   # trios et duos uniquement
  if ($reload) { next unless $format eq 'duo'; $format = 'reload' }
  next unless grep { $JOUEURS{$_} } @equipe;          # au moins un joueur de l'effectif actuel
  push @participations, { date => $date, tournoi => $nom, page => $page, format => $format, equipe => \@equipe };
}

# ---------- Games de chaque participation ----------
my $cache = {};
if (-e $CACHE) {
  open my $fc, '<:raw', $CACHE or die "$CACHE : $!\n";
  $cache = $json->decode(do { local $/; <$fc> });
}
my $limite = do { my @t = gmtime(time - 3 * 86400); sprintf '%04d-%02d-%02d', $t[5] + 1900, $t[4] + 1, $t[3] };
my $erreurs = 0;

for my $p (@participations) {
  my $cle = "$p->{page}|" . join('/', sort @{ $p->{equipe} });
  next if $cache->{$cle} && $p->{date} lt $limite;   # tournoi terminé, déjà lu
  my @games = eval {
    my @g = games_equipe(wikitexte($p->{page}), @{ $p->{equipe} });
    # Page d'ensemble de la saison (Worlds) : les games sont sur la sous-page Grand_Finals
    @g = games_equipe(wikitexte("$p->{page}/Grand_Finals"), @{ $p->{equipe} }) unless @g;
    @g;
  };
  if ($@) { warn $@; $erreurs++; next }
  unless (@games) { warn "Pas de games trouvées : $p->{tournoi} (@{ $p->{equipe} })\n"; next }
  my $kills = 0;
  $kills += $_->{kills} for @games;
  $cache->{$cle} = { %$p, games => scalar @games, victoires => scalar(grep { $_->{place} == 1 } @games), kills => $kills };
  print "  $p->{date} $p->{tournoi} ($p->{format} : @{ $p->{equipe} }) : ", scalar @games, " games\n";
}

# ---------- Totaux par joueur et par format ----------
# Taux de victoire : games gagnées (Top 1) / games jouées. Kills par game : kills de l'équipe / games.
my %stats;
for my $id (values %JOUEURS) {
  $stats{$id}{$_} = { tournois => 0, games => 0, victoires => 0, kills => 0 } for values(%FORMATS), 'reload';
}
# Seuls les tournois encore retenus comptent (ex. heats retirés) : les autres sortent aussi du cache
my %retenus = map { ("$_->{page}|" . join('/', sort @{ $_->{equipe} })) => 1 } @participations;
delete $cache->{$_} for grep { !$retenus{$_} } keys %$cache;
for my $t (values %$cache) {
  for my $nom (@{ $t->{equipe} }) {
    my $id = $JOUEURS{$nom} or next;
    my $s = $stats{$id}{ $t->{format} } or next;
    $s->{tournois}++;
    $s->{$_} += $t->{$_} for qw(games victoires kills);
  }
}
for my $s (map { values %$_ } values %stats) {
  $s->{taux}           = $s->{games} ? 0 + sprintf('%.1f', 100 * $s->{victoires} / $s->{games}) : 0;
  $s->{kills_par_game} = $s->{games} ? 0 + sprintf('%.2f', $s->{kills} / $s->{games}) : 0;
}

# ---------- Écriture ----------
mkdir 'data' unless -d 'data';
open my $fc, '>:raw', $CACHE or die "$CACHE : $!\n";
print $fc $json->encode($cache);
close $fc;

open my $fs, '>:raw', $SORTIE or die "$SORTIE : $!\n";
print $fs "// Fichier généré automatiquement depuis Liquipedia : ne pas modifier à la main.\n";
print $fs "// Réglages (joueurs, tournois comptés) : scripts/maj-stats-fortnite.pl\n";
print $fs "const STATS = {\n";
print $fs "  $_: ", $court->encode($stats{$_}), ",\n" for sort keys %stats;
print $fs "};\n";
close $fs;

exit($erreurs ? 1 : 0);
