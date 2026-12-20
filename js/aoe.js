// Remplit le cadre "Statistiques" de la page d'un joueur AoE : matchs (manches de chaque BO)
// et BO gagnés et perdus, avec leur taux de victoire, seulement chez M8.
// STATS vient de stats-aoe.js (Liquipedia, mis à jour chaque jour).

const nombre = (n, decimales = 0) =>
  n.toLocaleString("fr-FR", { minimumFractionDigits: decimales, maximumFractionDigits: decimales });

document.querySelectorAll(".player-stats[data-player]").forEach((bloc) => {
  const s = STATS[bloc.dataset.player];

  // Bloc retiré tant que le joueur n'a aucun match connu
  if (!s || s.gagnees + s.perdues === 0) {
    bloc.remove();
    return;
  }

  for (const cle of ["gagnees", "perdues", "bo_gagnes", "bo_perdus"]) {
    bloc.querySelector(`[data-stat="${cle}"]`).textContent = nombre(s[cle]);
  }
  for (const cle of ["taux", "taux_bo"]) {
    bloc.querySelector(`[data-stat="${cle}"]`).textContent = nombre(s[cle], 1) + " %";
  }

  bloc.querySelector(".source").innerHTML =
    `Dans ${s.tournois} tournoi${s.tournois > 1 ? "s" : ""}, en 1v1 et en 2v2, ` +
    `sans les qualifications, les petits tournois hebdomadaires ou mensuels, les showmatchs et les matchs par équipe. ` +
    `Source : <a href="https://liquipedia.net/ageofempires/${bloc.dataset.page}/Matches">Liquipedia</a>, mis à jour chaque jour. ` +
    `Stats uniquement chez Gentle Mates (M8).`;
});
