export const LIGNES=[[0,1,2],[3,4,5],[6,7,8],[0,3,6],[1,4,7],[2,5,8],[0,4,8],[2,4,6]];
export function normaliser(texte){
 return String(texte??"").toLowerCase().normalize("NFD").replace(/\p{M}/gu,"").replace(/[œæøłđðß]/g,c=>({"œ":"oe","æ":"ae","ø":"o","ł":"l","đ":"d","ð":"d","ß":"ss"}[c])).replace(/[^a-z0-9]+/g," ").trim();
}
function proche(a,b){
 if(Math.abs(a.length-b.length)>1)return false;
 let i=0,j=0,erreurs=0;
 while(i<a.length&&j<b.length){if(a[i]===b[j]){i++;j++;continue;}if(++erreurs>1)return false;if(a.length>=b.length)i++;if(b.length>=a.length)j++;}
 return erreurs+(i<a.length||j<b.length?1:0)<=1;
}
const indexRecherche=new WeakMap();
export function preparerRecherche(joueurs){
 let index=indexRecherche.get(joueurs);
 if(!index){index=joueurs.map(j=>{const nom=normaliser(j.nom),alias=normaliser(j.alias);return {j,nom,alias,tokens:(nom+" "+alias).split(" "),popularite:Number(j.popularite)||0};});indexRecherche.set(joueurs,index);}
 return index;
}
export function chercherJoueurs(joueurs,texte,limite=10){
 const q=normaliser(texte);if(q.length<2)return [];
 const mots=q.split(" "),trouves=[];
 for(const x of preparerRecherche(joueurs)){let score=99;
  if(x.nom===q||x.alias===q)score=0;
  else if(x.nom.startsWith(q)||x.tokens.some(t=>t.startsWith(q)))score=1;
  else if(mots.every(m=>x.tokens.some(t=>t.startsWith(m))))score=2;
  else if(mots.every(m=>(x.nom+" "+x.alias).includes(m)))score=3;
  else if(q.length>=4&&x.tokens.some(t=>proche(t,q)))score=5;
  if(score<99)trouves.push({...x,score});
 }
 return trouves.sort((a,b)=>a.score-b.score||b.popularite-a.popularite||a.nom.localeCompare(b.nom,"fr")||a.j.id.localeCompare(b.j.id)).slice(0,limite).map(x=>x.j);
}
function melanger(elements){
 const out=[...elements];for(let i=out.length-1;i>0;i--){const j=Math.floor(Math.random()*(i+1));[out[i],out[j]]=[out[j],out[i]];}return out;
}
export function nouvellePartie(catalogue,joueurs,precedent=null,reglages={}){
 const config={variante:"mix",unique:true,...precedent?.reglages,...reglages};
 const disponibles=catalogue.grilles.filter(g=>g.id!==precedent?.grille&&(g.mode||"classique")===config.variante);
 const grille=disponibles[Math.floor(Math.random()*disponibles.length)];
 if(!grille)throw Error("Aucune grille disponible pour ce mode.");
 const numero=(precedent?.numero||0)+1;
 return {id:precedent?.id||"local",code:null,statut:"jeu",joueurs,clubs:melanger(grille.clubs),pays:melanger(grille.pays).slice(0,3),reglages:config,
 grille:grille.id,cases:Array(9).fill(null),tour:(numero-1)%2,coups:0,passes:0,gagnant:null,ligne:[],numero,version:(precedent?.version||0)+1,
 scores:[...(precedent?.scores||[0,0])],historique:[],dernier_evenement:"Le match commence !"};
}
export function remplitCritere(joueur,critere){
 if(!joueur)return false;
 if(joueur.pays===critere)return true;
 if(critere.startsWith("club:"))return joueur.clubs.includes(critere.slice(5));
 return (joueur.criteres||[]).includes(critere);
}
export function correspond(joueur,p,cellule){
 return !!joueur&&joueur.clubs.includes(p.clubs[cellule%3])&&remplitCritere(joueur,p.pays[Math.floor(cellule/3)]);
}
export function jouer(p,cellule,joueur){
 if(p.statut!=="jeu")throw Error("Le match est terminé.");
 if(!Number.isInteger(cellule)||cellule<0||cellule>8)throw Error("Choisis une case de la grille.");
 if(p.cases[cellule])throw Error("Cette case est déjà prise.");
 if(!joueur)throw Error("Choisis un joueur du répertoire.");
 if(p.reglages?.unique!==false&&p.cases.some(c=>c?.id===joueur.id))throw Error("Ce joueur a déjà sa case. Choisis un autre nom.");
 const out=structuredClone(p),valide=correspond(joueur,p,cellule),pseudo=p.joueurs[p.tour].pseudo;
 out.coups++;out.version++;out.passes=0;
 out.historique=[{type:"jouer",equipe:p.tour,joueur:joueur.id,nom:joueur.nom,case:cellule,valide,tour:out.coups},...(p.historique||[])].slice(0,20);
 if(!valide){out.tour=1-p.tour;out.dernier_evenement=pseudo+" propose "+joueur.nom+" : les deux critères ne sont pas remplis. Tour suivant.";return out;}
 out.cases[cellule]={equipe:p.tour,id:joueur.id,nom:joueur.nom};
 out.dernier_evenement=pseudo+" prend une case avec "+joueur.nom+".";
 const ligne=LIGNES.find(indices=>indices.every(i=>out.cases[i]?.equipe===p.tour));
 if(ligne){out.statut="finie";out.gagnant=p.tour;out.ligne=ligne;out.scores[p.tour]++;out.dernier_evenement=pseudo+" aligne trois cases !";}
 else if(out.cases.every(Boolean)){out.statut="finie";out.dernier_evenement="Match nul, la grille est complète.";}
 else out.tour=1-p.tour;
 return out;
}
export function passer(p){
 if(p.statut!=="jeu")throw Error("Le match est terminé.");
 const out=structuredClone(p);out.coups++;out.version++;out.passes++;
 out.historique=[{type:"passer",equipe:p.tour,valide:false,tour:out.coups},...(p.historique||[])].slice(0,20);
 out.dernier_evenement=p.joueurs[p.tour].pseudo+" passe son tour.";out.tour=1-p.tour;
 if(out.passes>=2){out.statut="finie";out.dernier_evenement="Match nul, vous avez passé tous les deux.";}
 return out;
}

