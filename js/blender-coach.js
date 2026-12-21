// Remplit le bloc repliable "Project Blender" de la page d'un coach Valorant :
// maps gagnées, perdues et taux de victoire sur ce seul tournoi.
// STATS_BLENDER_COACHS vient de stats-valorant-blender.js (VLR.gg, relevé une fois : le tournoi est terminé).
{
  const bloc = document.querySelector(".player-blender[data-coach]");
  const coach = bloc && STATS_BLENDER_COACHS[bloc.dataset.coach];

  if (bloc && !coach) {
    bloc.remove();   // pas de bloc si le coach n'était pas là pour le tournoi
  } else if (bloc) {
    const total = coach.gagnees + coach.perdues;
    bloc.querySelector('[data-stat="gagnees"]').textContent = coach.gagnees;
    bloc.querySelector('[data-stat="perdues"]').textContent = coach.perdues;
    bloc.querySelector('[data-stat="taux"]').textContent =
      ((100 * coach.gagnees) / total).toLocaleString("fr-FR", { maximumFractionDigits: 1 }) + " %";
    bloc.querySelector(".source").innerHTML =
      `${total} maps en ${STATS_BLENDER_SOURCE.matchs} BO avec Gentle Mates, vainqueur du tournoi. ` +
      `Source : <a href="https://www.vlr.gg/event/3122/project-blender-2026">VLR.gg</a>.`;
  }
}
