import {zonesDu,position,memeHTML,hydrater,enregistrer} from "./rendu-meme.js?v=fete-2";
import "./musique.js?v=fete-2";
let modeles=null,chargement=null,moiInfo=null,moiDe=null,textesDe=null,jeModifie=null,envoi=null,envoyeDe=null;
let positions=[],zoneActive=0,filtre="tous",galerie=null,galerieDe=null,aSauver=[];
const jeu=BG.partieCommune({
 rpc:"memes",table:"me_parties",minJoueurs:3,graceMs:2200,
 rendu:{salon:renduSalon,jeu:renduJeu,fin:renduFin},
 avantRendu(p,avant){
  if(p.statut!=="salon")chargerMoi(p);
  if(avant&&(avant.statut!==p.statut||avant.manche!==p.manche||(!(avant.choix||[]).includes(jeu.moi.id)&&(p.choix||[]).includes(jeu.moi.id))))requestAnimationFrame(()=>window.scrollTo(0,0));
  if(avant&&avant.statut!==p.statut){$("#erreur-jeu").textContent="";if(p.statut==="resultats")BG.son(660,.12);}
 },
 tic(p,t){
  const total=p.statut==="creation"?((p.reglages?.secondes||90)+30)*1000:p.statut==="vote"?Math.min(90,20+6*(p.memes?.length||0))*1000:12000;
  const reste=jeu.chrono(p,t,total);
  if(p.statut==="resultats")$("#suite-compte").textContent=reste>0?"Suite dans "+Math.ceil(reste/1000)+" s":"On passe à la suite…";
  if(p.statut==="creation"&&reste<1300&&(p.choix||[]).includes(jeu.moi.id)&&envoyeDe!==cle(p)&&(!(p.rendus||[]).includes(jeu.moi.id)||jeModifie===cle(p)))envoyer(true);
 }
});
const {$,echapper,initiale}=jeu;
const cle=p=>[p.id,p.numero,p.manche,p.modeles?.[jeu.moi.id]||""].join(":");
const identite=p=>({manche:p.manche,numero:p.numero});
const textesSaisis=()=>[...document.querySelectorAll("#champs textarea")].map(i=>i.value);
const categorie=m=>m?.categorie==="fr"?"FR":m?.categorie==="recent"?"Récent":"Classique";
function dessinerTout(racine=document){if(modeles)hydrater(racine,modeles);}
async function chargerModeles(){
 if(modeles||chargement)return chargement;
 chargement=(async()=>{
  try{
   const r=await fetch(new URL("./catalogue.json?v=fete-2",import.meta.url));
   if(!r.ok)throw Error();const data=await r.json();modeles=Object.fromEntries(data.map(m=>[m.id,m]));
  }catch{
   const {data,error}=await BG.sb.from("me_modeles").select("*");
   if(error||!data?.length)throw Error("Le catalogue ne se charge pas. Vérifie ta connexion puis réessaie.");
   modeles=Object.fromEntries(data.map(m=>[m.id,m]));
  }
  $("#recharger-modeles").hidden=true;jeu.rendu();dessinerTout();
 })().catch(err=>{$("#erreur-jeu").textContent=err.message;$("#recharger-modeles").hidden=false;})
 .finally(()=>{chargement=null;});
 return chargement;
}
$("#recharger-modeles").addEventListener("click",()=>{if(!modeles)return chargerModeles();$("#recharger-modeles").hidden=true;$("#erreur-jeu").textContent="";$("#choix-memes").dataset.html="";jeu.rendu();dessinerTout();});
window.addEventListener("memes:image-error",()=>{$("#recharger-modeles").hidden=false;$("#recharger-modeles").textContent="Réessayer les images";});
$("#choix-memes").addEventListener("error",e=>{const im=e.target;if(im.tagName!=="IMG")return;const cadre=im.closest(".vignette-modele");if(cadre){cadre.classList.add("image-manquante");cadre.innerHTML="<b>Image indisponible</b><span>Réessaie le chargement.</span>";}$("#recharger-modeles").hidden=false;$("#recharger-modeles").textContent="Réessayer les images";},true);
async function chargerMoi(p){
 const k=[p.id,p.numero,p.manche,p.statut,p.modeles?.[jeu.moi.id]].join(":");
 if(moiDe===k)return;moiDe=k;moiInfo=null;
 const {data,error}=await BG.sb.rpc("memes_moi",{p_id:p.id});
 if(moiDe!==k)return;
 if(error){moiDe=null;return;}
 moiInfo=data;jeu.rendu();
}
function renduSalon(p){
 chargerModeles();const r=p.reglages||{},hote=p.hote===jeu.moi.id;
 for(const [sel,valeurs,actuelle,nom] of [["#reglage-manches",[2,3,4,5],r.manches||3,"manches"],["#reglage-secondes",[60,90,120],r.secondes||90,"secondes"]])
  jeu.poser(sel,valeurs.map(v=>'<button type="button" class="pastille'+(actuelle===v?" actif":"")+'" data-cle="'+nom+'" data-v="'+v+'" '+(hote?"":"disabled")+'>'+v+(nom==="secondes"?" s":"")+'</button>').join(""));
}
$("#vue-salon").addEventListener("click",async e=>{
 const b=e.target.closest("[data-cle]");if(!b||b.disabled)return;
 try{jeu.recevoir(await jeu.appel("configurer",{...jeu.partie.reglages,[b.dataset.cle]:Number(b.dataset.v)}));}
 catch(err){$("#erreur-salon").textContent=err.message;}
});
function renduJeu(p){
 chargerModeles();const choisi=(p.choix||[]).includes(jeu.moi.id);
 $("#code-en-jeu").textContent=p.code;
 jeu.poser("#titre-manche",'<div class="petit-titre">Manche '+p.manche+' / '+(p.reglages?.manches||3)+'</div><h1>'+
 (p.statut==="creation"?(choisi?"À toi de détourner l’image.":"Trouve ton inspiration."):p.statut==="vote"?"Qui t’a fait rire ?":"Les votes ont parlé.")+'</h1><p class="consigne">'+
 (p.statut==="creation"?(choisi?"Écris dans les zones prévues. L’aperçu est le mème que les autres verront.":"18 modèles, une seule mission : faire rire les autres."):p.statut==="vote"?"Un vote, 100 points. Les auteurs se dévoilent juste après.":"Les points s’ajoutent au classement. La partie continue automatiquement.")+'</p>');
 jeu.poser("#parcours",["Créer","Voter","Découvrir"].map((x,i)=>'<span class="'+((p.statut==="creation"?0:p.statut==="vote"?1:2)===i?"actif":"")+'"><i>'+String(i+1).padStart(2,"0")+'</i>'+x+'</span>').join(""));
 $("#phase").textContent=p.statut==="creation"?(p.rendus||[]).length+"/"+p.joueurs.length+" créations prêtes":p.statut==="vote"?Object.keys(p.votes||{}).length+"/"+p.joueurs.length+" votes":"100 points par vote";
 $("#suite-manche").hidden=p.statut!=="resultats";
 $("#manche-suivante").hidden=p.hote!==jeu.moi.id;
 $("#manche-suivante").textContent=p.manche>=(p.reglages?.manches||3)?"Voir le classement final":"Manche suivante";
 renduScores(p);
 if(p.statut==="creation")renduCreation(p);
 else if(p.statut==="vote")renduVote(p);
 else if(p.statut==="resultats")renduResultats(p);
 dessinerTout($("#vue-jeu"));
}
function renduScores(p){
 const points=p.statut==="resultats"?p.resultat?.points||{}:{};
 const fini=new Set(p.statut==="creation"?p.rendus||[]:Object.keys(p.votes||{}));
 jeu.poser("#scores",[...p.joueurs].sort((a,b)=>b.score-a.score).map((j,i)=>
 '<div class="ligne-score'+(j.id===jeu.moi.id?" moi":"")+'" data-joueur="'+j.id+'"><span class="rang-score">'+(i+1)+'</span><span class="initiale">'+initiale(j.pseudo)+'</span><span class="nom">'+echapper(j.pseudo)+(j.id===jeu.moi.id?" <small>toi</small>":"")+'</span>'+
 (points[j.id]?'<span class="etat vert">+'+points[j.id]+'</span>':fini.has(j.id)?'<span class="etat vert" aria-label="Prêt">✓</span>':"")+'<b>'+j.score+'</b></div>').join(""));
}
function brouillon(){
 if(!jeu.partie||textesDe!==cle(jeu.partie))return;
 try{sessionStorage.setItem("bg:meme:"+textesDe,JSON.stringify({textes:textesSaisis(),positions}));}catch{}
}
function renduCreation(p){
 const choisi=(p.choix||[]).includes(jeu.moi.id);$(".zone-creation").dataset.etape=choisi?"ecrire":"choisir";
 if(!choisi){
  const ids=p.propositions?.[jeu.moi.id]||[];
  const visibles=ids.filter(id=>filtre==="tous"||modeles?.[id]?.categorie===filtre);
  $("#nombre-modeles").textContent=visibles.length+" / "+ids.length+" modèles";
  document.querySelectorAll("[data-filtre]").forEach(b=>{b.classList.toggle("actif",b.dataset.filtre===filtre);b.setAttribute("aria-pressed",b.dataset.filtre===filtre);});
  jeu.poser("#choix-memes",visibles.map(id=>'<button type="button" class="carte-meme choix" data-modele="'+echapper(id)+'"><span class="vignette-modele"><img src="'+echapper(modeles?.[id]?.url||"")+'" alt="" loading="lazy" decoding="async"></span><span class="pied-meme"><b>'+echapper(modeles?.[id]?.nom||"Chargement…")+'</b><small>'+categorie(modeles?.[id])+'</small></span></button>').join("")||'<p class="consigne">Aucun modèle dans ce filtre. Essaie « Tous ».</p>');
  return;
 }
 const id=p.modeles?.[jeu.moi.id],m=modeles?.[id];if(!m)return;
 const k=cle(p),zs=zonesDu(m);
 if(textesDe!==k){
  textesDe=k;zoneActive=0;let draft=null;
  try{draft=JSON.parse(sessionStorage.getItem("bg:meme:"+k));}catch{}
  const connu=moiInfo?.modele===id?moiInfo:null;
  const textes=draft?.textes||connu?.textes||[];positions=zs.map((_,i)=>position((draft?.positions||connu?.positions||[])[i]));
  $("#champs").innerHTML=zs.map((z,i)=>'<label class="champ-legende"><span><i>'+String(i+1).padStart(2,"0")+'</i>'+echapper(z.label||"Texte "+(i+1))+'</span><textarea rows="2" data-i="'+i+'" maxlength="120" placeholder="Ta meilleure idée…" spellcheck="true">'+echapper(textes[i]||"")+'</textarea></label>').join("");
  $("#zone-active").innerHTML=zs.map((z,i)=>'<option value="'+i+'">'+echapper(z.label||"Texte "+(i+1))+'</option>').join("");
  renduPosition();
 }
 const fait=(p.rendus||[]).includes(jeu.moi.id)&&jeModifie!==k;
 jeu.poser("#apercu",memeHTML(m,textesSaisis(),positions));
 $("#nom-modele").textContent=m.nom;
 document.querySelectorAll("#champs textarea,#placement input,#zone-active,#reset-position").forEach(i=>i.disabled=fait);
 $("#changer").disabled=fait||!!envoi;
 $("#valider").disabled=!!envoi;
 $("#valider").textContent=envoi?"Envoi…":fait?"Retoucher mon mème":"Envoyer mon mème";
 $("#attente").textContent=fait?"C’est envoyé ! Ton mème reste secret jusqu’au vote.":"Ton brouillon est conservé sur cet appareil.";
}
function renduPosition(){
 $("#zone-active").value=String(zoneActive);const p=position(positions[zoneActive]);
 document.querySelectorAll("#placement input[data-position]").forEach(i=>{i.value=p[i.dataset.position];i.nextElementSibling.textContent=i.dataset.position==="scale"?Math.round(Number(i.value)*100)+" %":i.value+(i.dataset.position==="rotation"?"°":" %");});
}
function apercu(){const p=jeu.partie;if(!p||textesDe!==cle(p))return;jeu.poser("#apercu",memeHTML(modeles?.[p.modeles?.[jeu.moi.id]],textesSaisis(),positions));dessinerTout($("#apercu"));brouillon();}
$("#champs").addEventListener("input",apercu);
$("#champs").addEventListener("focusin",e=>{if(e.target.dataset.i===undefined)return;zoneActive=Number(e.target.dataset.i);renduPosition();});
$("#zone-active").addEventListener("change",e=>{zoneActive=Number(e.target.value);renduPosition();});
$("#placement").addEventListener("input",e=>{if(!e.target.dataset.position)return;positions[zoneActive]=position({...positions[zoneActive],[e.target.dataset.position]:Number(e.target.value)});renduPosition();apercu();});
$("#reset-position").addEventListener("click",()=>{positions[zoneActive]=position();renduPosition();apercu();});
$("#filtres").addEventListener("click",e=>{const b=e.target.closest("[data-filtre]");if(!b)return;filtre=b.dataset.filtre;renduCreation(jeu.partie);});
async function envoyer(auto){
 const p=jeu.partie;if(!p||p.statut!=="creation"||envoi)return;
 const k=cle(p),fait=(p.rendus||[]).includes(jeu.moi.id)&&jeModifie!==k;
 if(fait){if(!auto){jeModifie=k;envoyeDe=null;renduCreation(p);}return;}
 if(textesDe!==k)return;
 const textes=textesSaisis();if(!auto&&!textes.some(t=>t.trim())){$("#erreur-jeu").textContent="Écris au moins une légende.";return;}
 envoi=k;envoyeDe=k;brouillon();$("#erreur-jeu").textContent="";renduCreation(p);
 try{const r=await jeu.appel("ecrire",{...identite(p),modele:p.modeles[jeu.moi.id],textes,positions,fini:true});jeModifie=null;jeu.recevoir(r);}
 catch(err){if(!auto)$("#erreur-jeu").textContent=err.message;envoyeDe=null;}
 finally{envoi=null;jeu.rendu();}
}
$("#valider").addEventListener("click",()=>envoyer(false));
jeu.bouton("#changer","#erreur-jeu",async()=>{brouillon();textesDe=null;jeModifie=null;envoyeDe=null;filtre="tous";jeu.recevoir(await jeu.appel("choisir",{...identite(jeu.partie),modele:null}));});
$("#choix-memes").addEventListener("click",async e=>{
 const b=e.target.closest("[data-modele]");if(!b||b.disabled)return;
 document.querySelectorAll("#choix-memes button").forEach(x=>x.disabled=true);
 try{textesDe=null;jeModifie=null;envoyeDe=null;jeu.recevoir(await jeu.appel("choisir",{...identite(jeu.partie),modele:b.dataset.modele}));BG.son(620,.07);}
 catch(err){$("#erreur-jeu").textContent=err.message;}
 finally{document.querySelectorAll("#choix-memes button").forEach(x=>x.disabled=false);}
});
function renduVote(p){
 const vote=p.votes?.[jeu.moi.id],mien=moiInfo?.rang,pret=Number.isInteger(mien);
 jeu.poser("#grille-memes",(p.memes||[]).map((m,i)=>'<button type="button" class="carte-meme'+(vote===i?" choisi":"")+(mien===i?" mien":"")+'" data-vote="'+i+'" '+(!pret||mien===i?"disabled":"")+'>'+memeHTML(modeles?.[m.modele],m.textes,m.positions)+
 '<span class="pied-meme"><b>'+(mien===i?"Ta création":vote===i?"Ton vote ✓":"Voter pour ce mème")+'</b><small>#'+String(i+1).padStart(2,"0")+'</small></span></button>').join(""));
}
let voteEnCours=false;
$("#grille-memes").addEventListener("click",async e=>{
 const b=e.target.closest("[data-vote]");if(!b||b.disabled||voteEnCours||jeu.partie?.statut!=="vote")return;
 voteEnCours=true;try{jeu.recevoir(await jeu.appel("voter",{...identite(jeu.partie),meme:Number(b.dataset.vote)}));BG.son(520,.06);}
 catch(err){$("#erreur-jeu").textContent=err.message;}finally{voteEnCours=false;}
});
function carteSauvee(x,p,meilleur=false){
 const index=aSauver.push(x)-1;
 return '<article class="carte-meme resultat'+(meilleur?" gagnant":"")+'">'+memeHTML(modeles?.[x.modele],x.textes,x.positions)+
 '<div class="pied-meme" data-joueur="'+echapper(x.auteur)+'"><span class="initiale">'+initiale(jeu.pseudo(x.auteur))+'</span><b>'+echapper(jeu.pseudo(x.auteur))+'</b><span class="voix">'+(x.voix||0)+' vote'+(x.voix>1?"s":"")+'</span></div>'+
 '<div class="pied-actions"><small>Manche '+(x.manche||p.manche)+(meilleur?" · Coup de cœur":"")+'</small><button type="button" class="sauver" data-sauver="'+index+'">↓ Enregistrer</button></div><p class="retour-sauvegarde" role="status"></p></article>';
}
function renduResultats(p){
 const r=p.resultat||{};aSauver=[];
 const ordre=(p.memes||[]).map((m,i)=>({...m,voix:r.voix?.[i]||0,auteur:r.auteurs?.[i],manche:p.manche})).sort((a,b)=>b.voix-a.voix);
 jeu.poser("#grille-memes",ordre.map((x,i)=>carteSauvee(x,p,i===0&&x.voix>0)).join(""));
}
jeu.bouton("#manche-suivante","#erreur-jeu",async()=>jeu.recevoir(await jeu.appel("suivante",identite(jeu.partie))));
function galerieHistorique(p){return(p.historique||[]).flatMap(h=>(h.creations||[h.meme?{...h.meme,auteur:h.auteur,voix:h.voix}:null]).filter(Boolean).map(m=>({...m,manche:h.manche})));}
async function chargerGalerie(p){
 const k=p.id+":"+p.numero;if(galerieDe===k)return;galerieDe=k;galerie=null;
 const {data,error}=await BG.sb.rpc("memes_galerie",{p_id:p.id});
 if(galerieDe!==k)return;galerie=!error&&data?.length?data:galerieHistorique(p);jeu.rendu();
}
function renduFin(p){
 chargerModeles();chargerGalerie(p);const gagnants=p.joueurs.filter(j=>j.gagne);
 $("#fin-titre").textContent=gagnants.length===1?gagnants[0].pseudo+" a régalé.":gagnants.length?"Les rois du mème, à égalité.":"C’était du grand mème.";
 $("#fin-detail").textContent=p.manche+" manches · Tous les points cumulés · Garde tes pépites";
 BG.classementFin($("#fin-classement"),p.joueurs.map(j=>({id:j.id,nom:j.pseudo,score:j.score,moi:j.id===jeu.moi.id})),{unite:"pt"});
 aSauver=[];const liste=galerie||galerieHistorique(p);
 jeu.poser("#meilleurs",'<div class="tete-galerie"><div><div class="petit-titre">La collection du groupe</div><h2>À garder dans la pellicule.</h2></div><span>'+liste.length+' créations</span></div><div class="meilleurs-grille">'+liste.map(x=>carteSauvee(x,p)).join("")+'</div>');
 dessinerTout($("#meilleurs"));
}
document.addEventListener("click",async e=>{
 const b=e.target.closest("[data-sauver]");if(!b||b.disabled)return;const x=aSauver[Number(b.dataset.sauver)],m=modeles?.[x?.modele];if(!m)return;
 const retour=b.closest("article").querySelector(".retour-sauvegarde"),texte=b.textContent;b.disabled=true;b.textContent="Préparation…";retour.textContent="";
 try{await enregistrer(m,x.textes,x.positions,"bouffons-meme-manche-"+(x.manche||jeu.partie.manche)+".png");retour.textContent="Image prête. Sur téléphone, choisis Enregistrer l’image ou Fichiers.";}
 catch(err){if(err.name!=="AbortError")retour.textContent=err.message||"Impossible d’enregistrer l’image. Réessaie.";}
 finally{b.disabled=false;b.textContent=texte;}
});
chargerModeles();
