// Canonical client files also seed the server; no hand-maintained duplicate catalogue.
const fs=require('node:fs'),path=require('node:path');
const root=path.resolve(__dirname,'..'),catalogue=JSON.parse(fs.readFileSync(path.join(root,'catalogue.json'),'utf8'));
const tous=new Map(catalogue.joueurs.map(j=>[j.id,j]));
for(const fichier of catalogue.repertoire.fichiers)for(const j of JSON.parse(fs.readFileSync(path.join(root,fichier),'utf8')))tous.set(j.id,j);
if(tous.size!==catalogue.repertoire.total)throw Error('Répertoire incomplet');
const offset=Number(process.argv[2]||0),taille=Number(process.argv[3]||2000);
if(!Number.isInteger(offset)||offset<0||!Number.isInteger(taille)||taille<1||taille>5000)throw Error('Pagination invalide');
const lot=[...tous.values()].slice(offset,offset+taille).map(({id,nom,pays,clubs,criteres})=>({id,nom,pays,clubs,criteres}));
if(process.argv.includes('--json'))process.stdout.write(JSON.stringify(lot).replace(/[\u007f-\uffff]/g,c=>'\\u'+c.charCodeAt(0).toString(16).padStart(4,'0')));
else{
 const contenu=JSON.stringify(lot).replaceAll("'","''");
 process.stdout.write("with modifications as (insert into public.mf_footballeurs(id,nom,pays,clubs,criteres) select id,nom,pays,clubs,criteres from jsonb_to_recordset('"+contenu+"'::jsonb) as j(id text,nom text,pays text,clubs text[],criteres text[]) on conflict(id) do update set nom=excluded.nom,pays=excluded.pays,clubs=excluded.clubs,criteres=excluded.criteres returning id) select count(*) as enregistres from modifications;\n");
}
