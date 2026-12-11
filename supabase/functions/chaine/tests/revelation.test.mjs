import test from 'node:test';
import assert from 'node:assert/strict';
import {revelationAutorisee,chercherRevelation,classerReponses} from '../revelation.mjs';
const chaine=[{artiste:{id:'10',nom:'Déjà joué'}},{artiste:{id:'20',nom:'Dernier rappeur'}}];
const joueurs=[{id:'a',elimine:false},{id:'b',elimine:true},{id:'c',elimine:true},{id:'d',elimine:true}];
const fin={id:'match',jeu:'rap',statut:'finie',joueurs,gagnant:'a',chaine,dernier_evenement:'B est éliminé (temps écoulé). A gagne !'};
const panne=async()=>{throw Error('Indisponible');};
const lien=(id,nom,source='deezer')=>({jeu:'rap',a:'20',b:id,nom_a:'Dernier rappeur',nom_b:nom,source,oeuvres:['Un vrai morceau']});

test('aucune révélation pendant les éliminations à quatre, trois ou deux survivants',()=>{
 for(const nombre of [4,3,2]){
  const p={...fin,statut:'en_cours',joueurs:joueurs.map((j,i)=>({...j,elimine:i>=nombre}))};
  assert.equal(revelationAutorisee(p,'a'),false);
  assert.equal(revelationAutorisee({...p,statut:'finie'},'a'),false);
 }
 assert(revelationAutorisee(fin,'a'));assert(revelationAutorisee(fin,'c'));
 assert(!revelationAutorisee(fin,'intrus'));
 for(const modif of [{jeu:'cinema'},{statut:'salon'},{gagnant:'b'},{chaine:[]},{dernier_evenement:'Refusé au vote'}])assert(!revelationAutorisee({...fin,...modif},'a'));
});

test('un appel prématuré est refusé avant toute recherche de réponse',async()=>{
 let appels=0;const source=async()=>{appels++;return[];};
 await assert.rejects(()=>chercherRevelation({...fin,statut:'en_cours'},'a',{liens:source,elements:source,deezer:source}));
 await assert.rejects(()=>chercherRevelation(fin,'intrus',{liens:source,elements:source,deezer:source}));
 assert.equal(appels,0);
});

test('le plus populaire encore disponible gagne, les votes et répétitions sont exclus',async()=>{
 const r=await chercherRevelation(fin,'a',{
  liens:async()=>[lien('10','Déjà joué'),lien('30','Connu'),lien('40','Très connu'),lien('50','Faux lien','vote')],
  elements:async()=>[{id:'10',popularite:10000000},{id:'30',nom:'Connu',popularite:100},{id:'40',nom:'Très connu',popularite:200}],deezer:panne,
 });
 assert.equal(r.revelation.artiste.id,'40');assert.equal(r.revelation.avec.id,'20');assert.equal(r.revelation.oeuvres[0],'Un vrai morceau');
 assert(r.revelation.lien.startsWith('https://www.deezer.com/'));
 const tries=classerReponses([{id:'10',nom:'Déjà joué',popularite:999,oeuvres:['Titre']},{id:'30',nom:'Connu',oeuvres:[]},{id:'40',nom:'Disponible',oeuvres:['Titre']}],chaine);
 assert.deepEqual(tries.map(p=>p.id),['40']);
});

test('un nouveau feat exige les deux artistes dans les crédits du morceau',async()=>{
 const deezer=async p=>{
  if(p.startsWith('/artist/20/top'))return {data:[{id:1,title:'Duo',rank:100},{id:2,title:'Sans rapport',rank:200}]};
  if(p.startsWith('/search'))return {data:[]};
  if(p==='/track/1')return {id:1,title:'Duo',contributors:[{id:20,name:'Dernier rappeur'},{id:30,name:'Partenaire'},{id:10,name:'Déjà joué'}]};
  if(p==='/track/2')return {id:2,title:'Sans rapport',contributors:[{id:99,name:'Un autre'}]};
  if(p==='/artist/30')return {id:30,name:'Partenaire',nb_fan:9000};
  throw Error('Requête inattendue '+p);
 };
 const r=await chercherRevelation(fin,'b',{liens:async()=>[],elements:async()=>[],deezer});
 assert.equal(r.revelation.artiste.id,'30');assert.equal(r.revelation.oeuvres[0],'Duo');assert.equal(r.revelation.lien,'https://www.deezer.com/track/1');
});

test('aucune réponse inventée quand les sources sont vides ou indisponibles',async()=>{
 const vide=await chercherRevelation(fin,'a',{liens:async()=>[],elements:async()=>[],deezer:async()=>({data:[]})});
 assert.equal(vide.revelation,null);assert.equal(vide.indisponible,false);
 const inaccessible=await chercherRevelation(fin,'a',{liens:panne,elements:panne,deezer:panne});
 assert.equal(inaccessible.revelation,null);assert.equal(inaccessible.indisponible,true);
});
