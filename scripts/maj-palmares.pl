#!/usr/bin/perl
# Transforme la réponse de l'API Liquipedia (page "<équipe>/Results")
# en fichier js/palmares-<jeu>.js, avec uniquement les top 1, 2, 3 et 3-4.
#
# Utilisation : perl scripts/maj-palmares.pl resultats.json adresse-de-la-page [filtre] > js/palmares-<jeu>.js
#   filtre (facultatif) : ne garder que les tournois dont le nom correspond, ex. "Call of Duty League|Invitational"
#   Sur une page "Player_Results" (Fortnite), les joueurs de chaque résultat sont ajoutés.
use strict;
use warnings;
use JSON::PP;

my $fichier = shift or die "Indique le fichier JSON de Liquipedia\n";
my $source  = shift // 'https://liquipedia.net/rocketleague/Gentle_Mates/Results';
my $filtre  = shift;
open my $fh, '<:raw', $fichier or die "Impossible d'ouvrir $fichier : $!\n";
my $brut = do { local $/; <$fh> };
close $fh;

my $html = JSON::PP->new->utf8->decode($brut)->{parse}{text}
  or die "Réponse Liquipedia inattendue (pas de champ parse.text)\n";

my %LIBELLES = ('1' => '1er', '2' => '2eme', '3' => '3eme', '3-4' => '3-4eme');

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

my @resultats;
for my $ligne (split /<tr\b/, $html) {
  next unless $ligne =~ /row--body/;

  my ($date) = $ligne =~ /<td[^>]*>(\d{4}-\d\d-\d\d)</ or next;
  my ($place) = $ligne =~ /placement-text">(.*?)<\/span>/ or next;
  $place = texte($place);

  # "1st" -> 1, "2nd" -> 2, "3rd" -> 3, "3rd - 4th" -> 3-4 ; le reste est ignoré
  my $code;
  if    ($place =~ /^1st$/)            { $code = '1' }
  elsif ($place =~ /^2nd$/)            { $code = '2' }
  elsif ($place =~ /^3rd$/)            { $code = '3' }
  elsif ($place =~ /^3rd - 4th$/)      { $code = '3-4' }
  else                                 { next }

  # Nom du tournoi : dernière cellule triable qui ne contient qu'un lien texte
  # (la première est le tier : "S-Tier", "Qualifier"...)
  my @liens = $ligne =~ /<td[^>]*data-sort-value="[^"]*"><a [^>]*>([^<]+)<\/a><\/td>/g;
  next unless @liens >= 2;
  my $tournoi = texte($liens[-1]);
  next if defined $filtre && length $filtre && $tournoi !~ /$filtre/i;

  # Joueurs (pages "Player_Results", ex. Fortnite) : noms de la cellule des joueurs
  my @joueurs;
  if ($source =~ /Player_Results/ && $ligne =~ /block-players-wrapper(.*?)<\/td>/s) {
    @joueurs = map { texte($_) } $1 =~ /<span class="name"[^>]*><a [^>]*>([^<]+)<\/a>/g;
  }

  my ($a, $m, $j) = split /-/, $date;
  push @resultats, {
    place   => $LIBELLES{$code},
    tournoi => $tournoi,
    date    => "$j/$m/$a",
    iso     => $date,
    (@joueurs ? (joueurs => \@joueurs) : ()),
  };
}

# Sécurité : si Liquipedia change sa page, on n'écrase pas le palmarès existant.
die "Aucun résultat trouvé : la page Liquipedia a peut-être changé de format\n"
  unless @resultats;

# Du plus récent au plus ancien ; pour un même tournoi le même jour, la meilleure place d'abord
my %ORDRE = ('1er' => 1, '2eme' => 2, '3eme' => 3, '3-4eme' => 4);
@resultats = sort { $b->{iso} cmp $a->{iso} || $a->{tournoi} cmp $b->{tournoi} || $ORDRE{ $a->{place} } <=> $ORDRE{ $b->{place} } } @resultats;

my $json = JSON::PP->new->utf8->canonical;
binmode STDOUT, ':raw';
print "// Fichier généré automatiquement depuis Liquipedia : ne pas modifier à la main.\n";
print "// Source : $source (CC-BY-SA 3.0)\n";
print "const PALMARES = [\n";
print "  ", $json->encode($_), ",\n" for @resultats;
print "];\n";
