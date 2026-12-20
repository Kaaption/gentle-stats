#!/usr/bin/perl
# Derniers podiums de Gentle Mates, tous jeux confondus, pour la page d'accueil.
# Lit les fichiers js/palmares-<jeu>.js déjà générés : aucune requête sur Internet.
#
# Utilisation : perl scripts/maj-accueil.pl > js/palmares-accueil.js   (après les palmarès des jeux)
use strict;
use warnings;
use JSON::PP;

my $NOMBRE = 8;   # lignes affichées

# fichier du palmarès => nom affiché et page du site
my %JEUX = (
  'aoe'           => 'AoE',
  'call-of-duty'  => 'Call of Duty',
  'fgc'           => 'FGC',
  'fortnite'      => 'Fortnite',
  'rocket-league' => 'Rocket League',
  'tft'           => 'TFT',
  'valorant'      => 'Valorant',
  'valorant-gc'   => 'Valorant GC',
  'warzone'       => 'Warzone',
);

my @podiums;
for my $id (sort keys %JEUX) {
  my $fichier = "js/palmares-$id.js";
  open my $fh, '<:raw', $fichier or die "$fichier : $!\n";
  while (my $ligne = <$fh>) {
    my ($objet) = $ligne =~ /^\s*(\{.*\}),?\s*$/ or next;
    my $r = decode_json($objet);
    next unless $r->{place} =~ /^(1er|2eme|3eme|3-4eme)$/;   # podiums seulement
    push @podiums, { %$r, jeu => $JEUX{$id}, page => "$id.html" };
  }
}
die "Aucun podium trouvé dans js/palmares-*.js\n" unless @podiums;

@podiums = sort { $b->{iso} cmp $a->{iso} || $a->{tournoi} cmp $b->{tournoi} || $a->{place} cmp $b->{place} } @podiums;
splice @podiums, $NOMBRE if @podiums > $NOMBRE;

my $json = JSON::PP->new->utf8->canonical;
binmode STDOUT, ':raw';
print "// Fichier généré automatiquement par scripts/maj-accueil.pl : ne pas modifier à la main.\n";
print "const DERNIERS_PODIUMS = [\n";
print "  ", $json->encode($_), ",\n" for @podiums;
print "];\n";
