#!/usr/bin/perl
# Palmarès Warzone depuis Liquipedia : tops 1, 2, 3 et 3-4 de l'équipe, depuis son arrivée chez Gentle Mates.
# La page de résultats de l'équipe est incomplète : beaucoup de tournois y sont inscrits au nom des joueurs.
# On lit donc la page "<joueur>/Results" de deux titulaires (sur un trio, deux pages suffisent
# pour voir tous les tournois joués par au moins deux membres de l'équipe).
# Gardés : les tournois S, A et B-Tier joués sous le nom de M8, ou avec au moins deux joueurs M8 ensemble.
# Ignorés : qualifications, petits tournois (C et D-Tier), showmatchs et tournois joués avec un autre club.
#
# Utilisation : perl scripts/maj-palmares-warzone.pl [resultats.json ...] > js/palmares-warzone.js
#   (fichiers déjà téléchargés, pour les tests)
# Changement d'effectif : mettre à jour %JOUEURS, et @PAGES si un des deux joueurs lus s'en va.
use strict;
use warnings;
use JSON::PP;

# Pseudo Liquipedia => arrivée et départ de chez M8
my %JOUEURS = (
  Enkeo    => ['2025-04-05', '9999-12-31'],
  Gromalok => ['2025-04-05', '9999-12-31'],
  HalloW   => ['2025-04-05', '2026-11-23'],
  Niasen   => ['2026-11-25', '9999-12-31'],
);
my @PAGES = qw(Enkeo Gromalok);
my $DEBUT = '2025-04-05';
my $TIERS = qr/^[SAB]-Tier$/;

my $DEPOT = $ENV{GITHUB_REPOSITORY} || 'Kaaption/gentle-stats';
my $UA    = "gentle-stats/1.0 (https://github.com/$DEPOT)";
my $API   = 'https://liquipedia.net/callofduty/api.php';

sub texte {
  my $t = shift;
  $t =~ s/<[^>]+>//g;
  $t =~ s/&#160;|&nbsp;/ /g;
  $t =~ s/&#(\d+);/chr($1)/ge;
  $t =~ s/&amp;/&/g;
  $t =~ s/&quot;/"/g;
  $t =~ s/\s+/ /g;
  $t =~ s/^ | $//g;
  return $t;
}

# "1st" -> 1er, "2nd" -> 2eme, "3rd - 4th" -> 3-4eme
sub libelle {
  my @n = @_;
  return @n == 1 && $n[0] == 1 ? '1er' : join('-', @n) . 'eme';
}

my @sources = @ARGV ? map { my $f = $_; sub {
  open my $fh, '<:raw', $f or die "$f : $!\n";
  local $/; <$fh>;
} } @ARGV : map { my $page = $_; sub {
  sleep 30;   # Liquipedia demande 30 s entre deux requêtes "parse"
  my $brut = `curl -sSf --compressed -A "$UA" "$API?action=parse&page=$page/Results&prop=text&format=json&formatversion=2"`;
  die "Échec du téléchargement de $page/Results\n" if $? != 0;
  $brut;
} } @PAGES;

my %resultats;   # clé : date|tournoi|place, pour ne compter qu'une fois un tournoi vu sur les deux pages
for my $source (@sources) {
  my $html = decode_json($source->())->{parse}{text} or die "Réponse Liquipedia inattendue\n";
  my $lignes = 0;
  for my $ligne (split /<tr\b/, $html) {
    next unless $ligne =~ /row--body/;
    my ($date) = $ligne =~ /<td[^>]*>(\d{4}-\d\d-\d\d)</ or next;
    my ($place) = $ligne =~ /placement-text">(.*?)<\/span>/ or next;
    my @liens = $ligne =~ /<td[^>]*data-sort-value="[^"]*"><a [^>]*>([^<]+)<\/a><\/td>/g;
    next unless @liens >= 2;
    $lignes++;
    next if $date lt $DEBUT || texte($liens[0]) !~ $TIERS;
    my @chiffres = texte($place) =~ /(\d+)/g;
    next unless "@chiffres" =~ /^(1|2|3|3 4)$/;

    # Sous le nom de M8, ou au moins deux joueurs M8 à cette date
    my %noms = map { texte($_) => 1 } $ligne =~ /<span class="name"[^>]*>(.*?)<\/span>/g;
    my $m8 = grep { $noms{$_} && $date ge $JOUEURS{$_}[0] && $date le $JOUEURS{$_}[1] } keys %JOUEURS;
    next unless $m8 >= 2 || $ligne =~ /data-sort-value="Gentle Mates\/Warzone"/;

    my $tournoi = texte($liens[-1]);
    my ($a, $m, $j) = split /-/, $date;
    $resultats{"$date|$tournoi|@chiffres"} = {
      date => "$j/$m/$a", iso => $date, place => libelle(@chiffres), tournoi => $tournoi,
    };
  }
  # Sécurité : si Liquipedia change sa page, on n'écrase pas le palmarès existant.
  die "Aucun résultat trouvé : la page Liquipedia a peut-être changé de format\n" unless $lignes;
}
die "Aucun podium trouvé\n" unless %resultats;

my $json = JSON::PP->new->utf8->canonical;
binmode STDOUT, ':raw';
print "// Fichier généré automatiquement depuis Liquipedia : ne pas modifier à la main.\n";
print "// Source : https://liquipedia.net/callofduty/<joueur>/Results (CC-BY-SA 3.0) ; réglages : scripts/maj-palmares-warzone.pl\n";
print "const PALMARES = [\n";
print "  ", $json->encode($_), ",\n"
  for sort { $b->{iso} cmp $a->{iso} || $a->{tournoi} cmp $b->{tournoi} || $a->{place} cmp $b->{place} } values %resultats;
print "];\n";
