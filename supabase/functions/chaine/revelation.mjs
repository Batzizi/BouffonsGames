// A reply is computed only after the last timed elimination, never during play.
export function revelationAutorisee(partie, joueurId) {
 const joueurs=Array.isArray(partie?.joueurs)?partie.joueurs:[];
 const vivants=joueurs.filter(j=>!j.elimine);
 return partie?.jeu==='rap'&&partie.statut==='finie'&&joueurs.length>=2&&
  joueurs.some(j=>j.id===joueurId)&&vivants.length===1&&vivants[0].id===partie.gagnant&&
  String(partie.dernier_evenement||'').includes('(temps écoulé)')&&
  Array.isArray(partie.chaine)&&partie.chaine.length>0;
}

export function classerReponses(candidats, chaine) {
 const utilises=new Set(chaine.map(m=>String(m.artiste.id)));
 return candidats.filter(c=>c?.id&&c.nom&&!utilises.has(String(c.id))&&c.oeuvres?.some(t=>typeof t==='string'&&t.trim()))
  .sort((a,b)=>(Number(b.popularite)||0)-(Number(a.popularite)||0)||a.nom.localeCompare(b.nom,'fr')||String(a.id).localeCompare(String(b.id)));
}

const norm=s=>String(s||'').toLowerCase().normalize('NFD').replace(/\p{M}/gu,'').replace(/[^a-z0-9]+/g,' ').trim();

export async function chercherRevelation(partie, joueurId, sources) {
 if(!revelationAutorisee(partie,joueurId))throw Error('La révélation est réservée à la fin du duel final.');
 const actuel=partie.chaine.at(-1).artiste,id=String(actuel.id);
 if(!/^\d+$/.test(id))return {revelation:null};
 const utilises=new Set(partie.chaine.map(m=>String(m.artiste.id))),candidats=new Map();
 let sourceDisponible=false;
 const ajouter=(artiste,oeuvres,lien='')=>{
  const aid=String(artiste.id);if(!/^\d+$/.test(aid)||!artiste.nom||utilises.has(aid))return;
  const titres=oeuvres.filter(t=>typeof t==='string'&&t.trim());if(!titres.length)return;
  const avant=candidats.get(aid);
  candidats.set(aid,{...avant,...artiste,id:aid,oeuvres:[...new Set([...(avant?.oeuvres||[]),...titres])],lien:lien||avant?.lien||''});
 };
 try{
  const liens=await sources.liens(id);sourceDisponible=true;
  for(const l of liens){if(l.source==='vote'||l.jeu!=='rap')continue;
   const autre=String(l.a)===id?{id:l.b,nom:l.nom_b}:String(l.b)===id?{id:l.a,nom:l.nom_a}:null;
   if(autre)ajouter(autre,Array.isArray(l.oeuvres)&&l.oeuvres.length?l.oeuvres:l.exemple?[l.exemple]:[]);
  }
 }catch{ /* external sources can still supply an answer */ }
 // Discover collaborators through track credits, including features absent from titles.
 const recherches=await Promise.allSettled([
  sources.deezer('/artist/'+id+'/top?limit=100'),
  sources.deezer('/search?q='+encodeURIComponent('artist:"'+actuel.nom+'"')+'&limit=100'),
 ]);
 const pistes=new Map();
 for(const r of recherches)if(r.status==='fulfilled'){
  sourceDisponible=true;
  for(const t of r.value.data||[])if(/^\d+$/.test(String(t.id)))pistes.set(String(t.id),t);
 }
 const extraits=[...pistes.values()].sort((a,b)=>Number(/\b(feat|ft|featuring|avec|with)\b/i.test(b.title||''))-Number(/\b(feat|ft|featuring|avec|with)\b/i.test(a.title||''))||(Number(b.rank)||0)-(Number(a.rank)||0)).slice(0,18);
 const details=await Promise.allSettled(extraits.map(t=>sources.deezer('/track/'+t.id)));
 for(const r of details)if(r.status==='fulfilled'){
  const t=r.value,credits=t.contributors||[];
  if(!credits.some(a=>String(a.id)===id))continue;
  for(const a of credits)ajouter({id:a.id,nom:a.name,image:a.picture_medium||a.picture||''},[t.title],'https://www.deezer.com/track/'+encodeURIComponent(String(t.id)));
 }
 if(candidats.size){
  try{for(const a of await sources.elements([...candidats.keys()])){
   const c=candidats.get(String(a.id));if(c)candidats.set(String(a.id),{...c,...a,id:String(a.id),oeuvres:c.oeuvres,lien:c.lien});
  }}catch{ /* credits remain valid without a popularity score */ }
  const connus=new Set((sources.nomsConnus||[]).map(norm));
  const aCompleter=[...candidats.values()].filter(c=>!Number(c.popularite)).sort((a,b)=>Number(connus.has(norm(b.nom)))-Number(connus.has(norm(a.nom)))||a.nom.localeCompare(b.nom,'fr')).slice(0,8);
  await Promise.allSettled(aCompleter.map(async c=>{
   const a=await sources.deezer('/artist/'+c.id);
   if(String(a.id)===c.id)candidats.set(c.id,{...c,image:a.picture_medium||a.picture||c.image,popularite:Number(a.nb_fan)||0});
  }));
 }
 const meilleur=classerReponses([...candidats.values()],partie.chaine)[0];
 if(!meilleur)return {revelation:null,indisponible:!sourceDisponible};
 return {revelation:{
  artiste:{id:meilleur.id,nom:meilleur.nom,image:meilleur.image||''},
  avec:{id,nom:actuel.nom,image:actuel.image||''},
  oeuvres:meilleur.oeuvres.slice(0,3),source:'deezer',
  lien:meilleur.lien||'https://www.deezer.com/search/'+encodeURIComponent(actuel.nom+' '+meilleur.nom+' '+meilleur.oeuvres[0]),
 }};
}
