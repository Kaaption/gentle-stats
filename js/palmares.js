// Affiche le palmarès d'une page de jeu.
// PALMARES vient du fichier palmares-<jeu>.js chargé juste avant, mis à jour automatiquement.

// Date de la keynote Gentle Mates qui ouvre la saison en cours (année-mois-jour).
// À changer à chaque nouvelle keynote.
const DEBUT_SAISON = "2026-11-02";

const annee = Number(DEBUT_SAISON.slice(0, 4));
document.getElementById("titre-saison").textContent = `Saison ${annee}/${annee + 1}`;

// Contenu de chaque colonne, selon son en-tête (les colonnes Jeu et Joueurs n'existent que sur certaines pages)
const COLONNES = {
  "Place": (r) => r.place,
  "Événement": (r) => r.tournoi,
  "Jeu": (r) => r.jeu || "",
  "Joueurs": (r) => (r.joueurs || []).join(", "),
  "Date": (r) => r.date,
};

function remplir(idTableau, resultats) {
  const tbody = document.getElementById(idTableau);
  const entetes = [...tbody.closest("table").querySelectorAll("th")].map((th) => th.textContent);
  tbody.innerHTML = "";
  for (const r of resultats) {
    const tr = document.createElement("tr");
    for (const valeur of entetes.map((nom) => (COLONNES[nom] || (() => ""))(r))) {
      const td = document.createElement("td");
      td.textContent = valeur;
      tr.appendChild(td);
    }
    tbody.appendChild(tr);
  }
}

remplir("palmares-saison", PALMARES.filter((r) => r.iso >= DEBUT_SAISON));
remplir("palmares-precedents", PALMARES.filter((r) => r.iso < DEBUT_SAISON));
