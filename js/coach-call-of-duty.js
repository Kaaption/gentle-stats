// Remplit le cadre "Statistiques" de la page d'un coach Call of Duty : maps gagnées et perdues par mode de jeu.
// STATS_COACHS vient de stats-call-of-duty.js (codmunity.gg, mis à jour chaque jour),
// compté seulement depuis l'arrivée du coach chez M8.

const bloc = document.querySelector(".player-stats[data-coach]");
const coach = STATS_COACHS[bloc.dataset.coach];

let total = 0;
document.querySelectorAll(".stats-mode[data-mode]").forEach((ligne) => {
  const s = coach[ligne.dataset.mode] || { gagnees: 0, perdues: 0 };
  const maps = s.gagnees + s.perdues;
  total += maps;
  ligne.querySelector('[data-stat="bilan"]').textContent = `${s.gagnees}/${s.perdues}`;
  ligne.querySelector('[data-stat="taux"]').textContent =
    maps ? Math.round((100 * s.gagnees) / maps).toLocaleString("fr-FR") + " %" : "–";
  ligne.querySelector('[data-part="maps"]').textContent = `${maps} map${maps > 1 ? "s" : ""}`;
});

bloc.querySelector(".source").innerHTML =
  `${total} map${total > 1 ? "s" : ""} en Call of Duty League depuis son arrivée comme coach le ${coach.depuis}. ` +
  `Source : <a href="https://codmunity.gg/cdl/teams/paris-gentle-mates">codmunity.gg</a>, mis à jour chaque jour. ` +
  `Stats uniquement chez Gentle Mates (M8).`;
