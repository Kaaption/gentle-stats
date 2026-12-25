#!/usr/bin/perl
# Stats Call of Duty de Paris Gentle Mates, carte par carte :
# kills, morts et K/D par mode de jeu, kills par round en Search & Destroy,
# maps gagnées et perdues par mode pour les coachs.
#
# Sources :
#   - Liquipedia (CC-BY-SA 3.0) : liste des matchs de la saison CDL en cours, mode et score de chaque map ;
#   - breakingpoint.gg (lien donné par Liquipedia pour chaque match) : kills et morts des joueurs.
# Seuls les matchs officiels de la Call of Duty League sont comptés (Minors, Majors, Champs) :
# les invitations et les qualifications sont écartées.
#
# Utilisation : perl scripts/maj-stats-cod.pl
#   - garde en mémoire les matchs déjà comptés dans data/cod-matchs.json
#   - écrit les totaux dans js/stats-call-of-duty.js
use strict;
use warnings;
use JSON::PP;

# ---------- Réglages ----------
my @EQUIPE  = ('pgm', 'paris gentle mates');   # noms de l'équipe dans les modèles {{TeamOpponent|…}} de Liquipedia
my $BP_EQUIPE = 743;                           # Paris Gentle Mates sur breakingpoint.gg
my $DEPUIS  = '2025-11-26';                    # création de Paris Gentle Mates
my %JOUEURS = (                                # pseudo breakingpoint.gg (en minuscules) => identifiant du site
  joedeceives => 'joedeceives', abuzah => 'abuzah', drazah => 'drazah', '04' => '04',
);
my %COACHS  = (sender => '2026-10-21', rambo => '2026-10-21');  # arrivée comme coach (Liquipedia)
my @MODES   = ('Hardpoint', 'Search & Destroy', 'Hijack');     # modes affichés sur le site
my %NOMS_MODES = (hp => 'Hardpoint', snd => 'Search & Destroy', hij => 'Hijack',
                  ctl => 'Control', ovl => 'Overload');
my $ECARTES = qr/Qualifier|Invitational|Additional_Content|Regular_Season|Statistics/;

my $DEPOT  = $ENV{GITHUB_REPOSITORY} || 'Kaaption/gentle-stats';
my $UA     = "gentle-stats/1.0 (https://github.com/$DEPOT)";
my $API    = 'https://liquipedia.net/callofduty/api.php';
my $CACHE  = 'data/cod-matchs.json';
my $SORTIE = 'js/stats-call-of-duty.js';

# ---------- Outils ----------
my $json  = JSON::PP->new->utf8->canonical->pretty;
my $court = JSON::PP->new->utf8->canonical;

sub encoder { my $s = shift; $s =~ s/([^A-Za-z0-9_.\/-])/sprintf '%%%02X', ord $1/ge; return $s }

sub liquipedia {  # requête action=query (2 s entre deux requêtes, règle de Liquipedia)
  my $parametres = shift;
  sleep 2;
  my $reponse = `curl -sSfL --compressed -A "$UA" "$API?action=query&format=json&formatversion=2&$parametres"`;
  die "Échec du téléchargement depuis Liquipedia\n" if $? != 0;
  return decode_json($reponse);
}

sub donnees_bp {  # données d'une page breakingpoint.gg (bloc __NEXT_DATA__)
  my $url = shift;
  sleep 2;
  my $html = `curl -sSfL --compressed -A "$UA" "$url"`;
  die "Échec du téléchargement de $url\n" if $? != 0;
  my ($donnees) = $html =~ /<script id="__NEXT_DATA__"[^>]*>(.*?)<\/script>/s or die "$url : données introuvables\n";
  return decode_json($donnees)->{props}{pageProps};
}

sub jours {  # nombre de jours depuis 1970 d'une date année-mois-jour
  my ($a, $m, $j) = split /-/, shift;
  $m -= 3; if ($m < 0) { $m += 12; $a-- }
  return 365 * $a + int($a / 4) - int($a / 100) + int($a / 400) + int((153 * $m + 2) / 5) + $j;
}

my %nous = map { $_ => 1 } @EQUIPE;

# ---------- Tournois de la saison en cours ----------
# La saison en cours est la page « Call_of_Duty_League/Season_N » au numéro le plus grand.
my $toutes = liquipedia('list=allpages&apprefix=' . encoder('Call_of_Duty_League/Season_') . '&aplimit=500');
my ($saison) = sort { $b <=> $a } map { $_->{title} =~ m{^Call of Duty League/Season (\d+)$} ? $1 : () }
               @{ $toutes->{query}{allpages} || [] };
die "Saison CDL introuvable sur Liquipedia\n" unless $saison;
my $pages = liquipedia('list=allpages&apprefix=' . encoder("Call_of_Duty_League/Season_$saison/") . '&aplimit=500');
my @tournois = grep { (my $t = $_) =~ s/ /_/g; $t !~ $ECARTES } map { $_->{title} } @{ $pages->{query}{allpages} || [] };
die "Aucun tournoi trouvé pour la saison $saison\n" unless @tournois;

