// Remplit le cadre "Statistiques" de la page d'une joueuse Valorant GC.
// STATS vient de stats-valorant-gc.js, mis à jour automatiquement chaque jour.

const bloc = document.querySelector(".player-stats[data-player]");
const joueuse = STATS[bloc.dataset.player];

const nombre = (n) => n.toLocaleString("fr-FR");

bloc.querySelector('[data-stat="kills"]').textContent = nombre(joueuse.kills);
bloc.querySelector('[data-stat="assists"]').textContent = nombre(joueuse.assists);
bloc.querySelector('[data-stat="hs"]').textContent =
  joueuse.hs.toLocaleString("fr-FR", { maximumFractionDigits: 1 }) + " %";

// Part de l'équipe, calculée sur les seuls matchs joués par la joueuse
const pourcent = (n) => n.toLocaleString("fr-FR", { maximumFractionDigits: 1 }) + " %";
bloc.querySelector('[data-part="kills"]').textContent = pourcent(joueuse.part_kills) + " de l’équipe";
bloc.querySelector('[data-part="assists"]').textContent = pourcent(joueuse.part_assists) + " de l’équipe";

// Agents joués : du plus joué au moins joué (seuls ceux joués au moins une fois)
const NOMS_AGENTS = { Kayo: "KAY/O" };
const listeAgents = document.querySelector(".agents");
Object.entries(joueuse.agents)
  .sort((a, b) => b[1] - a[1])
  .forEach(([agent, maps]) => {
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

bloc.querySelector(".source").innerHTML =
  `${joueuse.matchs} BO joués en VCT Game Changers avec Gentle Mates GC. ` +
  `Source : <a href="https://www.vlr.gg/team/21093/gentle-mates-gc">VLR.gg</a>, mis à jour chaque jour. ` +
  `Stats uniquement chez Gentle Mates (M8).`;
