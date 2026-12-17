// Affiche le palmarès d'une page de jeu.
// PALMARES vient du fichier palmares-<jeu>.js chargé juste avant, mis à jour automatiquement.

// Date de la keynote Gentle Mates qui ouvre la saison en cours (année-mois-jour).
// À changer à chaque nouvelle keynote.
const DEBUT_SAISON = "2026-11-02";

const annee = Number(DEBUT_SAISON.slice(0, 4));
document.getElementById("titre-saison").textContent = `Saison ${annee}/${annee + 1}`;

function remplir(idTableau, resultats) {
  const tbody = document.getElementById(idTableau);
  const avecJoueurs = [...tbody.closest("table").querySelectorAll("th")].some((th) => th.textContent === "Joueurs");
  tbody.innerHTML = "";
  for (const r of resultats) {
    const tr = document.createElement("tr");
    // Colonne "Joueurs" seulement si la page en a une (Fortnite)
    const colonnes = avecJoueurs ? [r.place, r.tournoi, (r.joueurs || []).join(", "), r.date] : [r.place, r.tournoi, r.date];
    for (const valeur of colonnes) {
      const td = document.createElement("td");
      td.textContent = valeur;
      tr.appendChild(td);
    }
    tbody.appendChild(tr);
  }
}

remplir("palmares-saison", PALMARES.filter((r) => r.iso >= DEBUT_SAISON));
remplir("palmares-precedents", PALMARES.filter((r) => r.iso < DEBUT_SAISON));