# ---------- Matchs de l'équipe ----------
my %matchs;  # clé : date et adversaire
while (my @lot = splice @tournois, 0, 50) {
  my $r = liquipedia('prop=revisions&rvprop=content&rvslots=main&titles=' . join('|', map { encoder($_) } @lot));
  for my $page (@{ $r->{query}{pages} || [] }) {
    my $texte = $page->{revisions}[0]{slots}{main}{content} // next;
    # Un match va de « {{Match » à la ligne qui ne contient que « }} »
    while ($texte =~ /\{\{Match\b(.*?)\n[ \t]*\}\}[ \t]*$/msg) {
      my $bloc = $1;
      my %equipes = $bloc =~ /\|opponent(\d)=\{\{TeamOpponent\|([^|}]+)/g;
      my ($cote) = grep { $nous{ lc($equipes{$_} // '') } } 1, 2 or next;
      my ($date) = $bloc =~ /\|date=(\d{4}-\d\d-\d\d)/ or next;
      next if $date lt $DEPUIS;
      my ($bp) = $bloc =~ /\|breakingpoint=(\d+)/;
      my @cartes;
      while ($bloc =~ /\|map(\d+)=\{\{Map\|([^\n]*)\}\}/g) {
        my ($num, $p) = ($1, $2);
        my %v = map { /^\s*(\w+)=(.*?)\s*$/ ? ($1, $2) : () } split /\|/, $p;
        next unless ($v{winner} // '') =~ /^[12]$/ && length($v{score1} // '') && length($v{score2} // '');
        my $mode = $NOMS_MODES{ lc $v{mode} } // $v{mode};
        my ($a, $b) = $cote == 1 ? @v{qw(score1 score2)} : @v{qw(score2 score1)};
        push @cartes, { numero => $num + 0, mode => $mode, nous => $a + 0, eux => $b + 0, joueurs => {} };
      }
      next unless @cartes;   # pas encore joué
      my $adversaire = lc $equipes{ 3 - $cote };
      $matchs{"$date $adversaire"} = { date => $date, adversaire => $adversaire, cartes => \@cartes,
                                      $bp ? (breakingpoint => $bp + 0) : () };
    }
  }
}
die "Aucun match de l'équipe trouvé sur Liquipedia : le format a peut-être changé\n" unless %matchs;

# ---------- Cache ----------
my $cache = {};
if (-e $CACHE) {
  open my $fh, '<:raw', $CACHE or die "$CACHE : $!\n";
  $cache = $json->decode(do { local $/; <$fh> });
}

# ---------- Stats des joueurs (breakingpoint.gg) ----------
# Un match est relu tant qu'une de ses cartes n'a pas de stats ; il est toujours lu une première fois,
# puis on n'essaie plus 10 jours après le match.
# Si le lien donné par Liquipedia est faux (page absente ou match sans Paris Gentle Mates), le match est
# cherché dans les événements breakingpoint.gg déjà vus, par sa date (à un jour près) et son score en maps ;
# il doit avoir, map par map, le même mode et le même vainqueur.
my $limite = do { my @t = gmtime(time - 10 * 86400); sprintf '%04d-%02d-%02d', $t[5] + 1900, $t[4] + 1, $t[3] };
my %evenements = map { $_->{evenement} ? ($_->{evenement} => 1) : () } values %$cache;

sub lire_bp {  # cartes d'un match breakingpoint.gg (numéro => carte), s'il oppose bien Paris Gentle Mates
  my $id = shift;
  my $etat = eval { donnees_bp("https://www.breakingpoint.gg/match/$id")->{initialMatchState} } or do { warn $@; return };
  my @jeux = @{ $etat->{games} || [] };
  return unless grep { ($_->{team_1_id} // 0) == $BP_EQUIPE || ($_->{team_2_id} // 0) == $BP_EQUIPE } @jeux;
  my %jeux = map { $_->{game_num} => $_ } @jeux;
  my ($evenement) = map { $_->{event_id} // () } map { @{ $_->{player_stats} || [] } } @jeux;
  $evenements{$evenement} = 1 if $evenement;
  return { cartes => \%jeux, evenement => $evenement };
}

sub pareil {  # les maps lues sur Liquipedia correspondent-elles à celles du match breakingpoint.gg ?
  my ($m, $bp) = @_;
  return !grep {
    my $g = $bp->{cartes}{ $_->{numero} };
    !$g || ($g->{modes}{name} // '') ne $_->{mode} || (($g->{winner_id} // 0) == $BP_EQUIPE) != ($_->{nous} > $_->{eux})
  } @{ $m->{cartes} };
}

sub remplir {  # stats des joueurs de nos cartes à partir du match breakingpoint.gg
  my ($m, $bp) = @_;
  for my $carte (@{ $m->{cartes} }) {
    next if %{ $carte->{joueurs} };
    my $g = $bp->{cartes}{ $carte->{numero} } or next;
    next unless ($g->{modes}{name} // '') eq $carte->{mode};
    my %stats = map { lc($_->{player_tag}) => { kills => $_->{kills} + 0, morts => $_->{deaths} + 0 } }
                grep { ($_->{team_id} // 0) == $BP_EQUIPE && defined $_->{kills} } @{ $g->{player_stats} || [] };
    $carte->{joueurs} = \%stats if %stats;
  }
  $m->{evenement} = $bp->{evenement} if $bp->{evenement};
}

my @a_chercher;
for my $cle (sort keys %matchs) {
  my $m = $matchs{$cle};
  my $ancien = $cache->{$cle};
  if ($ancien) {  # garder les stats déjà lues
    my %avant = map { $_->{numero} => $_ } @{ $ancien->{cartes} || [] };
    for my $carte (@{ $m->{cartes} }) {
      my $a = $avant{ $carte->{numero} } or next;
      $carte->{joueurs} = $a->{joueurs} if %{ $a->{joueurs} || {} } && $a->{mode} eq $carte->{mode};
    }
    $m->{evenement} = $ancien->{evenement} if $ancien->{evenement};
    $m->{breakingpoint_trouve} = $ancien->{breakingpoint_trouve} if $ancien->{breakingpoint_trouve};
  }
  next unless grep { !%{ $_->{joueurs} } } @{ $m->{cartes} };
  next if $ancien && $m->{date} lt $limite;
  my $id = $m->{breakingpoint_trouve} // $m->{breakingpoint};
  my $bp = $id ? lire_bp($id) : undef;
  if ($bp && pareil($m, $bp)) { remplir($m, $bp) }
  else { push @a_chercher, $cle }
}

if (@a_chercher && %evenements) {
  my %utilises = map { my $i = $_->{breakingpoint_trouve} // $_->{breakingpoint}; $i ? ($i => 1) : () } values %matchs;
  my @bp_matchs;
  for my $e (sort keys %evenements) {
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
  for my $cle (@a_chercher) {
    my $m = $matchs{$cle};
    my $g = grep { $_->{nous} > $_->{eux} } @{ $m->{cartes} };
    my $p = @{ $m->{cartes} } - $g;
    my %vus;
    my @candidats = sort { abs(jours($a->{date}) - jours($m->{date})) <=> abs(jours($b->{date}) - jours($m->{date})) }
                    grep { !$utilises{ $_->{id} } && !$vus{ $_->{id} }++ && ($_->{nous} // -1) == $g && ($_->{eux} // -1) == $p
                           && abs(jours($_->{date}) - jours($m->{date})) <= 1 } @bp_matchs;
    for my $c (@candidats) {
      my $bp = lire_bp($c->{id}) or next;
      next unless pareil($m, $bp);
      remplir($m, $bp);
      $m->{breakingpoint_trouve} = $c->{id} + 0;
      $utilises{ $c->{id} } = 1;
      print "  $cle : lien breakingpoint.gg de Liquipedia faux, match retrouvé ($c->{id})\n";
      last;
    }
  }
}

for my $cle (sort keys %matchs) {
  my $m = $matchs{$cle};
  my $manque = grep { !%{ $_->{joueurs} } } @{ $m->{cartes} };
  warn "  $cle : stats des joueurs introuvables pour $manque map(s)\n" if $manque && $m->{date} ge $limite;
  $m->{complet} = $manque ? JSON::PP::false : JSON::PP::true;
  printf "  %s : %d map(s), %s\n", $cle, scalar @{ $m->{cartes} }, $manque ? "$manque sans stats des joueurs" : 'complet';
}
# Les matchs d'une saison précédente restent dans le cache
$cache->{$_} = $matchs{$_} for keys %matchs;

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
    if ($carte->{nous} != $carte->{eux}) {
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
      $t->{rounds} += $carte->{nous} + $carte->{eux};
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
print $fs "// Fichier généré automatiquement depuis Liquipedia et breakingpoint.gg : ne pas modifier à la main.\n";
print $fs "// Réglages (joueurs, date de départ) : scripts/maj-stats-cod.pl\n";
print $fs "const STATS = {\n";
print $fs '  ', $court->encode($_), ': ', $court->encode($stats{$_}), ",\n" for sort keys %stats;
print $fs "};\n";
print $fs "const STATS_SOURCE = ", $court->encode({ matchs => $nb_matchs }), ";\n";
print $fs "const STATS_COACHS = {\n";
print $fs "  $_: ", $court->encode($coachs{$_}), ",\n" for sort keys %coachs;
print $fs "};\n";
close $fs;

print "$nb_matchs matchs comptés.\n";
exit 0;
