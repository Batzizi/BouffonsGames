// Un même dessin pour l'éditeur, les votes et les fichiers PNG.
const images = new Map(), rendus = new WeakMap();
const ancien = {
 drake: [[52,2,46,46],[52,52,46,46]], cerveau: [[2,2,46,21],[2,27,46,21],[2,52,46,21],[2,77,46,21]],
 trois: [[2,2,46,29],[2,35,46,29],[2,68,46,29]],
 gru: [[28,9,19,37],[78,9,19,37],[28,59,19,37],[78,59,19,37]],
 "haut-bas": [[3,2,94,24],[3,74,94,23]]
};
export const echapper = s => String(s ?? "").replace(/[&<>"']/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"}[c]));
export function zonesDu(m) {
 if (m?.cadre?.zones?.length) return m.cadre.zones;
 return (ancien[m?.zones] || ancien["haut-bas"]).map(([x,y,w,h],i)=>({x,y,w,h,label:"Texte "+(i+1),color:m?.zones==="haut-bas"?"#fff":"#17171b",outline:m?.zones==="haut-bas"?0.06:0,font:"Arial",upper:false}));
}
export function position(p={}) {
 p=p&&typeof p==="object"?p:{};
 const n=(v,d,min,max)=>Number.isFinite(Number(v))?Math.max(min,Math.min(max,Number(v))):d;
 return {dx:n(p.dx,0,-25,25),dy:n(p.dy,0,-25,25),scale:n(p.scale,1,.5,1.7),rotation:n(p.rotation,0,-30,30)};
}
export function dimensions(m) {
 const w=m?.largeur||800,h=m?.hauteur||600;
 return {w,h:h*(1+(m?.cadre?.bandeau||0)),imageH:h};
}
export function memeHTML(m,textes=[],positions=[],classe="") {
 if (!m) return '<div class="meme meme-vide">Chargement du modèle…</div>';
 const d=dimensions(m);
 return '<div class="meme '+classe+'" style="aspect-ratio:'+d.w+'/'+d.h+'"><canvas data-modele="'+echapper(m.id)+'" data-textes="'+echapper(JSON.stringify(textes))+'" data-positions="'+echapper(JSON.stringify(positions))+'" role="img" aria-label="'+echapper(m.nom+(textes.some(Boolean)?" : "+textes.filter(Boolean).join(" · "):""))+'"></canvas><span class="erreur-image" hidden></span></div>';
}
async function imageDu(m) {
 const url=new URL(m.url,import.meta.url).href;
 if (!images.has(url)) images.set(url,new Promise((resolve,reject)=>{
  const im=new Image(); im.crossOrigin="anonymous";
  im.onload=()=>resolve(im); im.onerror=()=>{images.delete(url);window.dispatchEvent(new Event("memes:image-error"));reject(new Error("Cette image ne se charge pas. Réessaie."));}; im.src=url;
 }));
 return images.get(url);
}
// Conserve les retours à la ligne et coupe aussi les mots sans espace.
export function lignes(ctx,texte,largeur) {
 const resultat=[];
 for (const paragraphe of String(texte).split("\n")) {
  let ligne="";
  for (const mot of paragraphe.split(/\s+/).filter(Boolean)) {
   if(ctx.measureText(mot).width>largeur) {
    if(ligne){resultat.push(ligne);ligne="";}
    for(const c of Array.from(mot)){if(ligne&&ctx.measureText(ligne+c).width>largeur){resultat.push(ligne);ligne="";}ligne+=c;}
   } else if(ligne&&ctx.measureText(ligne+" "+mot).width>largeur){resultat.push(ligne);ligne=mot;}
   else ligne+=(ligne?" ":"")+mot;
  }
  resultat.push(ligne);
 }
 return resultat;
}
export function ajusterTexte(ctx,texte,w,h,max,font) {
 let bas=4,haut=Math.max(4,max),taille=bas,ls=[];
 for(let i=0;i<12;i++){
  const t=(bas+haut)/2;ctx.font="900 "+t+"px "+font;
  const essais=lignes(ctx,texte,w);
  if(essais.length*t*1.14<=h&&essais.every(l=>ctx.measureText(l).width<=w+.1)&&String(texte).split(/\s+/).every(mot=>ctx.measureText(mot).width<=w-.5||t<=4.05)){taille=t;ls=essais;bas=t;}else haut=t;
 }
 ctx.font="900 "+taille+"px "+font;
 return {taille,lignes:ls.length?ls:lignes(ctx,texte,w)};
}
function texteDans(ctx,texte,w,h,z) {
 const marge=Math.max(2,Math.min(w,h)*.055),font=(z.font==="Impact"?'Impact,"Arial Black",Arial':'Arial,"Arial Black",sans-serif');
 const t=z.upper?texte.toLocaleUpperCase("fr"):texte;
 const fit=ajusterTexte(ctx,t,w-2*marge,h-2*marge,Math.min(w*.35,h*.8,z.maxFont?w*z.maxFont/100:80),font);
 ctx.textAlign="center";ctx.textBaseline="middle";ctx.lineJoin="round";
 ctx.fillStyle=z.color||"#fff";ctx.strokeStyle="#111";ctx.lineWidth=fit.taille*(z.outline??.06);
 const debut=h/2-(fit.lignes.length-1)*fit.taille*1.14/2;
 fit.lignes.forEach((l,i)=>{const y=debut+i*fit.taille*1.14;if(ctx.lineWidth>0)ctx.strokeText(l,w/2,y);ctx.fillText(l,w/2,y);});
}
function triangle(ctx,img,s,d) {
 const den=s[0][0]*(s[1][1]-s[2][1])+s[1][0]*(s[2][1]-s[0][1])+s[2][0]*(s[0][1]-s[1][1]);
 if(Math.abs(den)<.001)return;
 const coeff=(v)=>[
  (v[0]*(s[1][1]-s[2][1])+v[1]*(s[2][1]-s[0][1])+v[2]*(s[0][1]-s[1][1]))/den,
  (v[0]*(s[2][0]-s[1][0])+v[1]*(s[0][0]-s[2][0])+v[2]*(s[1][0]-s[0][0]))/den,
  (v[0]*(s[1][0]*s[2][1]-s[2][0]*s[1][1])+v[1]*(s[2][0]*s[0][1]-s[0][0]*s[2][1])+v[2]*(s[0][0]*s[1][1]-s[1][0]*s[0][1]))/den];
 const x=coeff(d.map(p=>p[0])),y=coeff(d.map(p=>p[1]));
 ctx.save();ctx.beginPath();ctx.moveTo(...d[0]);ctx.lineTo(...d[1]);ctx.lineTo(...d[2]);ctx.closePath();ctx.clip();
 ctx.transform(x[0],y[0],x[1],y[1],x[2],y[2]);ctx.drawImage(img,0,0);ctx.restore();
}
export function projeter(quad,u,v) {
 const [p0,p1,p2,p3]=quad,dx1=p1[0]-p2[0],dx2=p3[0]-p2[0],dy1=p1[1]-p2[1],dy2=p3[1]-p2[1];
 const sx=p0[0]-p1[0]+p2[0]-p3[0],sy=p0[1]-p1[1]+p2[1]-p3[1],det=dx1*dy2-dx2*dy1;
 const g=Math.abs(det)<.001?0:(sx*dy2-sy*dx2)/det,h=Math.abs(det)<.001?0:(dx1*sy-dy1*sx)/det;
 const q=g*u+h*v+1;
 return [((p1[0]-p0[0]+g*p1[0])*u+(p3[0]-p0[0]+h*p3[0])*v+p0[0])/q,
 ((p1[1]-p0[1]+g*p1[1])*u+(p3[1]-p0[1]+h*p3[1])*v+p0[1])/q];
}
function quadrilatere(ctx,calque,q) {
 const n=6;
 for(let y=0;y<n;y++)for(let x=0;x<n;x++){
  const uv=[[x/n,y/n],[(x+1)/n,y/n],[(x+1)/n,(y+1)/n],[x/n,(y+1)/n]];
  const s=uv.map(([u,v])=>[u*calque.width,v*calque.height]),d=uv.map(([u,v])=>projeter(q,u,v));
  triangle(ctx,calque,[s[0],s[1],s[2]],[d[0],d[1],d[2]]);
  triangle(ctx,calque,[s[0],s[2],s[3]],[d[0],d[2],d[3]]);
 }
}
export async function dessiner(canvas,m,textes=[],positions=[]) {
 const im=await imageDu(m);
 if(document.fonts?.ready)await document.fonts.ready;
 const d=dimensions(m),w=d.w,h=Math.round(d.h);
 canvas.width=w;canvas.height=h;
 const ctx=canvas.getContext("2d");ctx.fillStyle="#fff";ctx.fillRect(0,0,w,h);
 ctx.drawImage(im,0,h-d.imageH,w,d.imageH);
 zonesDu(m).forEach((z,i)=>{
  const texte=String(zonesDu(m).length===1&&textes.length>1?textes.filter(Boolean).join("\n"):textes[i]||"").slice(0,720);if(!texte)return;
  const p=position(positions[i]),x=z.x*w/100,y=z.y*h/100,bw=z.w*w/100,bh=z.h*h/100;
  const calque=document.createElement("canvas");calque.width=Math.max(1,Math.round(bw));calque.height=Math.max(1,Math.round(bh));
  texteDans(calque.getContext("2d"),texte,calque.width,calque.height,z);
  if(z.quad){
   let q=z.quad.map(([qx,qy])=>[qx*w/100,qy*h/100]);
   const cx=q.reduce((n,a)=>n+a[0],0)/4,cy=q.reduce((n,a)=>n+a[1],0)/4,a=(p.rotation+(z.rotation||0))*Math.PI/180;
   q=q.map(([px,py])=>[cx+((px-cx)*Math.cos(a)-(py-cy)*Math.sin(a))*p.scale+p.dx*w/100,cy+((px-cx)*Math.sin(a)+(py-cy)*Math.cos(a))*p.scale+p.dy*h/100]);
   quadrilatere(ctx,calque,q);
  } else {
   ctx.save();ctx.translate(x+bw/2+p.dx*w/100,y+bh/2+p.dy*h/100);ctx.rotate(((z.rotation||0)+p.rotation)*Math.PI/180);
   ctx.scale(p.scale,p.scale);ctx.drawImage(calque,-bw/2,-bh/2,bw,bh);ctx.restore();
  }
 });
 return canvas;
}
export function hydrater(racine,modeles) {
 racine.querySelectorAll("canvas[data-modele]").forEach(c=>{
  const k=c.dataset.modele+":"+c.dataset.textes+":"+c.dataset.positions;if(rendus.get(c)===k)return;rendus.set(c,k);
  const m=modeles?.[c.dataset.modele];if(!m){rendus.delete(c);return;}
  // Dessin isolé : une ancienne saisie lente ne remplace jamais la plus récente.
  const tampon=document.createElement("canvas");
  dessiner(tampon,m,JSON.parse(c.dataset.textes||"[]"),JSON.parse(c.dataset.positions||"[]")).then(()=>{
   if(rendus.get(c)!==k)return;c.width=tampon.width;c.height=tampon.height;c.getContext("2d").drawImage(tampon,0,0);
   c.parentElement.querySelector(".erreur-image")?.setAttribute("hidden","");
  }).catch(err=>{rendus.delete(c);const e=c.parentElement.querySelector(".erreur-image");if(e){e.hidden=false;e.textContent=err.message;}});
 });
}
export async function fichierPNG(m,textes,positions,nom="bouffons-meme.png") {
 const canvas=await dessiner(document.createElement("canvas"),m,textes,positions);
 const blob=await new Promise((ok,ko)=>canvas.toBlob(b=>b?ok(b):ko(new Error("Enregistrement impossible.")),"image/png"));
 return new File([blob],nom,{type:"image/png"});
}
export async function enregistrer(m,textes,positions,nom) {
 const fichier=await fichierPNG(m,textes,positions,nom);
 if(navigator.canShare?.({files:[fichier]})&&/Android|iPhone|iPad|iPod/.test(navigator.userAgent)){
  await navigator.share({files:[fichier],title:"Mon mème · Bouffons Games"});return;
 }
 const url=URL.createObjectURL(fichier),a=document.createElement("a");
 a.href=url;a.download=fichier.name;document.body.appendChild(a);a.click();a.remove();setTimeout(()=>URL.revokeObjectURL(url),30000);
}
