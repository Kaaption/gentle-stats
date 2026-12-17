// Remplit les cadres "Statistiques" de la page d'un joueur Fortnite, un cadre par format (trio, duo, reload) :
// Majors FNCS (Grand Finals) et FNCS Global Championship, et Reload Elite Series de l'EWC, seulement chez M8.
// STATS vient de stats-fortnite.js (Liquipedia, mis à jour chaque jour).
// Liquipedia ne donne que les kills de l'équipe, pas ceux de chaque joueur.

const nombre = (n, decimales = 0) =>
  n.toLocaleString("fr-FR", { minimumFractionDigits: decimales, maximumFractionDigits: decimales });
const liquipedia = `<a href="https://liquipedia.net/fortnite/Gentle_Mates/Player_Results">Liquipedia</a>`;

// Textes de la ligne de source, selon le bloc
const TEXTES = {
  trio: { equipe: "trio", unite: "tournoi", quoi: "Grand Finals des Majors FNCS et FNCS Global Championship, en trio" },
  duo: { equipe: "duo", unite: "tournoi", quoi: "Grand Finals des Majors FNCS et FNCS Global Championship, en duo" },
  reload: { equipe: "duo", unite: "finale", quoi: "Reload Elite Series de l’EWC : finales de qualification et Championship, sans les heats, en duo" },
};

document.querySelectorAll(".player-stats[data-player][data-format]").forEach((bloc) => {
  const format = bloc.dataset.format; // "trio", "duo" ou "reload"
  const s = STATS[bloc.dataset.player][format];
  // Bloc retiré quand le joueur n'a aucune stat dans ce format ; il revient dès qu'il en a
  if (s.games === 0) {
    bloc.remove();
    return;
  }

  bloc.querySelector('[data-stat="kills"]').textContent = nombre(s.kills);
  bloc.querySelector('[data-stat="victoires"]').textContent = nombre(s.victoires);
  bloc.querySelector('[data-stat="taux"]').textContent = nombre(s.taux, 1) + " %";
  bloc.querySelector('[data-stat="kills_par_game"]').textContent = nombre(s.kills_par_game, 2);

  const t = TEXTES[format];
  bloc.querySelector(".source").innerHTML =
    `${s.games} games sur ${s.tournois} ${t.unite}${s.tournois > 1 ? "s" : ""} (${t.quoi}). ` +
      `Kills du ${t.equipe} : Liquipedia ne donne pas les kills de chaque joueur. ` +
      `Source : ${liquipedia}, mis à jour chaque jour. Stats uniquement chez Gentle Mates (M8).`;
});
