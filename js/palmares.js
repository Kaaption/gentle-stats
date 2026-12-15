// Affiche le palmarès (PALMARES vient de palmares-rocket-league.js, mis à jour automatiquement).

// Date de la keynote Gentle Mates qui ouvre la saison en cours (année-mois-jour).
// À changer à chaque nouvelle keynote.
const DEBUT_SAISON = "2026-11-01";

const annee = Number(DEBUT_SAISON.slice(0, 4));
document.getElementById("titre-saison").textContent = `Saison ${annee}/${annee + 1}`;

function remplir(idTableau, resultats) {
  const tbody = document.getElementById(idTableau);
  tbody.innerHTML = "";
  for (const r of resultats) {
    const tr = document.createElement("tr");
    for (const valeur of [r.place, r.tournoi, r.date]) {
      const td = document.createElement("td");
      td.textContent = valeur;
      tr.appendChild(td);
    }
    tbody.appendChild(tr);
  }
}

remplir("palmares-saison", PALMARES.filter((r) => r.iso >= DEBUT_SAISON));
remplir("palmares-precedents", PALMARES.filter((r) => r.iso < DEBUT_SAISON));
