#!/usr/bin/perl
# Stats Valorant depuis VLR.gg, match par match, pour chaque équipe Gentle Mates :
# kills, assists, taux de headshots, part de l'équipe et agents joués,
# pour les tournois officiels uniquement et seulement sous le maillot de Gentle Mates.
#
# Utilisation : perl scripts/maj-stats-vlr.pl
#   - lit la liste des matchs terminés de chaque équipe sur VLR.gg
#   - garde en mémoire les matchs déjà comptés dans data/vlr-<équipe>-matchs.json
#   - écrit les totaux dans js/stats-<équipe>.js
use strict;
use warnings;
use JSON::PP;

# ---------- Réglages ----------
my @EQUIPES = (
  {
    nom      => 'valorant-gc',
    liste    => 'https://www.vlr.gg/team/matches/21093/gentle-mates-gc/?group=completed',
    tag      => 'M8GC',                        # sigle de l'équipe sur les pages de match
    nom_equipe => 'Gentle Mates GC',             # nom de l'équipe dans l'en-tête des maps
    coachs   => { ex6tenz => '2026-01-24', idex => '2026-01-24' },  # arrivée comme coach
    depuis   => '2026-01-01',                  # matchs plus anciens ignorés (année-mois-jour)
    tournois => qr/Game Changers/i,            # tournois comptés : VCT Game Changers
    joueurs  => {                              # identifiant VLR.gg => identifiant du site
      39057 => 'safiaa', 30186 => 'nami', 47911 => 'berryx', 21158 => 'marti', 29442 => 'wens',
    },
  },
  {
    nom      => 'valorant',
    liste    => 'https://www.vlr.gg/team/matches/12694/gentle-mates/?group=completed',
    tag      => 'M8',
    nom_equipe => 'Gentle Mates',
    coachs   => { kaplan => '2026-11-25', desmo => '2026-11-25' },
    depuis   => '2027-01-01',                  # arrivée du roster 2027
    tournois => qr/VCT|Champions Tour|Valorant Champions|Masters/i,  # tournois officiels VCT
    joueurs  => {
      438 => 'boaster', 9810 => 'alfajer', 55681 => 'kozzy', 18677 => 'ruxic', 2173 => 'magnum',
    },
  },
);

my $DEPOT = $ENV{GITHUB_REPOSITORY} || 'Kaaption/gentle-stats';
my $UA    = "gentle-stats/1.0 (https://github.com/$DEPOT)";

# ---------- Outils ----------
my $json  = JSON::PP->new->utf8->canonical->pretty;
my $court = JSON::PP->new->utf8->canonical;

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

# Lit une page de match : tournoi, date, stats et agents des joueurs de l'équipe sur toute la série
sub lire_match {
  my ($html, $tag, $nom_equipe) = @_;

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
      next unless $ligne =~ /ovw-player-tag[^>]*>\s*\Q$tag\E\s*</;
      my ($k, $a, $hs) = (valeur($ligne, 'kills'), valeur($ligne, 'assists'), valeur($ligne, 'hsp'));
      next unless defined $k && $k =~ /^\d+$/;
      $hs = defined $hs && $hs =~ /(\d+)/ ? $1 : undef;
      $stats{$id} = { kills => $k + 0, assists => ($a // 0) + 0, hs => $hs };
    }
  }

  # Agents joués : un agent par joueur sur chaque map de la série
  while ($html =~ /class="vm-stats-game[^"]*" data-game-id="\d+">(.*?)(?=class="vm-stats-game[^"]*" data-game-id=|\z)/gs) {
    my $map = $1;
    for my $ligne (split /<div class="ovw-row">/, $map) {
      my ($id) = $ligne =~ /href="\/player\/(\d+)\// or next;
      next unless $ligne =~ /ovw-player-tag[^>]*>\s*\Q$tag\E\s*</;
      my ($agent) = $ligne =~ /mod-agent[^>]*><img[^>]*title="([^"]+)"/ or next;
      $stats{$id}{agents}{$agent}++ if $stats{$id};
    }
  }

  # Maps gagnées et perdues : score de chaque map dans son en-tête
  my %maps = (gagnees => 0, perdues => 0);
  while ($html =~ /class="vm-stats-game[^"]*" data-game-id="\d+">(.*?)class="vlr-rounds/gs) {
    my $entete = $1;
    my @noms   = map { s/^\s+|\s+$//gr } $entete =~ /class="team-name">(.*?)<\/div>/gs;
    my @scores = $entete =~ /class="score[^"]*"[^>]*>\s*(\d+)/g;
    next unless @noms == 2 && @scores == 2 && $scores[0] != $scores[1];
    my ($nous) = grep { $noms[$_] eq $nom_equipe } 0, 1;
    next unless defined $nous;
    my $gagne = $scores[$nous] > $scores[1 - $nous];
    $maps{ $gagne ? 'gagnees' : 'perdues' }++;
  }

  # Totaux de toute l'équipe sur la série (remplaçants compris)
  my %equipe = (kills => 0, assists => 0);
  for my $s (values %stats) {
    $equipe{kills}   += $s->{kills};
    $equipe{assists} += $s->{assists};
  }
  return { tournoi => $evt, date => $date, stats => \%stats, equipe => \%equipe, maps => \%maps };
}

