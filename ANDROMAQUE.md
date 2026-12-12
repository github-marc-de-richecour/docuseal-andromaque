# DocuSeal — version Andromaque Conseil

Ce dépôt est une version modifiée de [DocuSeal](https://github.com/docusealco/docuseal) 3.4.2
(édition open source gratuite), distribuée sous licence **GNU AGPL-3.0** avec les conditions
additionnelles de `LICENSE_ADDITIONAL_TERMS`. Les fichiers `LICENSE` et `LICENSE_ADDITIONAL_TERMS`
d'origine sont conservés sans modification.

Code source de cette version : https://github.com/github-marc-de-richecour/docuseal-andromaque
(lien « Code source » affiché sur les pages publiques et dans les emails, conformément à l'article 13 de l'AGPL).

## Ce qui change

Les modifications sont isolées pour faciliter la reprise des versions DocuSeal suivantes :

| Fichier | Rôle |
|---|---|
| `config/andromaque.yml` | Valeurs par défaut : marque, slogan, lien du code source, expéditeur, textes des emails. |
| `config/initializers/andromaque.rb` | Module `Andromaque` (`Andromaque.config`), surcharges des emails, priorité des vues. |
| `app/views/andromaque/**` | Surcharges de vues, prioritaires sur `app/views` (via `prepend_view_path`). |
| `public/andromaque/**` | Logo (SVG/PNG) et favicons. |
| `app/javascript/submission_form/completed.vue` | Seule retouche d'un fichier d'origine : classe CSS de la ligne « Powered by DocuSeal » de l'écran de fin de signature (`text-xs opacity-60`), texte et lien inchangés. |
| `spec/mailers/andromaque_submitter_mailer_spec.rb` | Tests des emails. |

Aucun fichier DocuSeal d'origine n'est modifié, sauf la classe CSS indiquée ci-dessus. Aucune vérification de licence ni fonction Pro/Enterprise
n'est touchée ou réactivée.

### Marque

- Logo « Andromaque Conseil » à la place du logo et du nom DocuSeal dans l'en-tête de la page de signature
  et des pages publiques (début de formulaire, document signé, lien expiré…).
- Titre des pages : « <document> | Andromaque Conseil » ; favicon et métadonnées de partage à la marque.
- Pied de page discret sur les pages publiques et les emails : slogan puis lien « Code source ».
- **Attribution DocuSeal conservée** : la mention « Powered by DocuSeal » des pages publiques est obligatoire
  (`LICENSE_ADDITIONAL_TERMS`, AGPL-3.0 §7(b)) et reste affichée, texte et lien inchangés, en petit (11 px, gris)
  au-dessus de notre pied de page.
  La ligne DocuSeal des emails est également conservée, en petit, sous notre pied de page.
- Paramètres > Personnalisation > Logo de l'entreprise : l'encart « Débloquer avec DocuSeal Pro » est remplacé
  par l'aperçu du logo et du nom Andromaque réellement utilisés (`personalization_settings/_logo_form`).
  Ils se règlent par la configuration Andromaque, pas par un envoi de fichier dans l'interface.
- Le reste de l'interface d'administration (connexion, tableau de bord) n'est pas modifié.

### Emails aux signataires

- Expéditeur : `mail_from` (par défaut `Andromaque Conseil <signature@andromaque-conseil.fr>`), au lieu du nom
  de l'utilisateur qui a créé l'envoi. En production, DocuSeal impose l'adresse de `SMTP_FROM` : réglez
  `SMTP_FROM=signature@andromaque-conseil.fr` ; le nom affiché reste « Andromaque Conseil ».
- Adresse de réponse : `reply_to` si renseignée, sinon aucune (les réponses vont à l'expéditeur). Une adresse
  de réponse définie explicitement dans DocuSeal (signataire, modèle, paramètres) reste prioritaire.
- Logo en en-tête et pied de page commun.
- Textes en français (vouvoiement) :
  - **Demande de signature** : premier envoi de l'invitation ;
  - **Relance** : tout nouvel envoi de l'invitation au même signataire (bouton « Renvoyer l'email » de la page
    de la soumission, disponible dans la version gratuite) ;
  - **Document signé** : copie envoyée au signataire avec le document et son certificat.

Variables : `{nom}` (nom du signataire, ou son email si le nom est vide), `{document}` (nom de la soumission,
à défaut du modèle), `{lien}` (lien de signature). Les variables DocuSeal d'origine (`{submitter.name}`,
`{template.name}`, `{submitter.link}`…) restent utilisables.

**Priorité** : un texte personnalisé dans DocuSeal reste prioritaire (message saisi à l'envoi, textes du modèle,
ou modèle d'email enregistré dans Paramètres > Personnalisation). Sans personnalisation, les textes Andromaque
s'appliquent. Les champs de personnalisation de l'interface sont pré-remplis avec les textes Andromaque.

**Relances automatiques** : ce sont une fonction Pro de DocuSeal ; elles ne sont pas activées. Seul le renvoi
manuel, gratuit, est utilisé (et reçoit le texte de relance).

## Variables d'environnement

| Variable | Effet |
|---|---|
| `ANDROMAQUE_CONFIG_PATH` | Chemin d'un fichier YAML complémentaire (ex. monté en volume ou en secret), sans recompiler ; il peut ne contenir que les clés à changer. |
| `ANDROMAQUE_BRAND_NAME` | Nom de la marque. |
| `ANDROMAQUE_TAGLINE` | Slogan du pied de page. |
| `ANDROMAQUE_SOURCE_URL` | Lien « Code source ». |
| `ANDROMAQUE_MAIL_FROM` | Expéditeur des emails. |
| `ANDROMAQUE_REPLY_TO` | Adresse de réponse des emails aux signataires. |
| `ANDROMAQUE_LOGO_PATH` / `ANDROMAQUE_LOGO_SVG_PATH` | Logo des emails (PNG) / des pages (SVG), chemins sous `public/`. |
| `ANDROMAQUE_INVITATION_SUBJECT` / `ANDROMAQUE_INVITATION_BODY` | Demande de signature. |
| `ANDROMAQUE_REMINDER_SUBJECT` / `ANDROMAQUE_REMINDER_BODY` | Relance. |
| `ANDROMAQUE_COMPLETED_SUBJECT` / `ANDROMAQUE_COMPLETED_BODY` | Document signé. |

Ordre, clé par clé : variable d'environnement > fichier `ANDROMAQUE_CONFIG_PATH` > `config/andromaque.yml`. Dans une variable d'environnement, écrivez `\n` pour un retour
à la ligne. Toute modification demande un redémarrage du service, pas une recompilation de l'image.

## Mettre à jour DocuSeal

```bash
git fetch https://github.com/docusealco/docuseal.git tag <nouvelle-version>
git merge <nouvelle-version>
```

Puis vérifier que les vues surchargées existent toujours sous le même nom dans `app/views`
(`submit_form/_docuseal_logo`, `personalization_settings/_logo_form`, `start_form/_docuseal_logo`, `shared/_attribution`, `shared/_html_title`,
`shared/_meta`, `layouts/_head_tags`, `layouts/mailer`) et que `SubmitterMailer` garde les méthodes surchargées
(`invitation_email`, `documents_copy_email`, `fetch_config_email_body`, `from_address_for_submitter`,
`build_submitter_reply_to`), puis lancer `bundle exec rspec spec/mailers/andromaque_submitter_mailer_spec.rb`.
