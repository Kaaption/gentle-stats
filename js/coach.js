// Remplit le cadre "Statistiques" de la page d'un coach : maps gagnées, perdues et taux de victoire.
// STATS_COACHS vient du fichier stats-<jeu>.js chargé juste avant, mis à jour automatiquement chaque jour.
// Le texte de la source est lu dans la page : data-competition, data-source et data-lien sur .player-stats.

const bloc = document.querySelector(".player-stats[data-coach]");
const coach = STATS_COACHS[bloc.dataset.coach];
const total = coach.gagnees + coach.perdues;

bloc.querySelector('[data-stat="gagnees"]').textContent = coach.gagnees;
bloc.querySelector('[data-stat="perdues"]').textContent = coach.perdues;
bloc.querySelector('[data-stat="taux"]').textContent = total
  ? ((100 * coach.gagnees) / total).toLocaleString("fr-FR", { maximumFractionDigits: 1 }) + " %"
  : "–";

const { competition, source, lien } = bloc.dataset;
bloc.querySelector(".source").innerHTML =
  `${total} map${total > 1 ? "s" : ""} en ${competition} depuis son arrivée comme coach le ${coach.depuis}. ` +
  `Source : <a href="${lien}">${source}</a>, mis à jour chaque jour. ` +
  `Stats uniquement chez Gentle Mates (M8).`;
