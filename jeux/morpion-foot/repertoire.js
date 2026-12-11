export async function chargerRepertoire(catalogue,lire=async fichier=>{
 const url=new URL(fichier,import.meta.url);url.searchParams.set("v",catalogue.repertoire.version);
 const response=await fetch(url);if(!response.ok)throw Error("Le répertoire ne charge pas. Recharge la page.");
 return response.json();
}){
 const meta=catalogue.repertoire;if(!meta?.fichiers?.length)return catalogue;
 const lots=await Promise.all(meta.fichiers.map(f=>{
  const morceaux=f.split("/");if(morceaux.length!==2||morceaux[0]!=="repertoire"||!/^joueurs-[0-9]+[.]json$/.test(morceaux[1]))throw Error("Fichier du répertoire invalide.");
  return lire(f);
 }));
 const joueurs=new Map((catalogue.joueurs||[]).map(j=>[j.id,j]));
 for(const lot of lots){if(!Array.isArray(lot))throw Error("Le répertoire est incomplet. Recharge la page.");for(const j of lot){if(!j.id||!j.nom||!j.pays||!Array.isArray(j.clubs))throw Error("Une fiche du répertoire est invalide.");joueurs.set(j.id,j);}}
 if(joueurs.size!==meta.total)throw Error("Le répertoire est incomplet. Recharge la page.");
 return {...catalogue,joueurs:[...joueurs.values()]};
}
