// Les notes et les réponses non dévoilées restent côté serveur.
(function(){
 const FAMILLES={assiette:"À table",ecran:"Films & séries",animanga:"Animés & mangas",gaming:"Gaming",quotidien:"La vraie vie",insolite:"Et si…",culture:"Pop culture",sport:"Sport & défis"};
 let prive=null,priveCle=null,saisieCle=null,visible=false,enCours=false,configEnCours=false,autoDe=null;
 const jeu=BG.partieCommune({rpc:"fausse_note",table:"fn_parties",minJoueurs:3,graceMs:1100,
  rendu:{salon:renduSalon,jeu:renduJeu,fin:renduFin},
  avantRendu(p,avant){
   if(!avant||avant.manche!==p.manche||avant.question!==p.question||avant.statut!==p.statut){visible=false;$("#erreur-jeu").textContent="";if(avant)requestAnimationFrame(()=>window.scrollTo(0,0));}
   if(p.statut!=="salon")chargerPrive(p);
   if(avant&&avant.statut!==p.statut&&p.statut==="resultats")BG.son(740,.12);
  },
  tic(p,t){
   const total=p.statut==="ecriture"?(p.reglages.secondes*1000):p.statut==="lecture"?10000:p.statut==="discussion"?30000:p.statut==="vote"?35000:15000;
   const reste=jeu.chrono(p,t,total);
   $("#suite-compte").textContent=reste>0?"Suite automatique dans "+Math.ceil(reste/1000)+" s":"Le plateau se prépare…";
   if(p.statut==="ecriture"&&reste<1300&&autoDe!==cle(p)&&!enCours&&$("#reponse").value.trim()&&!(p.rendus||[]).includes(jeu.moi.id)){autoDe=cle(p);envoyer(true);}
  }
 });
 const {$,echapper,initiale}=jeu;
 const cle=p=>[p.id,p.numero,p.manche,p.question].join(":");
 const identite=p=>({numero:p.numero,manche:p.manche,question:p.question,statut:p.statut});
 const nom=id=>jeu.pseudo(id);
 async function chargerPrive(p){
  const k=[cle(p),p.statut,(p.rendus||[]).includes(jeu.moi.id),(p.votants||[]).includes(jeu.moi.id)].join(":");
  if(k===priveCle)return;priveCle=k;
  if(prive?.numero!==p.numero||prive?.manche!==p.manche)prive=null;
  try{
   const {data,error}=await BG.sb.rpc("fausse_note_moi",{p_id:p.id});
   if(k!==priveCle)return;
   if(error)throw Error(error.message);
   prive=data;jeu.rendu();
  }catch{if(k===priveCle){priveCle=null;$("#erreur-jeu").textContent="Ta note ne se charge pas. Réessaie avec le bouton ci-dessous.";} }
 }
 function renduSalon(p){
  const h=p.hote===jeu.moi.id&&!configEnCours,r=p.reglages;
  for(const [key,vals,unit] of [["manches",[3,5,7],""],["indices",[1,2,3],""],["secondes",[30,45,60]," s"]])
   jeu.poser("#reglage-"+key,vals.map(v=>'<button class="pastille'+(r[key]===v?" actif":"")+'" type="button" data-reglage="'+key+'" data-valeur="'+v+'" aria-pressed="'+(r[key]===v)+'" '+(h?"":"disabled")+'>'+v+unit+'</button>').join(""));
  const fs=r.familles||[];
  jeu.poser("#reglage-familles",'<button type="button" data-famille="tout" class="univers'+(!fs.length?" actif":"")+'" aria-pressed="'+(!fs.length)+'" '+(h?"":"disabled")+'>Tout mélanger</button>'+Object.entries(FAMILLES).map(([k,n])=>'<button type="button" data-famille="'+k+'" class="univers'+(fs.includes(k)?" actif":"")+'" aria-pressed="'+fs.includes(k)+'" '+(h?"":"disabled")+'>'+n+'</button>').join(""));
 }
 $("#vue-salon").addEventListener("click",async e=>{
  const b=e.target.closest("[data-reglage],[data-famille]");if(!b||b.disabled||configEnCours)return;
  const r={...jeu.partie.reglages};
  if(b.dataset.reglage)r[b.dataset.reglage]=Number(b.dataset.valeur);
  else {const k=b.dataset.famille;r.familles=k==="tout"?[]:(r.familles||[]).includes(k)?r.familles.filter(f=>f!==k):[...(r.familles||[]),k];}
  configEnCours=true;renduSalon(jeu.partie);
  try{jeu.recevoir(await jeu.appel("configurer",r));}catch(err){$("#erreur-salon").textContent=err.message;}finally{configEnCours=false;jeu.rendu();}
 });
 function renduNote(p){
  const connue=prive&&prive.numero===p.numero&&prive.manche===p.manche;
  $("#note-personnelle").innerHTML=visible&&connue?'<span>'+Number(prive.note)+'</span><small>/10</small>':'<span>••</span><small>/10</small>';
  $("#voir-note").textContent=!connue?"Recharger ma note":visible?"Masquer ma note":"Voir ma note";
  $("#voir-note").setAttribute("aria-pressed",String(visible&&connue));
  $("#note-aide").textContent=connue?"Personne ne sait s’il a la note différente.":"Ta note arrive…";
 }
 $("#voir-note").addEventListener("click",()=>{const p=jeu.partie;if(!p)return;if(!prive||prive.manche!==p.manche){priveCle=null;chargerPrive(p);}else visible=!visible;renduNote(p);});
 window.addEventListener("blur",()=>{visible=false;if(jeu.partie)renduNote(jeu.partie);});
 function renduJeu(p){
  $("#code-en-jeu").textContent=p.code;$("#compteur-manche").textContent="Manche "+p.manche+" / "+p.reglages.manches;
  const titres={ecriture:"Fais parler tes goûts.",lecture:"Même thème. Vos réponses.",discussion:"Quelqu’un sonne faux.",vote:"À qui va ton vote ?",resultats:p.resultat?.demasque?"Bien vu, la bande.":"La fausse note s’échappe."};
  $("#titre-phase").textContent=titres[p.statut]||"Fausse Note";
  const etape=p.statut==="ecriture"||p.statut==="lecture"?0:p.statut==="discussion"?1:p.statut==="vote"?2:3;
  jeu.poser("#parcours",["Répondre","Comparer","Voter","Découvrir"].map((n,i)=>'<span class="'+(etape===i?"actif":"")+'"><i>'+String(i+1).padStart(2,"0")+'</i>'+n+'</span>').join(""));
  const faits=p.statut==="ecriture"?p.rendus:p.statut==="vote"?p.votants:p.prets;
  $("#phase").textContent=(faits||[]).length+"/"+p.joueurs.length+(p.statut==="ecriture"?" réponses":p.statut==="vote"?" votes":" prêts");
  const ecrit=p.statut==="ecriture",lecture=p.statut==="lecture",resultats=p.statut==="resultats";
  $("#carte-theme").hidden=!(ecrit||lecture);$("#espace-perso").hidden=resultats;
  $("#espace-perso").classList.toggle("compact",!ecrit);$("#form-reponse").hidden=!ecrit;
  $("#theme-famille").textContent=FAMILLES[p.theme?.famille]||"Thème";$("#theme-numero").textContent="Thème "+p.question+" / "+p.reglages.indices;
  $("#theme-titre").textContent=p.theme?.titre||"";$("#theme-bas").textContent=p.theme?.bas||"";$("#theme-haut").textContent=p.theme?.haut||"";
  renduNote(p);
  if(ecrit){
   const k=cle(p);
   if(saisieCle!==k){saisieCle=k;let draft="";try{draft=sessionStorage.getItem("fn:reponse:"+k)||"";}catch{}$("#reponse").value=draft||((prive?.question===p.question&&prive?.manche===p.manche)?prive.texte||"":"");}
   if(!$("#reponse").value&&prive?.question===p.question&&prive?.texte)$("#reponse").value=prive.texte;
   const fini=p.rendus.includes(jeu.moi.id);$("#envoyer-reponse").disabled=enCours;$("#envoyer-reponse").textContent=enCours?"Envoi…":fini?"Mettre à jour":"Envoyer ↗";
   $("#etat-reponse").textContent=fini?"Réponse envoyée. Tu peux encore la modifier jusqu’au dévoilement.":"Les autres découvriront ta réponse en même temps.";
  }
  $("#message-phase").textContent=ecrit?"":lecture?"Lisez les réponses sans annoncer vos notes.":p.statut==="discussion"?"Votre note est restée la même sur les deux thèmes. Comparez les réponses, défendez vos choix, puis préparez votre vote.".replace("les deux thèmes",p.reglages.indices===1?"ce thème":"les "+p.reglages.indices+" thèmes"):p.statut==="vote"?"Les votes restent secrets. Tu peux changer d’avis tant que le vote est ouvert.":"";
  $("#vote-actions").hidden=p.statut!=="vote";
  $("#actions-phase").hidden=!["lecture","discussion","resultats"].includes(p.statut);
  $("#avancer").hidden=p.hote!==jeu.moi.id;$("#avancer").disabled=enCours;
  $("#avancer").textContent=p.statut==="resultats"?(p.manche>=p.reglages.manches?"Voir le classement →":"Manche suivante →"):p.statut==="lecture"?(p.question<p.reglages.indices?"Thème suivant →":"Comparer →"):"Passer au vote →";
  const deja=p.prets.includes(jeu.moi.id);$("#pret").disabled=deja||enCours;
  $("#pret").textContent=deja?"Prêt ✓":p.statut==="lecture"?"C’est lu":p.statut==="discussion"?"Prêt à voter":"Prêt pour la suite";
  renduScores(p);renduMur(p);
  $("#revelation").hidden=!resultats;
  if(resultats)renduResultat(p);
  const archives=lecture?p.indices.slice(0,-1):ecrit?p.indices:[];
  jeu.poser("#anciens-indices",archives.length?'<details><summary>Revoir '+archives.length+' thème'+(archives.length>1?"s":"")+' précédent'+(archives.length>1?"s":"")+'</summary>'+archives.map(x=>'<h3>'+echapper(x.theme.titre)+'</h3>'+petitesReponses(x.reponses)).join("")+'</details>':"");
 }
 function renduScores(p){
  const faits=new Set(p.statut==="ecriture"?p.rendus:p.statut==="vote"?p.votants:p.prets);
  jeu.poser("#scores",[...p.joueurs].sort((a,b)=>b.score-a.score).map((j,i)=>'<div class="ligne-score'+(j.id===jeu.moi.id?" moi":"")+'" data-joueur="'+j.id+'"><span class="rang">'+(i+1)+'</span><span class="initiale">'+initiale(j.pseudo)+'</span><span class="nom">'+echapper(j.pseudo)+(j.id===jeu.moi.id?" <small>toi</small>":"")+'</span><b>'+j.score+'</b>'+(faits.has(j.id)?'<span class="valide" aria-label="Prêt">✓</span>':"")+'</div>').join(""));
 }
 function petitesReponses(rs){return '<div class="petites-reponses">'+(rs||[]).map(r=>'<p><b>'+echapper(nom(r.id))+'</b><span>'+echapper(r.texte)+'</span></p>').join("")+'</div>';}
 function renduMur(p){
  const estVote=p.statut==="vote",estAttente=p.statut==="ecriture",estLecture=p.statut==="lecture",monVote=prive?.vote;
  $("#mur-reponses").hidden=p.statut==="resultats";
  const indices=estLecture?p.indices.slice(-1):p.indices;
  jeu.poser("#mur-reponses",p.joueurs.map(j=>{
   const reponses=indices.map(x=>({theme:x.theme.titre,texte:x.reponses.find(r=>r.id===j.id)?.texte||"Sans réponse"}));
   const tag=estVote?"button":"article",moi=j.id===jeu.moi.id,pret=p.rendus.includes(j.id);
   return '<'+tag+' class="carte-reponse'+(estVote&&monVote===j.id?" choisie":"")+(moi?" moi":"")+'" '+(estVote?'type="button" data-voter="'+j.id+'" '+(moi||enCours?"disabled":""):"")+'><div class="auteur" data-joueur="'+j.id+'"><span class="initiale">'+initiale(j.pseudo)+'</span><b>'+echapper(j.pseudo)+'</b>'+(moi?'<small>toi</small>':"")+'</div>'+
    (estAttente?'<div class="reponse-attente">'+(pret?"Réponse gardée secrète ✓":"Cherche son idée…")+'</div>':reponses.map(x=>'<div class="indice-joueur">'+(estLecture?"":'<small>'+echapper(x.theme)+'</small>')+'<strong>'+echapper(x.texte)+'</strong></div>').join(""))+
    (estVote?'<span class="voter-label">'+(moi?"Ta carte":monVote===j.id?"Ton vote ✓":"Je soupçonne "+echapper(j.pseudo))+'</span>':"")+'</'+tag+'>';
  }).join(""));
  if(estVote){$("#abstention").disabled=enCours;$("#abstention").classList.toggle("selectionnee",monVote==="abstention");$("#retour-vote").textContent=p.votants.includes(jeu.moi.id)?monVote==="abstention"?"Abstention enregistrée.":"Ton vote est enregistré.":"Choisis une personne, ou abstiens-toi.";}
 }
 $("#reponse").addEventListener("input",()=>{const p=jeu.partie;if(p&&p.statut==="ecriture")try{sessionStorage.setItem("fn:reponse:"+cle(p),$("#reponse").value);}catch{}});
 $("#form-reponse").addEventListener("submit",e=>{e.preventDefault();envoyer(false);});
 async function envoyer(auto){
  const p=jeu.partie;if(!p||p.statut!=="ecriture"||enCours||saisieCle!==cle(p))return;
  const texte=$("#reponse").value.trim();if(!texte){if(!auto)$("#erreur-jeu").textContent="Donne une idée avant d’envoyer.";return;}
  enCours=true;renduJeu(p);$("#erreur-jeu").textContent="";
  try{jeu.recevoir(await jeu.appel("ecrire",{...identite(p),texte}));}catch(err){$("#erreur-jeu").textContent=err.message;autoDe=null;}finally{enCours=false;jeu.rendu();}
 }
 async function action(a,options={}){
  const p=jeu.partie;if(!p||enCours)return;enCours=true;$("#erreur-jeu").textContent="";renduJeu(p);
  try{
   const r=await jeu.appel(a,{...identite(p),...options});
   if(a==="voter"&&prive)prive={...prive,vote:options.cible};
   jeu.recevoir(r);
  }catch(err){$("#erreur-jeu").textContent=err.message;}finally{enCours=false;jeu.rendu();}
 }
 $("#mur-reponses").addEventListener("click",e=>{const b=e.target.closest("[data-voter]");if(b&&!b.disabled)action("voter",{cible:b.dataset.voter});});
 $("#abstention").addEventListener("click",()=>action("voter",{cible:"abstention"}));
 $("#pret").addEventListener("click",()=>action("pret"));$("#avancer").addEventListener("click",()=>action("suivante"));
 function renduResultat(p){
  const r=p.resultat,gain=r.points?.[jeu.moi.id]||0;
  jeu.poser("#revelation",'<div class="verdict"><span class="micro-titre">'+(r.demasque?"Imposteur démasqué":r.egalite?"Égalité au vote":"Imposteur sauvé")+'</span><h2>'+echapper(nom(r.imposteur))+' avait la fausse note.</h2><div class="notes-verdict"><div><small>La note commune</small><b>'+r.commune+'<span>/10</span></b></div><i>≠</i><div class="note-differente"><small>'+echapper(nom(r.imposteur))+'</small><b>'+r.differente+'<span>/10</span></b></div></div><p>'+(r.egalite?"L’égalité profite à l’imposteur.":r.demasque?"La bande a trouvé qui n’était pas dans le ton.":r.condamne?echapper(nom(r.condamne))+' a reçu le plus de votes.':"Aucune personne n’a été désignée.")+'</p><strong class="gain">+'+gain+' points pour toi</strong></div><div class="votes-detail">'+p.joueurs.map(j=>'<div><span>'+echapper(j.pseudo)+'</span><b>'+(r.decompte[j.id]||0)+' vote'+(r.decompte[j.id]>1?"s":"")+'</b><em>+'+(r.points[j.id]||0)+' pts</em></div>').join("")+'</div>');
 }
 function renduFin(p){
  const gs=p.joueurs.filter(j=>j.gagne);
  $("#fin-titre").textContent=gs.length===1?gs[0].pseudo+" a l’oreille.":gs.length?"Plusieurs joueurs dans le ton.":"La bande a donné le ton.";
  $("#fin-detail").textContent=p.manche+" manches · "+p.historique.reduce((n,h)=>n+h.indices.length,0)+" thèmes · Toutes les notes sont dévoilées.";
  BG.classementFin($("#fin-classement"),p.joueurs.map(j=>({id:j.id,nom:j.pseudo,score:j.score,moi:j.id===jeu.moi.id})),{unite:"pt"});
  jeu.poser("#recap-manches",'<span class="micro-titre">Les moments de la partie</span>'+p.historique.map(h=>'<details class="recap"><summary><b>Manche '+h.manche+'</b><span>'+echapper(nom(h.resultat.imposteur))+' · '+h.resultat.differente+'/10 au lieu de '+h.resultat.commune+'/10</span><em>'+(h.resultat.demasque?"Démasqué":"Passé entre les notes")+'</em></summary>'+h.indices.map(x=>'<h3>'+echapper(x.theme.titre)+'</h3>'+petitesReponses(x.reponses)).join("")+'</details>').join(""));
 }
})();
