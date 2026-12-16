// Remplit le cadre "Statistiques" de la page du joueur.
// STATS et STATS_SOURCE viennent de stats-rocket-league.js, mis à jour automatiquement chaque jour.

const bloc = document.querySelector(".player-stats[data-player]");
const joueur = STATS[bloc.dataset.player];

// Part du joueur dans le total des 3 joueurs, ex. "33,2 %"
function part(stat) {
  const total = Object.values(STATS).reduce((somme, j) => somme + j[stat], 0);
  const pourcent = total ? (joueur[stat] / total) * 100 : 0;
  return pourcent.toLocaleString("fr-FR", { maximumFractionDigits: 1 }) + " %";
}

bloc.querySelectorAll("[data-stat]").forEach((dd) => {
  dd.textContent = joueur[dd.dataset.stat];
});

bloc.querySelectorAll("[data-part]").forEach((dd) => {
  dd.textContent = part(dd.dataset.part) + " de l’équipe";
});

bloc.querySelector(".source").innerHTML =
  `${STATS_SOURCE.matchs} BO joués en RLCS et Coupe de France Slash depuis le ${STATS_SOURCE.depuis}. ` +
  `Source : <a href="https://sarpbc.org/team/gentle-mates-alpine">sarpbc.org</a>, mis à jour chaque jour. ` +
  `Stats uniquement chez Gentle Mates (M8).`;
