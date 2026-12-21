// Remplit le bloc repliable "Project Blender" de la page d'un joueur Valorant :
// kills, assists, headshots et agents joués sur ce seul tournoi.
// STATS_BLENDER vient de stats-valorant-blender.js (VLR.gg, relevé une fois : le tournoi est terminé).
{
  const bloc = document.querySelector(".player-blender[data-player]");
  const joueur = bloc && STATS_BLENDER[bloc.dataset.player];

  if (bloc && (!joueur || joueur.matchs === 0)) {
    bloc.remove();   // pas de bloc si le joueur n'a pas joué le tournoi avec M8
  } else if (bloc) {
    const nombre = (n) => n.toLocaleString("fr-FR");
    const pourcent = (n) => n.toLocaleString("fr-FR", { maximumFractionDigits: 1 }) + " %";

    bloc.querySelector('[data-stat="kills"]').textContent = nombre(joueur.kills);
    bloc.querySelector('[data-stat="assists"]').textContent = nombre(joueur.assists);
    bloc.querySelector('[data-stat="hs"]').textContent = pourcent(joueur.hs);
    bloc.querySelector('[data-part="kills"]').textContent = pourcent(joueur.part_kills) + " de l’équipe";
    bloc.querySelector('[data-part="assists"]').textContent = pourcent(joueur.part_assists) + " de l’équipe";

    // Agents : du plus joué au moins joué
    const NOMS_AGENTS = { Kayo: "KAY/O" };
    const liste = bloc.querySelector(".agents");
    Object.entries(joueur.agents).sort((a, b) => b[1] - a[1]).forEach(([agent, maps]) => {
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
      liste.appendChild(li);
    });

    bloc.querySelector(".source").innerHTML =
      `${joueur.matchs} BO joué${joueur.matchs > 1 ? "s" : ""} avec Gentle Mates, vainqueur du tournoi. ` +
      `Source : <a href="https://www.vlr.gg/event/3122/project-blender-2026">VLR.gg</a>.`;
  }
}
