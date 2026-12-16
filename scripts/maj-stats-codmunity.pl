#!/usr/bin/perl
# Stats Call of Duty depuis codmunity.gg, carte par carte, pour Paris Gentle Mates :
# kills, morts et K/D par mode de jeu, kills par round en Search & Destroy.
# Seuls les matchs de la Call of Duty League sous le maillot de Paris Gentle Mates sont comptés.
#
# Utilisation : perl scripts/maj-stats-codmunity.pl [pages de liste en plus...]
#   - lit les derniers matchs de l'équipe sur codmunity.gg (page de l'équipe et résultats)
#   - les pages données en arguments (ex. https://codmunity.gg/cdl/seasons/2026/major-1)
#     sont lues en plus, pour retrouver d'anciens matchs
#   - garde en mémoire les matchs déjà comptés dans data/codmunity-matchs.json
#   - écrit les totaux dans js/stats-call-of-duty.js
use strict;
use warnings;
use JSON::PP;

# ---------- Réglages ----------
my $EQUIPE  = 'paris-gentle-mates';            # identifiant de l'équipe sur codmunity.gg
my $NOM_EQUIPE = 'Paris Gentle Mates';       # nom de l'équipe dans la description des pages de match
my $DEPUIS  = '2025-11-26';                    # création de Paris Gentle Mates
my %JOUEURS = (                                # identifiant codmunity => identifiant du site
  joedeceives => 'joedeceives', abuzah => 'abuzah', drazah => 'drazah', '04' => '04',
);
my %COACHS  = (sender => '2026-10-21', rambo => '2026-10-21');  # arrivée comme coach (Liquipedia)
my @MODES   = ('Hardpoint', 'Search & Destroy', 'Hijack');     # modes affichés sur le site
my @LISTES  = (
  "https://codmunity.gg/cdl/teams/$EQUIPE",
  'https://codmunity.gg/cdl/results',
);

my $DEPOT  = $ENV{GITHUB_REPOSITORY} || 'Kaaption/gentle-stats';
my $UA     = "gentle-stats/1.0 (https://github.com/$DEPOT)";
my $CACHE  = 'data/codmunity-matchs.json';

# Complément breakingpoint.gg (cartes sans stats des joueurs sur codmunity.gg)
my $BP_EQUIPE     = 743;            # Paris Gentle Mates sur breakingpoint.gg
my @BP_EVENEMENTS = (1245 .. 1258); # événements CDL de la saison 2027 sur breakingpoint.gg
my $SORTIE = 'js/stats-call-of-duty.js';

my %MOIS = (January => 1, February => 2, March => 3, April => 4, May => 5, June => 6, July => 7,
            August => 8, September => 9, October => 10, November => 11, December => 12);

# ---------- Outils ----------
my $json  = JSON::PP->new->utf8->canonical->pretty;
my $court = JSON::PP->new->utf8->canonical;

sub telecharger {  # codmunity.gg sert ses pages en markdown sur demande
  my $url = shift;
  sleep 2;  # on reste poli avec le serveur
  my $contenu = `curl -sSfL --compressed -A "$UA" -H "Accept: text/markdown" "$url"`;
  die "Échec du téléchargement de $url\n" if $? != 0;
  return $contenu;
}

