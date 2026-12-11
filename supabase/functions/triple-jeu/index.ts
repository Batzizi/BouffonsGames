// Toute écriture de score passe par les RPC de service, sous verrou PostgreSQL.
// verify_jwt=false : les JWT utilisateurs sont vérifiés explicitement par auth.getUser.
// Seul le statut public de disponibilité est accessible sans compte.
import {createClient} from "npm:@supabase/supabase-js@2.120.0";
import {configuration,arbitrer} from "./arbitre.ts";
const admin=createClient(Deno.env.get("SUPABASE_URL")!,Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,{auth:{persistSession:false}});
const ORIGINES=new Set(["https://bouffonsgames.github.io","http://127.0.0.1:4331","http://localhost:4331"]);
const UUID=/^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
Deno.serve(async req=>{
 const origin=req.headers.get("origin");
 const headers={"Content-Type":"application/json","Access-Control-Allow-Origin":origin&&ORIGINES.has(origin)?origin:"https://bouffonsgames.github.io","Access-Control-Allow-Headers":"authorization,x-client-info,apikey,content-type","Access-Control-Allow-Methods":"GET,POST,OPTIONS","Vary":"Origin","Cache-Control":"no-store"};
 const repondre=(x:unknown,status=200)=>new Response(JSON.stringify(x),{status,headers});
 if(origin&&!ORIGINES.has(origin))return repondre({erreur:"Origine inconnue."},403);
 if(req.method==="OPTIONS")return new Response(null,{status:204,headers});
 const config=configuration(n=>Deno.env.get(n));
 if(req.method==="GET")return repondre({ia:!!config,fournisseur:config?.nom??null});
 if(req.method!=="POST")return repondre({erreur:"Méthode inconnue."},405);
 let travail:{id:string;verrou:string}|null=null;
 try{
  const jeton=(req.headers.get("authorization")||"").replace(/^Bearer\s+/i,"");
  const {data:{user},error:authError}=await admin.auth.getUser(jeton);
  if(authError||!user)return repondre({erreur:"Connecte-toi pour appeler l’arbitre."},401);
  const texte=await req.text();if(texte.length>2048)return repondre({erreur:"Requête trop longue."},400);
  const corps=JSON.parse(texte);
  if(!UUID.test(corps.id)||!["numero","manche","compteur"].every(k=>Number.isInteger(corps[k])&&corps[k]>0))return repondre({erreur:"Partie invalide."},400);
  const {data:contexte,error}=await admin.rpc("triple_jeu_ia_reserver",{p_id:corps.id,p_joueur:user.id,p_numero:corps.numero,p_manche:corps.manche,p_compteur:corps.compteur});
  if(error)return repondre({erreur:"Le plateau a changé ou tu ne fais pas partie de ce salon."},403);
  if(!contexte||contexte.occupe)return repondre({occupe:true});
  if(contexte.erreur)return repondre({partie:contexte.partie??null,erreur:contexte.erreur==="quota"?"Le quota gratuit de l’arbitre est atteint. Réessaie plus tard ou passe la proposition.":"Les essais d’arbitrage sont épuisés pour cette proposition."});
  travail={id:corps.id,verrou:contexte.verrou};
  if(!config)throw Error("configuration");
  const verdict=await arbitrer(config,contexte.personnages,contexte.affirmation);
  const {data:partie,error:rendre}=await admin.rpc("triple_jeu_ia_rendre",{p_id:corps.id,p_verrou:contexte.verrou,p_gagnants:verdict.gagnants,p_motif:verdict.motif,p_echec:false});
  if(rendre)throw Error("enregistrement");
  return repondre({partie});
 }catch(e){
  const categorie=e instanceof Error?e.message:"inconnu";
  // Aucune clé, identité secrète ni proposition de joueur dans les logs.
  console.warn("Point Barre : arbitrage interrompu",["quota","configuration","verdict","enregistrement"].includes(categorie)?categorie:"fournisseur");
  let partie=null;
  if(travail){const r=await admin.rpc("triple_jeu_ia_rendre",{p_id:travail.id,p_verrou:travail.verrou,p_gagnants:[],p_motif:categorie==="quota"?"quota":"indisponible",p_echec:true});partie=r.data;}
  return repondre({partie,erreur:categorie==="quota"?"Le quota gratuit de l’arbitre est momentanément atteint. Réessaie dans un instant.":"L’arbitre est indisponible pour le moment. La proposition peut être relancée ou passée."});
 }
});
