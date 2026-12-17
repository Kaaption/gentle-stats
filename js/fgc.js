// Remplit les cadres "Statistiques" de la page d'un joueur FGC, un cadre par jeu (ex. 2XKO) :
// matchs (manches de chaque BO) et BO gagnés et perdus, avec leur taux de victoire, seulement chez M8.
// STATS vient de stats-fgc.js (Liquipedia, mis à jour chaque jour).

const nombre = (n, decimales = 0) =>
  n.toLocaleString("fr-FR", { minimumFractionDigits: decimales, maximumFractionDigits: decimales });

document.querySelectorAll(".player-stats[data-player][data-jeu]").forEach((bloc) => {
  const s = (STATS[bloc.dataset.player] || {})[bloc.dataset.jeu];

  // Bloc retiré tant que le joueur n'a aucun match connu dans ce jeu
  if (!s || s.gagnees + s.perdues === 0) {
    bloc.remove();
    return;
  }

  bloc.querySelector('[data-stat="gagnees"]').textContent = nombre(s.gagnees);
  bloc.querySelector('[data-stat="perdues"]').textContent = nombre(s.perdues);
  bloc.querySelector('[data-stat="taux"]').textContent = nombre(s.taux, 1) + " %";
  bloc.querySelector('[data-stat="bo_gagnes"]').textContent = nombre(s.bo_gagnes);
  bloc.querySelector('[data-stat="bo_perdus"]').textContent = nombre(s.bo_perdus);
  bloc.querySelector('[data-stat="taux_bo"]').textContent = nombre(s.taux_bo, 1) + " %";

  bloc.querySelector(".source").innerHTML =
    `${nombre(s.gagnees + s.perdues)} matchs et ${nombre(s.bo_gagnes + s.bo_perdus)} BO, dans ${s.tournois} tournoi${s.tournois > 1 ? "s" : ""}. ` +
    `Uniquement les matchs notés dans les brackets de Liquipedia : les premières poules des gros tournois peuvent manquer. ` +
    `Source : <a href="https://liquipedia.net/fighters/${bloc.dataset.page}/Results">Liquipedia</a>, mis à jour chaque jour. ` +
    `Stats uniquement chez Gentle Mates (M8).`;
});
