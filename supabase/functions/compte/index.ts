// Fonction serveur des comptes : retrouver son compte sur un autre appareil avec son pseudo (sans mot de passe).
// Un compte est d'abord anonyme (lié à un navigateur). Avec « proteger », on lui ajoute un identifiant interne
// (jamais affiché, aucun mail envoyé) et un mot de passe. « adresse » retrouve cet identifiant à partir du pseudo,
// pour que la page se connecte ensuite avec signInWithPassword.
import { createClient } from "npm:@supabase/supabase-js@2";

const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false } });
const reponse = (corps: unknown) => new Response(JSON.stringify(corps), { headers: { ...CORS, "Content-Type": "application/json" } });
const identifiant = (id: string) => `${id}@joueurs.example.com`;   // adresse technique, jamais utilisée pour écrire

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });
  try {
    const corps = await req.json().catch(() => ({}));

    if (corps.action === "proteger") {
      const jeton = (req.headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "");
      const { data: { user } } = await admin.auth.getUser(jeton);
      if (!user) return reponse({ erreur: "Connecte-toi d'abord." });
      const { data: joueur } = await admin.from("joueurs").select("id").eq("id", user.id).maybeSingle();
      if (!joueur) return reponse({ erreur: "Choisis d'abord un pseudo." });
      const mdp = String(corps.mot_de_passe ?? "");
      if (mdp.length < 6 || mdp.length > 72) return reponse({ erreur: "Le mot de passe doit faire au moins 6 caractères." });
      const { error } = await admin.auth.admin.updateUserById(user.id, { email: identifiant(user.id), password: mdp, email_confirm: true });
      if (error) { console.error(error); return reponse({ erreur: "Impossible d'enregistrer le mot de passe. Réessaie." }); }
      // Changer le mot de passe ferme les sessions ouvertes : la page se reconnecte tout de suite avec cette adresse.
      return reponse({ ok: true, adresse: identifiant(user.id) });
    }

    if (corps.action === "etat") {
      const jeton = (req.headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "");
      const { data: { user } } = await admin.auth.getUser(jeton);
      return reponse({ ok: true, protege: !!user?.email });
    }

    // Connexion par pseudo seul (pas de mot de passe) : on fabrique un lien de connexion à usage unique pour ce compte,
    // sans envoyer de mail, et la page l'utilise tout de suite (verifyOtp).
    if (corps.action === "connexion") {
      const pseudo = String(corps.pseudo ?? "").trim();
      if (!pseudo) return reponse({ erreur: "Entre ton pseudo." });
      const { data: joueur } = await admin.from("joueurs").select("id").ilike("pseudo", pseudo.replace(/[%_\\]/g, "\\$&")).maybeSingle();
      if (!joueur) return reponse({ erreur: "Aucun joueur avec ce pseudo." });
      const { data: { user } } = await admin.auth.admin.getUserById(joueur.id);
      if (!user) return reponse({ erreur: "Compte introuvable." });
      let email = user.email;
      if (!email) {
        email = identifiant(user.id);
        const { error } = await admin.auth.admin.updateUserById(user.id, { email, email_confirm: true });
        if (error) { console.error(error); return reponse({ erreur: "Connexion impossible pour l'instant. Réessaie." }); }
      }
      const { data: lien, error } = await admin.auth.admin.generateLink({ type: "magiclink", email });
      if (error || !lien?.properties?.hashed_token) { console.error(error); return reponse({ erreur: "Connexion impossible pour l'instant. Réessaie." }); }
      return reponse({ ok: true, jeton: lien.properties.hashed_token });
    }

    if (corps.action === "adresse") {
      const pseudo = String(corps.pseudo ?? "").trim();
      if (!pseudo) return reponse({ erreur: "Entre ton pseudo." });
      const { data: joueur } = await admin.from("joueurs").select("id").ilike("pseudo", pseudo.replace(/[%_\\]/g, "\\$&")).maybeSingle();
      if (!joueur) return reponse({ erreur: "Aucun joueur avec ce pseudo." });
      const { data: { user } } = await admin.auth.admin.getUserById(joueur.id);
      if (!user?.email) return reponse({ erreur: "Ce compte n'a pas encore de mot de passe. Ajoute-en un depuis ton profil, sur l'appareil où tu es connecté." });
      return reponse({ ok: true, adresse: user.email });
    }

    return reponse({ erreur: "Action inconnue." });
  } catch (e) {
    console.error(e);
    return reponse({ erreur: "Erreur serveur, réessaie." });
  }
});