# ---------- Traitement de chaque équipe ----------
my %agents_vus;
my $erreurs = 0;

for my $eq (@EQUIPES) {
  print "== $eq->{nom}\n";
  my $cache_fichier = "data/vlr-$eq->{nom}-matchs.json";
  my $sortie        = "js/stats-$eq->{nom}.js";
  my %joueurs       = %{ $eq->{joueurs} };

  my $cache = {};
  if (-e $cache_fichier) {
    open my $fh, '<:raw', $cache_fichier or die "$cache_fichier : $!\n";
    $cache = $json->decode(do { local $/; <$fh> });
  }

  # Liste des matchs terminés (avec leur date, pour ne pas ouvrir les matchs trop anciens)
  my $liste = eval { telecharger($eq->{liste}) };
  unless (defined $liste) { warn $@; $erreurs++; next }
  my %trouves;
  while ($liste =~ m{<a href="(/(\d+)/[a-z0-9-]+)"[^>]*class="wf-card fc-flex m-item"(.*?)</a>}gs) {
    my ($url, $id, $carte) = ($1, $2, $3);
    my ($a, $m, $j) = $carte =~ /m-item-date[^>]*>\s*<div>\s*(\d{4})\/(\d\d)\/(\d\d)/;
    next if $a && "$a-$m-$j" lt $eq->{depuis};
    $trouves{$id} = "https://www.vlr.gg$url";
  }
  unless ($liste =~ /m-item/) {
    warn "$eq->{nom} : page de l'équipe illisible, VLR.gg a peut-être changé de format\n";
    $erreurs++;
    next;
  }

  # Lecture des nouveaux matchs
  for my $id (sort { $a <=> $b } keys %trouves) {
    next if $cache->{$id} && (!$cache->{$id}{compte} || $cache->{$id}{maps});
    my $match = eval { lire_match(telecharger($trouves{$id}), $eq->{tag}, $eq->{nom_equipe}) };
    unless ($match) {
      warn "Match $id : page illisible, ignoré pour aujourd'hui\n";
      next;
    }

    if ($match->{date} lt $eq->{depuis} || $match->{tournoi} !~ $eq->{tournois}) {
      $cache->{$id} = { date => $match->{date}, tournoi => $match->{tournoi}, compte => JSON::PP::false };
      print "  ignoré : $match->{date} $match->{tournoi} ($id)\n";
      next;
    }

    my %nos_stats = map { $joueurs{$_} => $match->{stats}{$_} } grep { $joueurs{$_} } keys %{ $match->{stats} };
    unless (%nos_stats) {
      print "  sans stats pour l'instant : $match->{date} $match->{tournoi} ($id)\n";
      next;
    }

    $cache->{$id} = {
      date       => $match->{date},
      tournoi    => $match->{tournoi},
      compte     => JSON::PP::true,
      joueuses   => \%nos_stats,
      equipe     => $match->{equipe},
      agents_lus => JSON::PP::true,
      maps       => $match->{maps},
    };
    print "  compté : $match->{date} $match->{tournoi} ($id)\n";
  }

  # Totaux
  # Agents : nombre de maps jouées avec chaque agent.
  # Taux de headshots : moyenne simple des taux donnés par VLR.gg pour chaque match.
  # Part de l'équipe : kills (ou assists) du joueur / kills (ou assists) de toute l'équipe,
  # sur les seuls matchs qu'il a joués. Un joueur arrivé plus tard n'est donc pas pénalisé.
  my %totaux = map { $_ => { matchs => 0, kills => 0, assists => 0, hs_somme => 0, hs_matchs => 0,
                             kills_equipe => 0, assists_equipe => 0, agents => {} } } values %joueurs;
  my $nb_matchs = 0;
  for my $match (values %$cache) {
    next unless $match->{compte} && $match->{date} ge $eq->{depuis};
    $nb_matchs++;
    for my $j (keys %{ $match->{joueuses} }) {
      next unless $totaux{$j};
      my $s = $match->{joueuses}{$j};
      $totaux{$j}{matchs}++;
      $totaux{$j}{kills}          += $s->{kills};
      $totaux{$j}{assists}        += $s->{assists};
      $totaux{$j}{kills_equipe}   += $match->{equipe}{kills};
      $totaux{$j}{assists_equipe} += $match->{equipe}{assists};
      $totaux{$j}{agents}{$_}     += $s->{agents}{$_} for keys %{ $s->{agents} || {} };
      if (defined $s->{hs}) {
        $totaux{$j}{hs_somme} += $s->{hs};
        $totaux{$j}{hs_matchs}++;
      }
    }
  }

  my %stats;
  for my $j (keys %totaux) {
    my $t = $totaux{$j};
    $stats{$j} = {
      matchs       => $t->{matchs},
      kills        => $t->{kills},
      assists      => $t->{assists},
      hs           => $t->{hs_matchs}      ? 0 + sprintf('%.1f', $t->{hs_somme} / $t->{hs_matchs}) : 0,
      part_kills   => $t->{kills_equipe}   ? 0 + sprintf('%.1f', 100 * $t->{kills}   / $t->{kills_equipe})   : 0,
      part_assists => $t->{assists_equipe} ? 0 + sprintf('%.1f', 100 * $t->{assists} / $t->{assists_equipe}) : 0,
      agents       => $t->{agents},
    };
    $agents_vus{$_} = 1 for keys %{ $t->{agents} };
  }

  # Coachs : maps gagnées et perdues, seulement depuis leur arrivée comme coach
  my %coachs = map { $_ => { gagnees => 0, perdues => 0, depuis => join('/', reverse split /-/, $eq->{coachs}{$_}) } }
               keys %{ $eq->{coachs} };
  for my $match (values %$cache) {
    next unless $match->{compte} && $match->{maps};
    for my $c (keys %coachs) {
      next if $match->{date} lt $eq->{coachs}{$c};
      $coachs{$c}{$_} += $match->{maps}{$_} for qw(gagnees perdues);
    }
  }

  # Écriture des fichiers
  mkdir 'data' unless -d 'data';
  open my $fc, '>:raw', $cache_fichier or die "$cache_fichier : $!\n";
  print $fc $json->encode($cache);
  close $fc;

  open my $fs, '>:raw', $sortie or die "$sortie : $!\n";
  print $fs "// Fichier généré automatiquement depuis VLR.gg : ne pas modifier à la main.\n";
  print $fs "// Réglages (joueurs, tournois comptés, date de départ) : scripts/maj-stats-vlr.pl\n";
  print $fs "const STATS = {\n";
  print $fs "  $_: ", $court->encode($stats{$_}), ",\n" for sort keys %stats;
  print $fs "};\n";
  print $fs "const STATS_SOURCE = ", $court->encode({ matchs => $nb_matchs }), ";\n";
  print $fs "const STATS_COACHS = {\n";
  print $fs "  $_: ", $court->encode($coachs{$_}), ",\n" for sort keys %coachs;
  print $fs "};\n";
  close $fs;

  print "  $nb_matchs matchs comptés.\n";
}

# ---------- Images des agents ----------
# Une image par agent dans img/agents/<nom>.png ; celle d'un nouvel agent est copiée depuis VLR.gg.
mkdir 'img/agents' unless -d 'img/agents';
for my $agent (sort keys %agents_vus) {
  my $nom = lc($agent) =~ s/[^a-z0-9]//gr;
  my $fichier = "img/agents/$nom.png";
  next if -e $fichier;
  sleep 2;
  if (system('curl', '-sSfL', '-A', $UA, '-o', $fichier, "https://www.vlr.gg/img/vlr/game/agents/$nom.png") == 0) {
    print "  image ajoutée : $fichier\n";
  } else {
    unlink $fichier;
    warn "Image introuvable pour l'agent $agent\n";
  }
}

exit($erreurs ? 1 : 0);
