#!/usr/bin/perl
# Transforme la réponse de l'API Liquipedia (page "<équipe>/Results")
# en fichier js/palmares-<jeu>.js, avec uniquement les top 1, 2, 3 et 3-4
# (ou tous les classements pour les tournois choisis).
#
# Utilisation : perl scripts/maj-palmares.pl resultats.json adresse-de-la-page [filtre] [tout] [depuis] [ecartes] > js/palmares-<jeu>.js
#   filtre (facultatif) : ne garder que les tournois dont le nom correspond, ex. "Call of Duty League|Invitational"
#   tout (facultatif) : tournois dont on garde tous les classements, pas seulement les tops, ex. "VCT|Game Changers"
#   depuis (facultatif) : AAAA-MM-JJ, résultats plus anciens ignorés (joueur arrivé en cours de route, ex. AoE)
#   ecartes (facultatif) : catégories Liquipedia ignorées, ex. "Qualifier|Weekly"
#   Les showmatchs sont toujours ignorés.
#   Sur une page "Player_Results" (Fortnite), les joueurs de chaque résultat sont ajoutés.
#   Sur le wiki TFT aussi (jeu individuel), avec le nom actuel du joueur et non le pseudo utilisé ce jour-là.
use strict;
use warnings;
use JSON::PP;

my $fichier = shift or die "Indique le fichier JSON de Liquipedia\n";
my $source  = shift // 'https://liquipedia.net/rocketleague/Gentle_Mates/Results';
my $filtre  = shift;
my $tout    = shift;
my $depuis  = shift // '';
my $ecartes = shift // '';
open my $fh, '<:raw', $fichier or die "Impossible d'ouvrir $fichier : $!\n";
my $brut = do { local $/; <$fh> };
close $fh;

my $html = JSON::PP->new->utf8->decode($brut)->{parse}{text}
  or die "Réponse Liquipedia inattendue (pas de champ parse.text)\n";

# "1st" -> 1er, "2nd" -> 2eme, "3rd - 4th" -> 3-4eme, "13th - 16th" -> 13-16eme
sub libelle {
  my @n = shift =~ /(\d+)/g;
  return @n == 1 && $n[0] == 1 ? '1er' : join('-', @n) . 'eme';
}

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

  # Chiffres de la place ("13th - 16th" -> 13, 16) ; les places sans chiffre ("W") sont ignorées
  my @chiffres = $place =~ /(\d+)/g or next;

  # Nom du tournoi : dernière cellule triable qui ne contient qu'un lien texte
  # (la première est le tier : "S-Tier", "Qualifier"...)
  my @liens = $ligne =~ /<td[^>]*data-sort-value="[^"]*"><a [^>]*>([^<]+)<\/a><\/td>/g;
  next unless @liens >= 2;
  my $tournoi = texte($liens[-1]);
  my $categorie = texte($liens[0]);
  next if $categorie eq 'Showmatch' || (length $ecartes && $categorie =~ /^(?:$ecartes)$/);
  next if $date lt $depuis;
  next if defined $filtre && length $filtre && $tournoi !~ /$filtre/i;
  # Tops 1, 2, 3 et 3-4, sauf pour les tournois dont on garde tous les classements
  my $top = "@chiffres" =~ /^(1|2|3|3 4)$/;
  next unless $top || (defined $tout && length $tout && $tournoi =~ /$tout/i);

  # Joueurs (pages "Player_Results", ex. Fortnite) : noms de la cellule des joueurs
  my @joueurs;
  if ($source =~ /Player_Results/ && $ligne =~ /block-players-wrapper(.*?)<\/td>/s) {
    @joueurs = map { texte($_) } $1 =~ /<span class="name"[^>]*><a [^>]*>([^<]+)<\/a>/g;
  }
  elsif ($source =~ m{/tft/} && $ligne =~ /block-player(.*?)<\/td>/s) {
    @joueurs = map { texte($_) } $1 =~ /<span class="name"[^>]*><a [^>]*title="([^"]+)"/g;
  }

  my ($a, $m, $j) = split /-/, $date;
  push @resultats, {
    place   => libelle($place),
    rang    => $chiffres[0],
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
@resultats = sort { $b->{iso} cmp $a->{iso} || $a->{tournoi} cmp $b->{tournoi} || $a->{rang} <=> $b->{rang} } @resultats;

my $json = JSON::PP->new->utf8->canonical;
binmode STDOUT, ':raw';
print "// Fichier généré automatiquement depuis Liquipedia : ne pas modifier à la main.\n";
print "// Source : $source (CC-BY-SA 3.0)\n";
print "const PALMARES = [\n";
delete $_->{rang} for @resultats;   # ne sert qu'au tri
print "  ", $json->encode($_), ",\n" for @resultats;
print "];\n";