sub nombre { my $n = shift; $n =~ s/,//g; return $n + 0 }

sub donnees_bp {  # données d'une page breakingpoint.gg (bloc __NEXT_DATA__)
  my $url = shift;
  sleep 2;
  my $html = `curl -sSfL --compressed -A "$UA" "$url"`;
  die "Échec du téléchargement de $url\n" if $? != 0;
  my ($json) = $html =~ /<script id="__NEXT_DATA__"[^>]*>(.*?)<\/script>/s or die "$url : données introuvables\n";
  return decode_json($json)->{props}{pageProps};
}

sub jours {  # nombre de jours depuis 1970 d'une date année-mois-jour
  my ($a, $m, $j) = split /-/, shift;
  $m -= 3; if ($m < 0) { $m += 12; $a-- }
  return 365 * $a + int($a / 4) - int($a / 100) + int($a / 400) + int((153 * $m + 2) / 5) + $j;
}

# Lit une page de match : date, puis pour chaque carte le mode, les scores et les stats de nos joueurs
sub lire_match {
  my $page = shift;
  my ($date) = $page =~ /^\s*description: ".*? on (\d{4}-\d\d-\d\d)[:,]/m;
  unless ($date) {
    my ($mois, $jour, $annee) = $page =~ /^\w+day, (\w+) (\d+), (\d{4})/m or return;
    return unless $MOIS{$mois};
    $date = sprintf '%04d-%02d-%02d', $annee, $MOIS{$mois}, $jour;
  }

  # Score de chaque carte dans le résumé du match (donné même sans stats des joueurs).
  # L'équipe citée en premier dans le titre a son score en premier.
  my ($premier) = $page =~ /^\s*description: "(.+?) vs /m;
  # Le nom de la carte (en tête de son tableau) peut finir par des chiffres (ex. Reactor U92) :
  # on le retire pour ne pas le confondre avec le score.
  my %noms = $page =~ /^\*\*Map (\d+) · [^·*]+? · ([^*]+?)\*\*/mg;
  my %resume;
  my %modes;
  while ($page =~ /Map (\d+) · ([^*·]+?)\*\*([^*]*)\*\*\s*(\d*)\s*-\s*(?:\*\*)?(\d+)/g) {
    my ($num, $nom_score, $b) = ($1, $3, $5);
    $modes{$num} = $2;
    my $a = length $4 ? $4 : defined $noms{$num} && index($nom_score, $noms{$num}) == 0
           ? substr($nom_score, length $noms{$num}) : ($nom_score =~ /(\d+)$/)[0] // '';
    next unless length $a;
    $resume{$num} = ($premier // '') eq $NOM_EQUIPE ? [$a, $b] : [$b, $a];
  }

  my @cartes;
  my @blocs = split /^\*\*Map (?=\d+ · )/m, $page;
  shift @blocs;  # avant la carte 1 : totaux de la série
  for my $bloc (@blocs) {
    my ($num, $mode) = $bloc =~ /^(\d+) · ([^·*]+?) ·/ or next;
    my (%scores, %stats, $equipe);
    for my $ligne (split /\n/, $bloc) {
      if ($ligne =~ m{\]\(https://codmunity\.gg/cdl/teams/([a-z0-9-]+)\)(\d+)\s*$}) {
        $equipe = $1;
        $scores{ $equipe eq $EQUIPE ? 'nous' : 'eux' } = $2;
      }
      elsif (defined $equipe && $equipe eq $EQUIPE
             && $ligne =~ m{^\| .*?\]\(https://codmunity\.gg/cdl/players/([^)]+)\) \| (\d+) \| (\d+) \|}) {
        $stats{$1} = { kills => $2 + 0, morts => $3 + 0 };
      }
    }
    @scores{qw(nous eux)} = @{ $resume{$num} } if $resume{$num};
    push @cartes, { numero => $num + 0, mode => $mode, %scores, joueurs => \%stats };
  }
  # Cartes sans tableau (page sans stats des joueurs) : mode et score du résumé seulement
  my %vues = map { $_->{numero} => 1 } @cartes;
  for my $num (sort { $a <=> $b } keys %resume) {
    next if $vues{$num};
    push @cartes, { numero => $num + 0, mode => $modes{$num}, nous => $resume{$num}[0], eux => $resume{$num}[1], joueurs => {} };
  }
  return { date => $date, cartes => \@cartes };
}

# ---------- Cache ----------
my $cache = {};
if (-e $CACHE) {
  open my $fh, '<:raw', $CACHE or die "$CACHE : $!\n";
  $cache = $json->decode(do { local $/; <$fh> });
}

# ---------- Liste des matchs de l'équipe ----------
# Sur les pages de liste, chaque match est un lien vers /cdl/match/<numéro> ;
# on garde ceux dont le texte du lien contient le nom de l'équipe.
my %trouves;
my $erreurs = 0;
for my $url (@LISTES, @ARGV) {
  my $liste = eval { telecharger($url) };
  unless (defined $liste) { warn $@; $erreurs++; next }
  # liens markdown [texte](…/match/N) (le texte peut contenir des images ![](…))
  while ($liste =~ m{\[((?:[^\[\]]|\[[^\]]*\])*)\]\(https://codmunity\.gg/cdl/match/(\d+)\)}g) {
    $trouves{$2} = 1 if index($1, 'Paris Gentle Mates') >= 0;
  }
  # liens HTML <a href="…/match/N">texte</a>
  while ($liste =~ m{<a href="https://codmunity\.gg/cdl/match/(\d+)">(.*?)</a>}gs) {
    $trouves{$1} = 1 if index($2, 'Paris Gentle Mates') >= 0;
  }
}
unless (%trouves) {
  warn "Aucun match trouvé : codmunity.gg a peut-être changé de format\n";
  exit 1;
}

# ---------- Lecture des nouveaux matchs ----------
# Un match est relu tant qu'une de ses cartes n'a pas de stats (données envoyées en retard).
my $aujourdhui = do { my @t = gmtime; sprintf '%04d-%02d-%02d', $t[5] + 1900, $t[4] + 1, $t[3] };
my $limite_bp  = do { my @t = gmtime(time - 10 * 86400); sprintf '%04d-%02d-%02d', $t[5] + 1900, $t[4] + 1, $t[3] };
for my $id (sort { $a <=> $b } keys %trouves) {
  my $c = $cache->{$id};
  next if $c && ($c->{complet} || $c->{date} lt $DEPUIS);
  my $match = eval { lire_match(telecharger("https://codmunity.gg/cdl/match/$id")) };
  unless ($match) { warn "Match $id : page illisible, ignoré pour aujourd'hui\n"; next }
  next if $match->{date} gt $aujourdhui;
  # Garder les stats déjà lues d'une carte si la page relue n'en a pas (codmunity sert parfois une version sans tableaux)
  if ($c) {
    my %avant = map { $_->{numero} => $_ } @{ $c->{cartes} || [] };
    for my $carte (@{ $match->{cartes} }) {
      my $ancienne = $avant{ $carte->{numero} } or next;
      $carte->{joueurs} = $ancienne->{joueurs} if !%{ $carte->{joueurs} } && %{ $ancienne->{joueurs} || {} };
    }
  }
  my @jouees = grep { %{ $_->{joueurs} } } @{ $match->{cartes} };
  my @jouees_score = grep { defined $_->{nous} } @{ $match->{cartes} };
  next unless @jouees || @jouees_score || $match->{date} lt $DEPUIS;   # pas encore joué
  $match->{complet} = (@jouees == @{ $match->{cartes} }) ? JSON::PP::true : JSON::PP::false;
  $cache->{$id} = $match;
  printf "  %s : %s, %d carte(s) sur %d\n", $match->{complet} ? 'compté' : 'incomplet',
         $match->{date}, scalar @jouees, scalar @{ $match->{cartes} };
}

# ---------- Complément breakingpoint.gg ----------
# Quand codmunity.gg n'a pas les stats des joueurs d'une carte, on les prend sur breakingpoint.gg.
# Le match y est retrouvé par sa date (à un jour près) et son score en maps ; on ne réessaie
# plus 10 jours après le match.
my @manquants = grep {
  my $m = $_;
  !$m->{complet} && $m->{date} ge $DEPUIS && $m->{date} ge $limite_bp
    && grep { !%{ $_->{joueurs} } } @{ $m->{cartes} }
} values %$cache;

if (@manquants) {
  my @bp_matchs;
  for my $e (@BP_EVENEMENTS) {
    my $page = eval { donnees_bp("https://www.breakingpoint.gg/events/$e") } or do { warn $@; next };
    my $chercher;
    $chercher = sub {
      my $x = shift;
      if (ref $x eq 'HASH') {
        if (defined $x->{id} && exists $x->{team_1_id} && ($x->{status} // '') eq 'complete'
            && grep { ($_ // 0) == $BP_EQUIPE } $x->{team_1_id}, $x->{team_2_id}) {
          my $premier = ($x->{team_1_id} // 0) == $BP_EQUIPE;
          push @bp_matchs, { id => $x->{id}, date => substr($x->{datetime} // '', 0, 10),
                             nous => $premier ? $x->{team_1_score} : $x->{team_2_score},
                             eux  => $premier ? $x->{team_2_score} : $x->{team_1_score} };
        }
        $chercher->($_) for values %$x;
      }
      elsif (ref $x eq 'ARRAY') { $chercher->($_) for @$x }
    };
    $chercher->($page);
  }

  my %utilises = map { $_->{breakingpoint} ? ($_->{breakingpoint} => 1) : () } values %$cache;
  for my $m (@manquants) {
    my ($g, $p) = (0, 0);
    for (@{ $m->{cartes} }) { next unless defined $_->{nous}; $_->{nous} > $_->{eux} ? $g++ : $p++ }
    # Candidats : même score en maps, à un jour près, pas déjà utilisés ; le plus proche en date d'abord.
    # Le match retenu doit avoir, carte par carte, le même mode et le même vainqueur.
    my @candidats = sort { abs(jours($a->{date}) - jours($m->{date})) <=> abs(jours($b->{date}) - jours($m->{date})) }
                    grep { !$utilises{ $_->{id} } && ($_->{nous} // -1) == $g && ($_->{eux} // -1) == $p
                           && abs(jours($_->{date}) - jours($m->{date})) <= 1 } @bp_matchs;
    my ($bp, %cartes_bp);
    for my $c (@candidats) {
      my $etat = eval { donnees_bp("https://www.breakingpoint.gg/match/$c->{id}")->{initialMatchState} } or next;
      my %jeux = map { $_->{game_num} => $_ } @{ $etat->{games} || [] };
      my $pareil = !grep {
        my $j = $jeux{ $_->{numero} };
        !$j || ($j->{modes}{name} // '') ne $_->{mode}
          || (defined $_->{nous} && (($j->{winner_id} // 0) == $BP_EQUIPE) != ($_->{nous} > $_->{eux}))
      } @{ $m->{cartes} };
      if ($pareil) { ($bp, %cartes_bp) = ($c, %jeux); last }
    }
    next unless $bp;
    $utilises{ $bp->{id} } = 1;
    my $ajout = 0;
    for my $carte (@{ $m->{cartes} }) {
      next if %{ $carte->{joueurs} };
      my $g = $cartes_bp{ $carte->{numero} } or next;
      next unless ($g->{modes}{name} // '') eq $carte->{mode};
      my %stats = map { lc($_->{player_tag}) => { kills => $_->{kills} + 0, morts => $_->{deaths} + 0 } }
                  grep { ($_->{team_id} // 0) == $BP_EQUIPE } @{ $g->{player_stats} || [] };
      next unless %stats;
      $carte->{joueurs} = \%stats;
      $carte->{source}  = 'breakingpoint';
      $ajout++;
    }
    $m->{breakingpoint} = $bp->{id};
    $m->{complet} = (grep { !%{ $_->{joueurs} } } @{ $m->{cartes} }) ? JSON::PP::false : JSON::PP::true;
    print "  complété par breakingpoint.gg : $m->{date}, $ajout carte(s) (match $bp->{id})\n";
  }
}

# ---------- Totaux ----------
# K/D : kills / morts sur toutes les cartes du mode.
# Kills par round (Search & Destroy) : kills / rounds joués (somme des deux scores de la carte).
# Kills par map (Hardpoint, Hijack) : kills / cartes jouées.
my %stats = map { $_ => { map { $_ => { maps => 0, kills => 0, morts => 0, rounds => 0 } } @MODES } } values %JOUEURS;
my %coachs = map { $_ => { depuis => join('/', reverse split /-/, $COACHS{$_}), map { $_ => { gagnees => 0, perdues => 0 } } @MODES } } keys %COACHS;
my %bo;
my $nb_matchs = 0;
for my $match (values %$cache) {
  next if $match->{date} lt $DEPUIS;
  my $compte = 0;
  my %present;
  for my $carte (@{ $match->{cartes} }) {
    # Coachs : maps gagnées et perdues par mode, depuis leur arrivée (avec ou sans stats des joueurs)
    if (defined $carte->{nous} && defined $carte->{eux} && $carte->{nous} != $carte->{eux}) {
      for my $c (keys %coachs) {
        next if $match->{date} lt $COACHS{$c};
        my $t = $coachs{$c}{ $carte->{mode} } or next;
        $t->{ $carte->{nous} > $carte->{eux} ? 'gagnees' : 'perdues' }++;
      }
    }
    next unless %{ $carte->{joueurs} };
    $compte = 1;
    for my $j (keys %{ $carte->{joueurs} }) {
      my $site = $JOUEURS{$j} or next;
      $present{$site} = 1;
      my $t = $stats{$site}{ $carte->{mode} } or next;
      my $s = $carte->{joueurs}{$j};
      $t->{maps}++;
      $t->{kills} += $s->{kills};
      $t->{morts} += $s->{morts};
      $t->{rounds} += ($carte->{nous} // 0) + ($carte->{eux} // 0);
    }
  }
  $nb_matchs += $compte;
  $bo{$_}++ for keys %present;
}
for my $j (keys %stats) {
  $stats{$j}{bo} = $bo{$j} // 0;
  for my $m (@MODES) {
    my $t = $stats{$j}{$m};
    $t->{kd}         = $t->{morts}  ? 0 + sprintf('%.2f', $t->{kills} / $t->{morts})  : 0;
    $t->{par_map}    = $t->{maps}   ? 0 + sprintf('%.1f', $t->{kills} / $t->{maps})   : 0;
    $t->{par_round}  = $t->{rounds} ? 0 + sprintf('%.2f', $t->{kills} / $t->{rounds}) : 0;
    delete @$t{qw(rounds par_round)} unless $m eq 'Search & Destroy';
    delete $t->{par_map} if $m eq 'Search & Destroy';
  }
}

# ---------- Écriture des fichiers ----------
mkdir 'data' unless -d 'data';
open my $fc, '>:raw', $CACHE or die "$CACHE : $!\n";
print $fc $json->encode($cache);
close $fc;

open my $fs, '>:raw', $SORTIE or die "$SORTIE : $!\n";
print $fs "// Fichier généré automatiquement depuis codmunity.gg : ne pas modifier à la main.\n";
print $fs "// Réglages (joueurs, date de départ) : scripts/maj-stats-codmunity.pl\n";
print $fs "const STATS = {\n";
print $fs '  ', $court->encode($_), ': ', $court->encode($stats{$_}), ",\n" for sort keys %stats;
print $fs "};\n";
print $fs "const STATS_SOURCE = ", $court->encode({ matchs => $nb_matchs }), ";\n";
print $fs "const STATS_COACHS = {\n";
print $fs "  $_: ", $court->encode($coachs{$_}), ",\n" for sort keys %coachs;
print $fs "};\n";
close $fs;

print "$nb_matchs matchs comptés.\n";
exit($erreurs ? 1 : 0);
