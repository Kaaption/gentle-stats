// Stats des joueurs Rocket League : c'est ici qu'on les modifie.
const STATS = {
  zen:    { buts: 69, saves: 107, demos: 114 },
  atow:   { buts: 69, saves: 75,  demos: 157 },
  vatira: { buts: 70, saves: 87,  demos: 115 },
};

// Remplit le cadre "Statistiques" de la page du joueur.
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
