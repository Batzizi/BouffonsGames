// Petite boucle originale : accords doux, basse ronde et percussions légères.
// Aucun fichier audio tiers ni lecture avant un geste du joueur.
const bouton=document.querySelector("#musique"),controle=document.querySelector("#controle-musique"),volume=document.querySelector("#volume-musique"),niveau=document.querySelector("#niveau-musique"),texte=document.querySelector("#texte-musique");
let audio=null,mix=null,timer=null,prochaine=0,etape=0,arret=null,bruit=null;
let souhaite=true,gain=.12;
try{souhaite=localStorage.getItem("bg_point_barre_musique")!=="off";const v=Number(localStorage.getItem("bg_point_barre_volume"));if(localStorage.getItem("bg_point_barre_volume")!==null&&Number.isFinite(v))gain=Math.max(0,Math.min(.35,v));}catch{}
volume.value=Math.round(gain*100);niveau.textContent=volume.value+" %";
const duree=60/78/2;
const accords=[[50,53,57,60],[55,58,62,65],[48,52,55,59],[53,57,60,64]];
const melodie=[72,null,null,76,null,null,74,null,71,null,72,null,null,67,null,null];
const frequence=n=>440*Math.pow(2,(n-69)/12);
function afficher(){
 const joue=!!timer&&audio?.state==="running";
 controle.dataset.joue=joue?"oui":"non";bouton.setAttribute("aria-pressed",String(joue));
 bouton.setAttribute("aria-label",joue?"Couper la musique chill":"Activer la musique chill");texte.textContent=joue?"Studio radio · en direct":"Studio radio";
}
function note(n,t,d,force=.07,type="sine"){
 const osc=audio.createOscillator(),env=audio.createGain(),filtre=audio.createBiquadFilter();
 osc.type=type;osc.frequency.value=frequence(n);filtre.type="lowpass";filtre.frequency.value=type==="triangle"?1100:2400;
 env.gain.setValueAtTime(.0001,t);env.gain.exponentialRampToValueAtTime(force,t+.055);env.gain.exponentialRampToValueAtTime(.0001,t+d);
 osc.connect(filtre).connect(env).connect(mix);osc.start(t);osc.stop(t+d+.03);
}
function percussion(t,grave){
 if(grave){
  const o=audio.createOscillator(),g=audio.createGain();o.frequency.setValueAtTime(90,t);o.frequency.exponentialRampToValueAtTime(42,t+.12);
  g.gain.setValueAtTime(.12,t);g.gain.exponentialRampToValueAtTime(.0001,t+.22);o.connect(g).connect(mix);o.start(t);o.stop(t+.23);
 }else{
  const s=audio.createBufferSource(),g=audio.createGain(),f=audio.createBiquadFilter();s.buffer=bruit;f.type="highpass";f.frequency.value=7500;
  g.gain.setValueAtTime(.012,t);g.gain.exponentialRampToValueAtTime(.0001,t+.045);s.connect(f).connect(g).connect(mix);s.start(t);s.stop(t+.05);
 }
}
function programmer(){
 if(!audio||audio.state!=="running")return;
 if(prochaine<audio.currentTime-.3)prochaine=audio.currentTime+.05;
 while(prochaine<audio.currentTime+.22){
  const a=accords[Math.floor(etape/16)%4],t=prochaine;
  if(etape%16===0)a.forEach((n,i)=>note(n,t+i*.025,duree*16+.2,.055,"triangle"));
  if([0,7,8,14].includes(etape%16))note(a[0]-12,t,duree*1.6,.12);
  const m=melodie[etape%16];if(m!==null)note(m+(Math.floor(etape/32)%2?0:-12),t+.015,duree*2.7,.075,"triangle");
  if(etape%8===0)percussion(t,true);if(etape%2===1)percussion(t,false);
  etape=(etape+1)%64;prochaine+=duree;
 }
}
async function jouer(){
 try{
  clearTimeout(arret);
  if(!audio){
   const C=window.AudioContext||window.webkitAudioContext;if(!C)throw Error();
   audio=new C();mix=audio.createGain();mix.gain.value=0;mix.connect(audio.destination);
   bruit=audio.createBuffer(1,Math.ceil(audio.sampleRate*.06),audio.sampleRate);
   const v=bruit.getChannelData(0);for(let i=0;i<v.length;i++)v[i]=(Math.random()*2-1)*Math.pow(1-i/v.length,2);
  }
  await audio.resume();mix.gain.setTargetAtTime(gain*.55,audio.currentTime,.25);
  if(!timer){prochaine=audio.currentTime+.06;programmer();timer=setInterval(programmer,80);}
  afficher();
 }catch{texte.textContent="Activer le son";afficher();}
}
function pause(){
 if(timer)clearInterval(timer);timer=null;
 if(audio){mix.gain.setTargetAtTime(0,audio.currentTime,.05);arret=setTimeout(()=>{if(!timer)audio.suspend().then(afficher).catch(()=>{});},180);}
 afficher();
}
bouton.addEventListener("click",()=>{
 if(timer){souhaite=false;pause();}else{souhaite=true;jouer();}
 try{localStorage.setItem("bg_point_barre_musique",souhaite?"on":"off");}catch{}
});
volume.addEventListener("input",()=>{
 gain=Number(volume.value)/100;niveau.textContent=volume.value+" %";
 if(mix)mix.gain.setTargetAtTime(timer?gain*.55:0,audio.currentTime,.1);
 try{localStorage.setItem("bg_point_barre_volume",String(gain));}catch{}
});
document.addEventListener("pointerdown",e=>{if(souhaite&&!timer&&e.target.closest("#creer,#lancer,#form-rejoindre,#vue-jeu,#rejouer"))jouer();});
document.addEventListener("keydown",e=>{if(souhaite&&!timer&&e.key==="Enter"&&e.target.closest("#creer,#lancer,#form-rejoindre,#rejouer"))jouer();});
document.addEventListener("visibilitychange",()=>{if(document.hidden)pause();else if(souhaite&&audio)jouer();});
window.addEventListener("pagehide",pause);
afficher();
