// Remplit les cadres "Statistiques" (et "Anciens modes de jeu") de la page d'un joueur Call of Duty.
// STATS vient de stats-call-of-duty.js (codmunity.gg, complété par breakingpoint.gg quand une carte
// n'a pas les stats des joueurs sur codmunity.gg ; mis à jour chaque jour).
// STATS_2026 vient de stats-call-of-duty-2026.js (breakingpoint.gg, saison 2026 terminée),
// chargé seulement sur la page des joueurs déjà chez M8 en 2026.

const bloc = document.querySelector(".player-stats[data-player]");
const id = bloc.dataset.player;
const actuel = STATS[id];
const ancien = typeof STATS_2026 !== "undefined" ? STATS_2026[id] : undefined;

const nombre = (n, decimales = 0) =>
  n.toLocaleString("fr-FR", { minimumFractionDigits: decimales, maximumFractionDigits: decimales });

// Additionne les totaux d'un mode sur les deux saisons (kills, morts, maps, rounds)
function totaux(mode) {
  const t = { kills: 0, morts: 0, maps: 0, rounds: 0 };
  [actuel?.[mode], ancien?.[mode]].forEach((s) => {
    if (!s) return;
    t.kills += s.kills;
    t.morts += s.morts;
    t.maps += s.maps;
    t.rounds += s.rounds || 0;
  });
  return t;
}

// Une ligne par mode : K/D (avec kills – morts), puis kills par round (S&D) ou kills par map
document.querySelectorAll(".stats-mode[data-mode]").forEach((ligne) => {
  const s = totaux(ligne.dataset.mode);
  const vide = s.maps === 0;
  ligne.querySelector('[data-stat="kd"]').textContent = vide ? "–" : nombre(s.morts ? s.kills / s.morts : s.kills, 2);
  ligne.querySelector('[data-part="kd"]').textContent = `${nombre(s.kills)}/${nombre(s.morts)}`;
  const moyenne = ligne.querySelector('[data-stat="moyenne"]');
  moyenne.textContent = vide ? "–"
    : moyenne.dataset.par === "round" ? nombre(s.rounds ? s.kills / s.rounds : 0, 2)
    : nombre(s.kills / s.maps, 1);
  ligne.querySelector('[data-part="maps"]').textContent = `${s.maps} map${s.maps > 1 ? "s" : ""}`;
});

// Lignes de source
const pluriel = (n) => `${n} BO joué${n > 1 ? "s" : ""}`;
const codmunity = `<a href="https://codmunity.gg/cdl/teams/paris-gentle-mates">codmunity.gg</a>`;
const breakingpoint = `<a href="https://www.breakingpoint.gg/events">breakingpoint.gg</a>`;

bloc.querySelector(".source").innerHTML = ancien
  ? `${pluriel(actuel.bo + ancien.bo)} en Call of Duty League avec Paris Gentle Mates ` +
    `(${ancien.bo} sur la saison 2026, ${actuel.bo} sur la saison 2027). ` +
    `Sources : ${codmunity} et ${breakingpoint}, mis à jour chaque jour. ` +
    `Stats uniquement chez Gentle Mates (M8).`
  : `${pluriel(actuel.bo)} en Call of Duty League avec Paris Gentle Mates. ` +
    `Sources : ${codmunity} et ${breakingpoint}, mis à jour chaque jour. Stats uniquement chez Gentle Mates (M8).`;

const blocAncien = document.querySelector(".player-stats-anciens .source");
if (blocAncien && ancien) {
  blocAncien.innerHTML =
    `Overload : mode joué en Call of Duty League 2026 (Black Ops 7), ${pluriel(ancien.bo)} avec Paris Gentle Mates. ` +
    `Source : ${breakingpoint}. Stats uniquement chez Gentle Mates (M8).`;
}
