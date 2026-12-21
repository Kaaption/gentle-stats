// Remplit les cadres "Statistiques" et "Agents joués" de la page d'un joueur ou d'une joueuse Valorant.
// STATS vient de stats-valorant.js ou stats-valorant-gc.js, mis à jour automatiquement chaque jour.
// Le texte de la source est lu dans la page : data-competition, data-equipe et data-vlr sur .player-stats.

const bloc = document.querySelector(".player-stats[data-player]");
const joueur = STATS[bloc.dataset.player];

const nombre = (n) => n.toLocaleString("fr-FR");
const pourcent = (n) => n.toLocaleString("fr-FR", { maximumFractionDigits: 1 }) + " %";

bloc.querySelector('[data-stat="kills"]').textContent = nombre(joueur.kills);
bloc.querySelector('[data-stat="assists"]').textContent = nombre(joueur.assists);
bloc.querySelector('[data-stat="hs"]').textContent = pourcent(joueur.hs);

// Part de l'équipe, calculée sur les seuls matchs joués par le joueur
bloc.querySelector('[data-part="kills"]').textContent = pourcent(joueur.part_kills) + " de l’équipe";
bloc.querySelector('[data-part="assists"]').textContent = pourcent(joueur.part_assists) + " de l’équipe";

// Agents joués : du plus joué au moins joué (seuls ceux joués au moins une fois)
const NOMS_AGENTS = { Kayo: "KAY/O" };
const listeAgents = document.querySelector(".player-agents .agents");
const agents = Object.entries(joueur.agents).sort((a, b) => b[1] - a[1]);

if (agents.length === 0) {
  const vide = document.createElement("p");
  vide.className = "agents-vide";
  vide.textContent = "Aucun agent joué pour l’instant en match officiel.";
  listeAgents.replaceWith(vide);
}

agents.forEach(([agent, maps]) => {
  const li = document.createElement("li");
  const nom = NOMS_AGENTS[agent] || agent;
  const img = document.createElement("img");
  img.className = "agent-img";
  img.src = `../img/agents/${agent.toLowerCase().replace(/[^a-z0-9]/g, "")}.png`;
  img.alt = nom;
  img.title = nom;
  const nb = document.createElement("span");
  nb.className = "agent-nb";
  nb.textContent = maps > 1 ? `${maps} maps` : `${maps} map`;
  li.append(img, nb);
  listeAgents.appendChild(li);
});

// Ligne de source sous les stats
const { competition, equipe, vlr } = bloc.dataset;
bloc.querySelector(".source").innerHTML =
  `${joueur.matchs} BO joué${joueur.matchs > 1 ? "s" : ""} en ${competition} avec ${equipe}. ` +
  `Source : <a href="${vlr}">VLR.gg</a>, mis à jour chaque jour. ` +
  `Stats uniquement chez Gentle Mates (M8).`;
