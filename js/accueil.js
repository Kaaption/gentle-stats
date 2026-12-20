// Page d'accueil : tableau des derniers podiums, tous jeux confondus.
// DERNIERS_PODIUMS vient de palmares-accueil.js, mis à jour chaque jour.
const tbody = document.getElementById("derniers-podiums");

for (const r of DERNIERS_PODIUMS) {
  const tr = document.createElement("tr");
  const jeu = document.createElement("a");
  jeu.href = r.page;
  jeu.textContent = r.jeu;
  // Les joueurs ne sont connus que pour la FGC, Fortnite et TFT
  const joueurs = r.joueurs && r.joueurs.length ? ` (${r.joueurs.join(", ")})` : "";
  for (const contenu of [[r.place], [r.tournoi], [jeu, joueurs], [r.date]]) {
    const td = document.createElement("td");
    td.append(...contenu);
    tr.appendChild(td);
  }
  tbody.appendChild(tr);
}
