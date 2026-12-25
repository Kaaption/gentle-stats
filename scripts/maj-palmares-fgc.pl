#!/usr/bin/perl
# Palmarès FGC depuis Liquipedia : tops 1, 2, 3 et 3-4 de chaque joueur FGC de Gentle Mates,
# depuis son arrivée chez M8, hors showmatchs, avec le jeu et le joueur de chaque résultat.
# Liquipedia n'a pas de page de résultats d'équipe pour la FGC : on lit la page "<joueur>/Results" de chacun.
#
# Utilisation : perl scripts/maj-palmares-fgc.pl [participations.json] > js/palmares-fgc.js
#   participations.json (facultatif) : tous les tournois joués chez M8 (joueur, date, page, jeu),
#   lus ensuite par scripts/maj-stats-fgc.pl pour les stats des joueurs.
# Nouveau joueur : l'ajouter à %JOUEURS avec sa date d'arrivée chez M8.
use strict;
use warnings;
use JSON::PP;

# Pseudo (page Liquipedia) => date d'arrivée chez M8
my %JOUEURS = (
  Wawa => '2025-11-26',
  Kayne => '2026-12-24',
  Paulee => '2026-12-24',
);

# Code du jeu dans la fiche du tournoi (|game=) => nom affiché
my %JEUX = (
  '2xko' => '2XKO', sf6 => 'Street Fighter 6', tekken8 => 'Tekken 8', t8 => 'Tekken 8',
  dbfz => 'Dragon Ball FighterZ', ggst => 'Guilty Gear -Strive-', mk1 => 'Mortal Kombat 1',
  ffcotw => 'Fatal Fury: City of the Wolves', gbvsr => 'Granblue Fantasy Versus: Rising',
  ssbu => 'Super Smash Bros. Ultimate', ivs => 'Invincible VS', uni2 => 'Under Night In-Birth II',
  kofxv => 'The King of Fighters XV', sfv => 'Street Fighter V', tekken7 => 'Tekken 7',
);

my $DEPOT = $ENV{GITHUB_REPOSITORY} || 'Kaaption/gentle-stats';
my $UA    = "gentle-stats/1.0 (https://github.com/$DEPOT)";
my $API   = 'https://liquipedia.net/fighters/api.php';
my $PARTICIPATIONS = shift;

