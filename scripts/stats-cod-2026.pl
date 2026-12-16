#!/usr/bin/perl
# Stats Call of Duty de la saison 2026 (Black Ops 7) depuis breakingpoint.gg, pour Paris Gentle Mates.
# codmunity.gg n'a pas les stats des joueurs de cette saison : ce script les lit une seule fois
# (la saison est terminée, il n'est pas lancé chaque jour).
#
# Utilisation : perl scripts/stats-cod-2026.pl
#   - lit les événements officiels CDL de la saison 2026 et garde les matchs de Paris Gentle Mates
#   - lit chaque match carte par carte (mode, score, kills et morts de nos joueurs)
#   - écrit js/stats-call-of-duty-2026.js
use strict;
use warnings;
use JSON::PP;

# ---------- Réglages ----------
my $EQUIPE    = 743;                 # Paris Gentle Mates sur breakingpoint.gg
my @EVENEMENTS = (100 .. 110);       # CDL 2026 : Majors, qualifications, Minors, Champs
my %JOUEURS   = (55 => 'joedeceives');  # identifiant breakingpoint.gg => identifiant du site (arrivé le 03/06/2026)
my %MODES     = ('Hardpoint' => 'Hardpoint', 'Search & Destroy' => 'Search & Destroy', 'Overload' => 'Overload');

my $DEPOT = $ENV{GITHUB_REPOSITORY} || 'Kaaption/gentle-stats';
my $UA    = "gentle-stats/1.0 (https://github.com/$DEPOT)";

my $court = JSON::PP->new->utf8->canonical;

sub donnees {  # données de la page (bloc __NEXT_DATA__)
  my $url = shift;
  sleep 2;  # on reste poli avec le serveur
  my $html = `curl -sSfL --compressed -A "$UA" "$url"`;
  die "Échec du téléchargement de $url\n" if $? != 0;
  my ($json) = $html =~ /<script id="__NEXT_DATA__"[^>]*>(.*?)<\/script>/s or die "$url : données introuvables\n";
  return decode_json($json)->{props}{pageProps};
}

# ---------- Matchs de l'équipe ----------
my %matchs;
for my $e (@EVENEMENTS) {
  my $page = donnees("https://www.breakingpoint.gg/events/$e");
  my $chercher;
  $chercher = sub {
    my $x = shift;
    if (ref $x eq 'HASH') {
      if (defined $x->{id} && exists $x->{team_1_id} && exists $x->{team_2_id}
          && grep { ($_ // 0) == $EQUIPE } $x->{team_1_id}, $x->{team_2_id}) {
        $matchs{ $x->{id} } = 1;
      }
      $chercher->($_) for values %$x;
    }
    elsif (ref $x eq 'ARRAY') { $chercher->($_) for @$x }
  };
  $chercher->($page);
}
print scalar(keys %matchs), " matchs de l'équipe trouvés.\n";

# ---------- Stats carte par carte ----------
my %stats = map { $_ => { bo => 0, map { $_ => { maps => 0, kills => 0, morts => 0, rounds => 0 } } values %MODES } } values %JOUEURS;
for my $id (sort { $a <=> $b } keys %matchs) {
  my $m = donnees("https://www.breakingpoint.gg/match/$id")->{initialMatchState};
  next unless ($m->{status} // '') eq 'complete';
  my %present;
  for my $carte (@{ $m->{games} || [] }) {
    my $mode = $MODES{ $carte->{modes}{name} // '' } or next;
    my $rounds = ($carte->{team_1_score} // 0) + ($carte->{team_2_score} // 0);
    for my $s (@{ $carte->{player_stats} || [] }) {
      next unless ($s->{team_id} // 0) == $EQUIPE;
      my $site = $JOUEURS{ $s->{player_id} } or next;
      my $t = $stats{$site}{$mode};
      $t->{maps}++;
      $t->{kills}  += $s->{kills}  // 0;
      $t->{morts}  += $s->{deaths} // 0;
      $t->{rounds} += $s->{snd_rounds} || $rounds;
      $present{$site} = 1;
    }
  }
  $stats{$_}{bo}++ for keys %present;
  print "  match $id : ", (%present ? 'compté' : 'sans stats'), "\n";
}

# ---------- Totaux (mêmes calculs que scripts/maj-stats-codmunity.pl) ----------
for my $j (keys %stats) {
  for my $m (values %MODES) {
    my $t = $stats{$j}{$m};
    $t->{kd} = $t->{morts} ? 0 + sprintf('%.2f', $t->{kills} / $t->{morts}) : 0;
    if ($m eq 'Search & Destroy') {
      $t->{par_round} = $t->{rounds} ? 0 + sprintf('%.2f', $t->{kills} / $t->{rounds}) : 0;
    } else {
      $t->{par_map} = $t->{maps} ? 0 + sprintf('%.1f', $t->{kills} / $t->{maps}) : 0;
      delete $t->{rounds};
    }
  }
}

open my $fs, '>:raw', 'js/stats-call-of-duty-2026.js' or die "js/stats-call-of-duty-2026.js : $!\n";
print $fs "// Fichier généré depuis breakingpoint.gg (saison 2026 terminée) : ne pas modifier à la main.\n";
print $fs "// Réglages : scripts/stats-cod-2026.pl\n";
print $fs "const STATS_2026 = {\n";
print $fs '  ', $court->encode($_), ': ', $court->encode($stats{$_}), ",\n" for sort keys %stats;
print $fs "};\n";
close $fs;
