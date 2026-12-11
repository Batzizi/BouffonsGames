// Point Barre : le serveur garde les identités et attribue tous les points.
(function(){
 const FAMILLES={crossovers:"Crossovers",anime:"Animés & mangas",heros:"Super-héros",gaming:"Gaming",cinema:"Cinéma & séries",animation:"Animation"};
 let prive=null,priveCle=null,visible=true,enCours=false,configEnCours=false,choisis=new Set(),saisieCle=null,regieCle=null,essaiAuto=null,choixPerso=null;
 let disponibilite={charge:false,ia:false},iaEnCours=false,iaCle="",iaProchain=0;
 const jeu=BG.partieCommune({rpc:"triple_jeu",table:"tj_parties",minJoueurs:1,salonJoueursPerso:true,graceMs:1100,
  rendu:{salon:renduSalon,jeu:renduJeu,fin:renduFin},
  avantRendu(p,avant){
   if(!avant||p.numero!==avant.numero||p.manche!==avant.manche){prive=null;priveCle=null;visible=true;choixPerso=null;}
   if(avant&&p.statut!==avant.statut){$("#erreur-jeu").textContent="";if(p.statut==="verdict"){BG.son(p.dernier_verdict?.gagnants?.length?660:280,.12,"triangle",.04);}requestAnimationFrame(()=>window.scrollTo({top:0,behavior:"instant"}));}
   if(p.statut!=="salon"&&p.arbitre===jeu.moi?.id)chargerPrive(p);
  },
  tic(p,t){
   const total=p.statut==="tour"?((p.plateau[p.tour]?.bot?3:p.reglages.secondes)*1000):p.statut==="arbitrage"?60000:p.statut==="presentation"?5000:p.statut==="deviner"?45000:p.statut==="verdict"?8000:20000;
   const reste=jeu.chrono(p,t,total);
   $("#suite-compte").textContent=reste>0?"Suite automatique dans "+Math.ceil(reste/1000)+" s":"Le plateau se prépare…";
   if(p.statut==="tour"&&p.plateau[p.tour]?.id===jeu.moi?.id&&reste<1300&&essaiAuto!==cle(p)&&!enCours&&$("#proposition").value.trim()){essaiAuto=cle(p);proposer(true);}
   if(p.statut==="arbitrage"&&p.reglages.mode==="ia"&&(p.hote===jeu.moi?.id||reste<52000))jugerIA(p);
  }
 });
 const {$,echapper,initiale}=jeu;
 const cle=p=>[p.id,p.numero,p.manche,p.compteur].join(":");
 const identite=p=>({numero:p.numero,manche:p.manche,compteur:p.compteur,statut:p.statut});
 const nom=id=>jeu.partie?.plateau?.find(j=>j.id===id)?.pseudo||jeu.pseudo(id);
 const montrer=(sel,oui)=>{$(sel).hidden=!oui;};
 const embleme=nom=>echapper(String(nom||"?").replace(/^(Le |La |Les |L’)/,"").slice(0,1).toUpperCase());
 async function disponibiliteIA(){
  try{
   const r=await fetch(BG_CONFIG.supabaseUrl+"/functions/v1/triple-jeu?statut=1",{signal:AbortSignal.timeout(8000)});
   if(!r.ok)throw Error();const x=await r.json();disponibilite={charge:true,ia:x.ia===true};
  }catch{disponibilite={charge:true,ia:false};}
  const el=$("#disponibilite-ia");el.textContent=disponibilite.ia?"Prêt · solo ou jusqu’à 3 amis":"Arbitre IA en attente d’activation";el.classList.toggle("pret",disponibilite.ia);
  if(jeu.partie?.statut==="salon")jeu.rendu();
 }
 disponibiliteIA();
 function reglage(id,valeurs,actuel,cleReg,hote,suffixe=""){
  jeu.poser(id,valeurs.map(v=>'<button type="button" class="reglage-bouton'+(v===actuel?' active':'')+'" data-reglage="'+cleReg+'" data-valeur="'+v+'" aria-pressed="'+(v===actuel)+'" '+(!hote?"disabled":"")+'>'+v+suffixe+'</button>').join(""));
 }
 function renduSalon(p){
  const h=p.hote===jeu.moi.id&&!configEnCours,r=p.reglages,humain=r.mode==="humain",n=p.joueurs.length;
  jeu.poser("#salon-joueurs",p.joueurs.map(j=>'<div class="joueur-salon" data-joueur="'+j.id+'"><span class="initiale">'+initiale(j.pseudo)+'</span><b>'+echapper(j.pseudo)+'</b><small>'+(j.id===p.arbitre?"ARBITRE":j.id===p.hote?"HÔTE · JOUEUR":"JOUEUR")+'</small></div>').join(""));
  jeu.poser("#reglage-mode",["humain","ia"].map(m=>'<button type="button" class="mode-choix'+(r.mode===m?' active':'')+'" data-mode="'+m+'" aria-pressed="'+(r.mode===m)+'" '+(!h||(m==="ia"&&!disponibilite.ia)?"disabled":"")+'><b>'+(m==="ia"?"✳ Arbitre IA":"↗ Un ami arbitre")+'</b><span>'+(m==="ia"?"Solo à 3 joueurs":"3 joueurs + 1 arbitre")+'</span></button>').join(""));
  $("#aide-ia").textContent=disponibilite.ia?"L’IA est disponible. Les personnages et leurs versions sont comparés côté serveur.":!disponibilite.charge?"Vérification de la disponibilité de l’IA…":"L’arbitre IA attend son activation. Le mode entre amis est disponible.";
  jeu.poser("#choix-arbitre",humain?'<label for="select-arbitre">Le maître du jeu</label><select id="select-arbitre" '+(!h?"disabled":"")+'>'+p.joueurs.map(j=>'<option value="'+j.id+'" '+(j.id===p.arbitre?"selected":"")+'>'+echapper(j.pseudo)+(j.id===jeu.moi.id?" (toi)":"")+'</option>').join("")+'</select>':"");
  reglage("#reglage-manches",[1,3,5],r.manches,"manches",h);reglage("#reglage-tours",[2,3,4],r.tours,"tours",h);reglage("#reglage-secondes",[30,45,60],r.secondes,"secondes",h," s");
  jeu.poser("#reglage-familles",[['tout',"Tout mélanger"],...Object.entries(FAMILLES)].map(([f,t])=>'<button type="button" class="reglage-bouton'+((f==="tout"?!r.familles.length:r.familles.includes(f))?' active':'')+'" data-famille="'+f+'" aria-pressed="'+(f==="tout"?!r.familles.length:r.familles.includes(f))+'" '+(!h?"disabled":"")+'>'+t+'</button>').join(""));
  const ok=humain?n===4:n>=1&&n<=3&&disponibilite.ia;
  $("#lancer").disabled=!ok||configEnCours;$("#lancer").textContent=humain?"Lever le rideau ↗":n===1?"Entrer dans l’arène solo ↗":"Distribuer les identités ↗";
  $("#salon-info").textContent=humain?n+"/4 amis dans le salon":n+"/3 joueurs";
  $("#aide-arbitre").textContent=humain?(p.arbitre===jeu.moi.id?"Tu seras l’arbitre : tu verras les personnages et décideras à qui va chaque point.":"L’arbitre voit les identités. Ton personnage reste secret jusqu’à la fin de la manche."):(n<3?(3-n)+" adversaire"+(n===1?"s virtuels complètent":" virtuel complète")+" le trio.":"Les trois joueurs sont prêts. L’IA s’occupe des points.");
 }
 $("#vue-salon").addEventListener("click",e=>{
  const b=e.target.closest("[data-reglage],[data-mode],[data-famille]");if(!b||b.disabled||configEnCours)return;
  const r={...jeu.partie.reglages};
  if(b.dataset.mode)r.mode=b.dataset.mode;
  else if(b.dataset.reglage)r[b.dataset.reglage]=Number(b.dataset.valeur);
  else{const f=b.dataset.famille;r.familles=f==="tout"?[]:r.familles.includes(f)?r.familles.filter(x=>x!==f):[...r.familles,f];}
  configurer(r);
 });
 $("#choix-arbitre").addEventListener("change",e=>{if(e.target.id==="select-arbitre")configurer({arbitre:e.target.value});});
 async function configurer(r){if(configEnCours)return;configEnCours=true;renduSalon(jeu.partie);$("#erreur-salon").textContent="";try{jeu.recevoir(await jeu.appel("configurer",r));}catch(e){$("#erreur-salon").textContent=e.message;}finally{configEnCours=false;jeu.rendu();}}
 async function chargerPrive(p){
  const k=[p.id,p.numero,p.manche,p.arbitre].join(":");if(k===priveCle)return;priveCle=k;
  try{const {data,error}=await BG.sb.rpc("triple_jeu_arbitre",{p_id:p.id});if(k!==priveCle)return;if(error)throw Error();prive=data;jeu.rendu();}
  catch{if(k===priveCle){priveCle=null;$("#erreur-jeu").textContent="Les cartes de l’arbitre ne se chargent pas. Elles vont être rechargées.";} }
 }
 function cartes(p){
  jeu.poser("#cartes-joueurs",p.plateau.map((j,i)=>{
   const gain=p.statut==="verdict"&&p.dernier_verdict?.gagnants?.includes(j.id),actif=p.statut==="tour"&&i===p.tour;
   return '<article class="carte-joueur'+(actif?' actif':'')+(gain?' gagne-point':'')+'"><div class="joueur-entete" '+(!j.bot?'data-joueur="'+j.id+'"':"")+'><span class="initiale">'+initiale(j.pseudo)+'</span><b>'+echapper(j.pseudo)+'</b><small>'+(j.bot?"VIRTUEL":j.id===jeu.moi.id?"TOI":"JOUEUR")+'</small></div><div class="identite-secrete"><div class="masque-mini">?</div><span class="identite-texte">Identité<br>sous scellés</span></div><div class="score-joueur"><strong>'+j.score+'</strong><span>POINTS AU TOTAL</span>'+(gain?'<b class="gain">+1</b>':"")+'</div></article>';
  }).join(""));
 }
 function renduJeu(p){
  $("#manche-label").textContent="Manche "+p.manche+" / "+p.reglages.manches;$("#theme-label").textContent=p.theme?.titre||"";$("#code-en-jeu").textContent=p.code;
  const titres={presentation:"Un nouveau trio entre en scène.",tour:"Fais parler ton personnage.",arbitrage:"À qui va le point ?",verdict:"Les points ont parlé.",deviner:"Recoupe les indices.",revelation:"Les masques tombent.",incident:"Une petite pause en régie."};
  $("#titre-phase").textContent=titres[p.statut]||"Point Barre";
  $("#etape-label").textContent=p.statut==="deviner"||p.statut==="revelation"?"LA RÉVÉLATION":"PROPOSITION "+p.compteur+" / "+(p.reglages.tours*3);
  $("#chrono-label").textContent=p.statut==="tour"?"pour proposer":p.statut==="arbitrage"?"pour trancher":p.statut==="deviner"?"pour deviner":"avant la suite";
  cartes(p);
  const moi=p.plateau[p.tour]?.id===jeu.moi.id,arbitre=p.arbitre===jeu.moi.id;
  montrer("#presentation",p.statut==="presentation");montrer("#form-proposition",p.statut==="tour"&&moi);
  montrer("#attente-tour",(p.statut==="tour"&&!moi)||(p.statut==="arbitrage"&&!arbitre));
  montrer("#affirmation-en-cours",["arbitrage","verdict","incident"].includes(p.statut));
  montrer("#regie-arbitre",p.statut==="arbitrage"&&arbitre);montrer("#verdict",p.statut==="verdict");
  montrer("#deviner",p.statut==="deviner");montrer("#revelation",p.statut==="revelation");montrer("#incident",p.statut==="incident");
  montrer("#actions-phase",["presentation","verdict","revelation"].includes(p.statut));
  $("#attente-titre").textContent=p.statut==="arbitrage"?(p.reglages.mode==="ia"?"L’IA fait les comptes.":"L’arbitre réfléchit."):(p.plateau[p.tour]?.pseudo||"Un joueur")+" cherche son affirmation.";
  $("#attente-detail").textContent=p.statut==="arbitrage"?"Le point ira au personnage qui correspond le mieux. Les noms et les explications restent secrets jusqu’à la révélation.":"Écoute son idée : le point pourrait très bien te revenir.";
  $("#auteur-affirmation").textContent=(p.proposition?"L’AFFIRMATION DE "+nom(p.proposition.auteur):"LA PROPOSITION").toUpperCase();
  $("#texte-affirmation").textContent=p.proposition?.texte||"";
  if(p.statut==="tour"&&moi){
   const k=cle(p);if(saisieCle!==k){saisieCle=k;try{$("#proposition").value=sessionStorage.getItem("tj:phrase:"+k)||"";}catch{$("#proposition").value="";}}
   $("#envoyer-proposition").disabled=enCours;$("#envoyer-proposition").textContent=enCours?"Envoi…":"Soumettre ↗";$("#passer-tour").disabled=enCours;compteurSaisie();
  }
  if(p.statut==="arbitrage"&&arbitre)renduRegie(p);
  if(p.statut==="verdict")renduVerdict(p);
  if(p.statut==="deviner")renduDeviner(p);
  if(p.statut==="revelation")renduRevelation(p);
  $("#pret").disabled=enCours||p.prets.includes(jeu.moi.id);$("#pret").textContent=p.prets.includes(jeu.moi.id)?"Prêt ✓":p.statut==="presentation"?"C’est parti":"Prêt pour la suite";
  $("#avancer").hidden=p.hote!==jeu.moi.id;$("#avancer").disabled=enCours;$("#avancer").textContent=p.statut==="revelation"?(p.manche>=p.reglages.manches?"Voir le podium →":"Manche suivante →"):"Accélérer →";
  $("#incident-detail").textContent=p.dernier_evenement?.includes("quota gratuit")?p.dernier_evenement:p.hote===jeu.moi.id?"Le service n’a pas rendu de verdict. Tu peux réessayer ou annuler cette proposition ; aucun point ne sera perdu.":"L’hôte peut relancer l’arbitre ou passer cette proposition. Vos points sont conservés.";
  $("#reessayer").hidden=p.hote!==jeu.moi.id;$("#passer-incident").hidden=p.hote!==jeu.moi.id;$("#reessayer").disabled=enCours;$("#passer-incident").disabled=enCours;
  renduHistorique(p);
 }
 function renduRegie(p){
  const k=cle(p);if(regieCle!==k){regieCle=k;choisis=new Set();$("#motif").value="";visible=true;}
  $("#masquer-regie").textContent=visible?"Masquer les rôles":"Afficher les rôles";$("#identites-arbitre").hidden=!visible;
  const cartes=prive?.identites||{};
  jeu.poser("#identites-arbitre",p.plateau.map(j=>{const c=cartes[j.id];return '<button type="button" class="carte-arbitre'+(choisis.has(j.id)?' selectionnee':'')+'" data-point="'+j.id+'" aria-pressed="'+choisis.has(j.id)+'" '+(enCours||!c?"disabled":"")+'><small>'+echapper(j.pseudo)+'</small><b>'+echapper(c?.nom||"Chargement…")+'</b><p>'+echapper(c?.univers||"")+'</p><div class="version">'+echapper(c?.version||"")+'</div><span class="case-point">'+(choisis.has(j.id)?"✓":"○")+'</span></button>';}).join(""));
  $("#valider-verdict").disabled=enCours||!choisis.size||!prive;$("#aucun-point").disabled=enCours||!prive;
 }
 function renduVerdict(p){
  const v=p.dernier_verdict,ids=v?.gagnants||[];
  $("#verdict-titre").textContent=ids.length===0?"Pas de point, cette fois.":ids.length===1?nom(ids[0])+" marque un point.":"Égalité. Des points à partager.";
  $("#verdict-detail").textContent=v?.source==="passe"?"Cette proposition a été passée. La manche continue.":"L’arbitre a tranché. L’explication sera dévoilée après la devinette pour garder les identités secrètes.";
  jeu.poser("#verdict-points",ids.map(id=>'<div class="point-attribue"><strong>+1</strong>'+echapper(nom(id))+'</div>').join(""));
 }
 function renduDeviner(p){
  const arbitre=p.arbitre===jeu.moi.id,fait=p.devines.includes(jeu.moi.id);
  $("#deviner-aide").textContent=arbitre?"Les joueurs essaient de retrouver leur personnage. Tu peux suivre leurs réponses envoyées, sans les influencer.":"Laquelle de ces trois identités était la tienne ? Une bonne réponse rapporte deux points.";
  jeu.poser("#candidats",p.candidats.map(c=>'<button type="button" class="candidat'+(choixPerso===c.id?' selectionnee':'')+'" data-deviner="'+echapper(c.id)+'" '+(arbitre||fait||enCours?"disabled":"")+'><span class="embleme">'+embleme(c.nom)+'</span><b>'+echapper(c.nom)+'</b><small>'+echapper(c.univers)+'</small></button>').join(""));
  $("#retour-devinette").textContent=arbitre?p.devines.length+"/3 joueurs ont proposé une identité.":fait?"Choix enregistré. Le masque tombera quand tout le monde aura répondu.":"Tu as jusqu’à la fin du chrono pour choisir.";
 }
 function identitesHTML(r){return (r?.identites||[]).map(x=>'<article class="identite-revelee"><small>'+echapper(x.pseudo)+'</small><div class="embleme">'+embleme(x.personnage.nom)+'</div><b>'+echapper(x.personnage.nom)+'</b><p>'+echapper(x.personnage.univers)+'<br>'+echapper(x.personnage.version)+'</p><span class="bonus">'+(x.bonus?"+2 POINTS · IDENTITÉ RETROUVÉE":"PAS DE BONUS CETTE FOIS")+'</span></article>').join("");}
 function explicationsHTML(r){return (r?.questions||[]).map(x=>'<article class="explication"><b>'+String(x.numero).padStart(2,"0")+' · '+echapper(x.texte)+'</b><p>'+echapper(x.motif)+'</p><small>'+((x.gagnants||[]).length?"Point pour "+x.gagnants.map(nom).map(echapper).join(", "):"Aucun point")+' · '+(x.source==="ia"?"Verdict IA":x.source==="humain"?"Verdict de l’arbitre":"Proposition passée")+'</small></article>').join("");}
 function renduRevelation(p){jeu.poser("#revelation-cartes",identitesHTML(p.revelation));jeu.poser("#explications",explicationsHTML(p.revelation));}
 function renduHistorique(p){
  $("#historique-aide").textContent=p.arbitre===jeu.moi.id?"Ton rôle : comparer, trancher, garder le mystère.":"Les points sont tes seuls indices. Compare les affirmations.";
  jeu.poser("#historique",p.historique.length?[...p.historique].reverse().map(x=>'<article class="indice"><small>'+String(x.numero).padStart(2,"0")+' · '+echapper(nom(x.auteur))+'</small><p>'+echapper(x.texte)+'</p><span>'+((x.gagnants||[]).length?"+1 · "+x.gagnants.map(nom).map(echapper).join(", "):"Aucun point")+'</span></article>').join(""):'<div class="indice vide">Le fil des affirmations apparaîtra ici. Chaque point vous rapproche des identités.</div>');
 }
 function renduFin(p){
  const scores=[...p.plateau].sort((a,b)=>b.score-a.score),vainqueurs=scores.filter(j=>j.score===scores[0].score);
  $("#fin-titre").textContent=vainqueurs.length>1?"La victoire se partage.":vainqueurs[0].id===jeu.moi.id?"Tu as mené le jeu.":vainqueurs[0].pseudo+" a mené le jeu.";
  $("#fin-detail").textContent=p.reglages.manches+" manche"+(p.reglages.manches>1?"s":"")+" · "+p.archives.reduce((n,x)=>n+x.questions.length,0)+" affirmations · Tous les masques sont tombés.";
  jeu.poser("#fin-classement",'<div class="classement-fin">'+scores.map(j=>'<div class="ligne-fin"><span class="rang">'+(1+scores.filter(x=>x.score>j.score).length)+'</span><span class="initiale">'+initiale(j.pseudo)+'</span><span class="nom">'+echapper(j.pseudo)+(j.id===jeu.moi.id?"<small>TOI</small>":j.bot?"<small>VIRTUEL</small>":"")+'</span><strong>'+j.score+'<span>POINTS</span></strong></div>').join("")+'</div>');
  jeu.poser("#archives",p.archives.map(r=>'<details class="archive"><summary><small>MANCHE '+r.manche+'</small><b>'+echapper(r.theme.titre)+'</b></summary><div class="mini-identites">'+r.identites.map(x=>'<span><b>'+echapper(x.pseudo)+'</b>'+echapper(x.personnage.nom)+(x.bonus?" · bonus +2":"")+'</span>').join("")+'</div>'+explicationsHTML(r)+'</details>').join(""));
 }
 function compteurSaisie(){$("#taille-proposition").textContent=$("#proposition").value.length+" / 180";}
 $("#proposition").addEventListener("input",()=>{compteurSaisie();if(jeu.partie)try{sessionStorage.setItem("tj:phrase:"+cle(jeu.partie),$("#proposition").value);}catch{}});
 $("#form-proposition").addEventListener("submit",e=>{e.preventDefault();proposer(false);});
 async function proposer(auto){const p=jeu.partie;if(!p||p.statut!=="tour"||p.plateau[p.tour]?.id!==jeu.moi.id||enCours)return;const texte=$("#proposition").value.trim();if(texte.length<4){if(!auto)$("#erreur-jeu").textContent="Écris une affirmation complète avant d’envoyer.";return;}await action("proposer",{texte});}
 async function action(a,options={}){
  const p=jeu.partie;if(!p||enCours)return;enCours=true;$("#erreur-jeu").textContent="";renduJeu(p);
  try{const r=await jeu.appel(a,{...identite(p),...options});if(a==="deviner")choixPerso=options.personnage;jeu.recevoir(r);}
  catch(e){$("#erreur-jeu").textContent=e.message;if(a==="proposer")essaiAuto=null;}
  finally{enCours=false;jeu.rendu();}
 }
 $("#identites-arbitre").addEventListener("click",e=>{const b=e.target.closest("[data-point]");if(!b||b.disabled)return;choisis.has(b.dataset.point)?choisis.delete(b.dataset.point):choisis.add(b.dataset.point);renduRegie(jeu.partie);});
 $("#masquer-regie").addEventListener("click",()=>{visible=!visible;renduRegie(jeu.partie);});
 window.addEventListener("blur",()=>{visible=false;if(jeu.partie?.statut==="arbitrage"&&jeu.partie.arbitre===jeu.moi?.id)renduRegie(jeu.partie);});
 $("#aucun-point").addEventListener("click",()=>action("juger",{gagnants:[],motif:$("#motif").value}));
 $("#valider-verdict").addEventListener("click",()=>action("juger",{gagnants:[...choisis],motif:$("#motif").value}));
 $("#candidats").addEventListener("click",e=>{const b=e.target.closest("[data-deviner]");if(b&&!b.disabled)action("deviner",{personnage:b.dataset.deviner});});
 $("#pret").addEventListener("click",()=>action("pret"));$("#avancer").addEventListener("click",()=>action("avancer"));
 $("#passer-tour").addEventListener("click",()=>action("passer"));$("#passer-incident").addEventListener("click",()=>action("passer"));$("#reessayer").addEventListener("click",()=>action("reessayer"));
 async function jugerIA(p){
  const k=cle(p);if(iaEnCours||(iaCle===k&&Date.now()<iaProchain))return;iaEnCours=true;iaCle=k;iaProchain=Date.now()+6500;
  try{const {data,error}=await BG.sb.functions.invoke("triple-jeu",{body:{id:p.id,numero:p.numero,manche:p.manche,compteur:p.compteur}});
   if(error)throw Error("La connexion à l’arbitre est interrompue.");
   if(data?.partie)jeu.recevoir(data.partie);
   if(data?.erreur&&jeu.partie?.statut==="arbitrage")$("#erreur-jeu").textContent=data.erreur;
  }catch(e){if(jeu.partie?.statut==="arbitrage")$("#erreur-jeu").textContent=e.message;}
  finally{iaEnCours=false;}
 }
})();