sub telecharger {
  my $url = shift;
  my $brut = `curl -sSf --compressed -A "$UA" "$url"`;
  die "Échec du téléchargement : $url\n" if $? != 0;
  return decode_json($brut);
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

# "1st" -> 1er, "2nd" -> 2eme, "3rd - 4th" -> 3-4eme
sub libelle {
  my @n = shift =~ /(\d+)/g;
  return @n == 1 && $n[0] == 1 ? '1er' : join('-', @n) . 'eme';
}

# ---------- Résultats de chaque joueur ----------
my %resultats;   # clé : date|tournoi|place, pour réunir deux joueurs M8 sur le même résultat
my @participations;   # tous les tournois joués chez M8, pour les stats
for my $joueur (sort keys %JOUEURS) {
  sleep 30;   # Liquipedia demande 30 s entre deux requêtes "parse"
  my $reponse = telecharger("$API?action=parse&page=$joueur/Results&prop=text&format=json&formatversion=2");
  # Joueur qui n'a pas encore de page de résultats sur Liquipedia (nouvelle recrue) : ignoré pour l'instant
  if (($reponse->{error}{code} // '') eq 'missingtitle') {
    warn "$joueur : pas encore de page de résultats sur Liquipedia, ignoré pour l'instant\n";
    next;
  }
  my $html = $reponse->{parse}{text} or die "Réponse Liquipedia inattendue pour $joueur\n";
  for my $ligne (split /<tr\b/, $html) {
    next unless $ligne =~ /row--body/;
    my ($date) = $ligne =~ /<td[^>]*>(\d{4}-\d\d-\d\d)</ or next;
    next if $date lt $JOUEURS{$joueur};
    my @liens = $ligne =~ /<td[^>]*data-sort-value="[^"]*"><a href="\/fighters\/([^"]+)"[^>]*>([^<]+)<\/a><\/td>/g;
    next unless @liens >= 4;
    next if texte($liens[1]) eq 'Showmatch';
    my ($page, $tournoi) = ($liens[-2], texte($liens[-1]));
    push @participations, { joueur => $joueur, iso => $date, page => $page, tournoi => $tournoi };
    my ($place) = $ligne =~ /placement-text">(.*?)<\/span>/ or next;
    my @chiffres = texte($place) =~ /(\d+)/g;
    next unless "@chiffres" =~ /^(1|2|3|3 4)$/;
    my $cle = "$date|$tournoi|@chiffres";
    $resultats{$cle} //= { iso => $date, tournoi => $tournoi, page => $page, place => libelle("@chiffres"),
                           rang => $chiffres[0], joueurs => [] };
    push @{ $resultats{$cle}{joueurs} }, $joueur;
  }
}

# Sécurité : si Liquipedia change sa page, on n'écrase pas le palmarès existant.
die "Aucun tournoi trouvé : la page Liquipedia a peut-être changé de format\n" unless @participations;

# ---------- Jeu de chaque tournoi, lu dans sa fiche (API "query", 50 pages par requête) ----------
my @pages = do { my %v; grep { !$v{$_}++ } map { $_->{page} } @participations };
my %jeu;
while (my @lot = splice @pages, 0, 50) {
  sleep 2;
  # Titres encodés pour l'adresse (et pour ne rien laisser d'interprétable par le shell)
  my $titres = join '%7C', map { (my $t = $_) =~ s/([^A-Za-z0-9_.~\/:-])/sprintf '%%%02X', ord $1/ge; $t } @lot;
  my $r = telecharger("$API?action=query&prop=revisions&rvprop=content&rvslots=main&format=json&formatversion=2&redirects=1&titles=$titres");
  # Titres renvoyés avec des espaces et éventuellement redirigés : on remonte au titre demandé
  my %origine = map { (my $t = $_) =~ tr/_/ /; ($t => $_) } @lot;
  for (@{ $r->{query}{normalized} || [] }) { $origine{ $_->{to} } = $origine{ $_->{from} } // $_->{from} }
  for (@{ $r->{query}{redirects} || [] })  { $origine{ $_->{to} } = $origine{ $_->{from} } // $_->{from} }
  for my $p (@{ $r->{query}{pages} || [] }) {
    my $contenu = $p->{revisions}[0]{slots}{main}{content} // next;
    my ($code) = $contenu =~ /\|\s*game\s*=\s*([^\s|}]+)/ or next;
    $jeu{ $origine{ $p->{title} } // $p->{title} } = $JEUX{ lc $code } // uc $code;
  }
}

# ---------- Écriture ----------
if ($PARTICIPATIONS) {
  $_->{jeu} = $jeu{ $_->{page} } // '' for @participations;
  open my $fp, '>:raw', $PARTICIPATIONS or die "$PARTICIPATIONS : $!\n";
  print $fp JSON::PP->new->utf8->canonical->pretty->encode(\@participations);
  close $fp;
}

my @liste = sort { $b->{iso} cmp $a->{iso} || $a->{tournoi} cmp $b->{tournoi} || $a->{rang} <=> $b->{rang} } values %resultats;
my $json = JSON::PP->new->utf8->canonical;
binmode STDOUT, ':raw';
print "// Fichier généré automatiquement depuis Liquipedia : ne pas modifier à la main.\n";
print "// Source : https://liquipedia.net/fighters/<joueur>/Results (CC-BY-SA 3.0) ; joueurs : scripts/maj-palmares-fgc.pl\n";
print "const PALMARES = [\n";
for my $r (@liste) {
  my ($a, $m, $j) = split /-/, $r->{iso};
  my %sortie = (date => "$j/$m/$a", iso => $r->{iso}, place => $r->{place}, tournoi => $r->{tournoi},
                jeu => $jeu{ $r->{page} } // '', joueurs => $r->{joueurs});
  print "  ", $json->encode(\%sortie), ",\n";
}
print "];\n";
