"
""Backend web minimal pour AXPL, prêt à être appelé par un frontend
séparé (React ou autre). Ne réimplémente rien : réutilise tel quel
AXPLJsonVisitor (⑦ pour le web), AXPLFormBuilder (①) et
AXPLReflexivityEngine (Ψ) — la même logique que AXPLFormApp côté desktop,
juste exposée en HTTP via Teapot au lieu de Spec2.

Routes :
  GET  /                                → l'application web AXΨL (une page, sans
                                          dépendance : HTML, CSS et JS servis par Pharo)
  GET  /form?level=simple|base|expert[&requiredOnly=true]
                                        → champs visibles dans ce contexte (JSON),
                                          leurs explications aux trois niveaux, leur
                                          section, et les champs masqués avec la raison
  POST /save                            → vérifie tout le dossier (règles de SimpleRene)
  POST /reset                           → repart d'un objet et d'un moteur Ψ neufs
  POST /field        {label, value}     → écrit une valeur (validée avant écriture)
  POST /psi/rename       {oldLabel, newLabel}
  POST /psi/set-level    {label, level}
  POST /psi/create-field {label, type, level, options?, explanation?}
  POST /psi/explain      {label, text, level?}  (sans level : tous niveaux)
  POST /psi/undo                        → annule la dernière modification Ψ
  POST /psi/remove-field {label}
  GET  /psi/trace                       → historique horodaté Ψ

Générique : le serveur sert TOUTES les classes de l'image qui déclarent
descriptionForAXPL (models, voir describedClasses) ; chaque dossier
garde son modèle, et « Nouveau dossier » demande lequel. Aucune classe
métier n'est connue du framework :
  AXPLWebServer onPort: 8080.                               ""tous les modèles""
  (AXPLWebServer new models: { Etudiant }; yourself) start: 8080.
  AXPLWebServer stopAll.
Un seul serveur AXΨL par port : redémarrer arrête l'ancien.

Dossiers (voir la catégorie 'dossiers') — l'application web gère
plusieurs dossiers, enregistrés en STON dans dossiersDirectory (par défaut
<image>/axpl-dossiers, le même dossier que la fenêtre Pharo : un dossier
enregistré d'un côté s'ouvre de l'autre) :
  GET    /                              → l'application : les domaines métier
  GET    /domaines/<Classe>             → l'application : les dossiers de ce domaine
  GET    /dossiers/<id>                 → l'application, sur ce dossier
  GET    /dossiers/<id>/a4              → son aperçu A4 (impression, PDF) ; options dans
                                          l'adresse : level, vierge, explications, trace, signature
  GET    /api/models                    → les domaines : {model, title, fields, kind}, kind
                                          'classe' (classe décrite) ou 'domaine' (décrit
                                          en données, créé sur le web)
  GET    /api/models/<model>/definition → sa description en données (AXPLDomain), pour
                                          le dupliquer ou le modifier
  GET    /api/levels                    → les niveaux configurés
  POST   /api/domains   {title, fields} → crée un domaine décrit en données
  POST   /api/domains/<id> {title, fields} → le modifie (EX-08-10 : la matrice de compatibilité
         refuse un RP et demande une note pour une modification à risque)
  POST   /api/domains/<id>/check {title, fields} → la classe de chaque modification et
         son effet sur les dossiers, sans rien publier
  GET    /api/compatibility                   → la matrice de compatibilité
  POST   /api/domains/<id>/archive {archived} → EX-08-07 : archive le document (plus de
         nouveaux dossiers ; les siens restent lisibles et exportables), ou le rouvre
  POST   /api/dossiers/<id>/migrate           → le brouillon passe à la version actuelle (EX-08-06)
  DELETE /api/domains/<id>              → le supprime (refusé s'il a des dossiers)
  GET    /nouveau-domaine, /domaines/<id>/modifier → l'éditeur de domaine
  GET    /api/models/<model>/letterhead → l'en-tête imprimé du domaine (logo, nom,
                                          informations, côté du logo et des informations)
  POST   /api/models/<model>/letterhead {name, lines, logo, logoPosition, infoPosition} → le remplace
  GET    /domaines/<model>/en-tete      → la page qui le modifie
  Domaines d'activité (AXPLSector : Hôpital, École…), qui regroupent des documents :
  GET    /api/sectors                   → les domaines et leurs documents
  POST   /api/sectors        {title}    → crée un domaine
  POST   /api/sectors/<id>   {title}    → le renomme
  DELETE /api/sectors/<id>              → le supprime (ses documents restent, sans domaine)
  POST   /api/sectors/<id>/documents {template[, title]} | {model} → ajoute un document :
                                          un modèle prêt de la bibliothèque, ou un document existant
  POST   /api/models/<model>/sector {sector} → range un document dans un domaine (null : aucun)
  GET    /api/templates                 → la bibliothèque de modèles prêts (AXPLTemplates)
  GET    /api/sectors/<id>/letterhead, POST … → l'en-tête commun du domaine
  GET    /api/models/<model>/letterhead?resolved=1 → l'en-tête imprimé : celui du document,
                                          sinon celui de son domaine
  GET    /secteurs/<id>, /secteurs/<id>/ajouter, /secteurs/<id>/en-tete → pages
  GET    /api/models/<model>/next       → le prochain numéro (numérotation automatique),
                                          sans le consommer : {number} (null sans numérotation)
  GET    /api/dossiers/<id>/file?label=… → le fichier d'un champ Pièce jointe, Image ou
                                          Signature (une image s'affiche, un PDF se télécharge)
  GET    /api/currencies                → les devises d'un montant (AXPLCurrency)
  GET    /api/live?since=N              → le canal en direct (AXPLLive) : les changements
                                          après la version N, dès qu'il y en a (la requête
                                          attend au plus 25 s) ; sans since, la version
                                          actuelle. {version, epoch, events, missed}
  GET    /api/dossiers                  → la liste des dossiers
  POST   /api/dossiers         {name}   → crée un dossier vide (non enregistré)
  DELETE /api/dossiers/<id>             → supprime le dossier
  GET    /api/dossiers/<id>/form?level=…[&requiredOnly=true]
  POST   /api/dossiers/<id>/field | reset | psi/…   (comme les routes sans dossier)
  POST   /api/dossiers/<id>/save              → vérifie, puis écrit le fichier
  POST   /api/dossiers/<id>/save-as  {name}   → copie sous un autre nom
  GET    /api/dossiers/<id>/workflow          → M09 : statut, historique, actions possibles
  POST   /api/dossiers/<id>/workflow {action, comment} → soumettre, retirer, prendre,
                                          valider, rejeter, archiver, rouvrir (AXPLWorkflow)
  POST   /api/dossiers/<id>/comments {text}   → un commentaire dans l'historique
  POST   /api/dossiers/<id>/assign {to, comment} → EX-09-06 : confie le dossier en cours à un
                                          responsable, ou le réaffecte (noté dans l'historique)
  GET    /api/search?q=&model=&status=&sector=&by=&from=&to=&sort=
                                        → M11 : les dossiers qui correspondent (et que l'on peut voir)
  GET    /api/models/<id>/table         → les dossiers d'un document, avec la valeur de ses six premiers
                                          champs et les statuts du circuit (vues Tableau et Colonnes)
  GET    /api/dashboard                 → le tableau de bord : nombres par statut et par document,
                                          dossiers à valider, rejetés, récents, activité
  GET    /api/export.csv?(mêmes filtres) → les dossiers en CSV (droit exportation, noté au journal)
  GET    /tableau-de-bord, /recherche   → pages
  GET    /api/settings                  → M14 : les paramètres de l'organisation (tous)
  POST   /api/settings {organisation, address, country, currency} → (administration)
  GET    /api/backup                    → une sauvegarde (dossiers, documents, paramètres) en JSON
  POST   /api/backup/restore (la sauvegarde) → la remet en place ; l'état d'avant est gardé
                                          dans <image>/axpl-sauvegardes (administration)
  GET    /api/status                    → l'état du serveur (administration)
  GET    /parametres                    → page
  GET    /api/journal?q=&by=&action=&objectType=&object=&result=&from=&to=&limit=
                                        → M13 : le journal (administration), du plus récent
  GET    /api/dossiers/<id>/journal           → le journal d'un dossier
  GET    /api/domains/<id>/versions           → les versions d'un document, et leurs différences
  GET    /api/domains/<id>/versions/<n>       → la description de la version n
  POST   /api/domains/<id>/versions/<n>/restore → la remet en place (la description
                                          actuelle devient à son tour une version)
  GET    /journal, /domaines/<id>/versions    → pages
  Un dossier Soumis, En validation, Validé ou Archivé ne se modifie plus
  (saisie, Ψ, Réinitialiser, Enregistrer, suppression : 409).
Les routes sans /api/dossiers (/form, /field, /psi/…) restent valables :
elles agissent sur l'objet donné à onPort:forTargetObject:, en mémoire.
Une requête est traitée à la fois (lock) : Zinc sert chaque connexion
dans son propre processus, et deux saisies simultanées sur le même
dossier ne doivent pas s'entremêler.

Sécurité (voir la catégorie 'security') :
- en-têtes de sécurité sur chaque réponse (securityHeaders) : politique de
  contenu stricte (CSP : seuls les fichiers de ce serveur s'exécutent, pas
  de script ni de style écrits dans la page), nosniff, interdiction d'être
  affiché dans un cadre, pas de Referer, API jamais mise en cache ;
- CORS FERMÉ par défaut : la page web est servie par ce même serveur, elle
  n'en a pas besoin. Un frontend séparé (Vite, React… sur une autre origine)
  doit être autorisé explicitement :
      server allowedOrigins: #('http://localhost:5173')
- une requête venant d'une autre origine non autorisée est refusée (403),
  et un POST qui n'envoie pas de JSON aussi (415) : un formulaire d'un
  autre site ne peut donc pas modifier le dossier.
- comptes, rôles et sessions (M10, catégorie 'access', AXPLAccounts) :
  chaque route demande une permission (requiredPermissionFor:) ; sans
  session 401, sans le droit 403 (authorizationOf:user:). Un compte limité
  à certains domaines ne voit que leurs documents et dossiers
  (AXPLCurrentUser). authentication: false ouvre tout (tests, démonstration).
    GET  /api/session                → {user, setup, authentication}
    POST /api/setup   {login, name, password} → premier administrateur (une fois)
    POST /api/session {login, password}       → cookie axpl_session (HttpOnly,
                                                SameSite=Strict) ; DELETE : déconnexion
    POST /api/me/password {current, password} → change son mot de passe
    GET|POST /api/users, POST /api/users/<login>[/password]  (administration)
    GET  /api/sessions, DELETE /api/sessions/<id>             (administration)
    GET  /connexion, /utilisateurs, /mot-de-passe             → pages

Les champs Date reçus du web arrivent en String JSON (format ISO
8601 'AAAA-MM-JJ', celui de <input type=date> et de
Date#asString côté JSON) — #writeField: les convertit explicitement
en Date Pharo avant validation/écriture, plutôt que de les stocker
tels quels et casser l'affichage desktop (qui attend un vrai Date).""
"
Class {
	#name : 'AXPLWebServer',
	#superclass : 'Object',
	#instVars : [
		'teapot',
		'framework',
		'debugMode',
		'allowedOrigins',
		'defaultFramework',
		'dossiers',
		'unsaved',
		'dossiersDirectory',
		'lock',
		'models',
		'port',
		'domains',
		'domainsDirectory',
		'sectors',
		'accounts',
		'accountsLock',
		'authentication',
		'workflows',
		'journal',
		'settings',
		'startedAt',
		'organisations',
		'tenants',
		'organisation',
		'homeDirectory',
		'publicRequestTimes'
	],
	#classVars : [
		'AssetSources',
		'AssetVersion',
		'Running'
	],
	#category : 'AXPL-Web',
	#package : 'AXPL-Web'
}

{ #category : 'instance creation' }
AXPLWebServer class >> onPort: aPort [
	"Le serveur générique : il sert toutes les classes qui déclarent
	descriptionForAXPL (models), sans en privilégier aucune."
	^ self new
		start: aPort;
		yourself
]

{ #category : 'models' }
AXPLWebServer class >> describedClasses [
	"Toutes les classes de l'image qui savent se décrire pour AXΨL
	(descriptionForAXPL côté classe), par ordre alphabétique. Aucune
	classe métier n'est connue du framework à l'avance."
	^ (Smalltalk allClasses select: [ :each |
		each class canUnderstand: #descriptionForAXPL ])
			asSortedCollection: [ :a :b | a name <= b name ]
]

{ #category : 'running' }
AXPLWebServer class >> running [
	"port -> serveur démarré par cette image."
	^ Running ifNil: [ Running := Dictionary new ]
]

{ #category : 'running' }
AXPLWebServer class >> stopAll [
	"Arrête tous les serveurs AXΨL démarrés dans cette image."
	self running values do: [ :each | each stop ].
	Running := nil
]

{ #category : 'instance creation' }
AXPLWebServer class >> onPort: aPort forTargetObject: anObject [
	^ self new
		targetObject: anObject;
		start: aPort;
		yourself
]

{ #category : 'building' }
AXPLWebServer >> formJsonFor: aLevelSymbol [
	^ self formJsonFor: aLevelSymbol requiredOnly: false
]

{ #category : 'building' }
AXPLWebServer >> formJsonFor: aLevelSymbol requiredOnly: aBoolean [
	"① + ⑦ : même AXPLJsonVisitor que le desktop utilise AXPLSpecVisitor,
	juste appelé directement plutôt que depuis un AXPLFormApp Spec2. Le
	filtrage ① est fait par le contexte (objectif 2) — le niveau, combiné
	à « obligatoires seulement » — comme dans la fenêtre Pharo. Le JSON
	porte aussi ce dont la page web a besoin pour la même présentation :
	sections, raison de chaque champ masqué, accès à Ψ."
	| context visible visitor json engine |
	context := AXPLContext level: aLevelSymbol.
	aBoolean ifTrue: [ context := context & AXPLContext requiredOnly ].
	visible := framework visibleFieldsIn: context.
	visitor := AXPLJsonVisitor on: framework targetObject level: aLevelSymbol.
	json := visitor visit: visible.
	"Étape B : chaque référence propose les fiches du document cité."
	(json at: #fields) do: [ :each |
		(each at: #type) = 'reference' ifTrue: [ self completeReference: each ].
		"M07 : un champ qui suit une fiche citée (lien dynamique) ne se saisit pas."
		(self dynamicSourceOf: (each at: #label)) ifNotNil: [ :reference |
			each at: #follows put: reference label ] ].
	"M04 : un champ inactif (ou d'une section masquée) n'est pas montré."
	json at: #fields put: ((json at: #fields) reject: [ :each | self isInactiveLabel: (each at: #label) ]) asArray.
	json at: #hidden put: (((framework hiddenFieldsIn: context) reject: [ :d | self isInactiveLabel: d label ]) collect: [ :d |
		Dictionary new
			at: #label put: d label;
			at: #requiredLevel put: (AXPLFormBuilder requiredLevelFor: d) asString;
			at: #reason put: (context reasonForHiding: d);
			at: #section put: d section;
			yourself ]) asArray.
	engine := framework psiEngine.
	json
		at: #level put: aLevelSymbol asString;
		at: #levels put: (AXPLFormBuilder levels collect: [ :each | each asString ]) asArray;
		at: #context put: context label;
		at: #sections put: self sectionTitles;
		at: #defaultSection put: self defaultSectionTitle;
		at: #psi put: aLevelSymbol = AXPLFormBuilder mostPrivilegedLevel;
		at: #canUndo put: engine canUndo;
		at: #lastChange put: (engine canUndo ifTrue: [ engine lastUndoableChange ] ifFalse: [ nil ]);
		at: #object put: framework modelName;
		at: #title put: self formTitle.
	^ json
]

{ #category : 'building' }
AXPLWebServer >> formTitle [
	"Le titre vient du méta-modèle (le label du container déclaré dans
	descriptionForAXPL), sinon du nom de la classe : le framework ne
	suppose aucun domaine métier."
	^ self titleOf: framework
]

{ #category : 'building' }
AXPLWebServer >> titleOf: anAXPLFramework [
	"Le label du container, sinon le nom du modèle."
	| label |
	label := anAXPLFramework metaContainer label.
	^ (label isNil or: [ label isEmpty ])
		ifTrue: [ anAXPLFramework modelName ]
		ifFalse: [ label ]
]

{ #category : 'building' }
AXPLWebServer >> defaultSectionTitle [
	"La section des champs qui n'en déclarent pas (créés par Ψ, par
	exemple) : la même règle que la fenêtre Pharo (AXPLSpecFormPresenter)."
	^ (framework metaContainer children anySatisfy: [ :each | each section notNil ])
		ifTrue: [ 'Autres champs' ]
		ifFalse: [ 'Champs' ]
]

{ #category : 'building' }
AXPLWebServer >> sectionTitles [
	"Les sections, dans l'ordre où leur premier champ apparaît."
	| default titles |
	default := self defaultSectionTitle.
	titles := OrderedCollection new.
	framework metaContainer children do: [ :each |
		| title |
		title := each section ifNil: [ default ].
		(titles includes: title) ifFalse: [ titles add: title ] ].
	^ titles asArray
]

{ #category : 'dossier' }
AXPLWebServer >> reset [
	"Réinitialiser : un objet et un moteur Ψ neufs, comme la fenêtre."
	| fresh |
	fresh := framework emptyCopy.
	"Repartir de zéro garde le numéro attribué ; les valeurs par défaut reviennent."
	self applyDefaultsTo: fresh.
	(self numberingFieldOf: framework) ifNotNil: [ :old |
		(self numberingFieldOf: fresh) write: (old read: framework targetObject) to: fresh targetObject ].
	framework == defaultFramework ifTrue: [ defaultFramework := fresh ].
	framework := fresh.
	^ self ok
]

{ #category : 'dossier' }
AXPLWebServer >> saveJson [
	"Enregistrer : chaque valeur est déjà dans l'objet (POST /field) ; on
	vérifie tout le dossier avec les règles de SimpleRene, comme
	AXPLFormApp >> save, et on dit quels champs sont invalides."
	^ self saveJsonFor: nil
]

{ #category : 'page' }
AXPLWebServer >> appResponse [
	"La page, qui demande le script et le style de cette version : le
	navigateur les garde alors en cache (une nouvelle version change
	l'adresse), et changer de page ne les retélécharge plus."
	| version |
	version := self class assetVersion.
	^ ZnResponse ok: (ZnEntity html: ((self class appPage
		copyReplaceAll: '"/app.js"' with: '"/app.js?v=' , version , '"')
		copyReplaceAll: '"/app.css"' with: '"/app.css?v=' , version , '"'))
]

{ #category : 'page' }
AXPLWebServer class >> assetVersion [
	"L'empreinte du script, du style et du dictionnaire. Elle change dès que
	l'un d'eux change, y compris recompilé à chaud dans l'image (une méthode
	recompilée rend une autre chaîne) ; calculée une fois par version."
	| sources |
	sources := { self appScript. self appStyle. self appEnglish }.
	(AssetSources notNil and: [ (1 to: 3) allSatisfy: [ :i | (AssetSources at: i) == (sources at: i) ] ])
		ifFalse: [
			AssetVersion := ((sources inject: 0 into: [ :acc :each | (acc * 31 + each hash + each size) \\ 16r3FFFFFFF ])
				printStringBase: 36) asLowercase.
			AssetSources := sources ].
	^ AssetVersion
]

{ #category : 'page' }
AXPLWebServer >> isCurrentAsset: aRequest [
	"Le script, le style ou le dictionnaire, demandés dans leur version actuelle."
	^ (#( '/app.js' '/app.css' '/i18n/en.json' ) includes: aRequest uri pathPrintString)
		and: [ (aRequest uri queryAt: 'v' ifAbsent: [ nil ]) = self class assetVersion ]
]

{ #category : 'page' }
AXPLWebServer >> scriptResponse [
	^ ZnResponse ok: (ZnEntity with: self class appScript type: 'text/javascript;charset=utf-8')
]

{ #category : 'public' }
AXPLWebServer class >> publicPaths [
	"Les pages publiques, à référencer par les moteurs de recherche."
	^ #( '/' '/decouvrir' '/a-propos' '/contact' '/aide' '/confidentialite' '/demande-de-compte' )
]

{ #category : 'public' }
AXPLWebServer >> siteBaseOf: aRequest [
	"https://hote ou http://hote, d'après la requête ; nil si l'hôte n'est
	pas un nom ordinaire (rien d'inattendu n'entre dans les fichiers)."
	| host scheme |
	host := aRequest headers at: 'Host' ifAbsent: [ ^ nil ].
	(host notEmpty and: [ host size <= 255 and: [
		host allSatisfy: [ :c | c isLetter or: [ c isDigit or: [ '.-:[]' includes: c ] ] ] ] ]) ifFalse: [ ^ nil ].
	scheme := (aRequest headers at: 'X-Forwarded-Proto' ifAbsent: [ 'http' ]) = 'https'
		ifTrue: [ 'https' ]
		ifFalse: [ 'http' ].
	^ scheme , '://' , host
]

{ #category : 'public' }
AXPLWebServer >> robotsResponseFor: aRequest [
	"Les pages publiques sont à référencer ; l'espace de travail et l'API, non."
	| base text |
	base := self siteBaseOf: aRequest.
	text := String streamContents: [ :s |
		s nextPutAll: 'User-agent: *'; lf; nextPutAll: 'Allow: /'; lf.
		#( '/api/' '/espace' '/domaines' '/dossiers' '/tableau-de-bord' '/recherche' '/utilisateurs' '/journal'
		   '/parametres' '/organisations' '/demandes' '/site/' '/connexion' '/mot-de-passe' ) do: [ :p |
			s nextPutAll: 'Disallow: '; nextPutAll: p; lf ].
		base ifNotNil: [ s nextPutAll: 'Sitemap: '; nextPutAll: base; nextPutAll: '/sitemap.xml'; lf ] ].
	^ ZnResponse ok: (ZnEntity with: text type: 'text/plain;charset=utf-8')
]

{ #category : 'public' }
AXPLWebServer >> sitemapResponseFor: aRequest [
	| base text |
	base := (self siteBaseOf: aRequest) ifNil: [ '' ].
	text := String streamContents: [ :s |
		s nextPutAll: '<?xml version="1.0" encoding="UTF-8"?>'; lf;
			nextPutAll: '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">'; lf.
		self class publicPaths do: [ :p |
			s nextPutAll: '<url><loc>'; nextPutAll: base; nextPutAll: p; nextPutAll: '</loc></url>'; lf ].
		s nextPutAll: '</urlset>'; lf ].
	^ ZnResponse ok: (ZnEntity with: text type: 'application/xml;charset=utf-8')
]

{ #category : 'page' }
AXPLWebServer >> englishResponse [
	"Le dictionnaire français → anglais de l'interface (le navigateur le
	demande quand la langue choisie est l'anglais)."
	^ ZnResponse ok: (ZnEntity with: self class appEnglish type: 'application/json;charset=utf-8')
]

{ #category : 'page' }
AXPLWebServer >> landingResponse [
	"La landing page d'AXΨL Platform : elle présente le produit à de
	nouvelles organisations (la page / reste le portail de l'organisation)."
	^ ZnResponse ok: (ZnEntity html: self class landingPage)
]

{ #category : 'page' }
AXPLWebServer >> landingScriptResponse [
	^ ZnResponse ok: (ZnEntity with: self class landingScript type: 'text/javascript;charset=utf-8')
]

{ #category : 'page' }
AXPLWebServer >> landingStyleResponse [
	^ ZnResponse ok: (ZnEntity with: self class landingStyle type: 'text/css;charset=utf-8')
]

{ #category : 'page' }
AXPLWebServer >> styleResponse [
	^ ZnResponse ok: (ZnEntity with: self class appStyle type: 'text/css;charset=utf-8')
]

{ #category : 'security' }
AXPLWebServer class >> contentSecurityPolicy [
	"Seuls les fichiers servis par ce serveur s'exécutent : aucun script ni
	style écrit dans la page, aucune ressource d'un autre site (l'icône est
	une image data:), la page ne parle qu'à ce serveur et ne peut pas être
	affichée dans le cadre d'un autre site."
	^ '; ' join: #(
		'default-src ''none'''
		'script-src ''self'''
		'style-src ''self'''
		'img-src ''self'' data:'
		'connect-src ''self'''
		'base-uri ''none'''
		'form-action ''self'''
		'frame-ancestors ''none''' )
]

{ #category : 'security' }
AXPLWebServer class >> securityHeaders [
	"Les en-têtes ajoutés à chaque réponse."
	^ OrderedDictionary new
		at: 'Content-Security-Policy' put: self contentSecurityPolicy;
		at: 'X-Content-Type-Options' put: 'nosniff';
		at: 'X-Frame-Options' put: 'DENY';
		at: 'Referrer-Policy' put: 'no-referrer';
		at: 'Permissions-Policy' put: 'camera=(), microphone=(), geolocation=(), payment=()';
		at: 'Cross-Origin-Opener-Policy' put: 'same-origin';
		at: 'Cross-Origin-Resource-Policy' put: 'same-origin';
		yourself
]

{ #category : 'security' }
AXPLWebServer >> allowedOrigins [
	"Les origines d'un frontend séparé autorisées par CORS (aucune par défaut)."
	^ allowedOrigins ifNil: [ #() ]
]

{ #category : 'security' }
AXPLWebServer >> allowedOrigins: aCollectionOfStrings [
	"Par exemple #('http://localhost:5173'), sans / final."
	allowedOrigins := aCollectionOfStrings asArray
]

{ #category : 'security' }
AXPLWebServer >> errorResponse: aMessage status: aCode [
	^ (ZnResponse statusCode: aCode)
		entity: (ZnEntity
			with: (NeoJSONWriter toString: (Dictionary new at: #error put: aMessage; yourself))
			type: ZnMimeType applicationJson);
		yourself
]

{ #category : 'security' }
AXPLWebServer >> guarded: aRequest do: aBlock [
	"Toutes les routes de l'API : la requête est d'abord vérifiée
	(rejectionOf:), puis exécutée sans jamais laisser fuir de trace
	Smalltalk (safely:)."
	(self rejectionOf: aRequest) ifNotNil: [ :rejection |
		^ self errorResponse: rejection value status: rejection key ].
	"En direct : ce qui change pendant la requête est publié une fois, à la
	fin (audit:user:do:), avec son auteur."
	^ AXPLLiveRequest value: Dictionary new during: [ self checked: aRequest do: aBlock ]
]

{ #category : 'security' }
AXPLWebServer >> checked: aRequest do: aBlock [
	"M10 : qui demande, et en a-t-il le droit ? (401 : pas connecté ;
	403 : son rôle ne le permet pas)."
	| user |
	self authentication ifFalse: [ ^ self audit: aRequest user: nil do: [ self safely: aBlock ] ].
	user := self userOf: aRequest.
	(self authorizationOf: aRequest user: user) ifNotNil: [ :refusal |
		| response |
		response := self errorResponse: refusal value status: refusal key.
		"M13 : un refus de droit est noté (pas une simple absence de session)."
		user ifNotNil: [ self audit: aRequest user: user do: [ response ] ].
		^ response ].
	"M01 : la requête ne voit que les données de l'organisation du compte."
	^ AXPLCurrentUser value: user during: [
		self withOrganisation: (user ifNotNil: [ :u | u organisation ]) do: [
			self audit: aRequest user: user do: [ self safely: aBlock ] ] ]
]

{ #category : 'security' }
AXPLWebServer >> guarded: aRequest response: aBlock [
	"Les fichiers de l'application (page, script, style)."
	(self rejectionOf: aRequest) ifNotNil: [ :rejection |
		^ self errorResponse: rejection value status: rejection key ].
	^ aBlock value
]

{ #category : 'security' }
AXPLWebServer >> isAllowedOrigin: anOrigin request: aRequest [
	"La même origine que ce serveur, ou une origine autorisée."
	^ (self isSameOrigin: anOrigin request: aRequest)
		or: [ self allowedOrigins includes: anOrigin ]
]

{ #category : 'security' }
AXPLWebServer >> isSameOrigin: anOrigin request: aRequest [
	| host |
	host := aRequest headers at: 'Host' ifAbsent: [ ^ false ].
	^ anOrigin = ('http://' , host) or: [ anOrigin = ('https://' , host) ]
]

{ #category : 'security' }
AXPLWebServer >> originOf: aRequest [
	"L'en-tête Origin (envoyé par le navigateur pour tout POST et toute
	requête d'un autre site), ou nil."
	^ aRequest headers at: 'Origin' ifAbsent: [ nil ]
]

{ #category : 'security' }
AXPLWebServer >> preflight: aRequest [
	"OPTIONS : un navigateur demande si une autre origine peut appeler
	l'API. Oui seulement pour une origine autorisée (les en-têtes CORS sont
	ajoutés par secure:for:)."
	| origin |
	origin := self originOf: aRequest.
	(origin notNil and: [ self allowedOrigins includes: origin ])
		ifFalse: [ ^ self errorResponse: 'Origine non autorisée.' status: 403 ].
	^ ZnResponse noContent
]

{ #category : 'security' }
AXPLWebServer >> rejectionOf: aRequest [
	"nil si la requête est acceptée, sinon code HTTP -> message.
	- une autre origine non autorisée : 403 ;
	- un POST sans corps JSON : 415 (un formulaire HTML d'un autre site ne
	  peut pas envoyer de JSON sans l'accord CORS du serveur)."
	| origin contentType |
	origin := self originOf: aRequest.
	(origin notNil and: [ (self isAllowedOrigin: origin request: aRequest) not ])
		ifTrue: [ ^ 403 -> ('Origine non autorisée : ' , origin) ].
	aRequest method asString asUppercase = 'POST' ifTrue: [
		contentType := aRequest contentType.
		(contentType notNil and: [ contentType matches: ZnMimeType applicationJson ])
			ifFalse: [ ^ 415 -> 'Corps JSON attendu (Content-Type: application/json).' ] ].
	^ nil
]

{ #category : 'security' }
AXPLWebServer >> secure: aResponse for: aRequest [
	"Chaque réponse : en-têtes de sécurité ; l'API n'est jamais mise en
	cache ; CORS seulement pour une origine autorisée explicitement."
	self class securityHeaders keysAndValuesDo: [ :name :value |
		aResponse headers at: name put: value ].
	"Le script, le style et le dictionnaire demandés dans leur version
	actuelle (?v=, voir appResponse) : gardés en cache, leur adresse change
	avec eux. Sinon, l'API n'est jamais gardée ; la page, et un fichier sans
	version, sont revérifiés à chaque fois (sans cela, le navigateur gardait
	un ancien app.js après une mise à jour d'AXΨL, qui appelait des routes
	disparues : « 404 »)."
	((self isCurrentAsset: aRequest) and: [ aResponse isSuccess ])
		ifTrue: [ aResponse headers at: 'Cache-Control' put: 'public,max-age=31536000,immutable' ]
		ifFalse: [
			(aResponse contentType notNil and: [ aResponse contentType matches: ZnMimeType applicationJson ])
				ifTrue: [ aResponse headers at: 'Cache-Control' put: 'no-store' ]
				ifFalse: [ aResponse headers at: 'Cache-Control' put: 'no-cache' ] ].
	(self originOf: aRequest) ifNotNil: [ :origin |
		(self allowedOrigins includes: origin) ifTrue: [
			aResponse headers
				at: 'Access-Control-Allow-Origin' put: origin;
				at: 'Access-Control-Allow-Methods' put: 'GET, POST, DELETE, OPTIONS';
				at: 'Access-Control-Allow-Headers' put: 'Content-Type,X-AXPL-Tab';
				at: 'Vary' put: 'Origin' ] ].
	^ aResponse
]

{ #category : 'private' }
AXPLWebServer >> coerceValue: aValue for: aDescription [
	"Le JSON n'a pas de type Date natif : un champ SRDateDescription arrive
	du web en String ISO 8601 ('AAAA-MM-JJ', tronquée si un timestamp
	complet est envoyé). On la convertit explicitement en Date Pharo avant
	toute validation/écriture — sinon la valeur brute finirait stockée en
	String et casserait l'affichage desktop, qui attend un vrai Date."
	"Un tableau : ses lignes, converties colonne par colonne."
	(aDescription isKindOf: AXPLTableDescription) ifTrue: [ ^ aDescription rowsFromJson: aValue ].
	"Une référence vide : aucune fiche citée."
	((aDescription isKindOf: AXPLReferenceDescription) and: [ aValue isString and: [ aValue trimBoth isEmpty ] ])
		ifTrue: [ ^ nil ].
	"M04 : une liste multiple : les choix cochés, dans l'ordre des options ;
	aucun : nil. Une date et heure : son texte, vide : nil."
	(aDescription isKindOf: AXPLMultipleChoiceDescription) ifTrue: [
		aValue ifNil: [ ^ nil ].
		((aValue isCollection and: [ aValue isString not ]) and: [ aValue allSatisfy: [ :each | each isString ] ]) ifFalse: [ ^ aValue ].
		(aValue anySatisfy: [ :each | (aDescription options includes: each) not ]) ifTrue: [ ^ aValue ].
		^ (aDescription ordered: aValue) ifEmpty: [ nil ] ].
	(aDescription isKindOf: AXPLDateTimeDescription) ifTrue: [
		aValue isString ifFalse: [ ^ aValue ].
		^ aValue trimBoth ifEmpty: [ nil ] ].
	"M07 : plusieurs fiches citées, sans doublon ni nom vide ; aucune : nil."
	((aDescription isKindOf: AXPLReferenceDescription) and: [ aDescription isMultiple ]) ifTrue: [
		| ids |
		aValue ifNil: [ ^ nil ].
		ids := aValue isString ifTrue: [ { aValue } ] ifFalse: [ aValue ].
		(ids isCollection and: [ ids allSatisfy: [ :each | each isString ] ]) ifFalse: [ ^ aValue ].
		ids := ((ids collect: [ :each | each trimBoth ]) reject: [ :each | each isEmpty ])
			inject: OrderedCollection new
			into: [ :all :each | (all includes: each) ifFalse: [ all add: each ]. all ].
		^ ids isEmpty ifTrue: [ nil ] ifFalse: [ ids asArray ] ].
	"Étape D : un fichier envoyé (nom et contenu en base64), vérifié par
	AXPLAttachment ; null le retire."
	(aDescription isKindOf: AXPLAttachmentDescription) ifTrue: [
		^ aValue ifNotNil: [ AXPLAttachment fromJson: aValue kind: aDescription attachmentKind ] ].
	"Un courriel, un téléphone, un identifiant : sans les espaces autour ;
	vide, il n'a pas de valeur (un champ obligatoire le signale). Un
	identifiant est remis au format de son masque (NIF, STAT…)."
	((aDescription isKindOf: AXPLEmailDescription)
		or: [ (aDescription isKindOf: AXPLPhoneDescription)
		or: [ aDescription isKindOf: AXPLIdentifierDescription ] ]) ifTrue: [
			aValue isString ifFalse: [ ^ aValue ].
			aValue trimBoth isEmpty ifTrue: [ ^ nil ].
			(aDescription isKindOf: AXPLIdentifierDescription) ifTrue: [
				^ (aDescription normalize: aValue) ifNil: [ aValue trimBoth ] ].
			^ aValue trimBoth ].
	(aDescription isKindOf: SRDateDescription) ifFalse: [ ^ aValue ].
	(aValue isKindOf: String) ifFalse: [ ^ aValue ].
	^ self dateFromIso: aValue
]

{ #category : 'private' }
AXPLWebServer >> dateFromIso: aString [
	| datePart parts year month day |
	datePart := aString copyFrom: 1 to: (10 min: aString size).
	parts := datePart substrings: '-'.
	(parts size = 3
		and: [ (year := (parts at: 1) asInteger) notNil
		and: [ (month := (parts at: 2) asInteger) notNil
		and: [ (day := (parts at: 3) asInteger) notNil ] ] ])
		ifFalse: [
			Error signal: 'Date invalide (attendu AAAA-MM-JJ) : ' , aString printString ].
	^ Date year: year month: month day: day
]

{ #category : 'private' }
AXPLWebServer >> jsonBodyOf: aRequest [
	"NeoJSONReader class >> fromString: parse les clés d'objet JSON en
	String (propertyNamesAsSymbols vaut false par défaut, vérifié dans la
	source de NeoJSON) — alors que toutes les routes ci-dessous lisent le
	corps avec des Symbol (body at: #label, #value...). Sans ce réglage,
	CHAQUE route POST échouerait avec 'key not found' sur une vraie
	requête HTTP, masqué en {error: ...} propre par safely: mais jamais
	fonctionnel."
	^ (NeoJSONReader on: aRequest entity contents readStream)
		propertyNamesAsSymbols: true;
		next
]

{ #category : 'private' }
AXPLWebServer >> messageFor: anError [
	"Un message clair, en français, pour le client : une requête à qui il
	manque une donnée, ou dont le corps n'est pas du JSON, ne renvoie pas
	le message technique de Pharo (« key not found »…)."
	(anError isKindOf: KeyNotFound) ifTrue: [
		^ 'Donnée manquante dans la requête : ' , anError key asString , '.' ].
	(anError class name beginsWith: 'NeoJSON') ifTrue: [
		^ 'Le corps de la requête n''est pas du JSON valide.' ].
	^ AXPLMessages translate: (anError messageText ifNil: [ anError class name asString ])
]

{ #category : 'private' }
AXPLWebServer >> ok [
	^ Dictionary new at: #ok put: true; yourself
]

{ #category : 'private' }
AXPLWebServer >> safely: aBlock [
	"Toutes les routes passent par ici : une requête malformée (JSON
	invalide, clé manquante, label inconnu, type de champ inconnu,
	niveau invalide...) ne doit jamais renvoyer une trace Smalltalk brute
	à un client HTTP externe — toujours du JSON propre avec un message
	clair, même en cas d'erreur."
	^ [ aBlock value ]
		on: Error
		do: [ :err | Dictionary new at: #error put: (self messageFor: err); yourself ]
]

{ #category : 'psi' }
AXPLWebServer >> psiCreateField: aRequest [
	"⑥ — les mêmes classes de description que côté desktop, choisies
	depuis le type texte reçu du frontend."
	| body typeClasses type level label explanation |
	body := self jsonBodyOf: aRequest.
	label := body at: #label.
	explanation := body at: #explanation ifAbsent: [ nil ].
	level := (body at: #level) asSymbol.
	type := body at: #type.
	type = 'select'
		ifTrue: [
			framework psiEngine
				createSelectionField: label
				options: (body at: #options)
				level: level
				explanation: explanation ]
		ifFalse: [
			typeClasses := Dictionary new
				at: 'string' put: SRStringDescription;
				at: 'number' put: SRNumberDescription;
				at: 'boolean' put: SRBooleanDescription;
				at: 'date' put: SRDateDescription;
				yourself.
			framework psiEngine
				createField: label
				type: (typeClasses at: type)
				level: level
				explanation: explanation ].
	^ self ok
]

{ #category : 'psi' }
AXPLWebServer >> psiExplain: aRequest [
	"⑤② — explication d'un champ pour un niveau, ou pour tous si le corps
	ne donne pas de level."
	| body |
	body := self jsonBodyOf: aRequest.
	(body at: #level ifAbsent: [ nil ])
		ifNil: [ framework psiEngine updateExplanation: (body at: #label) with: (body at: #text) ]
		ifNotNil: [ :level |
			framework psiEngine
				updateExplanation: (body at: #label)
				forLevel: level asSymbol
				with: (body at: #text) ].
	^ self ok
]

{ #category : 'psi' }
AXPLWebServer >> psiUndo [
	"↶ — renvoie le texte de la modification annulée, ou une erreur
	propre (via safely:) s'il n'y a rien à annuler."
	^ self ok
		at: #undone put: framework psiEngine undoLast;
		yourself
]

{ #category : 'psi' }
AXPLWebServer >> psiRemoveField: aRequest [
	"⑥"
	| body |
	body := self jsonBodyOf: aRequest.
	framework psiEngine removeField: (body at: #label).
	^ self ok
]

{ #category : 'psi' }
AXPLWebServer >> psiRename: aRequest [
	"④"
	| body |
	body := self jsonBodyOf: aRequest.
	framework psiEngine relabelDescription: (body at: #oldLabel) to: (body at: #newLabel).
	^ self ok
]

{ #category : 'psi' }
AXPLWebServer >> psiSetLevel: aRequest [
	"⑨"
	| body |
	body := self jsonBodyOf: aRequest.
	framework psiEngine setLevel: (body at: #level) asSymbol ofDescription: (body at: #label).
	^ self ok
]

{ #category : 'initialization' }
AXPLWebServer >> start: aPort [
	"Un seul serveur AXΨL par port : celui qui tournait déjà sur ce port
	est arrêté. Sinon l'ancien continuait de répondre — avec son ancienne
	classe — et le nouveau ne démarrait pas (constaté en passant de
	ClientHopital à Etudiant)."
	(self class running at: aPort ifAbsent: [ nil ]) ifNotNil: [ :previous | previous stop ].
	port := aPort.
	startedAt := DateAndTime now.
	self settings.
	self class running at: aPort put: self.
	"En direct : un changement de code AXΨL se voit dans les pages ouvertes."
	[ AXPLLive default watchCode ] on: Error do: [ :err | nil ].
	teapot := Teapot configure: {
		(#defaultOutput -> #json).
		(#port -> aPort).
		(#debugMode -> self debugMode) }.
	teapot
		after: '*' -> [ :req :resp | self secure: resp for: req ];
		OPTIONS: '/*' -> [ :req | self preflight: req ];
		"M10 : connexion, comptes, sessions"
		GET: '/connexion' -> [ :req | self guarded: req response: [ self appResponse ] ];
		GET: '/utilisateurs' -> [ :req | self guarded: req response: [ self appResponse ] ];
		GET: '/mot-de-passe' -> [ :req | self guarded: req response: [ self appResponse ] ];
		GET: '/api/session' -> [ :req |
			self guarded: req do: [ self sessionJsonFor: (self userOf: req) ] ];
		"Le canal en direct : hors de guarded:do: (ni verrou, ni journal, ni
		session prolongée), voir liveResponseFor:."
		GET: '/api/live' -> [ :req | self liveResponseFor: req ];
		POST: '/api/session' -> [ :req | self guarded: req do: [ self loginFrom: req ] ];
		DELETE: '/api/session' -> [ :req | self guarded: req do: [ self logoutFrom: req ] ];
		POST: '/api/setup' -> [ :req | self guarded: req do: [ self setupFrom: req ] ];
		POST: '/api/me/password' -> [ :req | self guarded: req do: [ self changePasswordFrom: req ] ];
		POST: '/api/me/language' -> [ :req | self guarded: req do: [ self changeLanguageFrom: req ] ];
		GET: '/api/users' -> [ :req | self guarded: req do: [ self usersJson ] ];
		"M01 : les organisations (administrateurs de la plateforme)"
		GET: '/organisations' -> [ :req | self guarded: req response: [ self appResponse ] ];
		GET: '/api/organisations' -> [ :req | self guarded: req do: [ self organisationsJson ] ];
		POST: '/api/organisations' -> [ :req |
			self guarded: req do: [ self createOrganisation: (self jsonBodyOf: req) ] ];
		POST: '/api/organisations/<id>' -> [ :req |
			self guarded: req do: [ self updateOrganisation: (req at: #id) with: (self jsonBodyOf: req) ] ];
		POST: '/api/organisations/<id>/admins' -> [ :req |
			self guarded: req do: [ self addAdministrator: (self jsonBodyOf: req) to: (req at: #id) ] ];
		POST: '/api/users' -> [ :req |
			self guarded: req do: [ self createUserFrom: (self jsonBodyOf: req) ] ];
		POST: '/api/users/<login>' -> [ :req |
			self guarded: req do: [ self updateUser: (req at: #login) from: (self jsonBodyOf: req) ] ];
		POST: '/api/users/<login>/password' -> [ :req |
			self guarded: req do: [ self resetPasswordOf: (req at: #login) ] ];
		GET: '/api/sessions' -> [ :req | self guarded: req do: [ self sessionsJsonFor: req ] ];
		DELETE: '/api/sessions/<id>' -> [ :req |
			self guarded: req do: [ self revokeSession: (req at: #id) ] ];
		GET: '/' -> [ :req | self guarded: req response: [ self appResponse ] ];
		GET: '/domaines' -> [ :req | self guarded: req response: [ self appResponse ] ];
		GET: '/espace' -> [ :req | self guarded: req response: [ self appResponse ] ];
		GET: '/espace/modifier' -> [ :req | self guarded: req response: [ self appResponse ] ];
		"La page publique (sans compte) et ses pages ; son éditeur et les
		demandes reçues, pour l'administrateur de la plateforme."
		GET: '/a-propos' -> [ :req | self guarded: req response: [ self appResponse ] ];
		GET: '/aide' -> [ :req | self guarded: req response: [ self appResponse ] ];
		GET: '/confidentialite' -> [ :req | self guarded: req response: [ self appResponse ] ];
		GET: '/contact' -> [ :req | self guarded: req response: [ self appResponse ] ];
		GET: '/demande-de-compte' -> [ :req | self guarded: req response: [ self appResponse ] ];
		GET: '/site/modifier' -> [ :req | self guarded: req response: [ self appResponse ] ];
		GET: '/demandes' -> [ :req | self guarded: req response: [ self appResponse ] ];
		GET: '/api/public' -> [ :req | self guarded: req do: [ lock critical: [ self publicJson ] ] ];
		GET: '/api/public/images/<name>' -> [ :req |
			self guarded: req do: [ lock critical: [ self publicImageResponse: (req at: #name) ] ] ];
		POST: '/api/public/contact' -> [ :req |
			self guarded: req do: [ lock critical: [ self submitPublicRequest: (self jsonBodyOf: req) ] ] ];
		GET: '/api/public-site/draft' -> [ :req | self guarded: req do: [ lock critical: [ self publicSiteDraftJson ] ] ];
		POST: '/api/public-site/draft' -> [ :req |
			self guarded: req do: [ lock critical: [ self savePublicSiteDraft: (self jsonBodyOf: req) ] ] ];
		POST: '/api/public-site/preview' -> [ :req |
			self guarded: req do: [ lock critical: [ self publicSitePreview: (self jsonBodyOf: req) ] ] ];
		POST: '/api/public-site/publish' -> [ :req |
			self guarded: req do: [ lock critical: [ self publishPublicSite ] ] ];
		POST: '/api/public-site/images' -> [ :req |
			self guarded: req do: [ lock critical: [ self uploadPublicImage: (self jsonBodyOf: req) ] ] ];
		GET: '/api/requests' -> [ :req | self guarded: req do: [ lock critical: [ self requestsJson ] ] ];
		POST: '/api/requests/<id>/accept' -> [ :req |
			self guarded: req do: [ lock critical: [ self acceptRequest: (req at: #id) with: (self jsonBodyOf: req) ] ] ];
		POST: '/api/requests/<id>/refuse' -> [ :req |
			self guarded: req do: [ lock critical: [ self closeRequest: (req at: #id) status: 'refusee' ] ] ];
		POST: '/api/requests/<id>/done' -> [ :req |
			self guarded: req do: [ lock critical: [ self closeRequest: (req at: #id) status: 'traitee' ] ] ];
		"Le portail d'accueil : la version publiée pour chacun ; le brouillon,
		l'aperçu et la publication pour l'administrateur."
		GET: '/api/portal' -> [ :req | self guarded: req do: [ lock critical: [ self portalJson ] ] ];
		GET: '/api/portal/draft' -> [ :req | self guarded: req do: [ lock critical: [ self portalDraftJson ] ] ];
		POST: '/api/portal/draft' -> [ :req |
			self guarded: req do: [ lock critical: [ self savePortalDraft: (self jsonBodyOf: req) ] ] ];
		POST: '/api/portal/preview' -> [ :req |
			self guarded: req do: [ lock critical: [ self portalPreview: (self jsonBodyOf: req) ] ] ];
		POST: '/api/portal/publish' -> [ :req |
			self guarded: req do: [ lock critical: [ self publishPortal ] ] ];
		GET: '/dossiers/<id>' -> [ :req | self guarded: req response: [ self appResponse ] ];
		GET: '/dossiers/<id>/a4' -> [ :req | self guarded: req response: [ self appResponse ] ];
		GET: '/domaines/<model>' -> [ :req | self guarded: req response: [ self appResponse ] ];
		GET: '/domaines/<model>/modifier' -> [ :req | self guarded: req response: [ self appResponse ] ];
		GET: '/nouveau-domaine' -> [ :req | self guarded: req response: [ self appResponse ] ];
		GET: '/secteurs/<id>' -> [ :req | self guarded: req response: [ self appResponse ] ];
		GET: '/secteurs/<id>/ajouter' -> [ :req | self guarded: req response: [ self appResponse ] ];
		GET: '/secteurs/<id>/en-tete' -> [ :req | self guarded: req response: [ self appResponse ] ];
		GET: '/domaines/<model>/en-tete' -> [ :req | self guarded: req response: [ self appResponse ] ];
		GET: '/decouvrir' -> [ :req | self guarded: req response: [ self landingResponse ] ];
		GET: '/landing.js' -> [ :req | self guarded: req response: [ self landingScriptResponse ] ];
		GET: '/landing.css' -> [ :req | self guarded: req response: [ self landingStyleResponse ] ];
		GET: '/app.js' -> [ :req | self guarded: req response: [ self scriptResponse ] ];
		GET: '/app.css' -> [ :req | self guarded: req response: [ self styleResponse ] ];
		GET: '/i18n/en.json' -> [ :req | self guarded: req response: [ self englishResponse ] ];
		GET: '/robots.txt' -> [ :req | self guarded: req response: [ self robotsResponseFor: req ] ];
		GET: '/sitemap.xml' -> [ :req | self guarded: req response: [ self sitemapResponseFor: req ] ];
		"Dossiers"
		GET: '/api/dossiers' -> [ :req | self guarded: req do: [ lock critical: [ self dossiersJson ] ] ];
		GET: '/api/models' -> [ :req | self guarded: req do: [ lock critical: [ self modelsJson ] ] ];
		GET: '/api/models/<model>/definition' -> [ :req |
			self guarded: req do: [ lock critical: [ self definitionOf: (req at: #model) ] ] ];
		GET: '/api/models/<model>/letterhead' -> [ :req |
			self guarded: req do: [
				lock critical: [
					(req at: #resolved ifAbsent: [ nil ]) = '1'
						ifTrue: [ self printedLetterheadOf: (req at: #model) ]
						ifFalse: [ self letterheadJsonOf: (req at: #model) ] ] ] ];
		POST: '/api/models/<model>/sector' -> [ :req |
			self guarded: req do: [
				| body |
				body := self jsonBodyOf: req.
				lock critical: [ self move: (req at: #model) toSector: (body at: #sector ifAbsent: [ nil ]) ] ] ];
		GET: '/api/templates' -> [ :req | self guarded: req do: [ self templatesJson ] ];
		POST: '/api/templates' -> [ :req |
			self guarded: req do: [ lock critical: [ self saveAsTemplate: (self jsonBodyOf: req) ] ] ];
		DELETE: '/api/templates/<id>' -> [ :req |
			self guarded: req do: [ lock critical: [ self deleteTemplate: (req at: #id) ] ] ];
		GET: '/api/models/<model>/next' -> [ :req |
			self guarded: req do: [
				lock critical: [
					self ok
						at: #number put: (self nextNumberFor: (AXPLFramework for: (self newObjectFor: (req at: #model))) consume: false);
						yourself ] ] ];
		GET: '/api/sectors' -> [ :req | self guarded: req do: [ lock critical: [ self sectorsJson ] ] ];
		POST: '/api/sectors' -> [ :req |
			self guarded: req do: [
				| body |
				body := self jsonBodyOf: req.
				lock critical: [ self createSector: (body at: #title ifAbsent: [ nil ]) ] ] ];
		POST: '/api/sectors/<id>' -> [ :req |
			self guarded: req do: [
				| body |
				body := self jsonBodyOf: req.
				lock critical: [ self updateSector: (req at: #id) with: body ] ] ];
		POST: '/api/sectors/<id>/duplicate' -> [ :req |
			self guarded: req do: [
				| body |
				body := self jsonBodyOf: req.
				lock critical: [ self duplicateSector: (req at: #id) title: (body at: #title ifAbsent: [ nil ]) ] ] ];
		GET: '/api/sector-categories' -> [ :req | self guarded: req do: [ self sectorCategoriesJson ] ];
		DELETE: '/api/sectors/<id>' -> [ :req |
			self guarded: req do: [ lock critical: [ self deleteSector: (req at: #id) ] ] ];
		POST: '/api/sectors/<id>/documents' -> [ :req |
			self guarded: req do: [
				| body |
				body := self jsonBodyOf: req.
				lock critical: [ self addDocument: body toSector: (req at: #id) ] ] ];
		GET: '/api/sectors/<id>/letterhead' -> [ :req |
			self guarded: req do: [ lock critical: [ self sectorLetterheadJsonOf: (req at: #id) ] ] ];
		POST: '/api/sectors/<id>/letterhead' -> [ :req |
			self guarded: req do: [
				| body |
				body := self jsonBodyOf: req.
				lock critical: [ self saveSectorLetterhead: body of: (req at: #id) ] ] ];
		POST: '/api/models/<model>/letterhead' -> [ :req |
			self guarded: req do: [
				| body |
				body := self jsonBodyOf: req.
				lock critical: [ self saveLetterhead: body of: (req at: #model) ] ] ];
		GET: '/api/levels' -> [ :req |
			self guarded: req do: [ (AXPLFormBuilder levels collect: [ :each | each asString ]) asArray ] ];
		"Domaines décrits en données"
		POST: '/api/domains' -> [ :req |
			self guarded: req do: [
				| body |
				body := self jsonBodyOf: req.
				lock critical: [ self createDomain: body ] ] ];
		POST: '/api/domains/<id>' -> [ :req |
			self guarded: req do: [
				| body |
				body := self jsonBodyOf: req.
				lock critical: [ self updateDomain: (req at: #id) with: body ] ] ];
		POST: '/api/domains/<id>/check' -> [ :req |
			self guarded: req do: [
				| body |
				body := self jsonBodyOf: req.
				lock critical: [ self checkDomain: (req at: #id) with: body ] ] ];
		GET: '/api/compatibility' -> [ :req | self guarded: req do: [ AXPLCompatibility matrix ] ];
		"EX-08-07 : archiver un document, ou le rouvrir (archived: false)."
		POST: '/api/domains/<id>/archive' -> [ :req |
			self guarded: req do: [
				| body |
				body := self jsonBodyOf: req.
				lock critical: [ self archiveDomain: (req at: #id) with: body ] ] ];
		DELETE: '/api/domains/<id>' -> [ :req |
			self guarded: req do: [ lock critical: [ self deleteDomain: (req at: #id) ] ] ];
		"M15 : l'assistant propose et relève ; il n'enregistre rien."
		POST: '/api/assistant/propose' -> [ :req |
			self guarded: req do: [ self assistantProposal: (self jsonBodyOf: req) ] ];
		POST: '/api/assistant/review' -> [ :req |
			self guarded: req do: [ self assistantReview: (self jsonBodyOf: req) ] ];
		POST: '/api/dossiers' -> [ :req |
			self guarded: req do: [
				| body |
				body := self jsonBodyOf: req.
				lock critical: [
					self createDossier: (body at: #name) model: (body at: #model ifAbsent: [ nil ]) ] ] ];
		DELETE: '/api/dossiers/<id>' -> [ :req |
			self guarded: req do: [ lock critical: [ self deleteDossier: (req at: #id) ] ] ];
		GET: '/api/dossiers/<id>/form' -> [ :req |
			self guarded: req do: [
				self dossier: (req at: #id) do: [
					self refreshLinksOf: (req at: #id).
					(self
						formJsonFor: (req at: #level ifAbsent: [ 'simple' ]) asSymbol
						requiredOnly: (req at: #requiredOnly ifAbsent: [ 'false' ]) = 'true')
						at: #dossier put: (self dossierInfo: (req at: #id));
						at: #backlinks put: (self backlinksOf: (req at: #id));
						at: #workflow put: (self workflowJsonOf: (req at: #id));
						at: #notCarried put: (self notCarriedJsonIgnored: false);
						at: #upgrade put: (([ self workflows isLocked: (req at: #id) ] on: Error do: [ false ])
							ifTrue: [ nil ]
							ifFalse: [ self upgradeJson ]);
						yourself ] ] ];
		GET: '/api/settings' -> [ :req | self guarded: req do: [ self settings asJson ] ];
		POST: '/api/settings' -> [ :req |
			self guarded: req do: [ lock critical: [ self updateSettings: (self jsonBodyOf: req) ] ] ];
		GET: '/api/backup' -> [ :req | self guarded: req do: [ lock critical: [ self backupResponse ] ] ];
		POST: '/api/backup/restore' -> [ :req |
			self guarded: req do: [ lock critical: [ self restoreBackup: (self jsonBodyOf: req) ] ] ];
		GET: '/api/status' -> [ :req | self guarded: req do: [ lock critical: [ self statusJson ] ] ];
		GET: '/parametres' -> [ :req | self guarded: req response: [ self appResponse ] ];
		GET: '/api/search' -> [ :req |
			self guarded: req do: [ lock critical: [ self searchJson: (self searchFilterOf: req) ] ] ];
		GET: '/api/dashboard' -> [ :req | self guarded: req do: [ lock critical: [ self dashboardJson ] ] ];
		GET: '/api/models/<id>/table' -> [ :req |
			self guarded: req do: [ lock critical: [ self tableJsonOf: (req at: #id) ] ] ];
		GET: '/api/export.csv' -> [ :req |
			self guarded: req do: [ lock critical: [ self exportCsv: (self searchFilterOf: req) ] ] ];
		GET: '/tableau-de-bord' -> [ :req | self guarded: req response: [ self appResponse ] ];
		GET: '/recherche' -> [ :req | self guarded: req response: [ self appResponse ] ];
		GET: '/api/journal' -> [ :req | self guarded: req do: [ self journal query: (self journalFilterOf: req) ] ];
		GET: '/api/dossiers/<id>/journal' -> [ :req |
			self guarded: req do: [
				self dossier: (req at: #id) do: [
					self journal query: ((self journalFilterOf: req)
						at: #objectType put: 'dossier';
						at: #object put: (req at: #id);
						yourself) ] ] ];
		GET: '/api/domains/<id>/versions' -> [ :req |
			self guarded: req do: [ lock critical: [ self versionsJsonOf: (req at: #id) ] ] ];
		GET: '/api/domains/<id>/versions/<n>' -> [ :req |
			self guarded: req do: [ lock critical: [ self version: (req at: #n) of: (req at: #id) ] ] ];
		POST: '/api/domains/<id>/versions/<n>/restore' -> [ :req |
			self guarded: req do: [ lock critical: [ self restoreVersion: (req at: #n) of: (req at: #id) ] ] ];
		GET: '/journal' -> [ :req | self guarded: req response: [ self appResponse ] ];
		GET: '/domaines/<model>/versions' -> [ :req | self guarded: req response: [ self appResponse ] ];
		GET: '/api/dossiers/<id>/workflow' -> [ :req |
			self guarded: req do: [ self dossier: (req at: #id) do: [ self workflowJsonOf: (req at: #id) ] ] ];
		POST: '/api/dossiers/<id>/workflow' -> [ :req |
			self guarded: req do: [
				| body |
				body := self jsonBodyOf: req.
				self dossier: (req at: #id) do: [ self applyWorkflow: body to: (req at: #id) ] ] ];
		POST: '/api/dossiers/<id>/comments' -> [ :req |
			self guarded: req do: [
				| body |
				body := self jsonBodyOf: req.
				self dossier: (req at: #id) do: [ self comment: body on: (req at: #id) ] ] ];
		POST: '/api/dossiers/<id>/save' -> [ :req |
			self guarded: req do: [ self dossier: (req at: #id) do: [ self saveDossier: (req at: #id) ] ] ];
		POST: '/api/dossiers/<id>/save-as' -> [ :req |
			self guarded: req do: [
				self dossier: (req at: #id) do: [
					self saveDossier: (req at: #id) as: ((self jsonBodyOf: req) at: #name) ] ] ];
		GET: '/api/dossiers/<id>/migrations' -> [ :req |
			self guarded: req do: [ self dossier: (req at: #id) do: [ self migrationsJson ] ] ];
		POST: '/api/dossiers/<id>/assign' -> [ :req |
			self guarded: req do: [
				| body |
				body := self jsonBodyOf: req.
				self dossier: (req at: #id) do: [ self assignDossier: (req at: #id) with: body ] ] ];
		POST: '/api/dossiers/<id>/migrate' -> [ :req |
			self guarded: req do: [ self dossier: (req at: #id) do: [ self migrateDossier: (req at: #id) ] ] ];
		POST: '/api/dossiers/<id>/not-carried/<n>/ignore' -> [ :req |
			self guarded: req do: [ self dossier: (req at: #id) do: [ self ignoreNotCarried: (req at: #n) of: (req at: #id) ] ] ];
		POST: '/api/dossiers/<id>/reset' -> [ :req |
			self guarded: req do: [ self dossier: (req at: #id) change: [ self reset ] ] ];
		POST: '/api/dossiers/<id>/field' -> [ :req |
			self guarded: req do: [ self dossier: (req at: #id) change: [ self writeField: req ] ] ];
		POST: '/api/dossiers/<id>/psi/rename' -> [ :req |
			self guarded: req do: [ self dossier: (req at: #id) change: [ self psiTimed: [ self psiRename: req ] ] ] ];
		POST: '/api/dossiers/<id>/psi/set-level' -> [ :req |
			self guarded: req do: [ self dossier: (req at: #id) change: [ self psiTimed: [ self psiSetLevel: req ] ] ] ];
		POST: '/api/dossiers/<id>/psi/create-field' -> [ :req |
			self guarded: req do: [ self dossier: (req at: #id) change: [ self psiTimed: [ self psiCreateField: req ] ] ] ];
		POST: '/api/dossiers/<id>/psi/remove-field' -> [ :req |
			self guarded: req do: [ self dossier: (req at: #id) change: [ self psiTimed: [ self psiRemoveField: req ] ] ] ];
		POST: '/api/dossiers/<id>/psi/explain' -> [ :req |
			self guarded: req do: [ self dossier: (req at: #id) change: [ self psiTimed: [ self psiExplain: req ] ] ] ];
		POST: '/api/dossiers/<id>/psi/undo' -> [ :req |
			self guarded: req do: [ self dossier: (req at: #id) change: [ self psiTimed: [ self psiUndo ] ] ] ];
		GET: '/api/dossiers/<id>/file' -> [ :req |
			self guarded: req do: [
				self dossier: (req at: #id) do: [ self fileResponse: (req at: #label ifAbsent: [ nil ]) ] ] ];
		GET: '/api/currencies' -> [ :req | self guarded: req do: [ AXPLCurrency all ] ];
		GET: '/api/dossiers/<id>/psi/trace' -> [ :req |
			self guarded: req do: [ self dossier: (req at: #id) do: [ self traceJson ] ] ];
		"L'objet donné au démarrage, sans dossier"
		GET: '/form' -> [ :req |
			self guarded: req do: [
				self onDefault: [
					self
						formJsonFor: (req at: #level ifAbsent: [ 'simple' ]) asSymbol
						requiredOnly: (req at: #requiredOnly ifAbsent: [ 'false' ]) = 'true' ] ] ];
		POST: '/save' -> [ :req | self guarded: req do: [ self onDefault: [ self saveJson ] ] ];
		POST: '/reset' -> [ :req | self guarded: req do: [ self onDefault: [ self reset ] ] ];
		POST: '/field' -> [ :req | self guarded: req do: [ self onDefault: [ self writeField: req ] ] ];
		POST: '/psi/rename' -> [ :req | self guarded: req do: [ self onDefault: [ self psiTimed: [ self psiRename: req ] ] ] ];
		POST: '/psi/set-level' -> [ :req | self guarded: req do: [ self onDefault: [ self psiTimed: [ self psiSetLevel: req ] ] ] ];
		POST: '/psi/create-field' -> [ :req | self guarded: req do: [ self onDefault: [ self psiTimed: [ self psiCreateField: req ] ] ] ];
		POST: '/psi/remove-field' -> [ :req | self guarded: req do: [ self onDefault: [ self psiTimed: [ self psiRemoveField: req ] ] ] ];
		POST: '/psi/explain' -> [ :req | self guarded: req do: [ self onDefault: [ self psiTimed: [ self psiExplain: req ] ] ] ];
		POST: '/psi/undo' -> [ :req | self guarded: req do: [ self onDefault: [ self psiTimed: [ self psiUndo ] ] ] ];
		GET: '/psi/trace' -> [ :req | self guarded: req do: [ self onDefault: [ self traceJson ] ] ].
	"Comme tout serveur web en production : les réponses sont compressées
	(gzip) quand le navigateur l'accepte — le script et le style pèsent
	environ quatre fois moins (mesuré par Lighthouse : la page s'affiche
	plus tôt). C'est Zinc qui compresse ; ne jamais poser soi-même
	Content-Encoding: gzip sur une réponse (Zinc compresserait une seconde
	fois, et ce chemin échoue)."
	teapot server useGzipCompressionAndChunking: true.
	teapot start.
]

{ #category : 'accessing' }
AXPLWebServer >> debugMode [
	"Option du serveur Zinc sous-jacent. Faux par défaut : une erreur hors
	de safely: renvoie une réponse 500 au lieu d'ouvrir le débogueur Pharo
	et de laisser la requête bloquée. À activer (avant start:) seulement
	pour déboguer en local."
	^ debugMode ifNil: [ false ]
]

{ #category : 'accessing' }
AXPLWebServer >> debugMode: aBoolean [
	debugMode := aBoolean
]

{ #category : 'accessing' }
AXPLWebServer >> stop [
	teapot ifNotNil: [ teapot stop ].
	port ifNotNil: [
		(self class running at: port ifAbsent: [ nil ]) == self
			ifTrue: [ self class running removeKey: port ] ]
]

{ #category : 'accessing' }
AXPLWebServer >> targetObject: anObject [
	"L'objet servi par les routes sans dossier ; sa classe est aussi celle
	des nouveaux dossiers."
	framework := AXPLFramework for: anObject.
	defaultFramework := framework
]

{ #category : 'initialization' }
AXPLWebServer >> initialize [
	super initialize.
	dossiers := Dictionary new.
	unsaved := Set new.
	lock := Mutex new.
	accountsLock := Mutex new
]

{ #category : 'accessing' }
AXPLWebServer >> traceJson [
	"[t]"
	^ framework psiEngine traceLog collect: [ :assoc |
		Dictionary new
			at: #timestamp put: assoc key printString;
			at: #action put: assoc value;
			yourself ]
]

{ #category : 'private' }
AXPLWebServer >> writeField: aRequest [
	"Comme AXPLSpecVisitor : jamais d'écriture sans validation passée
	(isSatisfiedBy:) — et jamais sans coercion du type JSON reçu vers le
	type Pharo attendu par la description (voir coerceValue:for:)."
	| body desc value |
	body := self jsonBodyOf: aRequest.
	desc := framework metaContainer children
		detect: [ :d | d label = (body at: #label) ]
		ifNone: [ ^ Dictionary new at: #error put: 'Champ inconnu'; yourself ].
	"M13 : la valeur d'avant, pour le journal (jamais celle d'un mot de passe)."
	(desc isKindOf: SRPasswordDescription)
		ifTrue: [ self auditNote: #secret put: true ]
		ifFalse: [ self auditNote: #before put: (desc read: framework targetObject) ].
	(desc isKindOf: AXPLComputedDescription) ifTrue: [
		^ Dictionary new at: #error put: 'Ce champ est calculé : il ne se saisit pas.'; yourself ].
	(self dynamicSourceOf: desc label) ifNotNil: [ :reference |
		^ Dictionary new
			at: #error put: 'Ce champ suit la fiche citée par « ' , reference label , ' » : il se modifie sur elle.';
			yourself ].
	((desc propertyAt: #axplLocked ifAbsent: [ false ])
		and: [ (desc read: framework targetObject) ifNil: [ false ] ifNotNil: [ :current | current asString notEmpty ] ])
		ifTrue: [ ^ Dictionary new at: #error put: 'Ce champ ne se modifie plus une fois rempli.'; yourself ].
	"Une valeur qui ne se convertit pas (date, ligne de tableau) est
	refusée avec sa raison, comme une valeur que SimpleRene refuse."
	value := [ self coerceValue: (body at: #value) for: desc ]
		on: Error
		do: [ :err | ^ Dictionary new at: #error put: (self messageFor: err); yourself ].
	(desc validationMessageFor: value) ifNotNil: [ :message |
		"Le message de SimpleRene (requis, condition...) plutôt qu'un
		'Valeur invalide' générique : le frontend peut l'afficher tel quel."
		^ Dictionary new at: #error put: message asString; yourself ].
	(desc isKindOf: AXPLReferenceDescription) ifTrue: [ ^ self writeReference: value to: desc ].
	desc write: value to: framework targetObject.
	"#value : la valeur enregistrée, telle que la page doit l'afficher
	(identifiant remis au format, nom et taille d'un fichier envoyé)."
	^ self ok
		at: #updates put: self computedUpdates;
		at: #value put: ((desc acceptAXPLVisitor: (AXPLJsonVisitor on: framework targetObject level: AXPLFormBuilder levels first)) at: #value);
		yourself
]

{ #category : 'private' }
AXPLWebServer >> computedUpdates [
	"Après une saisie : la nouvelle valeur de chaque calcul et les lignes
	de chaque tableau (colonnes calculées comprises), pour que la page les
	mette à jour sans tout recharger."
	| updates target |
	updates := Dictionary new.
	target := framework targetObject.
	framework metaContainer children do: [ :each |
		(each isKindOf: AXPLComputedDescription) ifTrue: [
			updates at: each label put: (AXPLFormula jsonNumber: (each read: target)) ].
		(each isKindOf: AXPLTableDescription) ifTrue: [
			updates at: each label put: (each rowsJsonOf: target) ] ].
	^ updates
]

{ #category : 'page' }
AXPLWebServer class >> appPage [
	"L'application web AXΨL (GET /), même présentation que la fenêtre
	Pharo : niveau en trois boutons, « obligatoires seulement », sections,
	champs masqués et leur raison, « Pourquoi ? » aux trois niveaux,
	commandes Ψ, validation à chaque saisie. Une seule page sans
	dépendance externe ; elle ne parle qu'aux routes de ce serveur."
	^ '<!DOCTYPE html>
<html lang="fr">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>AXΨL Platform</title>
<meta name="description" content="AXΨL Platform : créez, gérez et personnalisez vos documents et applications métier sans programmer.">
<link rel="icon" href="data:image/svg+xml,%3Csvg xmlns=%22http://www.w3.org/2000/svg%22 viewBox=%220 0 32 32%22%3E%3Cdefs%3E%3ClinearGradient id=%22g%22 x1=%220%22 y1=%220%22 x2=%221%22 y2=%221%22%3E%3Cstop offset=%220%22 stop-color=%22%231f6fa8%22/%3E%3Cstop offset=%221%22 stop-color=%22%235bc0eb%22/%3E%3C/linearGradient%3E%3C/defs%3E%3Crect width=%2232%22 height=%2232%22 rx=%229%22 fill=%22url%28%23g%29%22/%3E%3Cpath d=%22M16 9.5v15M10.5 12.5v3.2a5.5 5.5 0 0 0 11 0v-3.2%22 fill=%22none%22 stroke=%22%23fff%22 stroke-width=%222.6%22 stroke-linecap=%22round%22/%3E%3Ccircle cx=%2225.5%22 cy=%226.5%22 r=%222.6%22 fill=%22%23f5b82e%22/%3E%3C/svg%3E">
<link rel="stylesheet" href="/app.css">
<script src="/app.js" defer></script>
</head>
<body class="is-app">
<header class="top"><div class="wrap">
<a class="logo" href="/"><svg class="logo-mark" viewBox="0 0 32 32" aria-hidden="true" focusable="false"><defs><linearGradient id="lgA" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#1f6fa8"/><stop offset=".6" stop-color="#3d9bd8"/><stop offset="1" stop-color="#5bc0eb"/></linearGradient></defs><rect width="32" height="32" rx="9" fill="url(#lgA)"/><circle cx="16" cy="17" r="10.5" fill="none" stroke="#fff" stroke-opacity=".35" stroke-width="1.6" stroke-dasharray="52 14" stroke-linecap="round"/><path d="M16 9.5v15M10.5 12.5v3.2a5.5 5.5 0 0 0 11 0v-3.2" fill="none" stroke="#fff" stroke-width="2.4" stroke-linecap="round"/><circle class="logo-beacon" cx="25.5" cy="6.5" r="2.6" fill="#f5b82e"/></svg><span class="logo-word">AX<span class="logo-psi">Ψ</span>L</span></a>
<span class="org-logo-box" id="orgLogo" hidden></span><span class="org-name" id="orgName" hidden></span>
<nav aria-label="Navigation publique" id="publicNav" hidden><a class="navlink" href="/#solutions" id="navSolutions">Solutions</a><a class="navlink" href="/#actualites" id="navNews">Actualités</a><a class="navlink" href="/contact" id="navContact">Contact</a></nav>
<nav aria-label="Navigation" id="mainNav"><a class="navlink" href="/espace" id="navHome"><svg class="nav-ic" viewBox="0 0 24 24" aria-hidden="true" focusable="false"><path d="M3 11 12 4l9 7M5 10v10h5v-6h4v6h5V10"/></svg>Mon espace</a><a class="navlink" href="/domaines" id="navDomaines"><svg class="nav-ic" viewBox="0 0 24 24" aria-hidden="true" focusable="false"><path d="M4 4h7v7H4zM13 4h7v7h-7zM4 13h7v7H4zM13 13h7v7h-7z"/></svg>Domaines</a><a class="navlink" href="/tableau-de-bord" id="navDashboard"><svg class="nav-ic" viewBox="0 0 24 24" aria-hidden="true" focusable="false"><path d="M5 20v-9M11 20V5M17 20v-6M3 20h18"/></svg>Tableau de bord</a><a class="navlink" href="/recherche" id="navSearch"><svg class="nav-ic" viewBox="0 0 24 24" aria-hidden="true" focusable="false"><path d="M11 18a7 7 0 1 0 0-14 7 7 0 0 0 0 14zM20 20l-4-4"/></svg>Recherche</a><div class="nav-group" id="navAdmin" role="group" aria-labelledby="navAdminTitle" hidden><p class="nav-title" id="navAdminTitle">Administration</p><a class="navlink" href="/utilisateurs" id="navUsers" hidden><svg class="nav-ic" viewBox="0 0 24 24" aria-hidden="true" focusable="false"><path d="M9 11a4 4 0 1 0 0-8 4 4 0 0 0 0 8zM2 21c0-3.9 3.1-7 7-7s7 3.1 7 7M16 3.5a4 4 0 0 1 0 7.5M18 14.5c2.4.8 4 3.1 4 6.5"/></svg><span class="nav-text">Utilisateurs</span></a><a class="navlink" href="/journal" id="navJournal" hidden><svg class="nav-ic" viewBox="0 0 24 24" aria-hidden="true" focusable="false"><path d="M6 3h12v18H6zM9 8h6M9 12h6M9 16h4"/></svg><span class="nav-text">Journal</span></a><a class="navlink" href="/parametres" id="navSettings" hidden><svg class="nav-ic" viewBox="0 0 24 24" aria-hidden="true" focusable="false"><path d="M12 15a3 3 0 1 0 0-6 3 3 0 0 0 0 6zM19 12l2-1-1-3-2.3.2-1.3-1.5.3-2.3-3-1-1 2h-2l-1-2-3 1 .3 2.3L6.7 7.7 4.4 7.5l-1 3 2 1v1l-2 1 1 3 2.3-.2 1.3 1.5-.3 2.3 3 1 1-2h2l1 2 3-1-.3-2.3 1.3-1.5 2.3.2 1-3-2-1z"/></svg><span class="nav-text">Paramètres</span></a><a class="navlink" href="/organisations" id="navOrganisations" hidden><svg class="nav-ic" viewBox="0 0 24 24" aria-hidden="true" focusable="false"><path d="M4 21V5l8-3v19M12 9h8v12M7 8h2M7 12h2M7 16h2M15 13h2M15 17h2M2 21h20"/></svg><span class="nav-text">Organisations</span></a><a class="navlink" href="/demandes" id="navRequests" hidden><svg class="nav-ic" viewBox="0 0 24 24" aria-hidden="true" focusable="false"><path d="M3 13l3-8h12l3 8v6H3zM3 13h5l1 3h6l1-3h5"/></svg><span class="nav-text">Demandes</span></a><a class="navlink" href="/site/modifier" id="navSite" hidden><svg class="nav-ic" viewBox="0 0 24 24" aria-hidden="true" focusable="false"><path d="M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM3 12h18M12 3c2.5 2.7 3.8 5.7 3.8 9s-1.3 6.3-3.8 9c-2.5-2.7-3.8-5.7-3.8-9S9.5 5.7 12 3z"/></svg><span class="nav-text">Page publique</span></a></div></nav>
<div class="grow"></div>
<button type="button" class="cmdk-btn" id="cmdkOpen" aria-keyshortcuts="Control+K Meta+K" hidden><svg viewBox="0 0 24 24" aria-hidden="true" focusable="false"><path d="M11 18a7 7 0 1 0 0-14 7 7 0 0 0 0 14zM20 20l-4-4"/></svg><span class="cmdk-lbl">Aller à…</span><kbd aria-hidden="true">Ctrl K</kbd></button>
<span class="hbreak" aria-hidden="true"></span>
<span id="langBox"><label class="sr-only" for="lang" id="langLabel">Langue</label>
<select class="theme" id="lang" data-noi18n>
<option value="fr" lang="fr">Français</option>
<option value="en" lang="en">English</option>
</select></span>
<label class="sr-only" for="theme" id="themeLabel">Thème</label>
<select class="theme" id="theme">
<option value="system">Système</option>
<option value="light">Clair</option>
<option value="dark">Sombre</option>
</select>
<a class="primary linkbtn" href="/connexion" id="navLogin" hidden>Se connecter</a>
<details class="usermenu" id="userMenu" hidden>
<summary><span class="avatar" id="meInitials" aria-hidden="true"></span><span class="me-name" id="meName"></span></summary>
<div class="menu">
<p class="me-role" id="meRole"></p>
<a href="/utilisateurs" id="menuUsers" hidden>Utilisateurs</a>
<a href="/journal" id="menuJournal" hidden>Journal</a>
<a href="/parametres" id="menuSettings" hidden>Paramètres</a>
<a href="/organisations" id="menuOrganisations" hidden>Organisations</a>
<a href="/demandes" id="menuRequests" hidden>Demandes</a>
<a href="/site/modifier" id="menuSite" hidden>Page publique</a>
<a href="/mot-de-passe" id="menuPassword">Changer le mot de passe</a>
<button type="button" id="logout">Se déconnecter</button>
</div>
</details>
</div></header>
<div class="busy" id="busy" aria-hidden="true" hidden></div>
<div class="offline" id="offline" role="alert" hidden><div class="wrap">
<span><strong>Pharo ne répond pas.</strong> Vos saisies sont gardées et seront envoyées dès que la connexion revient.</span>
<button type="button" class="ghost small" id="retry">Réessayer</button>
</div></div>

<main class="wrap auth" id="authView" aria-label="Connexion" hidden></main>
<main class="wrap" id="usersView" aria-label="Utilisateurs" hidden></main>
<main class="wrap" id="journalView" aria-label="Journal" hidden></main>
<main class="wrap" id="dashboardView" aria-label="Tableau de bord" hidden></main>
<main class="public" id="publicView" aria-label="Accueil" hidden></main>
<main class="wrap" id="siteEditView" aria-label="Modifier la page publique" hidden></main>
<main class="wrap" id="requestsView" aria-label="Demandes" hidden></main>
<main class="wrap" id="portalView" aria-label="Mon espace" hidden></main>
<main class="wrap" id="portalEditView" aria-label="Modifier l’accueil" hidden></main>
<main class="wrap" id="searchView" aria-label="Recherche" hidden></main>
<main class="wrap" id="settingsView" aria-label="Paramètres" hidden></main>
<main class="wrap" id="organisationsView" aria-label="Organisations" hidden></main>
<main class="wrap" id="versionsView" aria-label="Versions du document" hidden></main>

<main class="wrap" id="homeView" aria-label="Domaines et dossiers" hidden>
<div class="crumb" id="homeCrumb" hidden><a href="/domaines">Domaines</a> <span aria-hidden="true">/</span> <span id="homeCrumbSectorWrap" hidden><a href="/" id="homeCrumbSector"></a> <span aria-hidden="true">/</span></span> <span id="homeCrumbName"></span></div>
<div class="head">
<div class="grow head-title">
<h1 id="homeTitle">Domaines métier</h1>
<p class="sub" id="homeCount">Chargement…</p>
</div>
<div class="head-actions">
<span id="domainActions" class="head-actions" hidden></span>
<button type="button" class="primary" id="newDossier" hidden>Nouveau dossier</button>
</div>
</div>
<p class="sector-note" id="domainArchived" role="note" hidden>Document archivé : ses dossiers se lisent, suivent leur circuit et s’exportent, mais on n’y crée plus de dossiers et sa description ne change plus. Pour le rouvrir : « Plus d’actions », « Désarchiver le document ».</p>
<div class="seg viewseg" role="group" aria-label="Affichage des dossiers" id="dossierViews" hidden><button type="button" data-view="liste" aria-pressed="true">Liste</button><button type="button" data-view="tableau" aria-pressed="false">Tableau</button><button type="button" data-view="colonnes" aria-pressed="false">Colonnes</button></div>
<div id="dossierList"><div class="skeleton short" aria-hidden="true"></div></div>
</main>

<main class="wrap" id="editorView" aria-labelledby="editorTitle" hidden>
<div class="crumb"><a href="/domaines">Domaines</a> <span aria-hidden="true">/</span> <span id="editorCrumb">Nouveau domaine</span></div>
<div class="head">
<div class="grow head-title">
<h1 id="editorTitle">Nouveau domaine</h1>
<p class="sub" id="editorSub">Décrivez ses champs : les dossiers, les niveaux, l’aperçu A4 et Ψ suivent sans écrire de code.</p>
</div>
</div>
<div class="err-summary" id="editorErrors" role="alert" tabindex="-1" hidden></div>
<form id="editorForm" novalidate>
<section class="card ed-card" aria-labelledby="edDomainHead"><header><h2 id="edDomainHead">Le document</h2></header>
<div class="ed-body">
<div class="ed-fld"><label for="edTitle">Nom du document</label>
<p class="hint" id="edTitleHint">Par exemple : Facture, Inscription, Contrat de location.</p>
<input class="in" type="text" id="edTitle" maxlength="80" autocomplete="off" aria-describedby="edTitleHint"></div>
</div></section>
<section class="card ed-card" aria-labelledby="edAssistHead"><header><h2 id="edAssistHead">Assistant</h2></header>
<div class="ed-body ed-wide">
<div class="ed-fld"><label for="edAssistText">Décrivez le formulaire en quelques mots</label>
<p class="hint" id="edAssistHint">Par exemple : Inscription au club : nom, prénom, date de naissance, téléphone, langues parlées, signature. L’assistant propose ; rien n’est enregistré sans votre approbation.</p>
<textarea class="in" rows="3" id="edAssistText" maxlength="2000" aria-describedby="edAssistHint"></textarea></div>
<div class="ed-assist-actions"><button type="button" class="ghost" id="edAssistGo">Proposer un formulaire</button>
<button type="button" class="ghost" id="edReview">Vérifier la cohérence</button></div>
<div id="edAssistOut" class="ed-assist-out" aria-live="polite" tabindex="-1"></div>
</div></section>
<section class="card ed-card" aria-labelledby="edPaletteHead"><header><h2 id="edPaletteHead">Composants</h2></header>
<div class="ed-body ed-wide">
<p class="hint">Cliquez sur un type pour ajouter le champ à la fin, ou glissez-le à l’endroit voulu parmi les champs.</p>
<ul class="ed-palette" id="edPalette"></ul>
</div></section>
<div class="ed-fields" id="edFields"></div>
<datalist id="edSections"></datalist>
<button type="button" class="ghost ed-add" id="edAdd">+ Ajouter un champ</button>
<section class="card ed-card" aria-labelledby="edSectionsHead"><header><h2 id="edSectionsHead">Sections</h2></header>
<div class="ed-body ed-wide">
<p class="hint">Renommer une section renomme celle de tous ses champs ; une section masquée n’est ni affichée ni vérifiée.</p>
<div id="edSectionList"></div>
</div></section>
<section class="card ed-card" aria-labelledby="edPreviewHead" tabindex="0"><header><h2 id="edPreviewHead">Aperçu du formulaire</h2></header>
<div class="ed-body ed-wide ed-preview" id="edPreview"></div></section>
<section class="card ed-card" aria-labelledby="edChecksHead"><header><h2 id="edChecksHead">Contrôles de cohérence</h2></header>
<div class="ed-body">
<p class="hint">Comparer deux champs (dates, nombres, montants, calculs) à l’enregistrement du dossier.</p>
<div id="edChecks"></div>
<button type="button" class="ghost small" id="edAddCheck">+ Ajouter un contrôle</button>
</div></section>
<section class="card ed-card" id="edNoteBox" aria-labelledby="edNoteHead" hidden><header><h2 id="edNoteHead">Nouvelle version</h2></header>
<div class="ed-body">
<p class="hint" id="edVersionHint">Enregistrer publie une nouvelle version du document. Les dossiers en brouillon y passent ; les dossiers soumis, validés ou archivés gardent la leur.</p>
<div class="ed-fld"><label for="edNote">Note de version <span class="opt">(facultatif)</span></label><input class="in" type="text" id="edNote" maxlength="500" autocomplete="off"></div>
</div></section>
</form>
</main>

<main class="wrap" id="letterheadView" aria-labelledby="lhTitle" hidden>
<div class="crumb"><a href="/domaines">Domaines</a> <span aria-hidden="true">/</span> <span id="lhCrumbSectorWrap" hidden><a href="/" id="lhCrumbSector"></a> <span aria-hidden="true">/</span></span> <a href="/" id="lhCrumbDomain">…</a> <span aria-hidden="true" id="lhCrumbSep">/</span> <span>En-tête et logo</span></div>
<div class="head">
<div class="grow head-title">
<h1 id="lhTitle">En-tête et logo</h1>
<p class="sub" id="lhSub">Imprimé en haut de l’aperçu A4 de chaque dossier, à la place du titre.</p>
</div>
</div>
<div class="err-summary" id="lhErrors" role="alert" tabindex="-1" hidden></div>
<div class="lh-layout">
<form id="lhForm" class="card lh-form" novalidate>
<div class="ed-fld">
<p class="lbl" id="lhLogoLabel">Logo</p>
<div class="lh-logo">
<div class="lh-logo-box" id="lhLogoBox"></div>
<div class="lh-logo-actions">
<button type="button" class="ghost" id="lhPick" aria-describedby="lhLogoHint">Choisir une image…</button>
<button type="button" class="ghost" id="lhRemove">Retirer le logo</button>
<input type="file" id="lhFile" accept="image/png,image/jpeg,image/webp,image/gif,image/svg+xml" aria-labelledby="lhLogoLabel" hidden>
</div>
</div>
<p class="hint" id="lhLogoHint">PNG, JPEG, WebP ou SVG. Une grande image est réduite automatiquement.</p>
</div>
<div class="lh-sides">
<fieldset class="lh-pos">
<legend>Place du logo</legend>
<label class="check"><input type="radio" name="lhLogoPos" value="gauche" id="lhLogoLeft">À gauche</label>
<label class="check"><input type="radio" name="lhLogoPos" value="droite" id="lhLogoRight">À droite</label>
</fieldset>
<fieldset class="lh-pos">
<legend>Place des informations</legend>
<label class="check"><input type="radio" name="lhInfoPos" value="gauche" id="lhInfoLeft">À gauche</label>
<label class="check"><input type="radio" name="lhInfoPos" value="droite" id="lhInfoRight">À droite</label>
</fieldset>
</div>
<div class="ed-fld"><label for="lhName">Nom de l’organisation</label>
<input class="in" type="text" id="lhName" maxlength="120" autocomplete="organization"></div>
<div class="ed-fld"><label for="lhLines">Informations</label>
<p class="hint" id="lhLinesHint">Une par ligne, par exemple « NIF : 4000 123 456 », « STAT : 62011 11 2020 0 00123 », « Tél. : 034 00 000 00 », l’adresse, le courriel.</p>
<textarea class="in" id="lhLines" rows="7" aria-describedby="lhLinesHint"></textarea></div>
<div class="ed-fld"><label for="lhFooter">Pied de page</label>
<p class="hint" id="lhFooterHint">Imprimé en bas de chaque page : mentions légales, RIB, adresse… (3 lignes au plus).</p>
<textarea class="in" id="lhFooter" rows="3" maxlength="300" aria-describedby="lhFooterHint"></textarea></div>
<fieldset class="lh-layout-box" id="lhLayoutBox" hidden>
<legend>Mise en page de l’impression</legend>
<p class="hint">Propre à ce document : le modèle d’impression est distinct du formulaire de saisie.</p>
<div class="ed-fld"><label for="lhPrintTitle">Titre imprimé</label>
<input class="in" type="text" id="lhPrintTitle" maxlength="80" autocomplete="off" aria-describedby="lhPrintTitleHint">
<p class="hint below" id="lhPrintTitleHint">Par exemple « FACTURE » ou « BON DE COMMANDE ». Vide : le nom du document.</p></div>
<label class="check"><input type="checkbox" id="lhHideEmpty">Ne pas imprimer les champs vides</label>
<div class="ed-fld"><label for="lhSignatures">Cases de signature</label>
<p class="hint" id="lhSigHint">Une par ligne (4 au plus), par exemple « Le client », « Le comptable ». Vide : les deux cases habituelles.</p>
<textarea class="in" id="lhSignatures" rows="3" aria-describedby="lhSigHint"></textarea></div>
<fieldset class="lh-excl"><legend>Champs imprimés</legend><div class="lh-excl-list" id="lhExcluded"></div></fieldset>
</fieldset>
</form>
<section class="lh-preview" aria-labelledby="lhPrevTitle">
<h2 class="over" id="lhPrevTitle">Aperçu du haut de la feuille</h2>
<div class="lh-paper" id="lhPaper"></div>
</section>
</div>
</main>

<main class="wrap" id="formView" aria-label="Formulaire du dossier" hidden>
<div class="crumb"><a href="/domaines">Domaines</a> <span aria-hidden="true">/</span> <span id="crumbSectorWrap" hidden><a href="/" id="crumbSector"></a> <span aria-hidden="true">/</span></span> <a href="/" id="crumbDomain">…</a> <span aria-hidden="true">/</span> <span id="crumbName"></span>
<span class="dossier" id="dossierState" hidden><span class="dot" aria-hidden="true"></span><span id="dossierText"></span></span></div>
<div id="formLoading" aria-hidden="true"><div class="skeleton head-skel"></div><div class="skeleton"></div><div class="skeleton"></div></div>
<div id="formContent" hidden>
<div class="head">
<div class="grow head-title with-ic">
<span class="doc-ic" aria-hidden="true"><svg viewBox="0 0 24 24" focusable="false"><path d="M14 3H7a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2V8zM14 3v5h5M9 13h6M9 17h4"/></svg></span>
<h1 id="title">Formulaire</h1>
<p class="sub" id="count">Chargement…</p>
<p class="fill" id="fillState" hidden><svg class="ring" viewBox="0 0 36 36" aria-hidden="true" focusable="false"><circle class="ring-bg" cx="18" cy="18" r="15"/><circle class="ring-fg" id="fillRing" cx="18" cy="18" r="15" pathLength="100" stroke-dasharray="0 100"/></svg><span id="fillText"></span></p>
<p class="sub backlinks" id="backlinks" hidden></p>
<p class="readonly-note" id="readOnlyNote" hidden></p>
</div>
<div class="ctl">
<div class="seg" role="group" aria-label="Votre niveau" id="levels"></div>
<div class="ctl-row">
<label class="switch"><input type="checkbox" role="switch" id="requiredOnly">Seulement les champs obligatoires</label>
<label class="pick">Affichage <select class="theme" id="display"><option value="">Selon le niveau</option><option value="page">Une page</option><option value="etapes">Étapes</option><option value="question">Une question</option></select></label>
</div>
</div>
</div>
<section class="flow" id="flowBox" aria-labelledby="flowTitle" hidden>
<div class="flow-head"><h2 class="flow-title" id="flowTitle">Circuit</h2><span id="flowStatus"></span><span class="flow-who" id="flowWho"></span></div>
<p class="flow-version" id="flowVersion" hidden></p>
<ol class="flow-line" id="flowLine" aria-label="Étapes du circuit"></ol>
<div class="flow-actions" id="flowActions"></div>
<details class="flow-history" id="flowHistory"><summary id="flowHistorySum">Historique</summary>
<ol class="flow-events" id="flowEvents"></ol>
<form class="flow-comment" id="flowComment" novalidate>
<label for="flowText">Ajouter un commentaire</label>
<textarea class="in" id="flowText" name="flowText" rows="2" maxlength="2000"></textarea>
<p class="merr" id="flowCommentErr" role="alert"></p>
<button type="submit" class="ghost">Commenter</button>
</form>
</details>
<details class="flow-history" id="dossierJournal"><summary>Journal du dossier : saisies et actions</summary>
<ol class="jlist compact" id="dossierJournalList"></ol>
</details>
</section>
<section class="flow upgrade" id="upgradeBox" aria-labelledby="upgradeTitle" hidden>
<h2 class="flow-title" id="upgradeTitle">Nouvelle version du modèle</h2>
<p class="nc-hint" id="upgradeText"></p>
<ul class="upgrade-list" id="upgradeList"></ul>
<div class="nc-acts"><button type="button" class="primary" id="upgradeGo"></button></div>
</section>
<section class="flow nc" id="ncBox" aria-labelledby="ncTitle" hidden>
<h2 class="flow-title" id="ncTitle">Valeurs non reprises</h2>
<p class="nc-hint">Ces valeurs n’ont pas trouvé leur place dans la version actuelle du document. Elles restent gardées dans le dossier : recopiez-les dans un autre champ, ou ignorez-les.</p>
<ul class="nc-list" id="ncList"></ul>
</section>
<div class="body" id="formBody">
<nav class="toc" id="toc" aria-label="Sommaire du formulaire" hidden></nav>
<div class="sections" id="sections"></div>
<aside class="side" aria-label="Explication du champ" id="side"></aside>
</div>
</div>
</main>

<main class="wrap" id="a4View" aria-label="Aperçu A4" hidden>
<div class="crumb a4-noprint"><a href="/domaines">Domaines</a> <span aria-hidden="true">/</span> <a href="/" id="a4CrumbDomain">…</a> <span aria-hidden="true">/</span> <a href="/" id="a4CrumbDossier">…</a> <span aria-hidden="true">/</span> <span>Aperçu A4</span></div>
<section class="a4-tools a4-noprint" aria-label="Options de l’aperçu">
<div class="seg" role="group" aria-label="Niveau imprimé" id="a4Levels"></div>
<div class="a4-opts">
<label class="switch"><input type="checkbox" id="a4Blank">Vierge, à remplir à la main</label>
<label class="switch"><input type="checkbox" id="a4Trace">Avec la trace Ψ en annexe</label>
<label class="switch"><input type="checkbox" id="a4Sign">Zone de signature</label>
</div>
<div class="a4-actions">
<a class="ghost linkbtn" id="a4Back" href="/">Retour au dossier</a>
<button type="button" class="primary" id="a4Print">Imprimer / Enregistrer en PDF</button>
</div>
<p class="a4-hint">Pour obtenir un PDF, choisissez « Enregistrer au format PDF » comme imprimante.</p>
</section>
<div class="paper" id="paper"><div class="skeleton" aria-hidden="true"></div></div>
</main>

<div class="bar" id="bar" hidden><div class="wrap">
<p class="status" id="status" role="status"></p>
<button type="button" class="ghost bar-ic" id="reset"><svg class="bi" viewBox="0 0 24 24" aria-hidden="true" focusable="false"><path d="M4 12a8 8 0 1 0 2.4-5.7M4 4v5h5"/></svg><span class="bl">Réinitialiser</span></button>
<a class="ghost linkbtn" id="a4Link" href="#">Aperçu A4</a>
<button type="button" class="ghost bar-ic" id="saveAs"><svg class="bi" viewBox="0 0 24 24" aria-hidden="true" focusable="false"><path d="M9 9h11v11H9zM5 15H4V4h11v1"/></svg><span class="bl">Enregistrer sous…</span></button>
<button type="button" class="primary" id="save">Enregistrer</button>
</div></div>
<div class="bar" id="editorBar" hidden><div class="wrap">
<p class="status" id="editorStatus" role="status"></p>
<a class="ghost linkbtn" id="editorCancel" href="/">Annuler</a>
<button type="submit" form="editorForm" class="primary" id="editorSave">Enregistrer le document</button>
</div></div>
<div class="bar" id="lhBar" hidden><div class="wrap">
<p class="status" id="lhStatus" role="status"></p>
<a class="ghost linkbtn" id="lhBack" href="/">Retour au domaine</a>
<button type="submit" form="lhForm" class="primary" id="lhSave">Enregistrer l’en-tête</button>
</div></div>
<div class="toast" id="toast" role="alert" hidden></div>
<p class="live-note" id="liveNote" role="status" hidden></p>
<dialog class="modal" id="modal" aria-labelledby="modal-title"></dialog>
<dialog class="cmdk" id="cmdk" aria-label="Aller à une page, un dossier ou une action">
<div class="cmdk-in"><svg viewBox="0 0 24 24" aria-hidden="true" focusable="false"><path d="M11 18a7 7 0 1 0 0-14 7 7 0 0 0 0 14zM20 20l-4-4"/></svg>
<input id="cmdkInput" type="text" role="combobox" aria-expanded="true" aria-controls="cmdkList" aria-autocomplete="list" autocomplete="off" spellcheck="false" aria-label="Page, dossier ou action" placeholder="Page, dossier ou action…">
<button type="button" class="cmdk-esc" id="cmdkClose">Échap</button></div>
<!-- [html-validate-disable-next prefer-native-element -- les résultats d''une palette de commandes : le motif « listbox » de l''ARIA, pas un select] --><div class="cmdk-list" id="cmdkList" role="listbox" aria-label="Résultats"></div>
<p class="cmdk-foot" aria-hidden="true"><span><kbd>↑</kbd> <kbd>↓</kbd> pour choisir</span><span><kbd>↵</kbd> pour ouvrir</span><span><kbd>Échap</kbd> pour fermer</span></p>
</dialog>

</body>
</html>
'
]

{ #category : 'page' }
AXPLWebServer class >> appScript [
	"Le JavaScript de l'application web (GET /app.js). Source : web/app.js (npm run sync)."
	^ '(function () {
  "use strict";
  /* Langue de l''interface. Le français est écrit dans le code ; en anglais,
     chaque texte affiché (pages, menus, boutons, messages du serveur) est
     traduit à la volée d''après web/i18n/en.json, servi par Pharo
     (GET /i18n/en.json). Une phrase variable y est un modèle :
     « Compte « {} » créé. » → "Account “{}” created.". Le choix est gardé avec
     le compte de la personne connectée (et dans le navigateur). */
  var LANGUAGES = ["fr", "en"];
  // La version des fichiers de l''application (donnée par Pharo dans l''adresse
  // du script) : le dictionnaire de cette version se garde en cache.
  var ASSET_V = "";
  try { ASSET_V = new URL(document.currentScript.src).searchParams.get("v") || ""; } catch { ASSET_V = ""; }
  var lang = "fr";
  try { lang = localStorage.getItem("axpl-lang") === "en" ? "en" : "fr"; } catch { lang = "fr"; }
  document.documentElement.lang = lang;
  var I18N = null, I18N_TPL = [], i18nCache = new Map(), i18nSeen = new WeakMap();
  var I18N_ATTRS = ["aria-label", "title", "placeholder", "alt"];
  var I18N_SKIP = { SCRIPT: 1, STYLE: 1, TEXTAREA: 1, CODE: 1, PRE: 1 };
  function reEscape(s) { return s.replace(/[.*+?^${}()|[\]\\]/g, "\\$&"); }
  function i18nFill(en, groups) {
    var k = 0;
    return en.replace(/\{(\d?)\}/g, function (all, n) { var g = groups[n ? Number(n) - 1 : k++]; return g == null ? "" : g; });
  }
  function i18nCore(t, depth) {
    if (Object.prototype.hasOwnProperty.call(I18N, t)) { return I18N[t]; }
    if (depth > 2) { return t; }
    for (var i = 0; i < I18N_TPL.length; i++) {
      var p = I18N_TPL[i];
      if (p.pre && t.lastIndexOf(p.pre, 0) !== 0) { continue; }
      if (p.suf && t.slice(-p.suf.length) !== p.suf) { continue; }
      if (p.mid && t.indexOf(p.mid) < 0) { continue; }
      var m = p.re.exec(t);
      if (m) { return i18nFill(p.en, m.slice(1).map(function (g) { return i18nCore(g, depth + 1); })); }
    }
    // Plusieurs phrases : chacune à part.
    var parts = t.split(/(?<=[.!?…])\s+(?=[A-ZÀ-ÝÉ«(])/);
    if (parts.length > 1) {
      var out = parts.map(function (s) { return i18nCore(s, depth + 1); });
      if (out.join(" ") !== t) { return out.join(" "); }
    }
    // Des morceaux séparés par « · » (« 6 champs · 9 dossiers ») : chacun à part.
    var bits = t.split(" · ");
    if (bits.length > 1) {
      var each = bits.map(function (s) { return i18nCore(s, depth + 1); });
      if (each.join(" · ") !== t) { return each.join(" · "); }
    }
    // Une ponctuation en tête (« — visible à partir du niveau Expert » après le
    // nom en gras des champs masqués, « (facultatif) », « . Vous pouvez citer : »
    // entre deux exemples) : le reste se traduit seul, comme l''extracteur l''a noté.
    var lead = /^([—–·:,;.(-]+\s*)(.+)$/.exec(t);
    if (lead) {
      var rest = i18nCore(lead[2], depth + 1);
      if (rest !== lead[2]) { return lead[1] + rest; }
    }
    // Une ponctuation de fin (« Domaine : », « 2 fiches de Client : », « Titre * ») :
    // le texte avant elle se traduit seul ; en anglais, pas d''espace avant « : ? ! ».
    var end = /^(.*?)(\s*[:*…?!.]+)$/.exec(t);
    if (end && end[1]) {
      var head = i18nCore(end[1], depth + 1);
      // (« Document : » : le même mot en anglais, mais connu du dictionnaire.)
      if (head !== end[1] || Object.prototype.hasOwnProperty.call(I18N, end[1])) { return head + end[2].replace(/^\s+(?=[:?!])/, ""); }
    }
    return t;
  }
  // Le texte traduit (ou tel quel), en gardant les espaces autour.
  function tr(s) {
    if (!I18N || !s || !/\p{L}/u.test(s)) { return s; }
    var t = s.replace(/\s+/g, " ").trim();
    var hit = i18nCache.get(t);
    if (hit === undefined) { hit = i18nCore(t, 0); i18nCache.set(t, hit); }
    if (hit === t) { return s; }
    return /^\s*/.exec(s)[0] + hit + /\s*$/.exec(s)[0];
  }
  /* Chaque texte traduit garde son original français : revenir au français
     le remet sur place, sans recharger la page (et l''anglais se réapplique
     de même, le dictionnaire une fois chargé). */
  var i18nOrig = new WeakMap(), i18nAttrOrig = new WeakMap();
  function i18nText(node) {
    var v = node.nodeValue;
    if (i18nSeen.get(node) === v) { return; }
    var r = tr(v);
    i18nSeen.set(node, r);
    if (r !== v) { i18nOrig.set(node, v); node.nodeValue = r; }
  }
  function i18nAttrs(el) {
    I18N_ATTRS.forEach(function (a) {
      var v = el.getAttribute(a);
      if (v) {
        var r = tr(v);
        if (r !== v) {
          var o = i18nAttrOrig.get(el) || {};
          o[a] = [v, r];
          i18nAttrOrig.set(el, o);
          el.setAttribute(a, r);
        }
      }
    });
  }
  function i18nTree(root) {
    if (!I18N || !root) { return; }
    if (root.nodeType === 3) {
      var p = root.parentElement;
      if (p && !I18N_SKIP[p.nodeName] && !p.closest("[data-noi18n]")) { i18nText(root); }
      return;
    }
    if (root.nodeType !== 1 || I18N_SKIP[root.nodeName] || root.closest("[data-noi18n]")) { return; }
    i18nAttrs(root);
    var walker = document.createTreeWalker(root, NodeFilter.SHOW_ELEMENT | NodeFilter.SHOW_TEXT, {
      acceptNode: function (n) {
        if (n.nodeType === 1) { return I18N_SKIP[n.nodeName] || n.hasAttribute("data-noi18n") ? NodeFilter.FILTER_REJECT : NodeFilter.FILTER_ACCEPT; }
        return NodeFilter.FILTER_ACCEPT;
      }
    });
    for (var n = walker.nextNode(); n; n = walker.nextNode()) {
      if (n.nodeType === 3) { i18nText(n); } else { i18nAttrs(n); }
    }
  }
  // Le dictionnaire anglais, chargé une fois (à l''avance si possible).
  var i18nDict = null, i18nLoading = null, i18nObserving = false, i18nTitleOrig = null;
  function i18nLoad() {
    if (i18nDict) { return Promise.resolve(i18nDict); }
    if (!i18nLoading) {
      i18nLoading = fetch("/i18n/en.json" + (ASSET_V ? "?v=" + encodeURIComponent(ASSET_V) : "")).then(function (r) { return r.json(); }).then(function (dict) {
        var built = {};
        Object.keys(dict).forEach(function (key) {
          // {} : un texte (traduit à son tour) ; {#} : un nombre (« {#} champs » : « 6 champs »).
          var en = dict[key].replace(/\{#\}/g, "{}"), fr = key.replace(/\{\d\}/g, "{}");
          if (!/\{#?\}/.test(fr)) { built[fr] = en; return; }
          var holes = fr.match(/\{#?\}/g), pieces = fr.split(/\{#?\}/);
          var longest = pieces.slice(1, -1).reduce(function (a, b) { return b.length > a.length ? b : a; }, "");
          var re = pieces.map(reEscape).reduce(function (acc, piece, i) {
            return acc + (holes[i - 1] === "{#}" ? "(\\d[\\d\\s\\u00a0\\u202f]*)" : "(.+?)") + piece;
          });
          I18N_TPL.push({ re: new RegExp("^" + re + "$"), en: en, pre: pieces[0], suf: pieces[pieces.length - 1], mid: longest,
            weight: fr.replace(/\{#?\}/g, "").length });
        });
        I18N_TPL.sort(function (a, b) { return b.weight - a.weight; });
        i18nDict = built;
        return built;
      });
      i18nLoading.catch(function () { i18nLoading = null; });
    }
    return i18nLoading;
  }
  function i18nTitle() {
    var t = tr(document.title);
    if (t !== document.title) { i18nTitleOrig = [document.title, t]; document.title = t; }
  }
  // L''anglais : toute la page traduite, puis chaque texte ajouté ou changé.
  function i18nOn() {
    I18N = i18nDict;
    i18nTree(document.body);
    i18nTitle();
    if (i18nObserving) { return; }
    i18nObserving = true;
    new MutationObserver(function (list) {
      if (!I18N) { return; }
      list.forEach(function (m) {
        if (m.type === "childList") { m.addedNodes.forEach(i18nTree); }
        else if (m.type === "characterData") { i18nTree(m.target); }
        else if (m.target.nodeType === 1 && !m.target.closest("[data-noi18n]")) { i18nAttrs(m.target); }
      });
    }).observe(document.body, { subtree: true, childList: true, characterData: true, attributes: true, attributeFilter: I18N_ATTRS });
    new MutationObserver(function () { if (I18N) { i18nTitle(); } })
      .observe(document.querySelector("title"), { childList: true, characterData: true, subtree: true });
  }
  // Le français : chaque texte retrouve son original, là où il est.
  function i18nOff() {
    I18N = null;
    var walker = document.createTreeWalker(document.body, NodeFilter.SHOW_ELEMENT | NodeFilter.SHOW_TEXT);
    for (var n = walker.nextNode(); n; n = walker.nextNode()) {
      if (n.nodeType === 3) {
        var o = i18nOrig.get(n);
        if (o !== undefined && i18nSeen.get(n) === n.nodeValue) { n.nodeValue = o; }
        i18nOrig.delete(n);
        i18nSeen.delete(n);
      } else {
        var attrs = i18nAttrOrig.get(n);
        if (attrs) {
          Object.keys(attrs).forEach(function (a) { if (n.getAttribute(a) === attrs[a][1]) { n.setAttribute(a, attrs[a][0]); } });
          i18nAttrOrig.delete(n);
        }
      }
    }
    if (i18nTitleOrig && document.title === i18nTitleOrig[1]) { document.title = i18nTitleOrig[0]; }
    i18nTitleOrig = null;
  }
  function i18nReady() { document.documentElement.classList.remove("i18n-wait"); }
  if (lang === "en") {
    document.documentElement.classList.add("i18n-wait");
    setTimeout(i18nReady, 3000);
    i18nLoad().then(function () { if (lang === "en") { i18nOn(); } i18nReady(); }, i18nReady);
  }
  /* Changer de langue, sur place : les textes de la page changent tout de
     suite (sans la recharger) ; le choix est gardé dans le navigateur et,
     en arrière-plan, avec le compte. */
  function applyLanguage(next) {
    next = LANGUAGES.indexOf(next) >= 0 ? next : "fr";
    try { localStorage.setItem("axpl-lang", next); } catch { /* stockage indisponible */ }
    if (next === lang) { return Promise.resolve(); }
    lang = next;
    document.documentElement.lang = lang;
    var t0 = performance.now();
    var done = function () {
      languageChanged();
      document.documentElement.setAttribute("data-lang-ms", String(Math.round(performance.now() - t0)));
    };
    if (lang === "fr") { i18nOff(); done(); i18nReady(); return Promise.resolve(); }
    if (!i18nDict) { document.documentElement.classList.add("i18n-wait"); setTimeout(i18nReady, 3000); }
    return i18nLoad().then(function () { if (lang === "en") { i18nOn(); done(); } i18nReady(); }, i18nReady);
  }
  function setLanguage(value) {
    var next = LANGUAGES.indexOf(value) >= 0 ? value : "fr";
    applyLanguage(next);
    // Choisie avant que la session soit connue, la langue attend de savoir
    // à quel compte elle appartient (sinon elle ne serait gardée qu''ici).
    (sessionKnown || Promise.resolve()).then(function () {
      return me ? post("/api/me/language", { language: next }) : {};
    }).then(function (r) { if (r && r.error) { toast(r.error); } });
  }
  // Le dictionnaire se charge dès qu''on approche du choix de la langue.
  ["pointerover", "focusin", "touchstart"].forEach(function (ev) {
    document.addEventListener(ev, function (e) {
      if (!i18nDict && e.target && e.target.closest && e.target.closest("#langBox, #cmdkOpen")) { i18nLoad(); }
    }, { passive: true });
  });

  var EYE = "<svg aria-hidden=\"true\" width=\"16\" height=\"16\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M3 3l18 18\"/><path d=\"M10.6 10.6a2 2 0 0 0 2.8 2.8\"/><path d=\"M9.4 5.2A9.9 9.9 0 0 1 12 5c6.5 0 10 7 10 7a17 17 0 0 1-3.1 3.9\"/><path d=\"M6.1 6.1C3.4 7.9 2 12 2 12s3.5 7 10 7a9.6 9.6 0 0 0 5.9-2.1\"/></svg>";
  var TYPES = { string: "Texte", number: "Nombre", boolean: "Oui / Non", date: "Date", select: "Liste", password: "Mot de passe", table: "Tableau", computed: "Calcul", reference: "Référence",
    integer: "Nombre entier", datetime: "Date et heure", multiselect: "Liste multiple",
    longtext: "Texte long", money: "Montant", email: "Courriel", phone: "Téléphone", identifier: "Identifiant", file: "Pièce jointe", image: "Image", signature: "Signature" };
  // Étape D : les champs dont la valeur est un fichier (envoyé à part, servi par Pharo).
  var ATTACH = { file: true, image: true, signature: true };
  // Cet onglet : Pharo le nomme dans le canal en direct, pour ne pas lui
  // renvoyer ses propres changements.
  var TAB = Math.random().toString(36).slice(2, 10);
  function freshState() { return { level: null, requiredOnly: false, data: null, focus: null, errors: {}, display: null, step: 0, q: 0 }; }
  var state = freshState();
  /* Forme du formulaire. Par défaut elle suit le niveau : le plus simple pose
     une question par écran, le plus expert montre la page entière, les
     niveaux du milieu avancent par étapes (une section par écran). Le
     sélecteur « Affichage » permet de changer ; le choix reste dans l''adresse. */
  var DISPLAYS = { page: "Une page", etapes: "Étapes", question: "Une question" };
  var $ = function (id) { return document.getElementById(id); };
  // Adresse de la page : /  (les dossiers)  ou  /dossiers/<nom>  (un dossier).
  // Adresses : /  (les domaines métier)  ·  /domaines/<Classe>  (ses dossiers)  ·  /dossiers/<nom>
  // (Recalculées à chaque changement de page : la navigation se fait sur place.)
  var match, a4Match, a4View, dossierId, domainMatch, domainId, editMatch, editorView, editedId,
    sectorMatch, addMatch, sectorId, lhMatch, lhSectorMatch, lhModel, lhIsSector, path;
  function parseLocation() {
    var p = location.pathname;
    match = /^\/dossiers\/([^/]+)\/?$/.exec(p);
    a4Match = /^\/dossiers\/([^/]+)\/a4\/?$/.exec(p);
    a4View = !!a4Match;
    dossierId = match ? decodeURIComponent(match[1]) : (a4Match ? decodeURIComponent(a4Match[1]) : null);
    domainMatch = /^\/domaines\/([^/]+)\/?$/.exec(p);
    domainId = domainMatch ? decodeURIComponent(domainMatch[1]) : null;
    // Éditeur de domaine : /nouveau-domaine[?depuis=<modèle>]  ·  /domaines/<id>/modifier
    editMatch = /^\/domaines\/([^/]+)\/modifier\/?$/.exec(p);
    editorView = !!editMatch || /^\/nouveau-domaine\/?$/.test(p);
    editedId = editMatch ? decodeURIComponent(editMatch[1]) : null;
    // Domaines d''activité : /secteurs/<id>  ·  /secteurs/<id>/ajouter  ·  /secteurs/<id>/en-tete
    sectorMatch = /^\/secteurs\/([^/]+)\/?$/.exec(p);
    addMatch = /^\/secteurs\/([^/]+)\/ajouter\/?$/.exec(p);
    sectorId = sectorMatch ? decodeURIComponent(sectorMatch[1]) : (addMatch ? decodeURIComponent(addMatch[1]) : null);
    // En-tête imprimé : d''un document (/domaines/<modèle>/en-tete) ou de tout un domaine (/secteurs/<id>/en-tete)
    lhMatch = /^\/domaines\/([^/]+)\/en-tete\/?$/.exec(p);
    lhSectorMatch = /^\/secteurs\/([^/]+)\/en-tete\/?$/.exec(p);
    lhModel = lhMatch ? decodeURIComponent(lhMatch[1]) : (lhSectorMatch ? decodeURIComponent(lhSectorMatch[1]) : null);
    lhIsSector = !!lhSectorMatch;
    path = p.replace(/\/$/, "");
  }
  parseLocation();
  function sectorUrl(id) { return "/secteurs/" + encodeURIComponent(id); }
  function lhApi() { return (lhIsSector ? "/api/sectors/" : "/api/models/") + encodeURIComponent(lhModel) + "/letterhead"; }
  function domainUrl(model) { return "/domaines/" + encodeURIComponent(model); }
  function api(path) { return "/api/dossiers/" + encodeURIComponent(dossierId) + "/" + path; }
  function dossierUrl(id) { return "/dossiers/" + encodeURIComponent(id); }

  function esc(s) {
    return String(s == null ? "" : s).replace(/[&<>"]/g, function (c) {
      return { "&": "&amp;", "<": "&lt;", ">": "&gt;", "\"": "&quot;" }[c];
    });
  }
  function cap(s) { return s ? s.charAt(0).toUpperCase() + s.slice(1) : ""; }
  function toast(text) {
    if (text === "Pharo ne répond pas.") { return; }   // le bandeau le dit déjà
    var t = $("toast");
    t.textContent = text;
    t.hidden = false;
    clearTimeout(toast.timer);
    toast.timer = setTimeout(function () { t.hidden = true; }, 4500);
  }
  /* Échanges avec Pharo. Toujours par send() : indicateur de chargement,
     délai maximum, et si Pharo ne répond pas, bandeau « hors ligne »
     (la promesse renvoie alors { offline: true, error }). */
  var OFFLINE = "Pharo ne répond pas.";
  var busy = 0, busyTimer = null, offline = false, pingTimer = null;
  // Chaque navigation sur place change de génération : les réponses d''une
  // page quittée n''écrivent plus rien dans la nouvelle.
  var navGen = 0;
  var pending = {};   // saisies pas encore envoyées : libellé -> valeur

  function setBusy(delta) {
    busy += delta;
    clearTimeout(busyTimer);
    if (busy > 0) {
      document.body.setAttribute("aria-busy", "true");
      // Pas de clignotement pour une réponse rapide.
      busyTimer = setTimeout(function () { $("busy").hidden = false; }, 250);
    } else {
      document.body.removeAttribute("aria-busy");
      $("busy").hidden = true;
    }
  }
  function send(method, path, body) {
    var gen = navGen;
    var ctl = new AbortController();
    var timer = setTimeout(function () { ctl.abort(); }, 10000);
    var opts = { method: method, signal: ctl.signal, headers: { "X-AXPL-Tab": TAB } };
    if (body !== undefined) { opts.headers["Content-Type"] = "application/json"; opts.body = JSON.stringify(body); }
    setBusy(1);
    return fetch(path, opts).then(function (r) {
      goOnline();
      // M10 : la session a expiré (ou a été fermée) : on se reconnecte.
      if (r.status === 401 && path !== "/api/session") { sessionLost(); }
      // Dire quelle adresse a échoué : un 404 vient souvent d''une page plus
      // récente (ou plus ancienne) que le code AXΨL chargé dans Pharo.
      return r.json().catch(function () {
        return { error: "Réponse inattendue de Pharo (" + r.status + ") pour " + method + " " + path.split("?")[0]
          + (r.status === 404 ? ". Rechargez la page (Ctrl+Maj+R) ; si cela continue, rechargez AXΨL dans Pharo." : ".") };
      });
    }, function () {
      goOffline();
      return { offline: true, error: OFFLINE };
    }).finally(function () { clearTimeout(timer); setBusy(-1); }).then(function (r) {
      return gen === navGen ? r : new Promise(function () { /* page quittée : sans suite */ });
    });
  }
  function post(path, body) { return send("POST", path, body || {}); }
  function get(path) { return send("GET", path); }

  function goOffline() {
    if (offline) { return; }
    offline = true;
    $("offline").hidden = false;
    clearInterval(pingTimer);
    pingTimer = setInterval(ping, 4000);
  }
  function ping() {
    fetch("/api/dossiers", { cache: "no-store" }).then(function (r) { if (r.ok) { goOnline(); } }, function () {});
  }
  function goOnline() {
    if (!offline) { return; }
    offline = false;
    clearInterval(pingTimer);
    $("offline").hidden = true;
    flushPending().then(function () {
      toast("Connexion à Pharo rétablie.");
      reloadView();
    });
  }
  function flushPending() {
    var labels = Object.keys(pending);
    return labels.reduce(function (chain, label) {
      return chain.then(function () {
        return post(api("field"), { label: label, value: pending[label] }).then(function (r) {
          if (!r.offline) { delete pending[label]; }
        });
      });
    }, Promise.resolve());
  }

  function load() {
    var url = api("form?level=" + encodeURIComponent(state.level) + "&requiredOnly=" + state.requiredOnly);
    return get(url).then(function (data) {
      if (data.offline) { return; }
      if (data.error) { showMissing(data.error); return; }
      state.data = data;
      state.errors = {};
      var labels = data.fields.map(function (f) { return f.label; });
      if (labels.indexOf(state.focus) < 0) { state.focus = labels[0] || null; }
      render();
    });
  }

  function field(label) {
    return state.data.fields.filter(function (f) { return f.label === label; })[0];
  }

  // Un champ verrouillé et rempli (un numéro attribué…) ne se modifie plus.
  // M07 : un champ qui suit une fiche citée (lien dynamique) se modifie sur elle.
  function isLockedNow(f) { return !!f.follows || (f.locked && f.value != null && String(f.value) !== ""); }
  function lockText(f) {
    if (f.follows) { return "Suit la fiche choisie dans « " + esc(f.follows) + " » : il se modifie sur elle."; }
    return f.numbering ? "Numéro attribué automatiquement : il ne se modifie plus." : "Rempli : il ne se modifie plus.";
  }
  function inputFor(f, id) {
    var err = state.errors[f.label] ? " err" : "";
    var ro = isLockedNow(f);
    if (f.type === "table") { return tableHtml(f, id); }
    if (f.type === "computed") {
      return "<output class=\"computed\" id=\"" + id + "\" data-computed=\"" + esc(f.label) + "\">" + esc(fmtValue(f.value, f.currency)) + "</output>";
    }
    if (f.type === "reference") { return referenceInput(f, id, err, ro); }
    if (ATTACH[f.type]) { return attachmentInput(f, id, err, ro); }
    // M04 : liste multiple : des cases à cocher.
    if (f.type === "multiselect") {
      var picked = f.value || [];
      return "<div class=\"refmulti" + err + "\" id=\"" + id + "\" role=\"group\" aria-labelledby=\"" + id + "-name\"><ul class=\"refchecks\">"
        + (f.options || []).map(function (o, k) {
          return "<li><label class=\"check\"><input type=\"checkbox\" id=\"" + id + "-o" + k + "\" data-multisel=\"" + esc(f.label) + "\" value=\"" + esc(o) + "\""
            + (picked.indexOf(o) >= 0 ? " checked" : "") + (ro ? " disabled" : "") + ">" + esc(o) + "</label></li>";
        }).join("") + "</ul></div>";
    }
    var v = f.value == null ? "" : f.value;
    if (f.type === "longtext") {
      return "<textarea class=\"in" + err + (ro ? " ro" : "") + "\" id=\"" + id + "\" rows=\"4\" data-label=\"" + esc(f.label) + "\""
        + (f.rules && f.rules.maxLength != null ? " maxlength=\"" + f.rules.maxLength + "\"" : "")
        + (err ? " aria-invalid=\"true\"" : "") + (ro ? " readonly aria-describedby=\"" + id + "-lock\"" : "") + ">" + esc(v) + "</textarea>"
        + (ro ? "<p class=\"lockinfo\" id=\"" + id + "-lock\">" + lockText(f) + "</p>" : "");
    }
    if (f.type === "boolean") {
      return "<label class=\"check\"><input id=\"" + id + "\" type=\"checkbox\" data-label=\"" + esc(f.label) + "\"" + (f.value === true ? " checked" : "") + (ro ? " disabled" : "") + ">Oui</label>";
    }
    if (f.type === "select") {
      var opts = "<option value=\"\">Choisir…</option>" + f.options.map(function (o) {
        return "<option" + (o === f.value ? " selected" : "") + ">" + esc(o) + "</option>";
      }).join("");
      return "<select class=\"in" + err + "\" id=\"" + id + "\" data-label=\"" + esc(f.label) + "\"" + (ro ? " disabled" : "") + ">" + opts + "</select>";
    }
    var type = { number: "number", integer: "number", money: "number", date: "date", datetime: "datetime-local", password: "password", email: "email", phone: "tel" }[f.type] || "text";
    // Étape D : montant (devise), courriel, téléphone, identifiant (masque).
    var extra = "", described = [], after = "", placeholder = f.required && !ro ? "Obligatoire" : "";
    if (f.type === "money") {
      extra = " step=\"" + moneyStep(f.currency) + "\" inputmode=\"decimal\"";
      described.push(id + "-cur");
    }
    if (f.type === "email") { extra = " autocomplete=\"off\" spellcheck=\"false\" inputmode=\"email\""; }
    if (f.type === "integer") { extra = " step=\"1\" inputmode=\"numeric\""; }
    if (f.type === "phone") { extra = " autocomplete=\"off\""; placeholder = placeholder || "+261 34 00 000 00"; }
    if (f.type === "identifier") {
      extra = " autocomplete=\"off\" spellcheck=\"false\"";
      placeholder = f.mask || "";
      described.push(id + "-mask");
      after = "<p class=\"maskinfo\" id=\"" + id + "-mask\">Format : <span class=\"mono\">" + esc(f.mask) + "</span> (" + esc(f.maskHint || "") + ")" + (f.required && !ro ? ", obligatoire" : "") + ".</p>";
    }
    var rules = f.rules || {};
    if (rules.maxLength != null) { extra += " maxlength=\"" + rules.maxLength + "\""; }
    if (rules.minLength != null) { extra += " minlength=\"" + rules.minLength + "\""; }
    if (rules.min != null) { extra += " min=\"" + esc(rules.min) + "\""; }
    if (rules.max != null) { extra += " max=\"" + esc(rules.max) + "\""; }
    if (ro) { described.push(id + "-lock"); }
    var input = "<input class=\"in" + err + (ro ? " ro" : "") + (f.type === "identifier" ? " mono" : "") + "\" id=\"" + id + "\" type=\"" + type + "\" value=\"" + esc(v) + "\" data-label=\"" + esc(f.label) + "\"" + extra
      + (placeholder ? " placeholder=\"" + esc(placeholder) + "\"" : "") + (err ? " aria-invalid=\"true\"" : "")
      + (ro ? " readonly" : "") + (described.length ? " aria-describedby=\"" + described.join(" ") + "\"" : "") + ">";
    if (f.type === "money") {
      var cur = f.currency || {};
      input = "<div class=\"money\">" + input + "<span class=\"cur\" id=\"" + id + "-cur\">" + esc(cur.symbol || "") + "<span class=\"sr-only\"> (" + esc(cur.name || "") + ")</span></span></div>";
    }
    return input + after
      + (ro ? "<p class=\"lockinfo\" id=\"" + id + "-lock\">" + lockText(f) + "</p>" : "");
  }

  // Étape B : une fiche d''un autre document, choisie par son nom.
  // M07 : une ou plusieurs fiches ; une case de recherche quand la liste est longue.
  var REF_SEARCH = 6;
  function refMatches(c, q) { return !q || c.label.toLowerCase().indexOf(q) >= 0 || c.id.toLowerCase().indexOf(q) >= 0; }
  function refOptions(f, q) {
    var choices = f.choices || [];
    var known = choices.some(function (c) { return c.id === f.value; });
    return "<option value=\"\">Choisir une fiche…</option>"
      + (f.value && !known ? "<option value=\"" + esc(f.value) + "\" selected>" + esc(f.displayValue || f.value) + "</option>" : "")
      + choices.filter(function (c) { return c.id === f.value || refMatches(c, q); }).map(function (c) {
        return "<option value=\"" + esc(c.id) + "\"" + (c.id === f.value ? " selected" : "") + ">" + esc(c.label) + "</option>";
      }).join("");
  }
  function refSearch(f, id, ro) {
    if (ro || f.canChoose === false || (f.choices || []).length < REF_SEARCH) { return ""; }
    return "<input class=\"in refsearch\" type=\"search\" id=\"" + id + "-q\" data-refsearch=\"" + esc(f.label) + "\" autocomplete=\"off\""
      + " placeholder=\"Rechercher une fiche…\" aria-label=\"Rechercher une fiche de « " + esc(f.targetTitle || f.target) + " »\" aria-controls=\"" + id + "\">";
  }
  function referenceInput(f, id, err, ro) {
    var off = ro || f.canChoose === false;
    if (f.multiple) {
      var chosen = f.value || [];
      var items = (f.choices || []).map(function (c, k) {
        return "<li><label class=\"check\"><input type=\"checkbox\" id=\"" + id + "-c" + k + "\" data-refmulti=\"" + esc(f.label) + "\" value=\"" + esc(c.id) + "\""
          + (chosen.indexOf(c.id) >= 0 ? " checked" : "") + (off ? " disabled" : "") + ">" + esc(c.label) + "</label></li>";
      }).join("");
      return refSearch(f, id, ro)
        + "<div class=\"refmulti" + err + "\" id=\"" + id + "\" role=\"group\" aria-labelledby=\"" + id + "-name\" aria-describedby=\"" + id + "-ref\">"
        + (items ? "<ul class=\"refchecks\">" + items + "</ul>" : "") + "</div>"
        + "<p class=\"reflink\" id=\"" + id + "-ref\">" + referenceNote(f) + "</p>";
    }
    return refSearch(f, id, ro)
      + "<select class=\"in" + err + "\" id=\"" + id + "\" data-label=\"" + esc(f.label) + "\"" + (off ? " disabled" : "")
      + (err ? " aria-invalid=\"true\"" : "") + " aria-describedby=\"" + id + "-ref\">" + refOptions(f, "") + "</select>"
      + "<p class=\"reflink\" id=\"" + id + "-ref\">" + referenceNote(f) + "</p>";
  }
  function refName(f, refId) {
    var c = (f.choices || []).filter(function (x) { return x.id === refId; })[0];
    return c ? c.label : refId;
  }
  function referenceNote(f) {
    var doc = "« " + esc(f.targetTitle || f.target) + " »";
    if (f.canChoose === false) {
      return "Vous n’avez pas accès aux fiches de " + doc + (f.displayValue ? " ; choisie : « " + esc(f.displayValue) + " »." : ".");
    }
    if (f.multiple && f.value && f.value.length) {
      return plural(f.value.length, "fiche", "fiches") + " de " + doc + " : " + f.value.map(function (v) {
        return "<a href=\"" + dossierUrl(v) + "\">" + esc(refName(f, v)) + "</a>";
      }).join(", ");
    }
    if (f.value && !f.multiple) {
      return "Fiche de " + doc + " : <a href=\"" + dossierUrl(f.value) + "\">ouvrir « " + esc(f.displayValue || f.value) + " »</a>"
        + (f.link === "dynamique" ? " — les valeurs reprises suivent ses changements." : "");
    }
    if (!(f.choices || []).length) {
      return "Aucune fiche de " + doc + " pour l’instant : <a href=\"" + domainUrl(f.target) + "\">en créer une</a>.";
    }
    if (f.multiple) { return "Cochez les fiches de " + doc + " liées à ce dossier."; }
    return f.link === "dynamique"
      ? "Une fiche de " + doc + " ; ses valeurs sont reprises ici et suivent ses changements."
      : "Une fiche de " + doc + " ; ses valeurs sont recopiées ici, telles qu’au jour du choix.";
  }

  // Étape D : montants. Le pas de saisie suit les décimales de la devise
  // (1 pour l''Ariary, 0,01 pour l''Euro) ; l''affichage ajoute son symbole.
  function moneyStep(c) {
    var d = c && typeof c.decimals === "number" ? c.decimals : 2;
    return d ? (1 / Math.pow(10, d)).toFixed(d) : "1";
  }
  function fmtMoney(v, c) {
    if (typeof v !== "number") { return "—"; }
    var d = c && typeof c.decimals === "number" ? c.decimals : 2;
    return v.toLocaleString("fr-FR", { minimumFractionDigits: d, maximumFractionDigits: d }) + (c && c.symbol ? "\u00a0" + c.symbol : "");
  }
  function fmtValue(v, c) { return c ? fmtMoney(v, c) : fmtNumber(v); }

  // Étape D : une pièce jointe, une image ou une signature. Le fichier part
  // en base64 ; Pharo le vérifie d''après son contenu, le garde avec le
  // dossier et le sert à l''adresse fileUrl.
  function fileUrl(f) {
    return api("file?label=" + encodeURIComponent(f.label)) + "&v=" + encodeURIComponent(f.value && f.value.stamp || "");
  }
  function attachmentSummary(f) {
    var v = f.value;
    if (!v) { return ""; }
    if (f.type === "file") {
      return "<p class=\"att-file\"><a href=\"" + fileUrl(f) + "\" download=\"" + esc(v.name) + "\">" + esc(v.name) + "</a> <span class=\"att-size\">(" + esc(v.sizeText) + ")</span></p>";
    }
    return "<img class=\"" + (f.type === "signature" ? "sig-img" : "att-img") + "\" src=\"" + fileUrl(f) + "\" alt=\"" + esc(f.label + " : " + (f.type === "signature" ? "signature enregistrée" : v.name)) + "\">";
  }
  function attachmentInput(f, id, err, ro) {
    var v = f.value, inv = err ? " aria-invalid=\"true\"" : "";
    var html = "<div class=\"att\" data-att=\"" + esc(f.label) + "\">" + attachmentSummary(f);
    if (ro) {
      return html + "<p class=\"lockinfo\" id=\"" + id + "-lock\">Rempli : il ne se modifie plus.</p></div>";
    }
    var remove = v ? "<button type=\"button\" class=\"ghost small\" data-unattach=\"" + esc(f.label) + "\">" + (f.type === "signature" ? "Effacer la signature" : "Retirer") + "</button>" : "";
    if (f.type === "signature") {
      return html + (v ? "<div class=\"att-actions\">" + remove + "</div></div>" : "<div class=\"sig\">"
        + "<canvas class=\"sig-pad\" width=\"600\" height=\"180\" data-sigpad=\"" + esc(f.label) + "\" role=\"img\" aria-label=\"Cadre de signature : signez avec la souris ou le doigt\"></canvas>"
        + "<label class=\"sub-label\" for=\"" + id + "\">Ou tapez votre nom pour signer</label>"
        + "<input class=\"in" + (err ? " err" : "") + "\" type=\"text\" id=\"" + id + "\" data-signame=\"" + esc(f.label) + "\" autocomplete=\"off\" maxlength=\"60\"" + inv + ">"
        + "<div class=\"att-actions\"><button type=\"button\" class=\"ghost small\" data-sigclear=\"" + esc(f.label) + "\">Recommencer</button>"
        + "<button type=\"button\" class=\"primary small\" data-sigsave=\"" + esc(f.label) + "\">Enregistrer la signature</button></div></div></div>");
    }
    var accept = (f.accept || []).join(",");
    var hint = (f.type === "image" ? "PNG, JPEG ou WebP" : "PDF ou image PNG, JPEG, WebP") + ", " + (f.maxSizeText || "2 Mo") + " au plus.";
    return html + "<input class=\"in file" + (err ? " err" : "") + "\" type=\"file\" id=\"" + id + "\" data-file=\"" + esc(f.label) + "\" accept=\"" + esc(accept) + "\" aria-describedby=\"" + id + "-fhint\"" + inv + ">"
      + "<p class=\"maskinfo\" id=\"" + id + "-fhint\">" + (v ? "Choisir un autre fichier le remplace. " : "") + hint + "</p>"
      + (remove ? "<div class=\"att-actions\">" + remove + "</div>" : "") + "</div>";
  }

  function autoDisplay(d) {
    var i = d.levels.indexOf(d.level);
    return i <= 0 ? "question" : (i >= d.levels.length - 1 ? "page" : "etapes");
  }
  function display() { return state.display || autoDisplay(state.data); }
  function sectionOf(f) { return f.section || state.data.defaultSection; }
  // Les sections qui ont au moins un champ affiché : les étapes.
  function steps() {
    var d = state.data;
    return d.sections.filter(function (t) { return d.fields.some(function (f) { return sectionOf(f) === t; }); });
  }
  // Les champs affichés, dans l''ordre des sections : les questions.
  function questions() {
    var d = state.data;
    return d.sections.reduce(function (all, t) {
      return all.concat(d.fields.filter(function (f) { return sectionOf(f) === t; }));
    }, []);
  }
  function showsHelp() { return state.data.level === state.data.levels[0] || display() === "question"; }

  // Un tableau n''a pas de case unique : son nom est un titre, repris par le tableau.
  function labelTag(f, id, big) {
    if (f.type === "table" || f.type === "multiselect" || (f.type === "reference" && f.multiple)) {
      return "<span class=\"tlabel" + (big ? " qlabel" : "") + "\" id=\"" + id + "-name\">" + esc(f.label) + "</span>";
    }
    return "<label for=\"" + id + "\"" + (big ? " class=\"qlabel\" id=\"qTitle\"" : "") + ">" + esc(f.label) + "</label>";
  }
  function fmtNumber(v) {
    return typeof v === "number" ? v.toLocaleString("fr-FR", { maximumFractionDigits: 2 }) : "—";
  }
  function tableHtml(f, id) {
    var cols = f.columns || [], rows = f.value || [];
    var head = cols.map(function (c) {
      return "<th scope=\"col\"" + (c.type === "number" || c.type === "money" || c.type === "computed" ? " class=\"num\"" : "") + ">" + esc(c.label)
        + (c.currency ? " <span class=\"cur-h\">(" + esc(c.currency.symbol) + ")</span>" : "") + "</th>";
    }).join("") + "<th scope=\"col\" class=\"act\"><span class=\"sr-only\">Retirer</span></th>";
    var body = rows.map(function (row, r) {
      return "<tr>" + cols.map(function (c, k) {
        var v = row[c.label], name = esc(c.label + ", ligne " + (r + 1)), at = " data-row=\"" + r + "\" data-col=\"" + k + "\" aria-label=\"" + name + "\"";
        if (c.type === "computed") { return "<td class=\"num\"><output data-out=\"" + k + "\">" + esc(fmtValue(v, c.currency)) + "</output></td>"; }
        if (c.type === "select") {
          return "<td><select class=\"in\"" + at + "><option value=\"\">Choisir…</option>" + (c.options || []).map(function (o) {
            return "<option" + (o === v ? " selected" : "") + ">" + esc(o) + "</option>";
          }).join("") + "</select></td>";
        }
        var type = c.type === "number" ? "number\" step=\"any" : (c.type === "money" ? "number\" inputmode=\"decimal\" step=\"" + moneyStep(c.currency) : (c.type === "date" ? "date" : "text"));
        return "<td" + (c.type === "number" || c.type === "money" ? " class=\"num\"" : "") + "><input class=\"in\" type=\"" + type + "\" value=\"" + esc(v == null ? "" : v) + "\"" + at + "></td>";
      }).join("") + "<td class=\"act\"><button type=\"button\" class=\"ghost small\" data-delrow=\"" + r + "\" aria-label=\"Retirer la ligne " + (r + 1) + "\">✕</button></td></tr>";
    }).join("");
    return "<div class=\"tbl\" data-table=\"" + esc(f.label) + "\" id=\"" + id + "\">"
      // Le tableau peut défiler en largeur (téléphone) : la zone se prend au clavier.
      + "<div class=\"tbl-scroll\" role=\"region\" aria-labelledby=\"" + id + "-name\" tabindex=\"0\"><table aria-labelledby=\"" + id + "-name\"><thead><tr>" + head + "</tr></thead><tbody>"
      + (body || "<tr class=\"no-row\"><td colspan=\"" + (cols.length + 1) + "\">Aucune ligne pour l’instant.</td></tr>")
      + "</tbody></table></div>"
      + "<button type=\"button\" class=\"ghost small add-row\" data-addrow>+ Ajouter une ligne</button></div>";
  }
  function condStar(f) {
    return f.condition && f.condition.effect === "required" && !f.required
      ? "<span class=\"req cond-req\" title=\"Obligatoire dans ce cas\" hidden>*</span>" : "";
  }
  function renderCell(f, big) {
    var d = state.data, i = d.fields.indexOf(f), id = "f" + i, sel = f.label === state.focus;
    var expl = f.explanations[d.level] || "";
    var below = state.errors[f.label]
      ? "<p class=\"error\" role=\"alert\">" + esc(state.errors[f.label]) + "</p>"
      : (showsHelp() && expl ? "<p class=\"help\">" + esc(expl) + "</p>" : "");
    var wide = f.type === "table" || f.width === "large" ? " wide" : "";
    // M04 : la description du champ, sous son libellé.
    var desc = f.description ? "<p class=\"fdesc\">" + esc(f.description) + "</p>" : "";
    if (big) {
      return "<div class=\"cell big" + wide + "\" data-focus=\"" + esc(f.label) + "\">"
        + "<div class=\"lrow\">" + labelTag(f, id, true)
        + (f.required ? "<span class=\"req\" title=\"Obligatoire\">*</span>" : "") + condStar(f) + "</div>"
        + desc + inputFor(f, id) + below + "</div>";
    }
    return "<div class=\"cell" + wide + (sel ? " sel" : "") + "\" data-focus=\"" + esc(f.label) + "\">"
      + "<div class=\"lrow\">" + labelTag(f, id, false)
      + (f.required ? "<span class=\"req\" title=\"Obligatoire\">*</span>" : "") + condStar(f)
      + "<button type=\"button\" class=\"why\" data-why=\"" + esc(f.label) + "\" aria-expanded=\"" + sel + "\">Pourquoi ?</button></div>"
      + desc + inputFor(f, id) + below
      + "<div class=\"inline\"><strong>" + esc(cap(d.level)) + " :</strong> " + esc(expl || "Pas d’explication pour ce niveau.") + "</div>"
      + "</div>";
  }

  function hiddenNotes(hidden) {
    var groups = {};
    hidden.forEach(function (h) { (groups[h.reason] = groups[h.reason] || []).push(h.label); });
    return Object.keys(groups).map(function (r) {
      return "<p class=\"note\">" + EYE + "<span><b>" + esc(groups[r].join(", ")) + "</b> — " + esc(r) + "</span></p>";
    }).join("");
  }

  function renderSection(title, headingFocus) {
    var d = state.data;
    var fields = d.fields.filter(function (f) { return sectionOf(f) === title; });
    var hidden = d.hidden.filter(function (h) { return (h.section || d.defaultSection) === title; });
    if (!fields.length && !hidden.length) { return ""; }
    var total = fields.length + hidden.length;
    var count = hidden.length ? fields.length + " sur " + total : total + (total > 1 ? " champs" : " champ");
    var cells = fields.map(function (f) { return renderCell(f, false); }).join("");
    var notes = hiddenNotes(hidden);
    return "<section class=\"card\" id=\"sec-" + d.sections.indexOf(title) + "\" aria-label=\"" + esc(title) + "\"><header><span class=\"sec-n\" aria-hidden=\"true\">" + (d.sections.indexOf(title) + 1) + "</span><h2" + (headingFocus ? " tabindex=\"-1\" id=\"stepTitle\"" : "") + ">" + esc(title) + "</h2><span class=\"count\">" + count + "</span></header>"
      + (cells ? "<div class=\"grid\">" + cells + "</div>" : "")
      + (notes ? "<div class=\"hidden-notes" + (cells ? " sep" : "") + "\">" + notes + "</div>" : "")
      + "</section>";
  }

  function renderSections() {
    return state.data.sections.map(function (t) { return renderSection(t, false); }).join("");
  }

  // Sommaire de la page entière (grands écrans).
  function renderToc() {
    var d = state.data;
    var items = d.sections.map(function (t, i) {
      var n = d.fields.filter(function (f) { return sectionOf(f) === t; }).length;
      var h = d.hidden.filter(function (x) { return (x.section || d.defaultSection) === t; }).length;
      if (!n && !h) { return ""; }
      return "<li><a href=\"#sec-" + i + "\" data-sec=\"" + i + "\"><span class=\"toc-n\" aria-hidden=\"true\">" + (i + 1) + "</span><span class=\"toc-t\">" + esc(t) + "</span><span class=\"count\">" + n + "</span></a></li>";
    }).join("");
    return "<p class=\"over\">Sommaire</p><ol>" + items + "</ol>";
  }

  function progress(label, n, total) {
    return "<div class=\"progress\"><p class=\"plabel\" id=\"progressLabel\">" + label + "</p>"
      + "<progress max=\"" + total + "\" value=\"" + n + "\" aria-labelledby=\"progressLabel\"></progress></div>";
  }
  function nothingShown() {
    return "<div class=\"empty\"><p>Aucun champ affiché dans ce contexte.</p></div>";
  }

  // Étapes : une section par écran.
  function renderSteps() {
    var list = steps();
    if (!list.length) { return nothingShown() + renderHiddenOnly(); }
    state.step = Math.max(0, Math.min(state.step, list.length - 1));
    var n = state.step, last = n === list.length - 1;
    var pills = "<ol class=\"steps\" aria-label=\"Étapes\">" + list.map(function (t, i) {
      return "<li><button type=\"button\" data-step=\"" + i + "\"" + (i === n ? " aria-current=\"step\"" : "") + (i < n ? " class=\"done\"" : "") + ">"
        + "<span class=\"num\" aria-hidden=\"true\">" + (i + 1) + "</span>" + esc(t) + "</button></li>";
    }).join("") + "</ol>";
    return pills + progress("Étape " + (n + 1) + " sur " + list.length + " — " + esc(list[n]), n + 1, list.length)
      + renderSection(list[n], true)
      + (last ? renderHiddenOnly() : "")
      + "<div class=\"stepnav\"><button type=\"button\" class=\"ghost\" data-go=\"-1\"" + (n ? "" : " disabled") + ">Précédent</button>"
      + (last ? "<button type=\"button\" class=\"primary\" data-finish>Enregistrer le dossier</button>"
        : "<button type=\"button\" class=\"primary\" data-go=\"1\">Suivant : " + esc(list[n + 1]) + "</button>")
      + "</div>";
  }
  // Les sections dont tous les champs sont masqués à ce niveau : annoncées à la fin.
  function renderHiddenOnly() {
    var d = state.data, list = steps();
    return d.sections.filter(function (t) { return list.indexOf(t) < 0; }).map(function (t) { return renderSection(t, false); }).join("");
  }

  // Une question par écran : grande, avec son explication.
  // Une réponse, lisible : pour le récapitulatif.
  function answerText(f) {
    var v = f.value;
    if (f.type === "boolean") { return v ? "Oui" : "Non"; }
    if (v == null || v === "" || (Array.isArray(v) && !v.length)) { return ""; }
    if (f.type === "password") { return "••••••"; }
    if (f.type === "table") { return plural(v.length, "ligne", "lignes"); }
    if (f.type === "signature") { return "Signé"; }
    if (f.type === "file" || f.type === "image") { return v.name || "Fichier joint"; }
    if (f.type === "money" || (f.type === "computed" && f.currency)) { return fmtMoney(v, f.currency); }
    if (typeof v === "number") { return fmtNumber(v); }
    if (f.type === "date") { return frDate(v); }
    if (Array.isArray(v)) { return v.join(", "); }
    if (typeof v === "object") { return v.title || v.id || ""; }
    return String(v);
  }
  // Après la dernière question : relire ses réponses avant d''enregistrer (comme GOV.UK).
  function renderReview(list) {
    var d = state.data, rows = list.map(function (f, i) {
      var text = answerText(f), missing = !text && f.required;
      return "<div class=\"rv-row" + (missing ? " missing" : "") + "\"><dt>" + esc(f.label) + "</dt>"
        + "<dd class=\"rv-val\">" + (text ? esc(text) : "<span class=\"" + (missing ? "rv-miss" : "rv-none") + "\">" + (missing ? "À remplir" : "Non renseigné") + "</span>") + "</dd>"
        + "<dd class=\"rv-act\">" + (f.type === "computed" ? "" : "<button type=\"button\" class=\"ghost small\" data-q=\"" + i + "\">Modifier<span class=\"sr-only\"> : " + esc(f.label) + "</span></button>") + "</dd></div>";
    }).join("");
    var missing = list.filter(function (f) { return f.required && !answerText(f); }).length;
    return "<section class=\"card qcard review\" aria-labelledby=\"reviewTitle\">"
      + progress("Récapitulatif", list.length, list.length)
      + "<h2 class=\"rv-title\" id=\"reviewTitle\" tabindex=\"-1\">Vérifiez vos réponses</h2>"
      + "<p class=\"sub\">" + (missing ? (missing > 1 ? missing + " réponses obligatoires manquent." : "1 réponse obligatoire manque.") : "Relisez vos réponses, puis enregistrez le dossier.") + "</p>"
      + "<dl class=\"rv-list\">" + rows + "</dl>"
      + "<div class=\"stepnav\"><button type=\"button\" class=\"ghost\" data-go=\"-1\">Précédent</button>"
      + "<button type=\"button\" class=\"primary\" data-finish>Enregistrer le dossier</button></div></section>"
      + (d.hidden.length ? "<div class=\"card hidden-notes\">" + hiddenNotes(d.hidden) + "</div>" : "");
  }
  function renderQuestion() {
    var d = state.data, list = questions();
    if (!list.length) { return nothingShown(); }
    state.q = Math.max(0, Math.min(state.q, list.length));
    if (state.q === list.length) { state.fromReview = false; return renderReview(list); }
    var n = state.q, f = list[n], last = n === list.length - 1;
    state.focus = f.label;
    return "<section class=\"card qcard\" aria-labelledby=\"" + (f.type === "table" ? "f" + d.fields.indexOf(f) + "-name" : "qTitle") + "\">"
      + progress("Question " + (n + 1) + " sur " + list.length, n + 1, list.length)
      + "<p class=\"over\">" + esc(sectionOf(f)) + "</p>"
      + renderCell(f, true)
      + "<div class=\"stepnav\"><button type=\"button\" class=\"ghost\" data-go=\"-1\"" + (n ? "" : " disabled") + ">Précédent</button>"
      + (state.fromReview ? "<button type=\"button\" class=\"primary\" data-go=\"" + (list.length - n) + "\">Revenir au récapitulatif</button>"
        : "<button type=\"button\" class=\"primary\" data-go=\"1\">" + (last ? "Vérifier vos réponses" : "Suivant") + "</button>")
      + "</div></section>";
  }

  function renderForm() {
    var mode = display();
    $("formBody").setAttribute("data-display", mode);
    $("sections").innerHTML = mode === "page" ? renderSections() : (mode === "etapes" ? renderSteps() : renderQuestion());
    $("toc").innerHTML = mode === "page" ? renderToc() : "";
    $("toc").hidden = mode !== "page";
    $("side").hidden = mode === "question";
    if (mode !== "question") { $("side").innerHTML = renderSide(); }
    lockForm();
    applyConditions();
    updateFill();
    requestAnimationFrame(watchToc);
  }
  /* Progression de la saisie : les champs remplis parmi ceux à remplir
     (hors calculs, cases à cocher et champs masqués par une condition). */
  function filled(v) { return v != null && v !== "" && !(Array.isArray(v) && !v.length); }
  function updateFill() {
    var d = state.data;
    if (!d || !$("fillState")) { return; }
    var list = d.fields.filter(function (f) {
      return f.type !== "computed" && f.type !== "boolean" && !(f.condition && f.condition.effect === "visible" && !conditionHolds(f.condition));
    });
    var n = list.filter(function (f) { return filled(f.value); }).length, pct = list.length ? Math.round(n * 100 / list.length) : 100;
    $("fillState").hidden = !list.length;
    $("fillState").classList.toggle("full", n === list.length);
    $("fillRing").setAttribute("stroke-dasharray", pct + " 100");
    $("fillText").textContent = list.length > 1 ? n + " sur " + list.length + " champs remplis" : n + " sur " + list.length + " champ rempli";
  }
  // Après chaque saisie envoyée à Pharo, la progression suit.
  ["change", "focusout", "click"].forEach(function (type) {
    $("formView").addEventListener(type, function () {
      setTimeout(function () { lastWrite.then(updateFill, updateFill); }, 0);
    });
  });
  // Sommaire de la page entière : la section à l''écran est marquée.
  // La dernière section commencée sous l''en-tête ; en bas de page, la dernière.
  var tocFrame = 0;
  function watchToc() {
    if (!state.data || display() !== "page" || $("formView").hidden || $("formContent").hidden) { return; }
    var list = document.querySelectorAll("#sections > section.card[id^=sec-]");
    if (!list.length) { return; }
    var current = list[0];
    var bottom = window.innerHeight + window.scrollY >= document.documentElement.scrollHeight - 4;
    list.forEach(function (s) { if (s.getBoundingClientRect().top < 140) { current = s; } });
    if (bottom) { current = list[list.length - 1]; }
    var i = current.id.replace("sec-", "");
    document.querySelectorAll("#toc a").forEach(function (a) {
      if (a.getAttribute("data-sec") === i) { a.setAttribute("aria-current", "location"); } else { a.removeAttribute("aria-current"); }
    });
  }
  window.addEventListener("scroll", function () {
    if (tocFrame) { return; }
    tocFrame = requestAnimationFrame(function () { tocFrame = 0; watchToc(); });
  }, { passive: true });
  /* M08 : un champ affiché, ou rendu obligatoire, selon la valeur d''un
     autre (le serveur fait la même vérification à l''enregistrement). */
  function condValue(v) {
    if (v === true) { return "oui"; }
    if (v === false) { return "non"; }
    return v == null ? "" : String(v);
  }
  function conditionHolds(c) {
    var g = field(c.field), v = g ? g.value : null;
    var blank = v == null || v === "" || (Array.isArray(v) && !v.length);
    if (c.op === "rempli") { return !blank; }
    if (c.op === "vide") { return blank; }
    var same = condValue(v).trim().toLowerCase() === String(c.value || "").trim().toLowerCase();
    return c.op === "egal" ? same : !same;
  }
  function applyConditions() {
    if (!state.data) { return; }
    state.data.fields.forEach(function (f) {
      if (!f.condition) { return; }
      var holds = conditionHolds(f.condition);
      document.querySelectorAll(".cell").forEach(function (cell) {
        if (cell.getAttribute("data-focus") !== f.label) { return; }
        if (f.condition.effect === "visible") { cell.hidden = !holds; }
        var star = cell.querySelector(".cond-req");
        if (star) { star.hidden = !holds; }
      });
    });
  }

  // Champ(s) de l''écran courant refusé(s) : on reste sur l''écran.
  function screenHasError() {
    var mode = display(), labels;
    if (mode === "etapes") {
      var t = steps()[state.step];
      labels = state.data.fields.filter(function (f) { return sectionOf(f) === t; }).map(function (f) { return f.label; });
    } else {
      var q = questions()[state.q];
      labels = q ? [q.label] : [];
    }
    return labels.some(function (l) { return state.errors[l]; });
  }
  function moveTo(step) {
    if (display() === "etapes") { state.step = step; } else { state.q = step; }
    renderForm();
    var target = display() === "etapes" ? $("stepTitle") : (document.querySelector(".cell.big [data-label]") || $("reviewTitle"));
    if (target) { target.focus(); }
    $("formContent").scrollIntoView({ block: "start" });
  }
  function go(delta) {
    var a = document.activeElement;
    if (a && a.hasAttribute && a.hasAttribute("data-label")) { a.blur(); }
    // On attend la saisie en cours : une valeur refusée garde l''écran.
    lastWrite.then(function () {
      if (delta >= 0 && screenHasError()) {
        var bad = document.querySelector("#sections [aria-invalid=true]");
        if (bad) { bad.focus(); }
        return;
      }
      // 0 : dernier écran, « Enregistrer le dossier ».
      if (delta === 0) { $("save").click(); return; }
      moveTo((display() === "etapes" ? state.step : state.q) + delta);
    });
  }
  function writeUrl() {
    var q = new URLSearchParams(location.search);
    q.set("level", state.level);
    if (state.display) { q.set("affichage", state.display); } else { q.delete("affichage"); }
    history.replaceState(null, "", location.pathname + "?" + q.toString());
  }

  function renderSide() {
    var d = state.data, f = field(state.focus);
    var psiOn = d.psi && can("publication") && !(d.workflow && d.workflow.locked);
    var html = "";
    if (f) {
      var badges = "<span class=\"badge" + (f.required ? " req" : "") + "\">" + (f.required ? "Obligatoire" : "Facultatif") + "</span>"
        + "<span class=\"badge\">" + esc(TYPES[f.type] || f.type) + "</span>"
        + (f.requiredLevel ? "<span class=\"badge\">Dès le niveau " + esc(cap(f.requiredLevel)) + "</span>" : "")
        + (f.psiCreated ? "<span class=\"badge psi\">Créé par Ψ</span>" : "");
      var expl = d.levels.map(function (lv) {
        var t = f.explanations[lv], cur = lv === d.level;
        return "<div class=\"expl" + (cur ? " cur" : "") + "\"><p class=\"lv\">" + esc(cap(lv)) + (cur ? " · votre niveau" : "") + "</p>"
          + "<p class=\"tx" + (t ? "" : " none") + "\">" + esc(t || "Pas d’explication pour ce niveau.") + "</p></div>";
      }).join("");
      var cmds = [["rename", "Renommer…"], ["level", "Changer le niveau…"], ["explain", "Modifier l’explication…"], ["remove", "Supprimer le champ"]];
      html += "<div class=\"blk\"><p class=\"over\">Pourquoi ce champ ?</p><p class=\"fname\">" + esc(f.label) + "</p><div class=\"badges\">" + badges + "</div></div>"
        + "<div class=\"blk tight\">" + expl + "</div>"
        + "<div class=\"blk list\"><p class=\"over\">Modifier ce champ (Ψ)</p>"
        + cmds.map(function (c) { return "<button type=\"button\" class=\"cmd\" data-cmd=\"" + c[0] + "\"" + (psiOn ? "" : " disabled") + "><i aria-hidden=\"true\">Ψ</i>" + c[1] + "</button>"; }).join("")
        + "</div>";
    } else {
      html += "<div class=\"blk\"><p class=\"over\">Pourquoi ce champ ?</p><p class=\"small flush\">Aucun champ affiché dans ce contexte.</p></div>";
    }
    html += "<div class=\"blk list\"><p class=\"over psi\">Réflexivité Ψ</p>"
      + "<button type=\"button\" class=\"cmd\" data-cmd=\"create\"" + (psiOn ? "" : " disabled") + "><i aria-hidden=\"true\">+</i>Créer un champ…</button>"
      + "<button type=\"button\" class=\"cmd\" data-cmd=\"undo\"" + (psiOn && d.canUndo ? "" : " disabled") + "><i aria-hidden=\"true\">↶</i>Annuler la dernière modification</button>"
      + "<p class=\"small\">" + esc(d.lastChange ? "Dernière : " + d.lastChange : "Aucune modification du modèle.") + "</p>"
      + (psiOn ? "" : "<p class=\"small\">" + (d.workflow && d.workflow.locked
        ? "Ce dossier est « " + esc(d.workflow.statusTitle) + " » : sa structure ne change plus."
        : can("publication")
        ? "Réservé au niveau " + esc(cap(d.levels[d.levels.length - 1])) + "."
        : "Votre rôle (" + esc(me.roleTitle) + ") ne permet pas de modifier la structure.") + "</p>")
      + "</div>";
    return html;
  }

  function renderStatus() {
    var n = Object.keys(state.errors).length, p = Object.keys(pending).length;
    var s = $("status");
    s.className = "status" + (n ? " bad" : (p ? " warn" : ""));
    s.textContent = n ? n + " saisie(s) refusée(s) (" + Object.keys(state.errors).join(", ") + ")"
      : (p ? p + " saisie(s) en attente d’envoi" : "Toutes les valeurs sont valides");
    $("save").disabled = n > 0 || p > 0 || saving;
  }

  function render() {
    var d = state.data;
    $("levels").innerHTML = d.levels.map(function (lv) {
      return "<button type=\"button\" data-level=\"" + lv + "\" aria-pressed=\"" + (lv === d.level) + "\">" + esc(cap(lv)) + "</button>";
    }).join("");
    $("requiredOnly").checked = state.requiredOnly;
    $("count").textContent = d.context + " · " + plural(d.fields.length, "champ affiché", "champs affichés") + ", " + plural(d.hidden.length, "masqué", "masqués");
    renderDossierState(d.dossier);
    renderBacklinks(d.backlinks || []);
    renderFlow(d.workflow);
    renderNotCarried(d.notCarried || [], !!(d.workflow && d.workflow.locked));
    renderUpgrade(d.upgrade);
    if ($("dossierJournal").open) { loadDossierJournal(); }
    $("a4Link").href = dossierUrl(dossierId) + "/a4?level=" + encodeURIComponent(d.level);
    if (d.dossier && d.dossier.model) {
      $("crumbDomain").textContent = d.title;
      $("crumbDomain").href = domainUrl(d.dossier.model);
      $("crumbSectorWrap").hidden = !d.dossier.sector;
      if (d.dossier.sector) { $("crumbSector").textContent = d.dossier.sectorTitle; $("crumbSector").href = sectorUrl(d.dossier.sector); }
    }
    $("title").textContent = d.title;
    document.title = d.title + " — AXΨL";
    $("display").options[0].textContent = "Selon le niveau (" + DISPLAYS[autoDisplay(d)] + ")";
    $("display").value = state.display || "";
    renderForm();
    renderStatus();
    // Tout apparaît d''un coup, à la place des blocs de chargement : rien ne bouge.
    $("formLoading").hidden = true;
    $("formContent").hidden = false;
  }

  /* EX-08-09 — les valeurs qu''une nouvelle version du document n''a pas
     reprises : jamais perdues, en lecture seule ; les recopier ou les ignorer. */
  function renderNotCarried(list, locked) {
    $("ncBox").hidden = !list.length;
    $("ncList").innerHTML = list.map(function (v) {
      var versions = v.from && v.to ? "Version " + v.from + " → version " + v.to : "";
      return "<li><div class=\"nc-main\"><p><strong>" + esc(v.label) + "</strong></p>"
        + "<p class=\"nc-value\" id=\"ncValue-" + v.id + "\">" + esc(v.text || "—") + "</p>"
        + "<p class=\"nc-meta\">" + [esc(v.reason || ""), versions, v.pending ? "Gardée à l’enregistrement du dossier" : ""].filter(Boolean).join(" · ") + "</p></div>"
        + "<div class=\"nc-acts\"><button type=\"button\" class=\"ghost small\" data-nccopy=\"" + v.id + "\" aria-label=\"Copier la valeur de " + esc(v.label) + "\">Copier</button>"
        + (locked ? "" : "<button type=\"button\" class=\"ghost small\" data-ncignore=\"" + v.id + "\" aria-label=\"Ignorer la valeur de " + esc(v.label) + "\">Ignorer</button>")
        + "</div></li>";
    }).join("");
  }
  /* EX-08-06 — une version plus récente du modèle que ce brouillon n''a pas
     prise seul (la matrice de compatibilité demande sa confirmation) :
     ce qui changerait pour lui, et le bouton pour y passer. */
  function changeText(c) { return (c.label ? "« " + c.label + " » : " : "") + c.detail; }
  function renderUpgrade(u) {
    $("upgradeBox").hidden = !u;
    if (!u) { return; }
    var mine = u.changes.filter(function (c) { return c.confirm; });
    $("upgradeText").textContent = "Le modèle est en version " + u.to + " ; ce dossier est en version " + u.from
      + ". Il n’y passe pas seul : " + (mine.length > 1 ? "ces modifications demandent" : "cette modification demande") + " votre confirmation.";
    $("upgradeList").innerHTML = u.changes.map(function (c) {
      return "<li" + (c.confirm ? " class=\"confirm\"" : "") + ">" + esc(changeText(c)) + "</li>";
    }).join("");
    $("upgradeGo").textContent = "Passer à la version " + u.to;
  }
  $("upgradeGo").addEventListener("click", function () {
    post(api("migrate")).then(function (r) {
      if (r.offline) { return; }
      if (r.error) { toast(r.error); return; }
      toast("Le dossier est passé à la version " + r.modelVersion + " du modèle.");
      reloadView();
    });
  });
  $("ncList").addEventListener("click", function (e) {
    var copy = e.target.closest("[data-nccopy]"), ignore = e.target.closest("[data-ncignore]");
    if (copy) {
      var v = (state.data.notCarried || []).filter(function (x) { return String(x.id) === copy.getAttribute("data-nccopy"); })[0];
      if (!v) { return; }
      var done = function () { toast("Valeur copiée : collez-la dans le champ de votre choix."); };
      var select = function () {
        var r = document.createRange();
        r.selectNodeContents($("ncValue-" + v.id));
        window.getSelection().removeAllRanges();
        window.getSelection().addRange(r);
        toast("La valeur est sélectionnée : copiez-la avec Ctrl+C.");
      };
      if (navigator.clipboard && window.isSecureContext) { navigator.clipboard.writeText(v.text || "").then(done, select); } else { select(); }
      return;
    }
    if (ignore) {
      post(api("not-carried/" + encodeURIComponent(ignore.getAttribute("data-ncignore")) + "/ignore")).then(function (r) {
        if (r.offline) { return; }
        if (r.error) { toast(r.error); return; }
        toast("Valeur ignorée : elle reste gardée dans le dossier.");
        reloadView();
      });
    }
  });

  // « Lié à » : les fiches d''autres documents qui citent ce dossier.
  function renderBacklinks(links) {
    var box = $("backlinks");
    box.hidden = !links.length;
    box.innerHTML = links.length ? "Lié à : " + links.map(function (l) {
      return "<a href=\"" + dossierUrl(l.id) + "\">" + esc(l.id) + "</a> <span class=\"muted\">(" + esc(l.modelTitle) + ")</span>";
    }).join(", ") : "";
  }

  function focusField(label) {
    if (state.focus === label) { return; }
    state.focus = label;
    document.querySelectorAll(".cell").forEach(function (c) {
      var on = c.getAttribute("data-focus") === label;
      c.classList.toggle("sel", on);
      var w = c.querySelector(".why");
      if (w) { w.setAttribute("aria-expanded", on); }
    });
    $("side").innerHTML = renderSide();
  }

  var lastWrite = Promise.resolve();
  function write(el) {
    var label = el.getAttribute("data-label"), f = field(label), value;
    if (el.type === "checkbox") { value = el.checked; }
    else if (f.type === "number" || f.type === "integer" || f.type === "money") { value = el.value === "" ? null : Number(el.value); }
    else if (f.type === "select" || f.type === "date" || f.type === "datetime" || f.type === "reference") { value = el.value === "" ? null : el.value; }
    else { value = el.value; }
    lastWrite = post(api("field"), { label: label, value: value }).then(function (r) {
      var cell = el.closest(".cell");
      var old = cell.querySelector(".error, .help, .pending");
      if (old) { old.remove(); }
      if (r.offline) {
        pending[label] = value;
        var w = document.createElement("p");
        w.className = "pending"; w.textContent = "Pas encore envoyé : sera envoyé dès que Pharo répond.";
        el.closest(".check") ? el.closest(".check").after(w) : el.after(w);
        renderStatus();
        return;
      }
      delete pending[label];
      if (r.error) { state.errors[label] = r.error; } else {
        delete state.errors[label]; markUnsaved(); applyUpdates(r.updates);
        // La valeur gardée par Pharo : un identifiant remis au format, un courriel sans espaces.
        f.value = Object.prototype.hasOwnProperty.call(r, "value") && f.type !== "password" ? r.value : value;
        if ((f.type === "identifier" || f.type === "email" || f.type === "phone") && el.value !== (f.value || "")) { el.value = f.value || ""; }
        if (f.type === "reference") { referenceChosen(f, el, r.copied); }
        applyConditions();
      }
      el.classList.toggle("err", !!r.error);
      if (r.error) {
        el.setAttribute("aria-invalid", "true");
        var p = document.createElement("p");
        p.className = "error"; p.setAttribute("role", "alert"); p.textContent = r.error;
        el.closest(".check") ? el.closest(".check").after(p) : el.after(p);
      } else {
        el.removeAttribute("aria-invalid");
        var expl = f.explanations[state.data.level];
        if (showsHelp() && expl) {
          var h = document.createElement("p"); h.className = "help"; h.textContent = expl;
          el.closest(".check") ? el.closest(".check").after(h) : el.after(h);
        }
      }
      renderStatus();
    });
  }

  // Une fiche choisie : son nom, son lien, et les valeurs recopiées dans les cases.
  function referenceChosen(f, el, copied) {
    var chosen = (f.choices || []).filter(function (c) { return c.id === f.value; })[0];
    f.displayValue = f.value ? (chosen ? chosen.label : f.value) : null;
    var note = $(el.id + "-ref");
    if (note) { note.innerHTML = referenceNote(f); }
    var names = Object.keys(copied || {});
    names.forEach(function (label) {
      var g = field(label);
      if (!g) { return; }
      g.value = copied[label];
      delete state.errors[label];
      document.querySelectorAll("[data-label]").forEach(function (box) {
        if (box.getAttribute("data-label") !== label) { return; }
        if (box.type === "checkbox") { box.checked = g.value === true; } else { box.value = g.value == null ? "" : g.value; }
        box.classList.remove("err");
        box.removeAttribute("aria-invalid");
        var cell = box.closest(".cell"), old = cell && cell.querySelector(".error");
        if (old) { old.remove(); }
      });
    });
    if (names.length) { toast(plural(names.length, "valeur recopiée", "valeurs recopiées") + " depuis « " + f.displayValue + " »."); }
    // M07 : lien dynamique : les champs repris passent en lecture seule (ou s''ouvrent si on retire la fiche).
    if (f.link === "dynamique") { load(); }
  }

  // Les calculs et les tableaux recalculés par Pharo après une saisie.
  function applyUpdates(updates) {
    Object.keys(updates || {}).forEach(function (label) {
      var f = field(label);
      if (!f) { return; }
      if (f.type === "table" && Array.isArray(f.value) && Array.isArray(updates[label])) {
        // Seules les colonnes calculées viennent de Pharo : les cases saisies
        // restent celles de la page (une saisie peut être partie depuis).
        f.value.forEach(function (row, r) {
          var server = updates[label][r] || {};
          f.columns.forEach(function (c) { if (c.type === "computed") { row[c.label] = server[c.label] === undefined ? null : server[c.label]; } });
        });
      } else {
        f.value = updates[label];
      }
      if (f.type === "computed") {
        document.querySelectorAll("[data-computed]").forEach(function (o) {
          if (o.getAttribute("data-computed") === label) { o.textContent = fmtValue(f.value, f.currency); }
        });
      }
      if (f.type === "table") {
        var box = tableBox(label);
        if (!box) { return; }
        box.querySelectorAll("tbody tr").forEach(function (tr, r) {
          tr.querySelectorAll("[data-out]").forEach(function (o) {
            var row = f.value[r] || {};
            var col = f.columns[Number(o.getAttribute("data-out"))];
            o.textContent = fmtValue(row[col.label], col.currency);
          });
        });
      }
    });
  }
  function tableBox(label) {
    return Array.prototype.filter.call(document.querySelectorAll("[data-table]"), function (b) { return b.getAttribute("data-table") === label; })[0];
  }
  // Un tableau s''envoie en entier (ses colonnes saisies) ; Pharo renvoie les calculs.
  // Les envois d''un tableau partent l''un après l''autre : chacun porte tout
  // le tableau, lu au moment de partir. Envoyés ensemble, une réponse
  // ancienne pouvait arriver la dernière et effacer une saisie plus récente.
  var tableQueue = Promise.resolve();
  function writeTable(box, focusAfter) {
    var label = box.getAttribute("data-table"), f = field(label), rows;
    tableQueue = tableQueue.then(function () {
      rows = (f.value || []).map(function (row) {
        var out = {};
        f.columns.forEach(function (c) { if (c.type !== "computed") { out[c.label] = row[c.label] == null ? null : row[c.label]; } });
        return out;
      });
      return post(api("field"), { label: label, value: rows });
    }).then(function (r) {
      var cell = box.closest(".cell"), old = cell && cell.querySelector(":scope > .error, :scope > .help, :scope > .pending");
      if (old) { old.remove(); }
      if (r.offline) {
        pending[label] = rows;
        var w = document.createElement("p");
        w.className = "pending"; w.textContent = "Pas encore envoyé : sera envoyé dès que Pharo répond.";
        box.after(w);
        renderStatus();
        return;
      }
      delete pending[label];
      if (r.error) {
        state.errors[label] = r.error;
        var p = document.createElement("p");
        p.className = "error"; p.setAttribute("role", "alert"); p.textContent = r.error;
        box.after(p);
      } else {
        delete state.errors[label];
        markUnsaved();
        applyUpdates(r.updates);
      }
      renderStatus();
      if (focusAfter) { focusAfter(); }
    }).catch(function () {});
    lastWrite = tableQueue;
  }
  function redrawTable(box, focusSelector) {
    var f = field(box.getAttribute("data-table"));
    var wrap = document.createElement("div");
    wrap.innerHTML = tableHtml(f, box.id);
    var fresh = wrap.firstChild;
    box.replaceWith(fresh);
    var target = focusSelector && fresh.querySelector(focusSelector);
    if (target) { target.focus(); }
    return fresh;
  }
  document.addEventListener("click", function (e) {
    var add = e.target.closest("[data-addrow]"), del = e.target.closest("[data-delrow]");
    if (!add && !del) { return; }
    var box = e.target.closest("[data-table]"), f = field(box.getAttribute("data-table"));
    f.value = (f.value || []).slice();
    if (add) {
      f.value.push({});
      box = redrawTable(box, "tbody tr:last-child [data-col]");
    } else {
      f.value.splice(Number(del.getAttribute("data-delrow")), 1);
      box = redrawTable(box, "[data-addrow]");
    }
    writeTable(box);
  });

  /* Ψ optimiste : la modification s''affiche tout de suite, d''après ce que
     Pharo va faire (predict), puis Pharo confirme. S''il refuse, l''écran
     revient tel qu''il était. Les commandes partent dans l''ordre (une
     annulation ne double jamais la création qu''elle annule). La pastille
     donne les trois temps : à l''écran, confirmé par Pharo, et dans le
     moteur Ψ lui-même. */
  var psiQueue = Promise.resolve(), psiWaiting = 0, psiBefore = [];
  function copyData(d) { return JSON.parse(JSON.stringify(d)); }
  function ms(x) { return x < 10 ? x.toFixed(1).replace(".", ",") : String(Math.round(x)); }
  // Annuler : l''écran d''avant la dernière modification Ψ faite ici, avec
  // les valeurs saisies depuis.
  function undoScreen(back) {
    return function (data) {
      var values = {}, keep = state.focus;
      data.fields.forEach(function (x) { values[x.label] = x.value; });
      Object.keys(data).forEach(function (k) { delete data[k]; });
      Object.assign(data, copyData(back));
      data.fields.forEach(function (x) { if (Object.prototype.hasOwnProperty.call(values, x.label)) { x.value = values[x.label]; } });
      if (!data.fields.some(function (x) { return x.label === keep; })) { state.focus = data.fields.length ? data.fields[0].label : null; }
    };
  }
  function psi(path, body, done, predict) {
    var t0 = performance.now(), before = null, gen = navGen, back = null;
    if (predict === "undo") {
      back = psiBefore.pop() || null;
      predict = back && undoScreen(back);
    }
    if (predict && state.data) {
      before = copyData(state.data);
      try {
        predict(state.data);
        state.data.canUndo = true;
        state.data.lastChange = done;
        render();
      } catch {
        state.data = before;
        before = null;
        render();
      }
    }
    var shown = performance.now() - t0;
    if (before) {
      if (!back) { psiBefore.push(before); }
      document.documentElement.setAttribute("data-psi-ms", ms(shown));
      liveNote("Ψ à l’écran en " + ms(shown) + " ms · Pharo confirme…");
    }
    psiWaiting++;
    psiQueue = psiQueue.then(function () { return post(api(path), body); }).then(function (r) {
      psiWaiting--;
      if (gen !== navGen) { return; }
      var total = performance.now() - t0;
      if (r.error) {
        // Refusé : l''écran revient tel qu''il était (Pharo a le dernier mot).
        if (before) { if (back) { psiBefore.push(back); } else { psiBefore.pop(); } state.data = before; render(); }
        toast("Ψ refusé : " + r.error + (before ? " L’écran est revenu comme avant." : ""));
        return;
      }
      document.documentElement.setAttribute("data-psi-confirm-ms", ms(total));
      liveNote([done,
        before ? "À l’écran en " + ms(shown) + " ms, confirmé par Pharo en " + ms(total) + " ms." : "Fait par Pharo en " + ms(total) + " ms.",
        r.pharoMicroseconds != null ? "Moteur Ψ : " + ms(r.pharoMicroseconds / 1000) + " ms." : ""]);
      // La dernière commande de la file relit le formulaire tel que Pharo l''a.
      if (!psiWaiting) { return load(); }
    });
    return psiQueue;
  }

  var TYPE_CHOICES = [["string", "Texte"], ["number", "Nombre"], ["boolean", "Oui / Non"], ["date", "Date"], ["select", "Liste de choix"]];

  /* Boîte de dialogue de la page (remplace prompt/confirm du navigateur).
     spec : { title, text, submit, danger, fields: [ { name, label, kind: "text"|"textarea"|"select",
     options: [[valeur, libellé]], value, required, hint, showIf: function (valeurs) } ] }
     Renvoie une promesse : les valeurs saisies, ou null si on annule. */
  function ask(spec) {
    return new Promise(function (resolve) {
      var dlg = $("modal");
      var fields = spec.fields || [];
      var body = fields.map(function (f, i) {
        var id = "m-" + f.name, ctl;
        if (f.kind === "select") {
          ctl = "<select class=\"in\" id=\"" + id + "\" name=\"" + f.name + "\">" + f.options.map(function (o) {
            return "<option value=\"" + esc(o[0]) + "\"" + (o[0] === f.value ? " selected" : "") + ">" + esc(o[1]) + "</option>";
          }).join("") + "</select>";
        } else if (f.kind === "textarea") {
          ctl = "<textarea class=\"in\" id=\"" + id + "\" name=\"" + f.name + "\">" + esc(f.value || "") + "</textarea>";
        } else {
          ctl = "<input class=\"in\" id=\"" + id + "\" name=\"" + f.name + "\" value=\"" + esc(f.value || "") + "\"" + (f.required ? " required" : "") + " autocomplete=\"off\">";
        }
        return "<div class=\"fld\" data-field=\"" + i + "\"><label for=\"" + id + "\">" + esc(f.label) + (f.required ? " <span class=\"req\">*</span>" : "") + "</label>" + ctl
          + (f.hint ? "<p class=\"hint\">" + esc(f.hint) + "</p>" : "") + "</div>";
      }).join("");
      dlg.innerHTML = "<form method=\"dialog\" novalidate><div class=\"mh\"><h2 id=\"modal-title\">" + esc(spec.title) + "</h2>"
        + (spec.text ? "<p>" + esc(spec.text) + "</p>" : "") + "</div>"
        + (body ? "<div class=\"mb\">" + body + "<p class=\"merr\" role=\"alert\"></p></div>" : "")
        + "<div class=\"mf\"><button type=\"button\" class=\"ghost\" data-cancel>Annuler</button>"
        + "<button type=\"submit\" class=\"" + (spec.danger ? "danger" : "primary") + "\">" + esc(spec.submit || "Valider") + "</button></div></form>";
      var form = dlg.querySelector("form");
      function values() {
        var v = {};
        fields.forEach(function (f) { v[f.name] = form.elements[f.name].value.trim(); });
        return v;
      }
      function refresh() {
        var v = values();
        fields.forEach(function (f, i) {
          var box = form.querySelector("[data-field=\"" + i + "\"]");
          box.hidden = f.showIf ? !f.showIf(v) : false;
        });
      }
      function close(result) { dlg.close(); resolve(result); }
      form.addEventListener("change", refresh);
      form.addEventListener("input", refresh);
      form.querySelector("[data-cancel]").addEventListener("click", function () { close(null); });
      dlg.oncancel = function (e) { e.preventDefault(); close(null); };
      form.addEventListener("submit", function (e) {
        e.preventDefault();
        var v = values();
        var missing = fields.filter(function (f, i) {
          return f.required && !v[f.name] && !form.querySelector("[data-field=\"" + i + "\"]").hidden;
        });
        if (missing.length) {
          form.querySelector(".merr").textContent = "À remplir : " + missing.map(function (f) { return f.label; }).join(", ");
          form.elements[missing[0].name].focus();
          return;
        }
        close(v);
      });
      refresh();
      dlg.showModal();
      var first = form.querySelector("input, select, textarea");
      if (first) { first.focus(); if (first.select) { first.select(); } }
    });
  }

  function levelChoices() {
    return state.data.levels.map(function (lv) { return [lv, cap(lv)]; });
  }

  function command(cmd) {
    var d = state.data, f = field(state.focus);
    if (cmd === "rename") {
      ask({ title: "Renommer le champ", text: "Ψ modifie le modèle : le champ garde sa valeur et ses explications.", submit: "Renommer",
        fields: [{ name: "label", label: "Nouveau nom", value: f.label, required: true }] }).then(function (v) {
        if (v && v.label !== f.label) {
          var old = f.label;
          state.focus = v.label;
          psi("psi/rename", { oldLabel: old, newLabel: v.label }, "Ψ : « " + old + " » s’appelle maintenant « " + v.label + " ».", function (data) {
            if (data.fields.some(function (x) { return x.label === v.label; })) { throw new Error("no-predict"); }
            field(old).label = v.label;
          });
        }
      });
    } else if (cmd === "level") {
      ask({ title: "Changer le niveau", text: "À partir de quel niveau « " + f.label + " » est-il visible ?", submit: "Changer",
        fields: [{ name: "level", label: "Visible à partir du niveau", kind: "select", options: levelChoices(), value: f.requiredLevel }] }).then(function (v) {
        if (v && v.level !== f.requiredLevel) {
          psi("psi/set-level", { label: f.label, level: v.level }, "Ψ : « " + f.label + " » est visible à partir du niveau " + cap(v.level) + ".", function (data) {
            var at = data.fields.indexOf(field(f.label));
            data.fields[at].requiredLevel = v.level;
            data.fields[at].level = v.level;
            // Réservé à un niveau au-dessus de celui de la page : il passe dans les champs masqués.
            if (data.levels.indexOf(v.level) > data.levels.indexOf(data.level)) {
              data.fields.splice(at, 1);
              (data.hidden = data.hidden || []).push({ label: f.label, requiredLevel: v.level, section: f.section, reason: "réservé au niveau " + cap(v.level) });
              state.focus = data.fields.length ? data.fields[Math.min(at, data.fields.length - 1)].label : null;
            }
          });
        }
      });
    } else if (cmd === "explain") {
      ask({ title: "Modifier l’explication", text: "« Pourquoi ce champ ? » pour « " + f.label + " ».", submit: "Enregistrer",
        fields: [
          { name: "level", label: "Pour le niveau", kind: "select", options: levelChoices().concat([["*", "Tous les niveaux"]]), value: d.level },
          { name: "text", label: "Explication", kind: "textarea", value: f.explanations[d.level] || "" }] }).then(function (v) {
        if (!v) { return; }
        var body = { label: f.label, text: v.text };
        if (v.level !== "*") { body.level = v.level; }
        psi("psi/explain", body, "Ψ : explication mise à jour.", function (data) {
          var x = data.fields.filter(function (g) { return g.label === f.label; })[0];
          (v.level === "*" ? data.levels : [v.level]).forEach(function (lv) { x.explanations[lv] = v.text; });
        });
      });
    } else if (cmd === "remove") {
      ask({ title: "Supprimer « " + f.label + " » ?", text: "Ψ retire ce champ du modèle. Vous pourrez l’annuler avec « Annuler la dernière modification ».", submit: "Supprimer", danger: true })
        .then(function (v) {
          if (!v) { return; }
          psi("psi/remove-field", { label: f.label }, "Ψ : champ « " + f.label + " » supprimé.", function (data) {
            var at = data.fields.indexOf(field(f.label));
            data.fields.splice(at, 1);
            state.focus = data.fields.length ? data.fields[Math.min(at, data.fields.length - 1)].label : null;
          });
        });
    } else if (cmd === "create") {
      ask({ title: "Créer un champ", text: "Ψ ajoute un champ au modèle, pendant l’exécution.", submit: "Créer le champ",
        fields: [
          { name: "label", label: "Nom du champ", required: true },
          { name: "type", label: "Type", kind: "select", options: TYPE_CHOICES, value: "string" },
          { name: "options", label: "Choix proposés", required: true, hint: "Séparés par des virgules, par exemple : Faible, Moyen, Élevé",
            showIf: function (v) { return v.type === "select"; } },
          { name: "level", label: "Visible à partir du niveau", kind: "select", options: levelChoices(), value: d.level },
          { name: "explanation", label: "Explication (facultative)", kind: "textarea", hint: "Affichée dans « Pourquoi ce champ ? », à tous les niveaux." }] }).then(function (v) {
        if (!v) { return; }
        var body = { label: v.label, type: v.type, level: v.level };
        if (v.type === "select") { body.options = v.options.split(",").map(function (o) { return o.trim(); }).filter(Boolean); }
        if (v.explanation) { body.explanation = v.explanation; }
        state.focus = v.label;
        psi("psi/create-field", body, "Ψ : champ « " + v.label + " » créé.", function (data) {
          if (data.fields.some(function (x) { return x.label === v.label; })) { throw new Error("no-predict"); }
          var expl = {};
          data.levels.forEach(function (lv) { expl[lv] = v.explanation || ""; });
          data.fields.push({ label: v.label, type: v.type, level: v.level, requiredLevel: v.level, value: v.type === "boolean" ? false : null,
            required: false, section: null, explanations: expl, psiCreated: true, help: v.explanation || "", options: body.options });
          if (data.levels.indexOf(v.level) > data.levels.indexOf(data.level)) { throw new Error("no-predict"); }
        });
      });
    } else if (cmd === "undo") {
      psi("psi/undo", {}, "Ψ annulé.", "undo");
    }
  }

  document.addEventListener("click", function (e) {
    var t = e.target.closest("[data-level],[data-why],[data-cmd],[data-go],[data-step],[data-finish],[data-q],[data-focus]");
    if (!t) { return; }
    if (t.hasAttribute("data-q")) { state.fromReview = true; moveTo(Number(t.getAttribute("data-q"))); return; }
    if (t.hasAttribute("data-level")) { state.level = t.getAttribute("data-level"); state.step = 0; state.q = 0; state.fromReview = false; writeUrl(); load(); }
    else if (t.hasAttribute("data-go")) { go(Number(t.getAttribute("data-go"))); }
    else if (t.hasAttribute("data-step")) { moveTo(Number(t.getAttribute("data-step"))); }
    else if (t.hasAttribute("data-finish")) { go(0); }
    else if (t.hasAttribute("data-why")) { focusField(t.getAttribute("data-why")); }
    else if (t.hasAttribute("data-cmd")) { command(t.getAttribute("data-cmd")); }
    else if (t.hasAttribute("data-focus") && e.target.closest("label")) { focusField(t.getAttribute("data-focus")); }
  });
  document.addEventListener("focusin", function (e) {
    var c = e.target.closest && e.target.closest("[data-focus]");
    if (c && e.target.hasAttribute("data-label")) { focusField(c.getAttribute("data-focus")); }
  });
  document.addEventListener("change", function (e) {
    if (e.target.id === "requiredOnly") { state.requiredOnly = e.target.checked; load(); }
    else if (e.target.id === "display") { state.display = DISPLAYS[e.target.value] ? e.target.value : null; state.step = 0; state.q = 0; state.fromReview = false; writeUrl(); renderForm(); }
    else if (e.target.hasAttribute("data-label")) { write(e.target); }
    else if (e.target.hasAttribute("data-col") && e.target.closest("[data-table]")) {
      var box = e.target.closest("[data-table]"), f = field(box.getAttribute("data-table"));
      var c = f.columns[Number(e.target.getAttribute("data-col"))], r = Number(e.target.getAttribute("data-row"));
      var v = e.target.value === "" ? null : (c.type === "number" || c.type === "money" ? Number(e.target.value) : e.target.value);
      f.value = (f.value || []).slice();
      f.value[r] = Object.assign({}, f.value[r] || {});
      f.value[r][c.label] = v;
      writeTable(box);
    }
  });
  // M04 : cocher les choix d''une liste multiple.
  document.addEventListener("change", function (e) {
    var box = e.target.closest && e.target.closest("[data-multisel]");
    if (!box) { return; }
    var label = box.getAttribute("data-multisel"), f = field(label), group = box.closest(".refmulti");
    var picked = Array.prototype.map.call(group.querySelectorAll("input:checked"), function (i) { return i.value; });
    var value = picked.length ? picked : null;
    lastWrite = post(api("field"), { label: label, value: value }).then(function (r) {
      if (r.offline) { toast("Pharo ne répond pas : le choix n’a pas été envoyé. Réessayez dans un instant."); return; }
      if (r.error) { state.errors[label] = r.error; } else {
        delete state.errors[label];
        f.value = Object.prototype.hasOwnProperty.call(r, "value") ? r.value : value;
        markUnsaved(); applyUpdates(r.updates); applyConditions();
      }
      redrawCell(label, "[data-multisel][value=\"" + (window.CSS && CSS.escape ? CSS.escape(box.value) : box.value) + "\"]");
      renderStatus();
    });
  });
  // M07 : chercher une fiche dans la liste ; cocher plusieurs fiches.
  document.addEventListener("input", function (e) {
    var box = e.target.closest && e.target.closest("[data-refsearch]");
    if (!box) { return; }
    var f = field(box.getAttribute("data-refsearch")), q = box.value.trim().toLowerCase();
    var target = $(box.getAttribute("aria-controls"));
    if (!f || !target) { return; }
    if (f.multiple) {
      target.querySelectorAll("li").forEach(function (li) {
        var input = li.querySelector("input");
        li.hidden = !input.checked && !refMatches({ id: input.value, label: li.textContent }, q);
      });
    } else {
      target.innerHTML = refOptions(f, q);
    }
  });
  document.addEventListener("change", function (e) {
    var box = e.target.closest && e.target.closest("[data-refmulti]");
    if (!box) { return; }
    var label = box.getAttribute("data-refmulti"), f = field(label), group = box.closest(".refmulti");
    var ids = Array.prototype.map.call(group.querySelectorAll("input:checked"), function (i) { return i.value; });
    var value = ids.length ? ids : null;
    lastWrite = post(api("field"), { label: label, value: value }).then(function (r) {
      if (r.offline) { toast("Pharo ne répond pas : le choix n’a pas été envoyé. Réessayez dans un instant."); return; }
      if (r.error) { state.errors[label] = r.error; } else {
        delete state.errors[label];
        f.value = value;
        f.displayValue = value ? value.map(function (v) { return refName(f, v); }).join(", ") : null;
        markUnsaved(); applyUpdates(r.updates); applyConditions();
      }
      redrawCell(label, "[data-refmulti][value=\"" + (window.CSS && CSS.escape ? CSS.escape(box.value) : box.value) + "\"]");
      renderStatus();
    });
  });

  // Étape D : envoyer, remplacer ou retirer un fichier ; signer.
  function redrawCell(label, focusSelector) {
    var f = field(label), cell = null;
    document.querySelectorAll(".cell").forEach(function (c) { if (c.getAttribute("data-focus") === label) { cell = c; } });
    if (!f || !cell) { return; }
    var wrap = document.createElement("div");
    wrap.innerHTML = renderCell(f, cell.classList.contains("big"));
    var fresh = wrap.firstChild;
    cell.replaceWith(fresh);
    lockForm();
    var target = focusSelector && fresh.querySelector(focusSelector);
    if (target) { target.focus(); }
  }
  function sendAttachment(label, value) {
    var f = field(label);
    lastWrite = post(api("field"), { label: label, value: value }).then(function (r) {
      if (r.offline) { toast("Pharo ne répond pas : le fichier n’a pas été envoyé. Réessayez dans un instant."); return; }
      if (r.error) {
        state.errors[label] = r.error;
      } else {
        delete state.errors[label];
        f.value = r.value || null;
        markUnsaved();
        applyUpdates(r.updates);
        toast(value
          ? (f.type === "signature" ? "Signature enregistrée." : "« " + f.value.name + " » ajouté (" + f.value.sizeText + ").")
          : (f.type === "signature" ? "Signature effacée." : "Fichier retiré."));
      }
      redrawCell(label, !r.error && f.value ? "[data-unattach]" : "[data-file],[data-signame]");
      renderStatus();
    });
  }
  function readFile(file) {
    return new Promise(function (resolve, reject) {
      var reader = new FileReader();
      reader.onerror = function () { reject(new Error("illisible")); };
      reader.onload = function () { resolve(String(reader.result)); };
      reader.readAsDataURL(file);
    });
  }
  document.addEventListener("change", function (e) {
    var input = e.target.closest && e.target.closest("[data-file]");
    if (!input || !input.files || !input.files[0]) { return; }
    var label = input.getAttribute("data-file"), f = field(label), file = input.files[0];
    if (f.maxSize && file.size > f.maxSize) {
      state.errors[label] = "« " + file.name + " » dépasse la taille permise (" + (f.maxSizeText || "2 Mo") + ").";
      redrawCell(label, "[data-file]");
      return;
    }
    readFile(file).then(function (data) { sendAttachment(label, { name: file.name, data: data }); }, function () {
      state.errors[label] = "Ce fichier ne se lit pas.";
      redrawCell(label, "[data-file]");
    });
  });
  function clearPad(canvas) {
    canvas.getContext("2d").clearRect(0, 0, canvas.width, canvas.height);
    canvas.signed = false;
    canvas.typed = false;
  }
  function padPoint(canvas, e) {
    var r = canvas.getBoundingClientRect();
    return { x: (e.clientX - r.left) * canvas.width / r.width, y: (e.clientY - r.top) * canvas.height / r.height };
  }
  document.addEventListener("click", function (e) {
    var b = e.target.closest("[data-unattach],[data-sigclear],[data-sigsave]");
    if (!b) { return; }
    if (b.hasAttribute("data-unattach")) { sendAttachment(b.getAttribute("data-unattach"), null); return; }
    var box = b.closest(".sig"), canvas = box.querySelector("canvas"), name = box.querySelector("[data-signame]");
    if (b.hasAttribute("data-sigclear")) { clearPad(canvas); name.value = ""; name.focus(); return; }
    if (!canvas.signed) { toast("Signez d’abord dans le cadre, ou tapez votre nom."); name.focus(); return; }
    sendAttachment(b.getAttribute("data-sigsave"), { name: "signature.png", data: canvas.toDataURL("image/png") });
  });
  // Signer à la souris, au doigt ou au stylet (le cadre garde le pointeur).
  document.addEventListener("pointerdown", function (e) {
    var canvas = e.target.closest && e.target.closest("[data-sigpad]");
    if (!canvas) { return; }
    e.preventDefault();
    if (canvas.setPointerCapture) { canvas.setPointerCapture(e.pointerId); }
    if (canvas.typed) {
      clearPad(canvas);
      canvas.closest(".sig").querySelector("[data-signame]").value = "";
    }
    var ctx = canvas.getContext("2d"), pt = padPoint(canvas, e);
    ctx.lineWidth = 3; ctx.lineCap = "round"; ctx.lineJoin = "round"; ctx.strokeStyle = "#111";
    ctx.beginPath(); ctx.moveTo(pt.x, pt.y); ctx.lineTo(pt.x + 0.1, pt.y + 0.1); ctx.stroke();
    canvas.drawing = true;
    canvas.signed = true;
  });
  document.addEventListener("pointermove", function (e) {
    var canvas = e.target.closest && e.target.closest("[data-sigpad]");
    if (!canvas || !canvas.drawing) { return; }
    var pt = padPoint(canvas, e), ctx = canvas.getContext("2d");
    ctx.lineTo(pt.x, pt.y);
    ctx.stroke();
  });
  ["pointerup", "pointercancel"].forEach(function (type) {
    document.addEventListener(type, function (e) {
      var canvas = e.target.closest && e.target.closest("[data-sigpad]");
      if (canvas) { canvas.drawing = false; }
    });
  });
  // Signer au clavier : le nom tapé, écrit à la main dans le cadre.
  document.addEventListener("input", function (e) {
    var name = e.target.closest && e.target.closest("[data-signame]");
    if (!name) { return; }
    var canvas = name.closest(".sig").querySelector("canvas"), ctx = canvas.getContext("2d"), text = name.value.trim(), size = 60;
    clearPad(canvas);
    if (!text) { return; }
    ctx.fillStyle = "#111"; ctx.textAlign = "center"; ctx.textBaseline = "middle";
    do {
      ctx.font = "italic " + size + "px \"Segoe Script\", \"Brush Script MT\", \"Snell Roundhand\", cursive";
      size -= 4;
    } while (ctx.measureText(text).width > canvas.width - 40 && size > 16);
    ctx.fillText(text, canvas.width / 2, canvas.height / 2);
    canvas.signed = true;
    canvas.typed = true;
  });
  document.addEventListener("keydown", function (e) {
    var el = e.target;
    if (e.key !== "Enter" || !state.data || display() !== "question" || !el.closest || !el.closest(".cell.big")) { return; }
    if (el.tagName === "INPUT" && el.type !== "checkbox" && el.hasAttribute("data-label")) { e.preventDefault(); go(state.fromReview ? questions().length - state.q : 1); }
  });
  function invalidText(r) {
    return "Impossible d’enregistrer, champs invalides :\n" + r.invalid.map(function (i) { return "– " + i.label + " : " + i.message; }).join("\n");
  }
  var saving = false;
  $("save").addEventListener("click", function () {
    if (saving) { return; }
    saving = true;
    $("save").textContent = "Enregistrement…";
    renderStatus();
    post(api("save")).then(function (r) {
      saving = false;
      $("save").textContent = "Enregistrer";
      renderStatus();
      if (r.error) { toast(r.error); return; }
      if (!r.saved) { toast(invalidText(r)); return; }
      state.data.dossier.saved = true;
      state.data.dossier.unsaved = false;
      renderDossierState(state.data.dossier);
      toast("Dossier « " + dossierId + " » enregistré.");
      // EX-08-08 : un passage de version vient d''être daté (panneau, historique).
      if ((state.data.notCarried || []).some(function (v) { return v.pending; })) { reloadView(); }
    });
  });
  $("saveAs").addEventListener("click", function () {
    ask({ title: "Enregistrer sous", text: "Une copie de ce dossier, sous un autre nom.", submit: "Enregistrer",
      fields: [{ name: "name", label: "Nom du nouveau dossier", value: dossierId + " (copie)", required: true,
        hint: "Pas de / \\ : dans le nom." }] }).then(function (v) {
      if (!v) { return; }
      post(api("save-as"), { name: v.name }).then(function (r) {
        if (r.error) { toast(r.error); return; }
        if (!r.saved) { toast(invalidText(r)); return; }
        navigate(dossierUrl(r.id) + location.search);
      });
    });
  });
  $("reset").addEventListener("click", function () {
    ask({ title: "Réinitialiser ?", text: "Repartir d’un objet vide, sans les saisies ni les modifications Ψ. Le fichier enregistré ne change pas tant que vous n’enregistrez pas.", submit: "Réinitialiser", danger: true })
      .then(function (v) { if (v) { post(api("reset")).then(function () { load(); toast("Réinitialisé."); }); } });
  });

  function renderDossierState(info) {
    var box = $("dossierState");
    box.hidden = !info;
    if (!info) { return; }
    var ok = !!(info.saved && !info.unsaved);
    box.querySelector(".dot").classList.toggle("ok", ok);
    $("dossierText").textContent = ok ? "Enregistré" : (info.saved ? "Modifications non enregistrées" : "Pas encore enregistré");
  }
  function markUnsaved() {
    if (state.data && state.data.dossier) { state.data.dossier.unsaved = true; renderDossierState(state.data.dossier); }
  }
  function showMissing(message) {
    state.data = null;
    $("formView").innerHTML = "<div class=\"empty\"><p>" + esc(message) + "</p><a class=\"primary linkbtn\" href=\"/domaines\">Voir les dossiers</a></div>";
    $("bar").hidden = true;
  }

  /* Accueil : la liste des dossiers. */
  /* Domaines métier : les classes qui déclarent descriptionForAXPL (les
     « modèles » du serveur). On choisit le domaine avant de créer un dossier. */
  function stateBadge(d) {
    // M09 : hors Brouillon, le statut du circuit dit tout (le dossier est enregistré).
    if (d.status && d.status !== "brouillon") { return flowBadge(d.status, d.statusTitle); }
    return d.saved && !d.unsaved ? "<span class=\"state\">Enregistré</span>"
      : "<span class=\"state warn\">" + (d.saved ? "Modifié" : "Non enregistré") + "</span>";
  }

  /* M09 — le circuit du dossier : statut, actions permises au rôle,
     historique et commentaires. Le serveur décide (permissions, règles,
     dossier complet) ; la page propose et affiche. */
  var FLOW_TONE = { soumis: "wait", "en-validation": "wait", "en-correction": "bad", valide: "ok", rejete: "bad" };
  var FLOW_TEXT = {
    soumettre: "Le dossier part en validation et ne se modifie plus, sauf si vous retirez la soumission.",
    retirer: "Le dossier redevient un brouillon modifiable.",
    prendre: "Vous devenez responsable de sa validation.",
    valider: "Le dossier est validé et verrouillé : pour le changer, il faudra le rouvrir.",
    rejeter: "Le dossier redevient modifiable, avec votre commentaire, pour être corrigé puis soumis à nouveau.",
    corriger: "Le dossier revient à la personne qui l’a soumis, avec votre motif : elle le corrige puis vous le renvoie.",
    renvoyer: "Le dossier repart chez son responsable, en validation, et ne se modifie plus.",
    archiver: "Le dossier est archivé : il ne changera plus.",
    rouvrir: "Le dossier redevient un brouillon modifiable. Dites pourquoi : cela reste dans son historique."
  };
  function flowBadge(status, title) {
    return "<span class=\"wf" + (FLOW_TONE[status] ? " " + FLOW_TONE[status] : "") + "\">" + esc(title) + "</span>";
  }
  function flowName(w, login) {
    var ev = w.history.filter(function (e) { return (e.by === login && e.name) || (e.responsible === login && e.responsibleName); }).pop();
    return ev ? (ev.by === login && ev.name ? ev.name : ev.responsibleName) : login;
  }
  function flowLockText(w) {
    var back = w.actions.filter(function (a) { return a.to === "brouillon"; })[0];
    return "Ce dossier est « " + w.statusTitle + " » : il ne se modifie plus." + (back ? " Pour le changer : « " + back.title + " »." : "");
  }
  function renderFlow(w) {
    $("flowBox").hidden = !w;
    if (!w) { return; }
    $("flowStatus").innerHTML = flowBadge(w.status, w.statusTitle);
    var who = [];
    if (w.submittedBy) { who.push("soumis par " + flowName(w, w.submittedBy)); }
    if (w.responsible) { who.push("responsable : " + flowName(w, w.responsible)); }
    $("flowWho").textContent = who.join(" · ");
    // EX-08-03 : la version du modèle avec laquelle ce dossier s''affiche.
    var v = $("flowVersion");
    v.hidden = !w.modelVersion;
    if (w.modelVersion) {
      v.innerHTML = "<strong>Version " + esc(String(w.modelVersion)) + " du modèle</strong>"
        + (w.modelLatest && w.modelLatest !== w.modelVersion
          ? (w.locked ? " · le modèle est en version " + esc(String(w.modelLatest)) + " ; ce dossier, " + esc((w.statusTitle || "").toLowerCase()) + ", garde la sienne."
            : " · le modèle est en version " + esc(String(w.modelLatest)) + " : ce dossier y passera à son prochain enregistrement.")
          : "");
    }
    $("flowLine").innerHTML = flowLine(w);
    $("flowActions").innerHTML = w.actions.map(function (a) {
      var main = a.id === "soumettre" || a.id === "valider";
      return "<button type=\"button\" class=\"" + (main ? "primary" : "ghost") + "\" data-flow=\"" + esc(a.id) + "\""
        + (a.allowed ? "" : " disabled aria-describedby=\"flowWhy-" + esc(a.id) + "\"") + ">" + esc(a.title) + "</button>";
    }).join("")
      // EX-09-06 : confier le dossier en cours, ou le réaffecter.
      + (w.canAssign ? "<button type=\"button\" class=\"ghost\" id=\"flowAssign\">" + (w.responsible ? "Réaffecter…" : "Confier à…") + "</button>" : "")
      + w.actions.filter(function (a) { return !a.allowed; }).map(function (a) {
      return "<p class=\"flow-why\" id=\"flowWhy-" + esc(a.id) + "\">" + esc(a.reason) + "</p>";
    }).join("");
    $("flowActions").hidden = !w.actions.length && !w.canAssign;
    var events = w.history.slice().reverse();
    $("flowHistorySum").textContent = events.length ? "Historique (" + events.length + ")" : "Historique : rien pour l’instant";
    $("flowEvents").innerHTML = events.map(function (e) {
      var moved = e.from !== e.to;
      return "<li><p class=\"ev-head\"><strong>" + esc(e.title) + "</strong>"
        + (moved ? " <span class=\"muted\">→ " + esc(flowStateTitle(e.to)) + "</span>" : "")
        + (e.responsible ? " <span class=\"muted\">" + (e.previous ? esc(e.previousName || e.previous) + " → " : "→ ") + esc(e.responsibleName || e.responsible) + "</span>" : "") + "</p>"
        + "<p class=\"ev-meta\">" + esc(e.name || e.by || "AXΨL") + " · " + esc(frStamp(e.at)) + "</p>"
        + (e.comment ? "<p class=\"ev-comment\">" + esc(e.comment) + "</p>" : "") + "</li>";
    }).join("");
    $("flowComment").hidden = !w.canComment;
  }
  /* M13 — le journal d''un dossier, chargé à l''ouverture de son volet. */
  $("dossierJournal").addEventListener("toggle", function () { if ($("dossierJournal").open) { loadDossierJournal(); } });
  function loadDossierJournal() {
    get(api("journal?limit=100")).then(function (events) {
      if (events.offline) { return; }
      $("dossierJournalList").innerHTML = events.error ? "<li>" + esc(events.error) + "</li>"
        : events.length ? events.map(function (e) { return journalItem(e, false); }).join("") : "<li class=\"muted\">Rien pour l’instant.</li>";
    });
  }
  /* La frise du circuit (comme le suivi d''une commande) : les étapes
     franchies, l''étape actuelle et celles à venir, avec leur date. */
  function flowLine(w) {
    var hist = w.history || [], s = w.status;
    var reached = function (id) {
      var at = null;
      hist.forEach(function (e) { if (e.to === id && e.from !== e.to) { at = e.at; } });
      return at;
    };
    var path = ["brouillon", "soumis"];
    // EX-10-01 : en correction, le dossier revient vers son auteur avant la validation.
    if (s === "en-correction") { path.push("en-correction"); }
    if (s === "en-validation" || s === "en-correction" || hist.some(function (e) { return e.to === "en-validation"; })) { path.push("en-validation"); }
    path.push(s === "rejete" ? "rejete" : "valide");
    if (s === "archive" || s === "valide") { path.push("archive"); }
    if (path.indexOf(s) < 0) { return ""; }
    var cur = path.indexOf(s);
    return path.map(function (id, i) {
      var kind = i < cur ? "done" : (i === cur ? (id === "rejete" ? "bad" : "now") : "next");
      var at = i === 0 && !reached(id) ? (hist.length ? hist[0].at : null) : reached(id);
      var label = { done: "étape franchie", now: "étape actuelle", bad: "étape actuelle", next: "étape à venir" }[kind];
      return "<li class=\"fl-" + kind + "\"" + (i === cur ? " aria-current=\"step\"" : "") + ">"
        + "<span class=\"fl-dot\" aria-hidden=\"true\">" + (kind === "done" ? "✓" : (kind === "bad" ? "✕" : i + 1)) + "</span>"
        + "<span class=\"fl-t\">" + esc(flowStateTitle(id)) + "</span><span class=\"sr-only\"> " + label + "</span>"
        + (at && kind !== "next" ? "<span class=\"fl-d\">" + esc(frStamp(at)) + "</span>" : "") + "</li>";
    }).join("");
  }
  var FLOW_STATES = { brouillon: "Brouillon", soumis: "Soumis", "en-validation": "En validation", "en-correction": "En correction", valide: "Validé", rejete: "Rejeté", archive: "Archivé" };
  function flowStateTitle(id) { return FLOW_STATES[id] || id; }
  function flowAction(id) {
    var w = state.data.workflow, a = w.actions.filter(function (x) { return x.id === id; })[0];
    if (!a || !a.allowed) { return; }
    var needs = a.comment === "required";
    ask({
      title: a.title + " ?", text: FLOW_TEXT[a.id] || "", submit: a.title, danger: a.id === "rejeter",
      fields: [{ name: "comment", label: needs ? "Commentaire" : "Commentaire (facultatif)", kind: "textarea", required: needs }]
    }).then(function (v) {
      if (!v) { return; }
      post(api("workflow"), { action: a.id, comment: v.comment }).then(function (r) {
        if (r.offline) { return; }
        if (r.error) { toast(r.error); return; }
        toast("Dossier « " + dossierId + " » : " + r.statusTitle + ".");
        load();
      });
    });
  }
  $("flowActions").addEventListener("click", function (e) {
    var b = e.target.closest("[data-flow]");
    if (b) { flowAction(b.getAttribute("data-flow")); }
    if (e.target.closest("#flowAssign")) { flowAssign(); }
  });
  /* EX-09-06 : un responsable unique ; chaque réaffectation est dans l''historique. */
  function flowAssign() {
    var w = state.data.workflow, people = w.assignees || [];
    if (!people.length) { toast("Personne d’autre ne peut recevoir ce dossier."); return; }
    ask({
      title: w.responsible ? "Réaffecter le dossier" : "Confier le dossier",
      text: w.responsible ? "Il est confié à " + flowName(w, w.responsible) + ". Le changement reste dans son historique." : "La personne choisie en devient le responsable.",
      submit: w.responsible ? "Réaffecter" : "Confier",
      fields: [
        { name: "to", label: "Nouveau responsable", kind: "select", options: people.map(function (p) { return [p.login, p.name || p.login]; }) },
        { name: "comment", label: w.responsible ? "Motif (facultatif)" : "Commentaire (facultatif)", kind: "textarea" }
      ]
    }).then(function (v) {
      if (!v) { return; }
      post(api("assign"), { to: v.to, comment: v.comment }).then(function (r) {
        if (r.offline) { return; }
        if (r.error) { toast(r.error); return; }
        toast("Dossier « " + dossierId + " » confié à " + flowName(r, r.responsible) + ".");
        load();
      });
    });
  }
  $("flowComment").addEventListener("submit", function (e) {
    e.preventDefault();
    var text = $("flowText").value.trim();
    $("flowCommentErr").textContent = text ? "" : "Écrivez d’abord votre commentaire.";
    if (!text) { $("flowText").focus(); return; }
    post(api("comments"), { text: text }).then(function (r) {
      if (r.offline) { return; }
      if (r.error) { $("flowCommentErr").textContent = r.error; return; }
      $("flowText").value = "";
      state.data.workflow = r;
      renderFlow(r);
      toast("Commentaire ajouté.");
    });
  });
  function plural(n, one, many) { return n + " " + (n > 1 ? many : one); }

  function docCard(m, list) {
    var count = list.filter(function (d) { return d.model === m.model; }).length;
    return "<li><a class=\"domain\" href=\"" + esc(domainUrl(m.model)) + "\"><span class=\"dtitle\">" + esc(m.title) + "</span>"
      + "<span class=\"dclass\">" + esc(m.model) + "</span>"
      + (m.kind === "domaine" ? "<span class=\"dkind\">Créé sur le web</span>" : "")
      + (m.archived ? "<span class=\"wf\">Archivé</span>" : "")
      + "<span class=\"dmeta\">" + plural(m.fields, "champ", "champs") + " · " + plural(count, "dossier", "dossiers") + "</span></a></li>";
  }
  /* Accueil : les domaines d''activité (Hôpital, École…), puis les
     documents qui ne sont rangés dans aucun domaine. */
  function loadDomains() {
    return Promise.all([get("/api/sectors"), get("/api/models"), get("/api/dossiers")]).then(function (res) {
      var sectors = res[0], models = res[1], list = res[2];
      if (sectors.offline || models.offline || list.offline) { $("homeCount").textContent = "Pharo ne répond pas"; return; }
      if (sectors.error || models.error || list.error) { toast(sectors.error || models.error || list.error); return; }
      var loose = models.filter(function (m) { return !m.sector; });
      $("homeCount").textContent = plural(sectors.length, "domaine", "domaines") + " · " + plural(models.length, "document", "documents")
        + " · choisissez un domaine, puis un document";
      var unread = list.filter(function (d) { return !d.model; }).length;
      var sectorCard = function (sec) {
        var dossiers = list.filter(function (d) { return sec.documents.some(function (m) { return m.model === d.model; }); }).length;
        return "<li><a class=\"sector\" href=\"" + esc(sectorUrl(sec.id)) + "\">"
          + "<span class=\"dbadges\">" + (sec.category && sec.category !== "autre" ? "<span class=\"dkind cat\">" + esc(sec.categoryTitle) + "</span>" : "")
          + (sec.state && sec.state !== "actif" ? "<span class=\"wf" + (sec.state === "archive" ? "" : " wait") + "\">" + esc(sec.stateTitle) + "</span>" : "") + "</span>"
          + "<span class=\"dtitle\">" + esc(sec.title) + "</span>"
          + (sec.description ? "<span class=\"tdesc\">" + esc(sec.description) + "</span>" : "")
          + "<span class=\"dnames\">" + (sec.documents.length ? esc(sec.documents.slice(0, 4).map(function (m) { return m.title; }).join(" · ")) + (sec.documents.length > 4 ? " …" : "") : "Aucun document pour l’instant") + "</span>"
          + "<span class=\"dmeta\">" + plural(sec.documents.length, "document", "documents") + " · " + plural(dossiers, "dossier", "dossiers") + "</span></a></li>";
      };
      var archived = sectors.filter(function (x) { return x.state === "archive"; });
      sectors = sectors.filter(function (x) { return x.state !== "archive"; });
      $("dossierList").innerHTML = "<h2 class=\"sec-title\">Domaines</h2><ul class=\"domains sectors\">" + sectors.map(sectorCard).join("")
        // Toujours en dernier : on peut toujours créer un domaine.
        + "<li><button type=\"button\" class=\"domain-add\" id=\"newSector\"><span class=\"plus\" aria-hidden=\"true\">+</span>"
        + "<span class=\"dtitle\">Nouveau domaine</span><span class=\"dhint\">Un métier, un service, une activité</span></button></li></ul>"
        + (archived.length ? "<details class=\"archived\" id=\"archivedSectors\"><summary>" + plural(archived.length, "domaine archivé", "domaines archivés") + "</summary><ul class=\"domains sectors\">" + archived.map(sectorCard).join("") + "</ul></details>" : "")
        + "<h2 class=\"sec-title\">" + (sectors.length ? "Documents sans domaine" : "Documents") + "</h2>"
        + "<ul class=\"domains\">" + loose.map(function (m) { return docCard(m, list); }).join("")
        + "<li><a class=\"domain-add\" id=\"newDocument\" href=\"/nouveau-domaine\"><span class=\"plus\" aria-hidden=\"true\">+</span>"
        + "<span class=\"dtitle\">Nouveau document</span><span class=\"dhint\">Décrire ses champs, sans code</span></a></li></ul>"
        + (unread ? "<p class=\"note-unread\">" + plural(unread, "dossier n’a", "dossiers n’ont") + " pas pu être lu(s) (classe absente de cette image).</p>" : "");
    });
  }
  function newSector() {
    ask({ title: "Nouveau domaine", text: "Un domaine regroupe les documents d’un même métier : fiches, factures, demandes…", submit: "Créer",
      fields: [{ name: "title", label: "Nom du domaine", required: true, hint: "Le nom d’un métier, d’un service ou d’une activité." }] }).then(function (v) {
      if (!v) { return; }
      post("/api/sectors", { title: v.title }).then(function (r) {
        if (r.offline) { return; }
        if (r.error) { toast(r.error); return; }
        navigate(sectorUrl(r.id) + "?ok=cree");
      });
    });
  }

  /* Un domaine d''activité : ses documents, et de quoi en ajouter. */
  var sector = null, sectorChoicesCache = null;
  function sectorChoices() {
    if (sectorChoicesCache) { return Promise.resolve(sectorChoicesCache); }
    return get("/api/sector-categories").then(function (c) {
      if (c.offline || c.error) { return { categories: [], states: [] }; }
      sectorChoicesCache = c;
      return c;
    });
  }
  function loadSector() {
    return Promise.all([get("/api/sectors"), get("/api/dossiers")]).then(function (res) {
      var sectors = res[0], list = res[1];
      if (sectors.offline || list.offline) { $("homeCount").textContent = "Pharo ne répond pas"; return; }
      if (sectors.error || list.error) { toast(sectors.error || list.error); return; }
      sector = sectors.filter(function (x) { return x.id === sectorId; })[0] || null;
      $("homeCrumb").hidden = false;
      if (!sector) {
        document.title = "Domaine inconnu — AXΨL";
        $("homeTitle").textContent = "Domaine inconnu";
        $("homeCrumbSectorWrap").hidden = true;
        $("homeCrumbName").textContent = sectorId;
        $("homeCount").textContent = sectorId;
        $("dossierList").innerHTML = "<div class=\"empty\"><p>Aucun domaine « " + esc(sectorId) + " ».</p><a class=\"primary linkbtn\" href=\"/domaines\">Voir les domaines</a></div>";
        return;
      }
      document.title = sector.title + " — AXΨL";
      $("homeCrumbName").textContent = sector.title;
      var dossiers = list.filter(function (d) { return sector.documents.some(function (m) { return m.model === d.model; }); }).length;
      if (addMatch) { return loadAddDocument(); }
      $("homeTitle").textContent = sector.title;
      $("homeCount").textContent = (sector.category !== "autre" ? sector.categoryTitle + " · " : "") + plural(sector.documents.length, "document", "documents") + " · " + plural(dossiers, "dossier", "dossiers")
        + (sector.state !== "actif" ? " · " + sector.stateTitle : "");
      // Comme pour un document : « Modifier » en vue, le reste dans « Plus d’actions ».
      $("domainActions").innerHTML = "<button type=\"button\" class=\"ghost\" id=\"renameSector\">Modifier</button>"
        + "<details class=\"more\" id=\"domainMore\"><summary class=\"ghost linkbtn\">Plus d’actions</summary><div class=\"menu\">"
        + "<a id=\"sectorLetterhead\" href=\"" + esc(sectorUrl(sector.id)) + "/en-tete\">En-tête et logo</a>"
        + "<button type=\"button\" id=\"duplicateSector\">Dupliquer</button>"
        + "<button type=\"button\" class=\"danger-item\" id=\"deleteSector\">Supprimer le domaine</button>"
        + "</div></details>";
      $("domainActions").hidden = false;
      var done = new URLSearchParams(location.search).get("ok");
      if (done) {
        toast(done === "cree" ? "Domaine « " + sector.title + " » créé. Ajoutez-y ses documents." : "Document ajouté au domaine « " + sector.title + " ».");
        history.replaceState(null, "", location.pathname);
      }
      var stateNote = sector.state === "actif" ? "" : "<p class=\"sector-note\" id=\"sectorState\" role=\"note\">" + (sector.state === "archive"
        ? "Domaine archivé : ses dossiers se consultent, mais on n’y crée plus de dossiers ni n’y range de documents. Pour le rouvrir : « Modifier », état « Actif »."
        : "Domaine désactivé : ses dossiers se consultent et se modifient, mais on n’y crée plus de nouveaux dossiers.") + "</p>";
      $("dossierList").innerHTML = (sector.description ? "<p class=\"sector-desc\" id=\"sectorDescription\">" + esc(sector.description) + "</p>" : "") + stateNote
        + "<ul class=\"domains\">" + sector.documents.map(function (m) { return docCard(m, list); }).join("")
        + (sector.state === "archive" ? "</ul>" : "<li><a class=\"domain-add\" id=\"addDocument\" href=\"" + esc(sectorUrl(sector.id)) + "/ajouter\"><span class=\"plus\" aria-hidden=\"true\">+</span>"
        + "<span class=\"dtitle\">Ajouter un document</span><span class=\"dhint\">Un modèle prêt, un document existant ou une page vide</span></a></li></ul>");
    });
  }
  // Ajouter un document : un modèle prêt de la bibliothèque, un document existant, ou une page vide.
  var templates = [];
  function loadAddDocument() {
    return Promise.all([get("/api/templates"), get("/api/models")]).then(function (res) {
      if (res[0].offline || res[1].offline) { return; }
      templates = Array.isArray(res[0]) ? res[0] : [];
      var loose = Array.isArray(res[1]) ? res[1].filter(function (m) { return !m.sector; }) : [];
      $("homeCrumbSectorWrap").hidden = false;
      $("homeCrumbSector").textContent = sector.title;
      $("homeCrumbSector").href = sectorUrl(sector.id);
      $("homeCrumbName").textContent = "Ajouter un document";
      $("homeTitle").textContent = "Ajouter un document";
      document.title = "Ajouter un document — " + sector.title + " — AXΨL";
      $("homeCount").textContent = "Au domaine « " + sector.title + " ». Chaque document s’adapte ensuite : titre, champs, niveaux, explications.";
      $("dossierList").innerHTML = "<div class=\"tpl-filter\"><label for=\"tplCategory\">Catégorie</label><select class=\"in\" id=\"tplCategory\"><option value=\"\">Toutes</option>"
          + templateCategories().map(function (c) { return "<option>" + esc(c) + "</option>"; }).join("") + "</select></div>"
        + "<div id=\"tplGroups\">" + templateGroups("") + "</div>"
        + "<h2 class=\"sec-title\">Documents existants</h2>"
        + (loose.length ? "<ul class=\"dlist\">" + loose.map(function (m) {
            return "<li><span class=\"dname static\">" + esc(m.title) + "</span><span class=\"model\">" + esc(m.model) + "</span>"
              + "<button type=\"button\" class=\"ghost small\" data-adopt=\"" + esc(m.model) + "\" aria-label=\"Ranger ici : " + esc(m.title) + "\">Ranger ici</button></li>";
          }).join("") + "</ul>"
          : "<p class=\"small flush\">Tous les documents sont déjà rangés dans un domaine.</p>")
        + "<h2 class=\"sec-title\">Page vide</h2><div class=\"empty\"><p>Composer un document champ par champ.</p>"
        + "<a class=\"primary linkbtn\" id=\"blankDocument\" href=\"/nouveau-domaine?secteur=" + encodeURIComponent(sector.id) + "\">Nouveau document</a></div>";
    });
  }
  // M05 : la bibliothèque, par sorte de modèle ; filtrée par catégorie (les modèles sectoriels).
  var TEMPLATE_KINDS = [["prédéfini", "Modèles prêts", "Vierge ou prédéfinis, fournis avec AXΨL."],
    ["personnalisé", "Modèles de votre organisation", "Enregistrés depuis vos documents (« Enregistrer comme modèle »)."],
    ["partagé", "Modèles partagés", "Partagés par les organisations de la plateforme."]];
  function templateCategories() {
    var seen = [];
    templates.forEach(function (t) { if (seen.indexOf(t.category) < 0) { seen.push(t.category); } });
    return seen.sort(function (a, b) { return a.localeCompare(b, "fr"); });
  }
  function templateCard(t) {
    return "<li><div class=\"domain tpl\"><span class=\"dkind cat\">" + esc(t.category) + (t.kind === "vierge" ? " · vierge" : "") + "</span><span class=\"dtitle\">" + esc(t.title) + "</span>"
      + (t.description ? "<span class=\"tdesc\">" + esc(t.description) + "</span>" : "")
      + "<span class=\"dmeta\">" + plural(t.fields, "champ", "champs") + (t.appearance ? " · avec son en-tête" : "")
      + (t.kind === "partagé" && t.organisationName ? " · partagé par " + esc(t.organisationName) : "") + "</span>"
      + "<span class=\"tpl-actions\"><button type=\"button\" class=\"primary small\" data-template=\"" + esc(t.template) + "\" aria-label=\"Ajouter le modèle " + esc(t.title) + "\">Ajouter</button>"
      + (t.canDelete ? "<button type=\"button\" class=\"ghost small\" data-droptemplate=\"" + esc(t.template) + "\" aria-label=\"Retirer le modèle " + esc(t.title) + " de la bibliothèque\">Retirer</button>" : "")
      + "</span></div></li>";
  }
  function templateGroups(category) {
    return TEMPLATE_KINDS.map(function (k) {
      var list = templates.filter(function (t) { return (t.kind === k[0] || (k[0] === "prédéfini" && t.kind === "vierge")) && (!category || t.category === category); });
      if (!list.length && k[0] !== "prédéfini") { return ""; }
      return "<h2 class=\"sec-title\">" + k[1] + "</h2><p class=\"small flush\">" + k[2] + "</p>"
        + (list.length ? "<ul class=\"domains\">" + list.map(templateCard).join("") + "</ul>" : "<p class=\"small flush\">Aucun modèle dans cette catégorie.</p>");
    }).join("");
  }
  document.addEventListener("change", function (e) {
    if (e.target.id === "tplCategory") { $("tplGroups").innerHTML = templateGroups(e.target.value); }
  });
  // M05 : enregistrer un document comme modèle de la bibliothèque.
  function saveAsTemplate() {
    ask({ title: "Enregistrer « " + domain.title + " » comme modèle",
      text: "Le modèle garde la structure, les champs, les règles, les calculs, les explications, les niveaux d’accès et l’en-tête. Jamais les dossiers ni les valeurs saisies.",
      submit: "Enregistrer le modèle", fields: [
        { name: "title", label: "Nom du modèle", value: domain.title, required: true },
        { name: "description", label: "Description", kind: "textarea", value: "", hint: "À quoi sert ce modèle (300 caractères au plus)." },
        { name: "category", label: "Catégorie", value: "", hint: "Par exemple : Commerce, Santé, Éducation. Vide : Personnalisé." },
        { name: "shared", label: "Visible par", kind: "select", value: "non", options: [["non", "Votre organisation"], ["oui", "Toutes les organisations (modèle partagé)"]] }] }).then(function (v) {
      if (!v) { return; }
      post("/api/templates", { model: domain.model, title: v.title, description: v.description, category: v.category, shared: v.shared === "oui" }).then(function (r) {
        if (r.offline) { return; }
        if (r.error) { toast(r.error); return; }
        toast("Modèle « " + v.title + " » ajouté à la bibliothèque" + (r.kind === "partagé" ? ", partagé avec toutes les organisations." : " de votre organisation."));
      });
    });
  }
  document.addEventListener("click", function (e) {
    if (e.target.closest("#saveTemplate")) { saveAsTemplate(); return; }
    var drop = e.target.closest("[data-droptemplate]");
    if (drop) {
      var dt = templates.filter(function (x) { return x.template === drop.getAttribute("data-droptemplate"); })[0];
      ask({ title: "Retirer « " + dt.title + " » de la bibliothèque ?", text: "Les documents déjà créés d’après ce modèle restent.", submit: "Retirer", danger: true }).then(function (v) {
        if (!v) { return; }
        send("DELETE", "/api/templates/" + encodeURIComponent(dt.template)).then(function (r) {
          if (r.offline) { return; }
          if (r.error) { toast(r.error); return; }
          toast("Modèle « " + dt.title + " » retiré.");
          loadAddDocument();
        });
      });
    }
  });
  document.addEventListener("click", function (e) {
    if (e.target.closest("#newSector")) { newSector(); return; }
    var tpl = e.target.closest("[data-template]"), adopt = e.target.closest("[data-adopt]");
    if (tpl) {
      var t = templates.filter(function (x) { return x.template === tpl.getAttribute("data-template"); })[0];
      ask({ title: "Ajouter « " + t.title + " »", text: "Le document sera ajouté au domaine « " + sector.title + " ». Vous pourrez ensuite le modifier.", submit: "Ajouter",
        fields: [{ name: "title", label: "Nom du document", value: t.title, required: true }] }).then(function (v) {
        if (!v) { return; }
        post("/api/sectors/" + encodeURIComponent(sector.id) + "/documents", { template: t.template, title: v.title }).then(function (r) {
          if (r.offline) { return; }
          if (r.error) { toast(r.error); return; }
          navigate(domainUrl(r.id) + "?ok=cree");
        });
      });
    } else if (adopt) {
      post("/api/sectors/" + encodeURIComponent(sector.id) + "/documents", { model: adopt.getAttribute("data-adopt") }).then(function (r) {
        if (r.offline) { return; }
        if (r.error) { toast(r.error); return; }
        navigate(sectorUrl(sector.id) + "?ok=ajoute");
      });
    } else if (e.target.closest("#renameSector")) {
      sectorChoices().then(function (c) {
        ask({ title: "Modifier le domaine", submit: "Enregistrer", fields: [
          { name: "title", label: "Nom du domaine", value: sector.title, required: true },
          { name: "description", label: "Description", kind: "textarea", value: sector.description, hint: "À quoi sert ce domaine, pour qui (500 caractères au plus)." },
          { name: "category", label: "Catégorie", kind: "select", value: sector.category, options: c.categories.map(function (x) { return [x.id, x.title]; }) },
          { name: "state", label: "État", kind: "select", value: sector.state, options: c.states.map(function (x) { return [x.id, x.title]; }),
            hint: "Désactivé : plus de nouveaux dossiers. Archivé : de plus, plus de nouveaux documents." }] }).then(function (v) {
          if (!v) { return; }
          post("/api/sectors/" + encodeURIComponent(sector.id), v).then(function (r) {
            if (r.error) { toast(r.error); return; }
            if (!r.offline) { loadSector(); toast("Domaine modifié."); }
          });
        });
      });
    } else if (e.target.closest("#duplicateSector")) {
      ask({ title: "Dupliquer « " + sector.title + " »", submit: "Dupliquer",
        text: "Un nouveau domaine avec une copie modifiable de chacun de ses documents et de son en-tête. Les dossiers ne sont pas copiés.",
        fields: [{ name: "title", label: "Nom du nouveau domaine", value: sector.title + " (copie)", required: true }] }).then(function (v) {
        if (!v) { return; }
        post("/api/sectors/" + encodeURIComponent(sector.id) + "/duplicate", { title: v.title }).then(function (r) {
          if (r.offline) { return; }
          if (r.error) { toast(r.error); return; }
          try { sessionStorage.setItem("axpl-toast", "Domaine dupliqué : " + plural(r.documents, "document copié", "documents copiés") + "."); } catch { /* stockage indisponible */ }
          navigate(sectorUrl(r.id));
        });
      });
    } else if (e.target.closest("#deleteSector")) {
      ask({ title: "Supprimer le domaine « " + sector.title + " » ?", text: "Ses documents et leurs dossiers sont gardés : ils reviennent dans « Documents sans domaine ».", submit: "Supprimer", danger: true }).then(function (v) {
        if (!v) { return; }
        send("DELETE", "/api/sectors/" + encodeURIComponent(sector.id)).then(function (r) {
          if (r.error) { toast(r.error); return; }
          if (!r.offline) { navigate("/domaines"); }
        });
      });
    } else if (e.target.closest("#moveDocument")) {
      get("/api/sectors").then(function (sectors) {
        if (!Array.isArray(sectors)) { return; }
        ask({ title: "Changer de domaine", text: "Ranger « " + domain.title + " » dans un domaine d’activité.", submit: "Ranger",
          fields: [{ name: "sector", label: "Domaine", kind: "select", value: domain.sector || "",
            options: [["", "Aucun domaine"]].concat(sectors.map(function (x) { return [x.id, x.title]; })) }] }).then(function (v) {
          if (!v) { return; }
          post(api0("models/" + encodeURIComponent(domain.model) + "/sector"), { sector: v.sector || null }).then(function (r) {
            if (r.error) { toast(r.error); return; }
            if (!r.offline) { loadDomain(); toast(v.sector ? "Document rangé." : "Document retiré de son domaine."); }
          });
        });
      });
    }
  });
  function api0(path) { return "/api/" + path; }

  var domain = null;
  function loadDomain() {
    return Promise.all([get("/api/models"), get("/api/dossiers"), get("/api/sectors")]).then(function (res) {
      var models = res[0], list = res[1], sectors = Array.isArray(res[2]) ? res[2] : [];
      if (models.offline || list.offline) { $("homeCount").textContent = "Pharo ne répond pas"; return; }
      if (models.error || list.error) { toast(models.error || list.error); return; }
      domain = models.filter(function (m) { return m.model === domainId; })[0] || null;
      if (!domain) {
        document.title = "Document inconnu — AXΨL";
        $("homeTitle").textContent = "Document inconnu";
        $("homeCrumb").hidden = false;
        $("homeCrumbSectorWrap").hidden = true;
        $("homeCrumbName").textContent = domainId;
        $("domainActions").hidden = true;
        $("homeCount").textContent = domainId;
        $("newDossier").hidden = true;
        $("dossierList").innerHTML = "<div class=\"empty\"><p>Aucun document « " + esc(domainId) + " ».</p>"
          + "<a class=\"primary linkbtn\" href=\"/domaines\">Voir les domaines</a></div>";
        return;
      }
      var shown = list.filter(function (d) { return d.model === domain.model; });
      var mySector = sectors.filter(function (x) { return x.id === domain.sector; })[0];
      $("homeCrumbSectorWrap").hidden = !mySector;
      if (mySector) { $("homeCrumbSector").textContent = mySector.title; $("homeCrumbSector").href = sectorUrl(mySector.id); }
      $("homeTitle").textContent = domain.title;
      $("homeCrumbName").textContent = domain.title;
      document.title = domain.title + " — AXΨL";
      $("homeCount").textContent = domain.model + " · " + (shown.length ? plural(shown.length, "dossier", "dossiers") : "aucun dossier pour l’instant");
      // EX-08-07 : un document archivé n''accepte plus de nouveaux dossiers.
      var archived = !!domain.archived;
      $("newDossier").hidden = archived;
      $("domainArchived").hidden = !archived;
      // Un document créé sur le web se modifie et se supprime ; tout document se duplique.
      var editable = domain.kind === "domaine";
      // Les actions de tous les jours restent visibles ; les autres sont dans « Plus d’actions ».
      $("domainActions").innerHTML = (editable && !archived
        ? "<a class=\"ghost linkbtn\" id=\"editDomain\" href=\"" + esc(domainUrl(domain.model)) + "/modifier\">Modifier le document</a>" : "")
        + "<details class=\"more\" id=\"domainMore\"><summary class=\"ghost linkbtn\">Plus d’actions</summary><div class=\"menu\">"
        + "<a id=\"letterheadLink\" href=\"" + esc(domainUrl(domain.model)) + "/en-tete\">En-tête et logo</a>"
        + "<a id=\"copyDomain\" href=\"/nouveau-domaine?depuis=" + encodeURIComponent(domain.model) + "\">"
        + (editable ? "Dupliquer" : "Dupliquer en document modifiable") + "</a>"
        + (editable ? "<a id=\"versionsLink\" href=\"" + esc(domainUrl(domain.model)) + "/versions\">Versions</a>" : "")
        + "<button type=\"button\" id=\"saveTemplate\">Enregistrer comme modèle</button>"
        + "<button type=\"button\" id=\"moveDocument\">Changer de domaine…</button>"
        + (editable ? "<button type=\"button\" id=\"archiveDomain\">" + (archived ? "Désarchiver le document" : "Archiver le document") + "</button>" : "")
        + (editable ? "<button type=\"button\" class=\"danger-item\" id=\"deleteDomain\">Supprimer le document</button>" : "")
        + "</div></details>";
      $("domainActions").hidden = false;
      var done = new URLSearchParams(location.search).get("ok");
      if (done) {
        toast(done === "modifie" ? "Document « " + domain.title + " » enregistré." : "Document « " + domain.title + " » créé. Créez maintenant son premier dossier.");
        history.replaceState(null, "", location.pathname);
      }
      domainShown = shown;
      domainTable = null;
      renderDomainView();
    });
  }
  /* Les dossiers d''un document : en liste, en tableau (les valeurs de ses
     premiers champs, triables) ou en colonnes par statut (comme Airtable). */
  var DOSSIER_VIEWS = { liste: 1, tableau: 1, colonnes: 1 };
  var domainShown = [], domainTable = null, tableSort = { key: "updated", dir: -1 };
  function domainView() {
    var v = new URLSearchParams(location.search).get("vue");
    if (!DOSSIER_VIEWS[v]) { try { v = localStorage.getItem("axpl-vue"); } catch { v = null; } }
    return DOSSIER_VIEWS[v] ? v : "liste";
  }
  function dossierListHtml(shown) {
    return shown.length
      ? "<ul class=\"dlist\">" + shown.map(function (d) {
          return "<li><a class=\"dname\" href=\"" + esc(dossierUrl(d.id)) + "\">" + esc(d.id) + "</a>" + stateBadge(d)
            + (d.locked ? "" : "<button type=\"button\" class=\"ghost small\" data-delete=\"" + esc(d.id) + "\" aria-label=\"Supprimer le dossier " + esc(d.id) + "\">Supprimer</button>") + "</li>";
        }).join("") + "</ul>"
      : domain && domain.archived
        ? "<div class=\"empty\"><p>Ce document archivé n’a aucun dossier.</p></div>"
        : "<div class=\"empty\"><p>Créez le premier dossier de ce document.</p><button type=\"button\" class=\"primary\" data-new>Nouveau dossier</button></div>";
  }
  function renderDomainView() {
    var v = domainView(), shown = domainShown;
    $("dossierViews").hidden = !shown.length;
    $("dossierViews").querySelectorAll("[data-view]").forEach(function (b) { b.setAttribute("aria-pressed", String(b.getAttribute("data-view") === v)); });
    if (!shown.length || v === "liste") { $("dossierList").innerHTML = dossierListHtml(shown); return; }
    if (domainTable) { $("dossierList").innerHTML = v === "tableau" ? dossierTableHtml(domainTable) : dossierBoardHtml(domainTable); return; }
    $("dossierList").innerHTML = "<div class=\"skeleton short\" aria-hidden=\"true\"></div>";
    get("/api/models/" + encodeURIComponent(domain.model) + "/table").then(function (t) {
      if (t.offline) { return; }
      if (t.error) { toast(t.error); $("dossierList").innerHTML = dossierListHtml(shown); return; }
      domainTable = t;
      renderDomainView();
    });
  }
  function sortValue(row, key) {
    if (key === "id") { return row.id; }
    if (key === "status") { return row.statusTitle || row.status || ""; }
    if (key === "updated") { return row.updated || ""; }
    return (row.values || {})[key.slice(2)] || "";
  }
  function compareRows(a, b) {
    var x = sortValue(a, tableSort.key), y = sortValue(b, tableSort.key);
    var nx = Number(String(x).replace(",", ".")), ny = Number(String(y).replace(",", "."));
    var c = x !== "" && y !== "" && !isNaN(nx) && !isNaN(ny) ? nx - ny : String(x).localeCompare(String(y), "fr", { numeric: true });
    return c * tableSort.dir;
  }
  /* Les valeurs du tableau viennent de Pharo en texte brut (« 750000 ») :
     un nombre ou un montant s''affiche groupé (« 750 000 »), jamais un
     identifiant (NIF, numéro), d''après le type de la colonne. */
  var NUMBER_KINDS = { number: 1, integer: 1, money: 1, computed: 1 };
  function tableValue(t, c, v) {
    var kind = (t.kinds || [])[t.columns.indexOf(c)];
    if (!v || !NUMBER_KINDS[kind] || !/^-?[\d\s\u00a0\u202f]+([.,]\d+)?$/.test(v)) { return v; }
    var n = Number(v.replace(/[\s\u00a0\u202f]/g, "").replace(",", "."));
    return isFinite(n) ? n.toLocaleString("fr-FR", { maximumFractionDigits: 2 }) : v;
  }
  function dossierTableHtml(t) {
    var cols = [["id", "Dossier"], ["status", "Statut"]].concat(t.columns.map(function (c) { return ["c:" + c, c]; })).concat([["updated", "Modifié le"]]);
    // Une colonne dont toutes les valeurs sont des nombres s''aligne à droite.
    var numeric = {};
    t.columns.forEach(function (c) {
      var vals = t.dossiers.map(function (d) { return (d.values || {})[c] || ""; }).filter(Boolean);
      numeric[c] = vals.length > 0 && vals.every(function (v) { return /^-?[\d\s\u00a0\u202f]+([.,]\d+)?$/.test(v); });
    });
    var head = cols.map(function (c) {
      var on = tableSort.key === c[0];
      return "<th scope=\"col\"" + (numeric[c[1]] && c[0].indexOf("c:") === 0 ? " class=\"num\"" : "") + " aria-sort=\"" + (on ? (tableSort.dir > 0 ? "ascending" : "descending") : "none") + "\"><button type=\"button\" class=\"th-sort\" data-sort=\"" + esc(c[0]) + "\">"
        + esc(c[1]) + "<span class=\"sort-ic\" aria-hidden=\"true\">" + (on ? (tableSort.dir > 0 ? "▲" : "▼") : "↕") + "</span></button></th>";
    }).join("");
    var rows = t.dossiers.slice().sort(compareRows).map(function (d) {
      return "<tr><th scope=\"row\"><a class=\"dname\" href=\"" + esc(dossierUrl(d.id)) + "\">" + esc(d.id) + "</a></th><td>" + stateBadge(d) + "</td>"
        + t.columns.map(function (c) { return "<td" + (numeric[c] ? " class=\"num\"" : "") + ">" + esc(tableValue(t, c, (d.values || {})[c] || "")) + "</td>"; }).join("")
        + "<td class=\"nowrap\">" + (d.updated ? esc(frStamp(d.updated)) : "") + "</td></tr>";
    }).join("");
    return "<div class=\"dtable-wrap\" role=\"region\" aria-label=\"Dossiers en tableau\" tabindex=\"0\"><table class=\"dtable\"><thead><tr>" + head + "</tr></thead><tbody>" + rows + "</tbody></table></div>";
  }
  function dossierBoardHtml(t) {
    var known = {};
    t.states.forEach(function (s) { known[s.status] = true; });
    var cols = t.states.map(function (s, i) {
      var cards = t.dossiers.filter(function (d) { return (d.status || "brouillon") === s.status; });
      return "<section class=\"kcol tone-" + (STATUS_TONES[s.status] || "draft") + "\" aria-labelledby=\"kc-" + i + "\"><header><span class=\"tdot\" aria-hidden=\"true\"></span><h2 id=\"kc-" + i + "\">" + esc(s.title) + "</h2><span class=\"cpill\">" + cards.length + "</span></header>"
        + "<ul class=\"kcards\">" + (cards.length ? cards.map(function (d) {
          var vals = t.columns.map(function (c) { return tableValue(t, c, (d.values || {})[c] || ""); }).filter(Boolean).slice(0, 2);
          return "<li class=\"kcard\"><a class=\"dname\" href=\"" + esc(dossierUrl(d.id)) + "\">" + esc(d.id) + "</a>"
            + (vals.length ? "<p class=\"kmeta\">" + esc(vals.join(" · ")) + "</p>" : "")
            + (d.updated ? "<p class=\"ev-meta\">" + esc("modifié le " + frStamp(d.updated)) + "</p>" : "") + "</li>";
        }).join("") : "<li class=\"kempty\">Aucun dossier</li>") + "</ul></section>";
    }).join("");
    return "<div class=\"kboard\" role=\"region\" aria-label=\"Dossiers par statut\" tabindex=\"0\">" + cols + "</div>";
  }
  $("dossierViews").addEventListener("click", function (e) {
    var b = e.target.closest("[data-view]");
    if (!b) { return; }
    var v = b.getAttribute("data-view"), q = new URLSearchParams(location.search);
    try { localStorage.setItem("axpl-vue", v); } catch { /* stockage indisponible */ }
    if (v === "liste") { q.delete("vue"); } else { q.set("vue", v); }
    history.replaceState(null, "", location.pathname + (q.toString() ? "?" + q.toString() : ""));
    renderDomainView();
  });
  $("dossierList").addEventListener("click", function (e) {
    var b = e.target.closest("[data-sort]");
    if (!b || !domainTable) { return; }
    var key = b.getAttribute("data-sort");
    tableSort = { key: key, dir: tableSort.key === key ? -tableSort.dir : 1 };
    $("dossierList").innerHTML = dossierTableHtml(domainTable);
    var again = $("dossierList").querySelector("[data-sort=\"" + key + "\"]");
    if (again) { again.focus(); }
  });
  function reloadView() {
    if (sectorId) { return loadSector(); }
    if (lhModel) { return lh.dirty ? Promise.resolve() : loadLetterhead(); }
    // L''éditeur garde ce qui a été saisi : on ne le recharge pas au retour de Pharo.
    if (editorView) { return ed.fields.length ? Promise.resolve() : loadEditor(); }
    if (a4View) { return loadA4(); }
    if (dossierId) { return load(); }
    return domainId ? loadDomain() : loadDomains();
  }
  function newDossier() {
    if (!domain) { return; }
    // Un document numéroté propose son prochain numéro comme nom du dossier.
    get("/api/models/" + encodeURIComponent(domain.model) + "/next").then(function (r) {
      askNewDossier(r && r.number ? r.number : "");
    });
  }
  function askNewDossier(number) {
    ask({ title: "Nouveau dossier", text: "Document : " + domain.title + ". Un formulaire vide, que vous enregistrerez ensuite.", submit: "Créer",
      fields: [{ name: "name", label: "Nom du dossier", required: true, value: number,
        hint: number ? "Proposé : le prochain numéro, attribué au dossier. Pas de / \\ : dans le nom." : "Par exemple : dupont-2026. Pas de / \\ : dans le nom." }] }).then(function (v) {
      if (!v) { return; }
      post("/api/dossiers", { name: v.name, model: domain.model }).then(function (r) {
        if (r.error) { toast(r.error); return; }
        navigate(dossierUrl(r.id));
      });
    });
  }
  function deleteDossier(id) {
    ask({ title: "Supprimer « " + id + " » ?", text: "Le dossier et son fichier sont supprimés définitivement.", submit: "Supprimer", danger: true }).then(function (v) {
      if (!v) { return; }
      send("DELETE", "/api/dossiers/" + encodeURIComponent(id)).then(function (r) {
        if (r.error) { toast(r.error); return; }
        toast("Dossier « " + id + " » supprimé.");
        reloadView();
      });
    });
  }
  $("newDossier").addEventListener("click", newDossier);
  $("retry").addEventListener("click", ping);
  window.addEventListener("offline", goOffline);
  window.addEventListener("online", ping);
  document.addEventListener("click", function (e) {
    var b = e.target.closest("[data-delete]");
    if (b) { deleteDossier(b.getAttribute("data-delete")); }
    if (e.target.closest("[data-new]")) { newDossier(); }
  });

  /* Aperçu A4 : la même description, mise en page pour l''impression ou un
     PDF (« Enregistrer au format PDF » dans la fenêtre d''impression). Les
     options sont dans l''adresse, pour qu''un aperçu se partage tel quel. */
  var a4 = { level: "simple", blank: false, trace: false, sign: true };
  function readA4Options() {
    var q = new URLSearchParams(location.search);
    a4.level = q.get("level") || "simple";
    a4.blank = q.get("vierge") === "1";
    a4.trace = q.get("trace") === "1";
    a4.sign = q.get("signature") !== "0";
  }
  function writeA4Options() {
    var q = new URLSearchParams();
    q.set("level", a4.level);
    if (a4.blank) { q.set("vierge", "1"); }
    if (a4.trace) { q.set("trace", "1"); }
    if (!a4.sign) { q.set("signature", "0"); }
    history.replaceState(null, "", location.pathname + "?" + q.toString());
  }
  function frDate(iso) {
    var m = /^(\d{4})-(\d{2})-(\d{2})/.exec(iso || "");
    return m ? m[3] + "/" + m[2] + "/" + m[1] : iso;
  }
  /* Dates à la française, sans Intl : le premier Intl.DateTimeFormat d''une
     page charge les données de fuseaux horaires (une tâche longue, non
     attribuée, de plusieurs centaines de millisecondes). */
  function two(n) { return (n < 10 ? "0" : "") + n; }
  function frDay(d) { return two(d.getDate()) + "/" + two(d.getMonth() + 1) + "/" + d.getFullYear(); }
  function frClock(d) { return frDay(d) + " " + two(d.getHours()) + ":" + two(d.getMinutes()); }
  function frDateTime(text) {
    var d = new Date(text);
    return isNaN(d.getTime()) ? text : frClock(d);
  }
  function a4Table(f) {
    var cols = f.columns || [], rows = a4.blank ? [{}, {}, {}, {}] : (f.value || []);
    var num = function (c) { return c.type === "number" || c.type === "money" || c.type === "computed"; };
    return "<table class=\"lines\"><thead><tr>" + cols.map(function (c) {
      return "<th scope=\"col\"" + (num(c) ? " class=\"num\"" : "") + ">" + esc(c.label) + (c.currency ? " (" + esc(c.currency.symbol) + ")" : "") + "</th>";
    }).join("") + "</tr></thead><tbody>" + (rows.length ? rows.map(function (row) {
      return "<tr>" + cols.map(function (c) {
        var v = row[c.label];
        var text = a4.blank ? "" : (v == null || v === "" ? "" : (num(c) ? fmtValue(v, c.currency) : (c.type === "date" ? frDate(v) : v)));
        return "<td" + (num(c) ? " class=\"num\"" : "") + ">" + esc(text) + "</td>";
      }).join("") + "</tr>";
    }).join("") : "<tr><td colspan=\"" + cols.length + "\" class=\"empty-val\">Aucune ligne</td></tr>") + "</tbody></table>";
  }
  function a4Value(f) {
    var v = f.value;
    if (f.type === "table") { return a4Table(f); }
    if (f.type === "computed") { return a4.blank ? "<span class=\"fill\"><span class=\"sr-only\">À calculer</span></span>" : "<strong>" + esc(fmtValue(v, f.currency)) + "</strong>"; }
    if (a4.blank) {
      if (f.type === "signature" || f.type === "image") { return "<span class=\"fill tall\"><span class=\"sr-only\">" + (f.type === "signature" ? "À signer" : "Image") + "</span></span>"; }
      if (f.type === "longtext") { return "<span class=\"fill tall\"><span class=\"sr-only\">À remplir</span></span>"; }
      if (f.type === "boolean") { return "<span class=\"box\">☐ Oui</span><span class=\"box\">☐ Non</span>"; }
      if (f.type === "select" || f.type === "multiselect") { return f.options.map(function (o) { return "<span class=\"box\">☐ " + esc(o) + "</span>"; }).join(" "); }
      if (f.type === "date") { return "<span class=\"fill date\"><span>jj</span><span>mm</span><span>aaaa</span></span>"; }
      return "<span class=\"fill\"><span class=\"sr-only\">À remplir</span></span>";
    }
    if (f.type === "boolean") { return v === true ? "<span class=\"box\">☑ Oui</span><span class=\"box\">☐ Non</span>" : "<span class=\"box\">☐ Oui</span><span class=\"box\">☑ Non</span>"; }
    if (v === null || v === undefined || v === "") { return "<span class=\"empty-val\">Non renseigné</span>"; }
    if (f.type === "date") { return esc(frDate(v)); }
    if (f.type === "datetime") { return esc(frDate(String(v).slice(0, 10)) + " à " + String(v).slice(11, 16)); }
    if (f.type === "multiselect") { return esc((v || []).join(", ")); }
    if (f.type === "password") { return "••••••"; }
    if (f.type === "reference") { return esc(f.displayValue || v); }
    // Étape D
    if (f.type === "money") { return esc(fmtMoney(v, f.currency)); }
    if (f.type === "longtext") { return "<span class=\"multiline\">" + esc(v) + "</span>"; }
    if (f.type === "identifier") { return "<span class=\"ident\">" + esc(v) + "</span>"; }
    if (f.type === "signature") { return "<img class=\"a4-sig\" src=\"" + fileUrl(f) + "\" alt=\"Signature\">"; }
    if (f.type === "image") { return "<img class=\"a4-img\" src=\"" + fileUrl(f) + "\" alt=\"" + esc(v.name) + "\">"; }
    if (f.type === "file") { return "Pièce jointe : " + esc(v.name) + " <span class=\"empty-val\">(" + esc(v.sizeText) + ")</span>"; }
    return esc(v);
  }
  /* Une seule page A4 : la feuille est mesurée hors écran, à la taille
     exacte de la page imprimée (186 × 267 mm entre les marges), puis
     resserrée cran par cran (espacements, 3 puis 4 colonnes, police)
     jusqu''à ce qu''elle tienne. Au-delà du dernier cran (des dizaines de
     champs), elle s''imprime sur plusieurs pages. */
  var FITS = 4;
  function fitLevel(html) {
    var probe = document.createElement("div");
    probe.className = "sheet measure";
    probe.setAttribute("aria-hidden", "true");
    probe.innerHTML = html;
    document.body.appendChild(probe);
    var limit = 263 * 96 / 25.4;   // 267 mm moins une marge de sûreté
    var level = 0;
    for (; level <= FITS; level++) {
      probe.className = "sheet measure fit-" + level;
      if (probe.offsetHeight <= limit) { break; }
    }
    probe.remove();
    return level;
  }
  // Le haut de la feuille : l''en-tête du domaine (logo, organisation,
  // informations) d''un côté, le titre et les références du document de l''autre.
  function hasLetterhead(lh) { return !!(lh && (lh.name || (lh.lines || []).length || lh.logo)); }
  function infoHtml(lh) {
    var lines = (lh.lines || []).map(function (line) {
      var m = /^([^:]{1,30}?)\s*:\s*(.+)$/.exec(line);
      return "<p>" + (m ? "<b>" + esc(m[1]) + " :</b> " + esc(m[2]) : esc(line)) + "</p>";
    }).join("");
    return lh.name || lines ? "<div class=\"issuer-text\">" + (lh.name ? "<p class=\"org\">" + esc(lh.name) + "</p>" : "") + lines + "</div>" : "";
  }
  // Avec un en-tête, le haut de la feuille ne montre que ses deux blocs, le
  // logo et les informations, chacun à gauche ou à droite ; le titre reste
  // pour les lecteurs d''écran. Sur un même côté, le logo est au bord.
  function sheetHead(title, meta, lh) {
    if (!hasLetterhead(lh)) {
      return "<header class=\"shead\"><div><p class=\"brand\">AXΨL</p><h1>" + esc(title) + "</h1></div><p class=\"meta\">" + meta + "</p></header>";
    }
    var logo = lh.logo ? "<img class=\"logo-img\" src=\"" + esc(lh.logo) + "\" alt=\"" + (lh.name ? "" : "Logo") + "\">" : "";
    var info = infoHtml(lh), left = "", right = "";
    var logoLeft = lh.logoPosition === "gauche", infoLeft = lh.infoPosition === "gauche";
    if (logoLeft) { left += logo; }
    if (infoLeft) { left += info; } else { right += info; }
    if (!logoLeft) { right += logo; }
    var sides = "<div class=\"lh-side left\">" + left + "</div><div class=\"lh-side right\">" + right + "</div>";
    if (lh.printTitle) { return "<header class=\"shead lh\">" + sides + "</header><h1 class=\"doc-title\">" + esc(title) + "</h1>"; }
    return "<header class=\"shead lh\"><h1 class=\"sr-only\">" + esc(title) + "</h1>" + sides + "</header>";
  }
  function renderA4(d, trace) {
    var today = frDay(new Date());
    var info = d.dossier || {};
    var status = a4.blank ? "Formulaire vierge" : (info.saved && !info.unsaved ? "Dossier enregistré" : "Dossier non enregistré");
    var lhp = a4.letterhead || {}, excluded = lhp.excluded || [];
    var blankValue = function (f) { var v = f.value; return v == null || v === "" || (Array.isArray(v) && !v.length); };
    var sections = d.sections.map(function (title) {
      var fields = d.fields.filter(function (f) {
        return (f.section || d.defaultSection) === title && excluded.indexOf(f.label) < 0
          && !(lhp.hideEmpty && !a4.blank && f.type !== "computed" && blankValue(f));
      });
      var hidden = d.hidden.filter(function (h) { return (h.section || d.defaultSection) === title; });
      if (!fields.length) { return ""; }
      var rows = fields.map(function (f) {
        return "<div class=\"fld" + (f.type === "table" || f.type === "longtext" ? " wide" : "") + (f.type === "computed" ? " total" : "") + "\"><dt>" + esc(f.label) + "</dt><dd>" + a4Value(f) + "</dd></div>";
      }).join("");
      var note = hidden.length ? "<p class=\"hidden-line\">Non imprimés à ce niveau : " + esc(hidden.map(function (h) { return h.label; }).join(", ")) + ".</p>" : "";
      // Une section de calculs seulement : un bloc de totaux, à droite, le dernier en gras.
      if (fields.every(function (f) { return f.type === "computed"; })) {
        return "<section class=\"totals-sec\"><h2>" + esc(title) + "</h2><table class=\"totals\"><tbody>" + fields.map(function (f, k) {
          return "<tr" + (k === fields.length - 1 && fields.length > 1 ? " class=\"grand\"" : "") + "><th scope=\"row\">" + esc(f.label) + "</th><td class=\"num\">"
            + (a4.blank ? "" : esc(fmtValue(f.value, f.currency))) + "</td></tr>";
        }).join("") + "</tbody></table>" + note + "</section>";
      }
      return "<section><h2>" + esc(title) + "</h2><dl class=\"fields\">" + rows + "</dl>" + note + "</section>";
    }).join("");
    var signers = (lhp.signatures || []).length ? lhp.signatures : ["Signature de la personne concernée", "Signature du responsable"];
    var sign = a4.sign ? "<section class=\"sign\"><h2>Signatures</h2><div class=\"sgrid\">"
      + "<div class=\"fld\"><p class=\"sl\">Fait à</p><span class=\"fill\"></span></div>"
      + "<div class=\"fld\"><p class=\"sl\">Le</p><span class=\"fill date\"><span>jj</span><span>mm</span><span>aaaa</span></span></div>"
      + signers.map(function (who) { return "<div class=\"fld\"><p class=\"sl\">" + esc(who) + "</p><span class=\"fill tall\"></span></div>"; }).join("")
      + "</div></section>" : "";
    var annex = "";
    if (a4.trace) {
      annex = "<section class=\"annex\"><h2>Annexe — modifications du modèle (Ψ)</h2>" + (trace.length
        ? "<table><tr><th scope=\"col\">Date</th><th scope=\"col\">Modification</th></tr>" + trace.map(function (t) {
            return "<tr><td>" + esc(frDateTime(t.timestamp)) + "</td><td>" + esc(t.action) + "</td></tr>";
          }).join("") + "</table>"
        : "<p>Aucune modification du modèle : le formulaire est celui déclaré par la classe.</p>") + "</section>";
    }
    var meta = (a4.blank ? "" : "Dossier <strong>" + esc(dossierId) + "</strong><br>") + "Niveau " + esc(cap(d.level))
      + "<br>" + status + "<br>Imprimé le " + today;
    var page1 = "<div class=\"page1\">" + sheetHead(lhp.printTitle || d.title, meta, a4.letterhead)
      + sections + sign
      + "</div>";
    var fit = fitLevel(page1);
    var foot = lhp.footer ? "<footer class=\"sheet-foot\">" + esc(lhp.footer).replace(/\n/g, "<br>") + "</footer>" : "";
    $("paper").innerHTML = "<article class=\"sheet fit-" + fit + (fit > FITS ? " multi" : "") + (foot ? " has-foot" : "") + "\" aria-label=\"Feuille A4\">"
      + page1 + annex + foot + "</article>";
  }
  function loadA4() {
    writeA4Options();
    $("a4Levels").innerHTML = ["simple", "base", "expert"].map(function (lv) {
      return "<button type=\"button\" data-a4level=\"" + lv + "\" aria-pressed=\"" + (lv === a4.level) + "\">" + cap(lv) + "</button>";
    }).join("");
    $("a4Blank").checked = a4.blank;
    $("a4Trace").checked = a4.trace;
    $("a4Sign").checked = a4.sign;
    var calls = [get(api("form?level=" + encodeURIComponent(a4.level)))];
    if (a4.trace) { calls.push(get(api("psi/trace"))); }
    return Promise.all(calls).then(function (res) {
      var d = res[0];
      if (d.offline) { return; }
      if (d.error) { showMissingIn("paper", d.error); return; }
      if (d.levels) {
        $("a4Levels").innerHTML = d.levels.map(function (lv) {
          return "<button type=\"button\" data-a4level=\"" + lv + "\" aria-pressed=\"" + (lv === a4.level) + "\">" + esc(cap(lv)) + "</button>";
        }).join("");
      }
      var trace = res[1] && Array.isArray(res[1]) ? res[1] : [];
      var model = d.dossier && d.dossier.model;
      return (model ? get("/api/models/" + encodeURIComponent(model) + "/letterhead?resolved=1") : Promise.resolve(null)).then(function (lh) {
        a4.letterhead = lh && !lh.error && !lh.offline ? lh : null;
        showA4(d, trace);
      });
    });
  }
  function showA4(d, trace) {
    document.title = "Aperçu A4 — " + dossierId + " — AXΨL";
    $("a4CrumbDossier").textContent = dossierId;
    $("a4CrumbDossier").href = dossierUrl(dossierId) + "?level=" + encodeURIComponent(a4.level);
    $("a4Back").href = dossierUrl(dossierId) + "?level=" + encodeURIComponent(a4.level);
    if (d.dossier && d.dossier.model) {
      $("a4CrumbDomain").textContent = d.title;
      $("a4CrumbDomain").href = domainUrl(d.dossier.model);
    }
    renderA4(d, trace);
  }
  function showMissingIn(id, message) {
    $(id).innerHTML = "<div class=\"empty\"><p>" + esc(message) + "</p><a class=\"primary linkbtn\" href=\"/domaines\">Voir les domaines</a></div>";
  }
  document.addEventListener("click", function (e) {
    var b = e.target.closest("[data-a4level]");
    if (b) { a4.level = b.getAttribute("data-a4level"); loadA4(); }
  });
  [["a4Blank", "blank"], ["a4Trace", "trace"], ["a4Sign", "sign"]].forEach(function (pair) {
    $(pair[0]).addEventListener("change", function (e) { a4[pair[1]] = e.target.checked; loadA4(); });
  });
  $("a4Print").addEventListener("click", function () { window.print(); });


  /* Éditeur de domaine : un domaine métier décrit en données (AXPLDomain),
     sans classe Pharo. On le crée, on le duplique (y compris une classe
     décrite) ou on le modifie ; Pharo vérifie tout avant d''enregistrer. */
  var ED_TYPES = [["string", "Texte"], ["longtext", "Texte long (plusieurs lignes)"], ["integer", "Nombre entier"], ["number", "Nombre décimal"], ["money", "Montant (avec devise)"],
    ["boolean", "Oui / Non"], ["date", "Date"], ["datetime", "Date et heure"], ["select", "Liste de choix (un seul)"], ["multiselect", "Liste à choix multiples"], ["email", "Courriel"], ["phone", "Téléphone"],
    ["identifier", "Identifiant (NIF, STAT, CIN…)"], ["table", "Tableau (lignes répétées)"], ["computed", "Calcul"],
    ["reference", "Référence à une autre fiche"], ["file", "Pièce jointe (PDF ou image)"], ["image", "Image"], ["signature", "Signature"]];
  // Une icône par type de champ (palette et cartes du studio ; décoratives).
  var TYPE_ICONS = { string: "M4 7V5h16v2M12 5v14M9 19h6", longtext: "M4 6h16M4 10h16M4 14h16M4 18h10",
    integer: "M4 9h16M4 15h16M10 3 8 21M16 3l-2 18", number: "M4 9h16M4 15h16M10 3 8 21M16 3l-2 18",
    money: "M12 2v20M17 6H9.5a3.5 3.5 0 0 0 0 7h5a3.5 3.5 0 0 1 0 7H6", boolean: "M8 7h8a5 5 0 0 1 0 10H8A5 5 0 0 1 8 7zM16 15a3 3 0 1 0 0-6 3 3 0 0 0 0 6z",
    date: "M4 5h16v16H4zM4 10h16M8 3v4M16 3v4", datetime: "M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM12 7v5l3 2",
    select: "M4 6h16v12H4zM9 11l3 3 3-3", multiselect: "M4 6l2 2 3-3M4 13l2 2 3-3M12 7h8M12 14h8M12 20h8M4 20h3",
    email: "M3 6h18v12H3zM3 7l9 6 9-6", phone: "M5 3h4l2 5-3 2a11 11 0 0 0 6 6l2-3 5 2v4a2 2 0 0 1-2 2A17 17 0 0 1 3 5a2 2 0 0 1 2-2z",
    identifier: "M3 5h18v14H3zM8 12a2 2 0 1 0 0-4 2 2 0 0 0 0 4zM5 16c.5-1.7 1.7-2.5 3-2.5s2.5.8 3 2.5M14 9h4M14 13h4",
    table: "M3 5h18v14H3zM3 10h18M3 15h18M9 5v14", computed: "M5 3h14v18H5zM8 7h8M8 12h.01M12 12h.01M16 12h.01M8 16h.01M12 16h.01M16 16h.01",
    reference: "M10 14a4 4 0 0 0 5.7 0l3-3a4 4 0 0 0-5.7-5.7l-1 1M14 10a4 4 0 0 0-5.7 0l-3 3a4 4 0 0 0 5.7 5.7l1-1",
    file: "M21 11l-8.5 8.5a5 5 0 0 1-7-7L14 4a3.5 3.5 0 0 1 5 5l-8.5 8.5a2 2 0 0 1-3-3L15 7",
    image: "M3 5h18v14H3zM8.5 10.5h.01M21 15l-5-5-11 9", signature: "M4 20h4L19 9l-4-4L4 16zM14 6l4 4" };
  function typeIcon(type, cls) {
    return "<svg class=\"" + cls + "\" viewBox=\"0 0 24 24\" aria-hidden=\"true\" focusable=\"false\"><path d=\"" + (TYPE_ICONS[type] || TYPE_ICONS.string) + "\"/></svg>";
  }
  var COL_TYPES = [["string", "Texte"], ["number", "Nombre"], ["money", "Montant"], ["date", "Date"], ["select", "Liste"], ["computed", "Calcul"]];
  // Étape D : formats d''identifiant proposés (0 chiffre, A lettre, * l''un ou l''autre).
  var MASKS = [["0000000000", "NIF (10 chiffres)"], ["00000 00 0000 0 00000", "STAT (17 chiffres)"], ["000 000 000 000", "CIN (12 chiffres)"]];
  var NUMERIC = { number: true, integer: true, money: true, computed: true };
  var ed = { levels: ["simple", "base", "expert"], title: "", fields: [], checks: [], hiddenSections: [], assisted: false, approved: false, dirty: false, saving: false, models: [], targets: {},
    currencies: [{ code: "MGA", name: "Ariary", symbol: "Ar", decimals: 0 }] };
  function emptyField() {
    return { label: "", type: "string", section: "", level: ed.levels[0], required: false, options: [], explanations: {}, columns: [], formula: "", default: null, numbering: null, locked: false, reference: "", display: [], copies: [], link: "copie", multiple: false, currency: null, mask: "",
      minLength: null, maxLength: null, min: null, max: null, unique: false, condition: null, key: "", description: "", width: "normal", active: true };
  }
  function edFieldFrom(f) {
    return { label: f.label || "", type: f.type || "string", section: f.section || "", level: f.level || ed.levels[0],
      required: f.required === true, options: (f.options || []).slice(), explanations: Object.assign({}, f.explanations || {}),
      columns: (f.columns || []).map(function (c) { return { label: c.label || "", type: c.type || "string", options: (c.options || []).slice(), formula: c.formula || "", currency: c.currency || null }; }),
      currency: f.currency || null, mask: f.mask || "",
      formula: f.formula || "", default: f.default == null ? null : f.default, numbering: f.numbering || null, locked: f.locked === true,
      reference: f.reference || "", display: (f.display || []).slice(), link: f.link === "dynamique" ? "dynamique" : "copie", multiple: f.multiple === true,
      copies: (f.copies || []).map(function (c) { return { from: c.from || "", to: c.to || "" }; }),
      minLength: f.minLength == null ? null : f.minLength, maxLength: f.maxLength == null ? null : f.maxLength,
      min: f.min == null ? null : f.min, max: f.max == null ? null : f.max, unique: f.unique === true,
      key: f.key || "", description: f.description || "", width: f.width === "large" ? "large" : "normal", active: f.active !== false,
      condition: f.condition ? { field: f.condition.field || "", op: f.condition.op || "rempli", value: f.condition.value || "", effect: f.condition.effect || "visible" } : null };
  }
  function edCard(f, i) {
    var n = i + 1, id = function (k) { return "ed-" + k + "-" + i; };
    var types = ED_TYPES.map(function (t) { return "<option value=\"" + t[0] + "\"" + (t[0] === f.type ? " selected" : "") + ">" + t[1] + "</option>"; }).join("");
    var levels = ed.levels.map(function (lv) { return "<option value=\"" + esc(lv) + "\"" + (lv === f.level ? " selected" : "") + ">" + esc(cap(lv)) + "</option>"; }).join("");
    var expl = ed.levels.map(function (lv) {
      return "<div class=\"ed-fld\"><label for=\"" + id("x" + lv) + "\">Niveau " + esc(cap(lv)) + "</label>"
        + "<textarea class=\"in\" rows=\"2\" id=\"" + id("x" + lv) + "\" data-i=\"" + i + "\" data-k=\"x:" + esc(lv) + "\">" + esc(f.explanations[lv] || "") + "</textarea></div>";
    }).join("");
    return "<section class=\"card ed-field" + (f.active ? "" : " ed-off") + "\" aria-labelledby=\"" + id("h") + "\" data-card=\"" + i + "\">"
      + "<header><span class=\"ed-grip\" draggable=\"true\" data-grip=\"" + i + "\" title=\"Glisser pour déplacer (ou ↑ ↓)\" aria-hidden=\"true\">⠿</span>"
      + "<span class=\"ed-tic\">" + typeIcon(f.type, "") + "</span>"
      + "<h2 id=\"" + id("h") + "\">Champ " + n + "<span class=\"count\" id=\"" + id("name") + "\">" + (f.label ? " — " + esc(f.label) : "") + "</span>"
      + (f.active ? "" : " <span class=\"count\">(inactif)</span>") + "</h2>"
      + "<div class=\"ed-actions\">"
      + "<button type=\"button\" class=\"ghost small\" data-move=\"-1\" data-i=\"" + i + "\"" + (i ? "" : " disabled") + " aria-label=\"Monter le champ " + n + "\">↑</button>"
      + "<button type=\"button\" class=\"ghost small\" data-move=\"1\" data-i=\"" + i + "\"" + (i < ed.fields.length - 1 ? "" : " disabled") + " aria-label=\"Descendre le champ " + n + "\">↓</button>"
      + "<button type=\"button\" class=\"ghost small\" data-drop=\"" + i + "\"" + (ed.fields.length > 1 ? "" : " disabled") + " aria-label=\"Supprimer le champ " + n + "\">Supprimer</button>"
      + "</div></header>"
      + "<div class=\"ed-grid\">"
      + "<div class=\"ed-fld\"><label for=\"" + id("label") + "\">Libellé</label><input class=\"in\" type=\"text\" id=\"" + id("label") + "\" data-i=\"" + i + "\" data-k=\"label\" data-old=\"" + esc(f.label.trim()) + "\" maxlength=\"80\" autocomplete=\"off\" value=\"" + esc(f.label) + "\"></div>"
      + "<div class=\"ed-fld\"><label for=\"" + id("type") + "\">Type</label><select class=\"in\" id=\"" + id("type") + "\" data-i=\"" + i + "\" data-k=\"type\">" + types + "</select></div>"
      + "<div class=\"ed-fld\"><label for=\"" + id("section") + "\">Section <span class=\"opt\">(facultatif)</span></label><input class=\"in\" type=\"text\" id=\"" + id("section") + "\" data-i=\"" + i + "\" data-k=\"section\" list=\"edSections\" maxlength=\"60\" autocomplete=\"off\" value=\"" + esc(f.section) + "\"></div>"
      + "<div class=\"ed-fld\"><label for=\"" + id("level") + "\">Visible à partir du niveau</label><select class=\"in\" id=\"" + id("level") + "\" data-i=\"" + i + "\" data-k=\"level\">" + levels + "</select></div>"
      + "<div class=\"ed-fld wide\"><label for=\"" + id("desc") + "\">Description <span class=\"opt\">(facultatif, affichée sous le libellé)</span></label>"
      + "<input class=\"in\" type=\"text\" id=\"" + id("desc") + "\" data-i=\"" + i + "\" data-k=\"description\" maxlength=\"300\" autocomplete=\"off\" value=\"" + esc(f.description) + "\"></div>"
      + "<div class=\"ed-fld\"><label for=\"" + id("width") + "\">Largeur</label><select class=\"in\" id=\"" + id("width") + "\" data-i=\"" + i + "\" data-k=\"width\">"
      + opts([["normal", "Normale"], ["large", "Toute la ligne"]], f.width) + "</select></div>"
      + "<div class=\"ed-fld\"><p class=\"lbl\">Identifiant technique</p><p class=\"ed-key mono\" id=\"" + id("key") + "\">"
      + (f.key ? esc(f.key) : "<span class=\"opt\">attribué à l’enregistrement</span>") + "</p></div>"
      + "<div class=\"ed-fld\"><label class=\"check\"><input type=\"checkbox\" id=\"" + id("active") + "\" data-i=\"" + i + "\" data-k=\"active\"" + (f.active ? " checked" : "") + ">Actif</label></div>"
      + "<div class=\"ed-fld wide\"" + (f.type === "select" || f.type === "multiselect" ? "" : " hidden") + " data-options=\"" + i + "\"><label for=\"" + id("options") + "\">Choix de la liste</label>"
      + "<p class=\"hint\" id=\"" + id("ohint") + "\">Un choix par ligne.</p>"
      + "<textarea class=\"in\" rows=\"3\" id=\"" + id("options") + "\" data-i=\"" + i + "\" data-k=\"options\" aria-describedby=\"" + id("ohint") + "\">" + esc(f.options.join("\n")) + "</textarea></div>"
      + (f.type === "computed" ? edFormulaBlock(f, i) : "")
      + (f.type === "table" ? edColumnsBlock(f, i) : "")
      + (f.type === "reference" ? edReferenceBlock(f, i) : "")
      + (f.type === "money" || f.type === "computed" ? edCurrencyBlock(f, i) : "")
      + (f.type === "identifier" ? edMaskBlock(f, i) : "")
      + (f.type === "computed" ? "" : "<label class=\"check wide\"><input type=\"checkbox\" data-i=\"" + i + "\" data-k=\"required\"" + (f.required ? " checked" : "") + ">"
        + (f.type === "table" ? "Obligatoire (au moins une ligne)" : "Obligatoire") + "</label>")
      + (f.type === "table" || f.type === "computed" || f.type === "reference" || f.type === "datetime" || f.type === "multiselect" || ATTACH[f.type] ? "" : edOptionsBlock(f, i))
      + edRulesBlock(f, i)
      + "<details class=\"ed-expl wide\"><summary>Explications « Pourquoi ce champ ? » <span class=\"opt\">(facultatif)</span></summary><div class=\"ed-xgrid\">" + expl + "</div></details>"
      + "</div></section>";
  }
  // Ce qu''une formule peut citer : les champs Nombre et Calcul, et les
  // colonnes Nombre et Calcul des tableaux.
  function edReferences(except) {
    var refs = [];
    ed.fields.forEach(function (f) {
      if (!f.label.trim() || f === except) { return; }
      if (NUMERIC[f.type]) { refs.push("[" + f.label.trim() + "]"); }
      if (f.type === "table") {
        f.columns.forEach(function (c) {
          if (c.label.trim() && NUMERIC[c.type]) { refs.push("[" + f.label.trim() + "].[" + c.label.trim() + "]"); }
        });
      }
    });
    return refs;
  }
  // Étape C : valeur par défaut, numérotation automatique, verrouillage.
  function numberingPreview(format) {
    var now = new Date(), pad = function (n, w) { return String(n).padStart(w, "0"); };
    return String(format || "").replace(/\{AAAA\}/g, now.getFullYear()).replace(/\{AA\}/g, pad(now.getFullYear() % 100, 2))
      .replace(/\{MM\}/g, pad(now.getMonth() + 1, 2)).replace(/\{JJ\}/g, pad(now.getDate(), 2))
      .replace(/\{N\}/g, "1").replace(/\{(0+)\}/g, function (m, zeros) { return pad(1, zeros.length); });
  }
  /* M08 : les règles d''un champ (longueur, bornes, unicité, condition) et
     les contrôles de cohérence entre champs. Des données, jamais du code. */
  var TEXT_TYPES = { string: true, longtext: true, email: true, phone: true };
  var BOUND_TYPES = { number: true, integer: true, money: true, date: true };
  var UNIQUE_TYPES = { string: true, email: true, phone: true, identifier: true, number: true, integer: true };
  var COMPARABLE = { number: true, integer: true, money: true, computed: true, date: true };
  var COND_OPS = [["rempli", "est rempli"], ["vide", "est vide"], ["egal", "vaut"], ["different", "ne vaut pas"]];
  var CHECK_OPS = [["<", "avant / plus petit que"], ["<=", "au plus égal à"], ["=", "égal à"], ["!=", "différent de"], [">=", "au moins égal à"], [">", "après / plus grand que"]];
  function opts(list, value) {
    return list.map(function (o) { return "<option value=\"" + esc(o[0]) + "\"" + (o[0] === value ? " selected" : "") + ">" + esc(o[1]) + "</option>"; }).join("");
  }
  function edRulesBlock(f, i) {
    if (f.type === "table" || ATTACH[f.type]) { return ""; }
    var id = function (k) { return "ed-" + k + "-" + i; }, at = " data-i=\"" + i + "\"";
    var num = function (k, label, value, type) {
      return "<div class=\"ed-fld\"><label for=\"" + id(k) + "\">" + label + "</label><input class=\"in\" type=\"" + (type || "number") + "\"" + (type ? "" : " step=\"any\"")
        + " id=\"" + id(k) + "\"" + at + " data-k=\"rule:" + k + "\" value=\"" + esc(value == null ? "" : value) + "\"></div>";
    };
    var others = ed.fields.filter(function (g) { return g !== f && g.label.trim() && g.type !== "table" && !ATTACH[g.type]; });
    var c = f.condition || { field: "", op: "rempli", value: "", effect: "visible" };
    var parts = [];
    if (TEXT_TYPES[f.type]) { parts.push(num("minLength", "Longueur minimale", f.minLength) + num("maxLength", "Longueur maximale", f.maxLength)); }
    if (BOUND_TYPES[f.type]) {
      var t = f.type === "date" ? "date" : null;
      parts.push(num("min", f.type === "date" ? "Date au plus tôt" : "Valeur minimale", f.min, t) + num("max", f.type === "date" ? "Date au plus tard" : "Valeur maximale", f.max, t));
    }
    if (UNIQUE_TYPES[f.type]) {
      parts.push("<div class=\"ed-fld\"><label class=\"check\"><input type=\"checkbox\"" + at + " data-k=\"rule:unique\" id=\"" + id("unique") + "\"" + (f.unique ? " checked" : "") + ">Unique : deux dossiers ne peuvent pas avoir la même valeur</label></div>");
    }
    parts.push("<fieldset class=\"ed-cond wide\"><legend>Condition</legend>"
      + "<div class=\"ed-fld\"><label for=\"" + id("ceffect") + "\">Ce champ est</label><select class=\"in\" id=\"" + id("ceffect") + "\"" + at + " data-k=\"cond:effect\">"
      + opts(f.type === "computed" ? [["visible", "affiché seulement"]] : [["visible", "affiché seulement"], ["required", "obligatoire seulement"]], c.effect) + "</select></div>"
      + "<div class=\"ed-fld\"><label for=\"" + id("cfield") + "\">quand le champ</label><select class=\"in\" id=\"" + id("cfield") + "\"" + at + " data-k=\"cond:field\">"
      + "<option value=\"\">Toujours (pas de condition)</option>" + opts(others.map(function (g) { return [g.label.trim(), g.label.trim()]; }), c.field) + "</select></div>"
      + (c.field ? "<div class=\"ed-fld\"><label for=\"" + id("cop") + "\">…</label><select class=\"in\" id=\"" + id("cop") + "\"" + at + " data-k=\"cond:op\">" + opts(COND_OPS, c.op) + "</select></div>"
        + (c.op === "egal" || c.op === "different" ? "<div class=\"ed-fld\"><label for=\"" + id("cvalue") + "\">la valeur</label><input class=\"in\" type=\"text\" id=\"" + id("cvalue") + "\"" + at
          + " data-k=\"cond:value\" autocomplete=\"off\" aria-describedby=\"" + id("cvhint") + "\" value=\"" + esc(c.value) + "\"><p class=\"hint below\" id=\"" + id("cvhint") + "\">Pour une case à cocher : oui ou non.</p></div>" : "") : "")
      + "</fieldset>");
    var active = [];
    if (f.minLength != null || f.maxLength != null) { active.push("longueur"); }
    if (f.min != null || f.max != null) { active.push("bornes"); }
    if (f.unique) { active.push("unique"); }
    if (c.field) { active.push("condition"); }
    return "<details class=\"ed-more wide\"" + (active.length ? " open" : "") + "><summary>Règles" + (active.length ? " : " + active.join(", ") : " : longueur, bornes, unicité, condition") + "</summary><div class=\"ed-mgrid\">"
      + parts.join("") + "</div></details>";
  }
  function edRenderChecks() {
    var comparable = ed.fields.filter(function (g) { return g.label.trim() && COMPARABLE[g.type]; }).map(function (g) { return [g.label.trim(), g.label.trim()]; });
    $("edChecks").innerHTML = ed.checks.length ? "<ol class=\"ed-checks\">" + ed.checks.map(function (k, n) {
      var id = function (x) { return "ed-chk" + x + "-" + n; }, at = " data-c=\"" + n + "\"";
      return "<li><fieldset><legend>Contrôle " + (n + 1) + "</legend><div class=\"ed-chk-row\">"
        + "<div class=\"ed-fld\"><label for=\"" + id("left") + "\">Le champ</label><select class=\"in\" id=\"" + id("left") + "\"" + at + " data-k=\"chk:left\"><option value=\"\">Choisir…</option>" + opts(comparable, k.left) + "</select></div>"
        + "<div class=\"ed-fld\"><label for=\"" + id("op") + "\">doit être</label><select class=\"in\" id=\"" + id("op") + "\"" + at + " data-k=\"chk:op\">" + opts(CHECK_OPS, k.op) + "</select></div>"
        + "<div class=\"ed-fld\"><label for=\"" + id("right") + "\">le champ</label><select class=\"in\" id=\"" + id("right") + "\"" + at + " data-k=\"chk:right\"><option value=\"\">Choisir…</option>" + opts(comparable, k.right) + "</select></div>"
        + "<div class=\"ed-fld wide\"><label for=\"" + id("msg") + "\">Message si ce n’est pas le cas <span class=\"opt\">(facultatif)</span></label><input class=\"in\" type=\"text\" maxlength=\"200\" id=\"" + id("msg") + "\"" + at + " data-k=\"chk:message\" autocomplete=\"off\" value=\"" + esc(k.message || "") + "\"></div>"
        + "</div><button type=\"button\" class=\"ghost small\" data-dropcheck=\"" + n + "\">Retirer le contrôle " + (n + 1) + "</button></fieldset></li>";
    }).join("") + "</ol>" : "<p class=\"hint\">Aucun contrôle. Par exemple : « Date de fin » au moins égale à « Date de début », « Acompte » au plus égal à « Total ».</p>";
  }

  function edOptionsBlock(f, i) {
    var id = function (k) { return "ed-" + k + "-" + i; }, at = " data-i=\"" + i + "\"";
    var dflt;
    if (f.type === "boolean") {
      dflt = "<select class=\"in\" id=\"" + id("default") + "\"" + at + " data-k=\"default\"><option value=\"\">Aucune</option>"
        + "<option value=\"true\"" + (f.default === true ? " selected" : "") + ">Oui</option><option value=\"false\"" + (f.default === false ? " selected" : "") + ">Non</option></select>";
    } else if (f.type === "date") {
      dflt = "<select class=\"in\" id=\"" + id("default") + "\"" + at + " data-k=\"default\"><option value=\"\">Aucune</option>"
        + "<option value=\"today\"" + (f.default === "today" ? " selected" : "") + ">Date du jour</option></select>";
    } else if (f.type === "select") {
      dflt = "<select class=\"in\" id=\"" + id("default") + "\"" + at + " data-k=\"default\"><option value=\"\">Aucune</option>"
        + f.options.map(function (o) { return "<option" + (o === f.default ? " selected" : "") + ">" + esc(o) + "</option>"; }).join("") + "</select>";
    } else {
      dflt = "<input class=\"in\" type=\"" + (f.type === "integer" ? "number\" step=\"1" : (f.type === "number" || f.type === "money" ? "number\" step=\"any" : "text")) + "\" id=\"" + id("default") + "\"" + at + " data-k=\"default\" autocomplete=\"off\" value=\"" + esc(f.default == null ? "" : f.default) + "\">";
    }
    var numbered = f.numbering != null;
    var open = f.default != null || numbered || f.locked;
    return "<details class=\"ed-more wide\"" + (open ? " open" : "") + "><summary>Options : valeur par défaut" + (f.type === "string" ? ", numérotation" : "") + ", verrouillage</summary><div class=\"ed-mgrid\">"
      + "<div class=\"ed-fld\"><label for=\"" + id("default") + "\">Valeur par défaut</label>" + dflt + "</div>"
      + (f.type === "string" ? "<div class=\"ed-fld\"><label class=\"check\"><input type=\"checkbox\"" + at + " data-k=\"numberingOn\" id=\"" + id("non") + "\"" + (numbered ? " checked" : "") + ">Numérotation automatique</label>"
        + (numbered ? "<label for=\"" + id("numbering") + "\" class=\"sub-label\">Format</label><input class=\"in mono\" type=\"text\" id=\"" + id("numbering") + "\"" + at + " data-k=\"numbering\" maxlength=\"40\" autocomplete=\"off\" spellcheck=\"false\" aria-describedby=\"" + id("nhint") + "\" value=\"" + esc(f.numbering) + "\">"
          + "<p class=\"hint below\" id=\"" + id("nhint") + "\">{AAAA} année, {MM} mois, {0000} compteur. Premier numéro : <strong id=\"" + id("npreview") + "\">" + esc(numberingPreview(f.numbering)) + "</strong></p>" : "")
        + "</div>" : "")
      + "<div class=\"ed-fld\"><label class=\"check\"><input type=\"checkbox\"" + at + " data-k=\"locked\" id=\"" + id("locked") + "\"" + (f.locked || numbered ? " checked" : "") + (numbered ? " disabled" : "") + ">Ne se modifie plus une fois rempli</label></div>"
      + "</div></details>";
  }
  // Étape D : la devise d''un montant (ou d''un calcul affiché comme un montant).
  function currencyOptions(selected, none) {
    return (none ? "<option value=\"\">" + none + "</option>" : "") + ed.currencies.map(function (c) {
      return "<option value=\"" + esc(c.code) + "\"" + (c.code === selected ? " selected" : "") + ">" + esc(c.name + " (" + c.symbol + ")") + "</option>";
    }).join("");
  }
  function edCurrencyBlock(f, i) {
    var id = "ed-currency-" + i;
    return "<div class=\"ed-fld\"><label for=\"" + id + "\">" + (f.type === "money" ? "Devise" : "Afficher le résultat") + "</label>"
      + "<select class=\"in\" id=\"" + id + "\" data-i=\"" + i + "\" data-k=\"currency\">"
      + currencyOptions(f.currency || (f.type === "money" ? "MGA" : ""), f.type === "money" ? null : "Comme un nombre") + "</select></div>";
  }
  function edMaskBlock(f, i) {
    var id = function (k) { return "ed-" + k + "-" + i; }, at = " data-i=\"" + i + "\"";
    var known = MASKS.some(function (m) { return m[0] === f.mask; });
    return "<div class=\"ed-fld\"><label for=\"" + id("mpreset") + "\">Identifiant</label><select class=\"in\" id=\"" + id("mpreset") + "\"" + at + " data-k=\"maskPreset\">"
      + MASKS.map(function (m) { return "<option value=\"" + esc(m[0]) + "\"" + (m[0] === f.mask ? " selected" : "") + ">" + esc(m[1]) + "</option>"; }).join("")
      + "<option value=\"\"" + (known ? "" : " selected") + ">Autre format…</option></select></div>"
      + "<div class=\"ed-fld\"><label for=\"" + id("mask") + "\">Format</label><input class=\"in mono\" type=\"text\" id=\"" + id("mask") + "\"" + at + " data-k=\"mask\" maxlength=\"40\" autocomplete=\"off\" spellcheck=\"false\" aria-describedby=\"" + id("mhint") + "\" value=\"" + esc(f.mask) + "\">"
      + "<p class=\"hint below\" id=\"" + id("mhint") + "\">0 un chiffre, A une lettre, * l’un ou l’autre ; espaces, tirets, points ou / entre eux. On peut ensuite taper l’identifiant avec ou sans espaces.</p></div>";
  }
  function edFormulaBlock(f, i) {
    var refs = edReferences(f);
    return "<div class=\"ed-fld wide\"><label for=\"ed-formula-" + i + "\">Formule</label>"
      + "<p class=\"hint\" id=\"ed-fhint-" + i + "\">Par exemple <code>somme([Articles].[Total])</code>, <code>arrondi([Total HT] * {TVA}; 2)</code>, <code>[Total HT] + [TVA]</code>. "
      + "Fonctions : somme, moyenne, min, max, nombre, arrondi, pourcentage. Un taux réglé dans Paramètres s’écrit entre accolades : <code>{TVA}</code>."
      + (refs.length ? " Vous pouvez citer : " + refs.map(function (r) { return "<code>" + esc(r) + "</code>"; }).join(", ") + "." : " Ajoutez d’abord un champ Nombre ou un tableau.") + "</p>"
      + "<input class=\"in mono\" type=\"text\" id=\"ed-formula-" + i + "\" data-i=\"" + i + "\" data-k=\"formula\" maxlength=\"300\" autocomplete=\"off\" spellcheck=\"false\" aria-describedby=\"ed-fhint-" + i + "\" value=\"" + esc(f.formula) + "\"></div>";
  }
  // Étape B : le document cité, les champs qui nomment ses fiches, et ce
  // qui est recopié de la fiche choisie dans ce document.
  function edReferenceBlock(f, i) {
    var id = function (k) { return "ed-" + k + "-" + i; }, at = " data-i=\"" + i + "\"";
    var docs = "<option value=\"\">Choisir un document…</option>" + ed.models.filter(function (m) { return m.model !== editedId; }).map(function (m) {
      return "<option value=\"" + esc(m.model) + "\"" + (m.model === f.reference ? " selected" : "") + ">" + esc(m.title) + "</option>";
    }).join("");
    var html = "<div class=\"ed-fld wide\"><label for=\"" + id("ref") + "\">Document cité</label>"
      + "<p class=\"hint\" id=\"" + id("rhint") + "\">Le dossier choisira l’une de ses fiches, par exemple le client d’une facture.</p>"
      + "<select class=\"in\" id=\"" + id("ref") + "\"" + at + " data-k=\"reference\" aria-describedby=\"" + id("rhint") + "\">" + docs + "</select></div>";
    if (!f.reference) { return html; }
    var labels = ed.targets[f.reference];
    if (!labels) { return html + "<p class=\"hint wide\">Chargement des champs du document…</p>"; }
    var names = labels.map(function (l, k) {
      return "<label class=\"check\"><input type=\"checkbox\"" + at + " data-k=\"display\" value=\"" + esc(l) + "\" id=\"" + id("d" + k) + "\"" + (f.display.indexOf(l) >= 0 ? " checked" : "") + ">" + esc(l) + "</label>";
    }).join("");
    var mine = ed.fields.filter(function (g) {
      return g !== f && g.label.trim() && ["table", "computed", "reference"].indexOf(g.type) < 0 && !ATTACH[g.type] && !(g.type === "string" && g.numbering);
    }).map(function (g) { return g.label.trim(); });
    var pick = function (list, value) {
      return "<option value=\"\">Choisir…</option>" + list.map(function (l) { return "<option" + (l === value ? " selected" : "") + ">" + esc(l) + "</option>"; }).join("");
    };
    var rows = f.copies.map(function (c, k) {
      var cid = function (x) { return "ed-cp" + x + "-" + i + "-" + k; }, cat = at + " data-c=\"" + k + "\"";
      return "<div class=\"ed-copy\">"
        + "<div class=\"ed-fld\"><label for=\"" + cid("from") + "\">Champ de la fiche</label><select class=\"in\" id=\"" + cid("from") + "\"" + cat + " data-k=\"copy:from\">" + pick(labels, c.from) + "</select></div>"
        + "<span class=\"arrow\" aria-hidden=\"true\">→</span>"
        + "<div class=\"ed-fld\"><label for=\"" + cid("to") + "\">Recopié dans</label><select class=\"in\" id=\"" + cid("to") + "\"" + cat + " data-k=\"copy:to\">" + pick(mine, c.to) + "</select></div>"
        + "<button type=\"button\" class=\"ghost small\" data-dropcopy=\"" + k + "\"" + at + " aria-label=\"Retirer la recopie " + (k + 1) + "\">Retirer</button>"
        + "</div>";
    }).join("");
    // M07 : le type de relation (une fiche ou plusieurs) et la nature du lien (copie figée ou dynamique).
    var relation = "<fieldset class=\"ed-fld wide ed-names\"><legend>Relation</legend><div class=\"ed-checks\">"
      + "<label class=\"check\"><input type=\"radio\" name=\"" + id("rel") + "\"" + at + " data-k=\"multiple\" value=\"one\" id=\"" + id("rel1") + "\"" + (f.multiple ? "" : " checked") + ">Une seule fiche (une facture cite son client)</label>"
      + "<label class=\"check\"><input type=\"radio\" name=\"" + id("rel") + "\"" + at + " data-k=\"multiple\" value=\"many\" id=\"" + id("reln") + "\"" + (f.multiple ? " checked" : "") + ">Plusieurs fiches (une commande cite ses produits)</label>"
      + "</div></fieldset>"
      + (f.multiple ? "" : "<fieldset class=\"ed-fld wide ed-names\"><legend>Valeurs reprises de la fiche</legend><div class=\"ed-checks\">"
        + "<label class=\"check\"><input type=\"radio\" name=\"" + id("link") + "\"" + at + " data-k=\"link\" value=\"copie\" id=\"" + id("lkc") + "\"" + (f.link === "dynamique" ? "" : " checked") + ">Copie historique : figées au jour du choix</label>"
        + "<label class=\"check\"><input type=\"radio\" name=\"" + id("link") + "\"" + at + " data-k=\"link\" value=\"dynamique\" id=\"" + id("lkd") + "\"" + (f.link === "dynamique" ? " checked" : "") + ">Lien dynamique : suivent la fiche, en lecture seule ici</label>"
        + "</div></fieldset>");
    return html + relation
      + "<fieldset class=\"ed-fld wide ed-names\"><legend>Champs qui nomment la fiche <span class=\"opt\">(sinon son nom de dossier)</span></legend><div class=\"ed-checks\">" + names + "</div></fieldset>"
      + (f.multiple ? "" : "<div class=\"ed-fld wide ed-copies\"><p class=\"lbl\">" + (f.link === "dynamique" ? "Reprendre de la fiche" : "Recopier à la sélection") + " <span class=\"opt\">(facultatif)</span></p>"
      + (mine.length ? "" : "<p class=\"hint\">Ajoutez d’abord à ce document les champs qui recevront les valeurs.</p>")
      + rows + "<button type=\"button\" class=\"ghost small\" data-addcopy=\"" + i + "\"" + at + (mine.length ? "" : " disabled") + ">+ Recopier un champ</button></div>");
  }
  // Les libellés des champs d''un document cité, lus une fois.
  function edLoadTarget(model) {
    if (!model || ed.targets[model]) { return Promise.resolve(); }
    return get("/api/models/" + encodeURIComponent(model) + "/definition").then(function (def) {
      ed.targets[model] = def && def.fields ? def.fields.map(function (g) { return g.label; }) : [];
    });
  }
  function edColumnsBlock(f, i) {
    var cols = f.columns.map(function (c, k) {
      var id = function (x) { return "ed-c" + x + "-" + i + "-" + k; };
      var at = " data-i=\"" + i + "\" data-c=\"" + k + "\"";
      var earlier = f.columns.slice(0, k).filter(function (x) { return x.label.trim() && NUMERIC[x.type]; })
        .map(function (x) { return "<code>[" + esc(x.label.trim()) + "]</code>"; });
      return "<div class=\"ed-col\">"
        + "<div class=\"ed-fld\"><label for=\"" + id("label") + "\">Colonne " + (k + 1) + "</label><input class=\"in\" type=\"text\" id=\"" + id("label") + "\"" + at + " data-k=\"col:label\" maxlength=\"60\" autocomplete=\"off\" value=\"" + esc(c.label) + "\"></div>"
        + "<div class=\"ed-fld\"><label for=\"" + id("type") + "\">Type</label><select class=\"in\" id=\"" + id("type") + "\"" + at + " data-k=\"col:type\">"
        + COL_TYPES.map(function (t) { return "<option value=\"" + t[0] + "\"" + (t[0] === c.type ? " selected" : "") + ">" + t[1] + "</option>"; }).join("") + "</select></div>"
        + (c.type === "money" || c.type === "computed" ? "<div class=\"ed-fld\"><label for=\"" + id("currency") + "\">" + (c.type === "money" ? "Devise" : "Afficher") + "</label><select class=\"in\" id=\"" + id("currency") + "\"" + at + " data-k=\"col:currency\">"
          + currencyOptions(c.currency || (c.type === "money" ? "MGA" : ""), c.type === "money" ? null : "Comme un nombre") + "</select></div>" : "")
        + (c.type === "select" ? "<div class=\"ed-fld\"><label for=\"" + id("options") + "\">Choix (séparés par des virgules)</label><input class=\"in\" type=\"text\" id=\"" + id("options") + "\"" + at + " data-k=\"col:options\" value=\"" + esc(c.options.join(", ")) + "\"></div>" : "")
        + (c.type === "computed" ? "<div class=\"ed-fld\"><label for=\"" + id("formula") + "\">Formule</label><input class=\"in mono\" type=\"text\" id=\"" + id("formula") + "\"" + at + " data-k=\"col:formula\" maxlength=\"300\" autocomplete=\"off\" spellcheck=\"false\" aria-describedby=\"" + id("fh") + "\" value=\"" + esc(c.formula) + "\">"
          + "<p class=\"hint below\" id=\"" + id("fh") + "\">" + (earlier.length ? "Colonnes utilisables : " + earlier.join(", ") + ". Par exemple <code>[Quantité] * [Prix unitaire]</code>." : "Une colonne calculée cite les colonnes Nombre placées avant elle.") + "</p></div>" : "")
        + "<button type=\"button\" class=\"ghost small ed-dropcol\" data-dropcol=\"" + k + "\" data-i=\"" + i + "\"" + (f.columns.length > 1 ? "" : " disabled") + " aria-label=\"Retirer la colonne " + (k + 1) + "\">Retirer</button>"
        + "</div>";
    }).join("");
    return "<div class=\"ed-fld wide ed-cols\"><p class=\"lbl\">Colonnes du tableau</p>" + cols
      + "<button type=\"button\" class=\"ghost small\" data-addcol=\"" + i + "\">+ Ajouter une colonne</button></div>";
  }
  function edRender(focusId) {
    $("edTitle").value = ed.title;
    $("edFields").innerHTML = ed.fields.map(edCard).join("");
    edRenderChecks();
    edSections();
    edStatus();
    if (focusId && $(focusId)) { $(focusId).focus(); }
  }
  // M04 : les sections, dans l''ordre de leur premier champ.
  function edSectionNames() {
    var seen = [];
    ed.fields.forEach(function (f) { var s = f.section.trim(); if (s && seen.indexOf(s) < 0) { seen.push(s); } });
    return seen;
  }
  function edSections() {
    var seen = edSectionNames();
    ed.hiddenSections = ed.hiddenSections.filter(function (s) { return seen.indexOf(s) >= 0; });
    $("edSections").innerHTML = seen.map(function (t) { return "<option value=\"" + esc(t) + "\"></option>"; }).join("");
    $("edSectionList").innerHTML = seen.length ? "<ul class=\"ed-seclist\">" + seen.map(function (s, k) {
      var hid = ed.hiddenSections.indexOf(s) >= 0, n = ed.fields.filter(function (f) { return f.section.trim() === s; }).length;
      return "<li class=\"ed-sec\"><label class=\"sr-only\" for=\"ed-secname-" + k + "\">Nom de la section " + (k + 1) + "</label>"
        + "<input class=\"in\" type=\"text\" id=\"ed-secname-" + k + "\" data-sec=\"" + k + "\" data-old=\"" + esc(s) + "\" maxlength=\"60\" autocomplete=\"off\" value=\"" + esc(s) + "\">"
        + "<span class=\"count\">" + plural(n, "champ", "champs") + "</span>"
        + "<button type=\"button\" class=\"ghost small\" data-secmove=\"-1\" data-sec=\"" + k + "\"" + (k ? "" : " disabled") + " aria-label=\"Monter la section " + esc(s) + "\">↑</button>"
        + "<button type=\"button\" class=\"ghost small\" data-secmove=\"1\" data-sec=\"" + k + "\"" + (k < seen.length - 1 ? "" : " disabled") + " aria-label=\"Descendre la section " + esc(s) + "\">↓</button>"
        + "<label class=\"check\"><input type=\"checkbox\" data-sechide=\"" + esc(s) + "\"" + (hid ? " checked" : "") + ">Masquée</label></li>";
    }).join("") + "</ul>" : "<p class=\"hint\">Aucune section : donnez une section aux champs pour les regrouper.</p>";
    edPreview();
  }
  // Déplacer le bloc d''une section avant ou après sa voisine.
  function edMoveSection(k, dir) {
    var names = edSectionNames(), j = k + dir;
    if (j < 0 || j >= names.length) { return; }
    var tmp = names[k]; names[k] = names[j]; names[j] = tmp;
    var free = ed.fields.filter(function (f) { return !f.section.trim(); });
    var ordered = [];
    names.forEach(function (s) { ed.fields.forEach(function (f) { if (f.section.trim() === s) { ordered.push(f); } }); });
    // Les champs sans section gardent leur place en tête.
    ed.fields = free.concat(ordered);
    ed.dirty = true;
    edRender();
    var again = document.querySelector("[data-secmove=\"" + dir + "\"][data-sec=\"" + j + "\"]");
    (again && !again.disabled ? again : $("ed-secname-" + j)).focus();
  }
  // M04 : l''aperçu du formulaire, tel que la personne le remplira.
  function edPreview() {
    var box = $("edPreview");
    if (!box) { return; }
    var html = "", current = null;
    ed.fields.forEach(function (f) {
      var s = f.section.trim();
      if (!f.active || !f.label.trim() || ed.hiddenSections.indexOf(s) >= 0) { return; }
      if (s !== current) { html += (current !== null ? "</div>" : "") + (s ? "<h3>" + esc(s) + "</h3>" : "") + "<div class=\"ed-pvgrid\">"; current = s; }
      var type = (ED_TYPES.filter(function (t) { return t[0] === f.type; })[0] || ["", f.type])[1];
      html += "<div class=\"ed-pvf" + (f.width === "large" || f.type === "table" ? " wide" : "") + "\"><span class=\"lbl\">" + esc(f.label.trim()) + (f.required ? " <span class=\"req\">*</span>" : "") + "</span>"
        + (f.description.trim() ? "<span class=\"fdesc\">" + esc(f.description.trim()) + "</span>" : "")
        + "<span class=\"ed-pvin\">" + ((f.type === "select" || f.type === "multiselect") && f.options.length ? esc(f.options.join(" · ")) : esc(type)) + "</span></div>";
    });
    box.innerHTML = html ? html + "</div>" : "<p class=\"hint\">Aucun champ actif à montrer.</p>";
  }
  function edStatus() {
    var req = ed.fields.filter(function (f) { return f.required; }).length;
    $("editorStatus").className = "status";
    $("editorStatus").textContent = plural(ed.fields.length, "champ", "champs") + (req ? ", dont " + req + " obligatoire" + (req > 1 ? "s" : "") : "");
  }
  // Vérification avant l''envoi (Pharo revérifie) : un résumé en haut, chaque erreur mène à son champ.
  function edErrors() {
    var errs = [], seen = {};
    if (!ed.title.trim()) { errs.push(["edTitle", "Donnez un nom au document."]); }
    ed.fields.forEach(function (f, i) {
      var label = f.label.trim();
      if (!label) { errs.push(["ed-label-" + i, "Le champ " + (i + 1) + " n’a pas de libellé."]); }
      else if (seen[label]) { errs.push(["ed-label-" + i, "Deux champs s’appellent « " + label + " »."]); }
      seen[label] = true;
      if ((f.type === "select" || f.type === "multiselect") && !f.options.length) { errs.push(["ed-options-" + i, "La liste « " + (label || "champ " + (i + 1)) + " » doit proposer au moins un choix."]); }
      if (f.type === "reference" && !f.reference) { errs.push(["ed-ref-" + i, "La référence « " + (label || "champ " + (i + 1)) + " » doit nommer le document cité."]); }
      if (f.type === "reference") {
        f.copies.forEach(function (c, k) {
          if (!c.from || !c.to) { errs.push(["ed-cp" + (c.from ? "to" : "from") + "-" + i + "-" + k, "La recopie " + (k + 1) + " de « " + (label || "champ " + (i + 1)) + " » est incomplète."]); }
        });
      }
      if (f.type === "identifier" && !/^(?=.*[0A*])[0A* ./-]{1,40}$/.test(f.mask)) {
        errs.push(["ed-mask-" + i, "Le format de l’identifiant « " + (label || "champ " + (i + 1)) + " » n’est pas valide : 0 pour un chiffre, A pour une lettre, * pour l’un ou l’autre."]);
      }
      if (f.type === "computed" && !f.formula.trim()) { errs.push(["ed-formula-" + i, "Le calcul « " + (label || "champ " + (i + 1)) + " » n’a pas de formule."]); }
      if (f.type === "table") {
        f.columns.forEach(function (c, k) {
          if (!c.label.trim()) { errs.push(["ed-clabel-" + i + "-" + k, "La colonne " + (k + 1) + " du tableau « " + (label || "champ " + (i + 1)) + " » n’a pas de nom."]); }
          if (c.type === "computed" && !c.formula.trim()) { errs.push(["ed-cformula-" + i + "-" + k, "La colonne « " + (c.label || k + 1) + " » n’a pas de formule."]); }
        });
      }
    });
    ed.checks.forEach(function (k, n) {
      if ((k.left || k.right) && (!k.left || !k.right)) { errs.push(["ed-chk" + (k.left ? "right" : "left") + "-" + n, "Le contrôle " + (n + 1) + " doit nommer deux champs."]); }
      else if (k.left && k.left === k.right) { errs.push(["ed-chkright-" + n, "Le contrôle " + (n + 1) + " compare un champ à lui-même."]); }
    });
    if (ed.assisted && !ed.approved) { errs.push(["edApprove", "Relisez la proposition de l’assistant et cochez « Je l’approuve » avant d’enregistrer."]); }
    ed.fields.forEach(function (f, i) {
      if (f.minLength != null && f.maxLength != null && f.minLength > f.maxLength) { errs.push(["ed-minLength-" + i, "« " + (f.label || i + 1) + " » : la longueur minimale dépasse la maximale."]); }
      if (f.min != null && f.max != null && f.min > f.max) { errs.push(["ed-min-" + i, "« " + (f.label || i + 1) + " » : le minimum dépasse le maximum."]); }
      if (f.condition && f.condition.field && (f.condition.op === "egal" || f.condition.op === "different") && !String(f.condition.value || "").trim()) {
        errs.push(["ed-cvalue-" + i, "« " + (f.label || i + 1) + " » : indiquez la valeur de la condition."]);
      }
    });
    return errs;
  }
  function edShowErrors(errs) {
    document.querySelectorAll("#editorView [aria-invalid]").forEach(function (el) { el.removeAttribute("aria-invalid"); });
    var box = $("editorErrors");
    if (!errs.length) { box.hidden = true; document.title = document.title.replace(/^Erreur : /, ""); return; }
    errs.forEach(function (e) { if ($(e[0])) { $(e[0]).setAttribute("aria-invalid", "true"); } });
    box.innerHTML = "<h2>Le document n’est pas encore enregistré</h2><ul>" + errs.map(function (e) {
      return "<li>" + (e[0] ? "<a href=\"#" + e[0] + "\" data-goto=\"" + e[0] + "\">" + esc(e[1]) + "</a>" : esc(e[1])) + "</li>";
    }).join("") + "</ul>";
    box.hidden = false;
    box.focus();
    document.title = "Erreur : " + document.title.replace(/^Erreur : /, "");
  }
  function edPayload() {
    return { title: ed.title.trim(), fields: ed.fields.map(function (f) {
      var x = {};
      Object.keys(f.explanations).forEach(function (lv) { if ((f.explanations[lv] || "").trim()) { x[lv] = f.explanations[lv].trim(); } });
      return { label: f.label.trim(), type: f.type, section: f.section.trim() || null, level: f.level, required: f.type !== "computed" && f.required,
        options: f.type === "select" || f.type === "multiselect" ? f.options : [], explanations: x,
        key: f.key || null, description: f.description.trim() || null, width: f.width, active: f.active,
        columns: f.type === "table" ? f.columns.map(function (c) {
          return { label: c.label.trim(), type: c.type, options: c.type === "select" ? c.options : [], formula: c.type === "computed" ? c.formula.trim() : null,
            currency: c.type === "money" ? c.currency || "MGA" : (c.type === "computed" ? c.currency || null : null) };
        }) : [],
        formula: f.type === "computed" ? f.formula.trim() : null,
        default: f.type === "table" || f.type === "computed" || f.type === "reference" || f.type === "datetime" || f.type === "multiselect" || ATTACH[f.type] ? null : f.default,
        currency: f.type === "money" ? f.currency || "MGA" : (f.type === "computed" ? f.currency || null : null),
        mask: f.type === "identifier" ? f.mask.trim() : null,
        reference: f.type === "reference" ? f.reference : null,
        display: f.type === "reference" ? f.display : [],
        copies: f.type === "reference" && !f.multiple ? f.copies : [],
        link: f.type === "reference" ? f.link : "copie",
        multiple: f.type === "reference" && f.multiple,
        numbering: f.type === "string" && f.numbering ? f.numbering.trim() : null,
        locked: f.type !== "table" && f.type !== "computed" && !ATTACH[f.type] && (f.locked || !!(f.type === "string" && f.numbering)),
        minLength: TEXT_TYPES[f.type] ? f.minLength : null, maxLength: TEXT_TYPES[f.type] ? f.maxLength : null,
        min: BOUND_TYPES[f.type] ? f.min : null, max: BOUND_TYPES[f.type] ? f.max : null,
        unique: !!UNIQUE_TYPES[f.type] && f.unique,
        condition: f.condition && f.condition.field ? f.condition : null };
    }), checks: ed.checks.filter(function (k) { return k.left || k.right; }), hiddenSections: ed.hiddenSections,
    assisted: ed.assisted, approved: ed.approved };
  }
  function edBusy(busy) {
    ed.saving = busy;
    $("editorSave").disabled = busy;
    $("editorSave").textContent = busy ? "Enregistrement…" : "Enregistrer le document";
  }
  function edSave() {
    if (ed.saving) { return; }
    var errs = edErrors();
    edShowErrors(errs);
    if (errs.length) { return; }
    edBusy(true);
    var payload = edPayload(), into = new URLSearchParams(location.search).get("secteur");
    if (!editedId && into) { payload.sector = into; }
    // EX-08-04 : la note de la version publiée par cet enregistrement.
    if (editedId && $("edNote").value.trim()) { payload.note = $("edNote").value.trim(); }
    if (!editedId) { edPublish(payload); return; }
    /* EX-08-10 : avant de publier, le serveur classe chaque modification
       avec la matrice de compatibilité. Un refus s''affiche avec les
       erreurs ; une justification à donner, ou des brouillons qui
       attendront leur auteur, ouvrent l''analyse d''impact. */
    post("/api/domains/" + encodeURIComponent(editedId) + "/check", payload).then(function (r) {
      if (r.offline) { edBusy(false); return; }
      if (r.error) { edBusy(false); edShowErrors([["", r.error]]); return; }
      if (r.refused) {
        edBusy(false);
        edShowErrors(r.changes.filter(function (c) { return c.result === "RP"; }).map(function (c) {
          return ["", "Refusé par la matrice de compatibilité : " + changeText(c) + "."];
        }));
        return;
      }
      if (!r.justification && !(r.impact && r.impact.confirm)) { edPublish(payload); return; }
      impactDialog(r, payload.note).then(function (note) {
        if (note === null) { edBusy(false); return; }
        if (note) { payload.note = note; }
        edPublish(payload);
      });
    });
  }
  function edPublish(payload) {
    post(editedId ? "/api/domains/" + encodeURIComponent(editedId) : "/api/domains", payload).then(function (r) {
      edBusy(false);
      if (r.offline) { return; }
      if (r.error) { edShowErrors([["", r.error]]); return; }
      ed.dirty = false;
      navigate(domainUrl(r.id) + "?ok=" + (editedId ? "modifie" : "cree"));
    });
  }
  var MATRIX_RESULTS = { "MA": "Migration automatique", "MA-avert": "Migration automatique, avec avertissement",
    "MC": "Migration avec confirmation", "RP": "Refusée" };
  // L''analyse d''impact : rend la justification (texte, peut-être vide), ou null (Annuler).
  function impactDialog(r, note) {
    return new Promise(function (resolve) {
      var dlg = $("modal"), i = r.impact || {};
      dlg.innerHTML = "<form method=\"dialog\" novalidate><div class=\"mh\"><h2 id=\"modal-title\">Analyse d’impact</h2>"
        + "<p>Cet enregistrement publiera la version " + ((r.version || 0) + 1) + " du document.</p></div><div class=\"mb\">"
        + "<ul class=\"impact-list\">" + r.changes.map(function (c) {
          return "<li><span class=\"badge" + (c.result === "MC" ? " warn" : "") + "\">" + esc(MATRIX_RESULTS[c.result] || c.result) + "</span> " + esc(changeText(c)) + "</li>";
        }).join("") + "</ul>"
        + "<p class=\"impact-sum\">Brouillons qui passeront seuls à cette version : " + (i.automatic || 0)
        + " · qui attendront la confirmation de leur auteur : " + (i.confirm || 0)
        + " · dossiers soumis ou clos, qui gardent leur version : " + (i.kept || 0) + "</p>"
        + (r.justification ? "<div class=\"fld\"><label for=\"m-justif\">Justification <span class=\"req\">*</span></label>"
          + "<textarea class=\"in\" id=\"m-justif\" name=\"justif\" maxlength=\"500\">" + esc(note || "") + "</textarea>"
          + "<p class=\"hint\">Obligatoire pour une modification à risque : elle devient la note de la version.</p></div>" : "")
        + "<p class=\"merr\" role=\"alert\"></p></div>"
        + "<div class=\"mf\"><button type=\"button\" class=\"ghost\" data-cancel>Annuler</button>"
        + "<button type=\"submit\" class=\"primary\">Publier</button></div></form>";
      var form = dlg.querySelector("form");
      function close(result) { dlg.close(); resolve(result); }
      form.querySelector("[data-cancel]").addEventListener("click", function () { close(null); });
      dlg.oncancel = function (e) { e.preventDefault(); close(null); };
      form.addEventListener("submit", function (e) {
        e.preventDefault();
        var text = r.justification ? form.elements.justif.value.trim() : (note || "");
        if (r.justification && !text) {
          form.querySelector(".merr").textContent = "Donnez une justification pour publier.";
          form.elements.justif.focus();
          return;
        }
        close(text);
      });
      dlg.showModal();
      (form.querySelector("textarea") || form.querySelector("button[type=submit]")).focus();
    });
  }
  function loadEditor() {
    var from = new URLSearchParams(location.search).get("depuis");
    var source = editedId || from;
    var calls = [get("/api/levels"), get("/api/models"), get("/api/currencies")];
    if (source) { calls.push(get("/api/models/" + encodeURIComponent(source) + "/definition")); }
    return Promise.all(calls).then(function (res) {
      if (res[0].offline) { return { offline: true }; }
      if (Array.isArray(res[0]) && res[0].length) { ed.levels = res[0]; }
      if (Array.isArray(res[1])) { ed.models = res[1]; }
      if (Array.isArray(res[2]) && res[2].length) { ed.currencies = res[2]; }
      var def = res[3];
      // Les champs des documents cités, avant le premier affichage.
      var cited = def && def.fields ? def.fields.filter(function (g) { return g.type === "reference" && g.reference; }) : [];
      return Promise.all(cited.map(function (g) { return edLoadTarget(g.reference); })).then(function () { return { def: def }; });
    }).then(function (loaded) {
      if (loaded.offline) { return; }
      var def = loaded.def;
      if (def && def.error) {
        $("editorForm").hidden = true;
        $("editorBar").hidden = true;
        $("editorErrors").hidden = true;
        $("editorTitle").textContent = "Domaine introuvable";
        $("editorSub").innerHTML = esc(def.error) + " <a href=\"/domaines\">Voir les domaines</a>";
        return;
      }
      if (editedId && def && def.kind !== "domaine") {
        location.replace("/nouveau-domaine?depuis=" + encodeURIComponent(editedId));
        return;
      }
      if (def) {
        ed.title = editedId ? def.title : def.title + " (copie)";
        ed.fields = def.fields.map(edFieldFrom);
        ed.checks = (def.checks || []).map(function (k) { return { left: k.left || "", op: k.op || "<=", right: k.right || "", message: k.message || "" }; });
        ed.hiddenSections = (def.hiddenSections || []).slice();
      } else {
        ed.fields = [emptyField()];
      }
      // EX-08-01 : modifier un document en publie la version suivante.
      $("edNoteBox").hidden = !editedId;
      $("edNote").value = "";
      if (editedId && def.publication && def.publication.number) {
        $("edVersionHint").textContent = "Le document est en version " + def.publication.number + ". Enregistrer publie la version " + (def.publication.number + 1)
          + ". Les dossiers en brouillon y passent ; les dossiers soumis, validés ou archivés gardent la leur.";
      }
      var heading = editedId ? "Modifier « " + def.title + " »" : (def ? "Dupliquer « " + def.title + " »" : "Nouveau document");
      $("editorTitle").textContent = heading;
      $("editorCrumb").textContent = heading;
      document.title = heading + " — AXΨL";
      if (editedId) {
        $("editorSub").textContent = "Les dossiers de ce document suivent la nouvelle description ; leurs valeurs sont gardées par libellé.";
        $("editorCancel").href = domainUrl(editedId);
      } else if (from) {
        $("editorSub").textContent = "Une copie modifiable : changez ce qu’il faut pour l’autre métier. L’original ne change pas.";
        $("editorCancel").href = domainUrl(from);
      }
      var into = new URLSearchParams(location.search).get("secteur");
      if (into && !editedId) { $("editorCancel").href = sectorUrl(into); }
      edRender();
    });
  }
  function edField(el) { return ed.fields[Number(el.getAttribute("data-i"))]; }
  // EX-04-03 : un champ renommé reste cité par les règles qui le citaient.
  // Une colonne de tableau ([Tableau].[colonne]) n''est pas un champ.
  function renameInFormula(text, from, to) {
    var out = "", i = 0, prev = "";
    while (i < text.length) {
      var ch = text.charAt(i), close = ch === "[" ? text.indexOf("]", i + 1) : -1;
      if (close > 0 && prev !== ".") {
        var name = text.slice(i + 1, close);
        out += "[" + (name.trim() === from ? to : name) + "]";
        prev = "]";
        i = close + 1;
      } else {
        out += ch;
        if (!/\s/.test(ch)) { prev = ch; }
        i += 1;
      }
    }
    return out;
  }
  function edRenameRefs(from, to) {
    ed.fields.forEach(function (g) {
      if (g.condition && g.condition.field === from) { g.condition.field = to; }
      if (g.type === "computed" && g.formula) { g.formula = renameInFormula(g.formula, from, to); }
      (g.copies || []).forEach(function (c) { if (c.to === from) { c.to = to; } });
    });
    ed.checks.forEach(function (k) {
      if (k.left === from) { k.left = to; }
      if (k.right === from) { k.right = to; }
    });
  }
  function edLabelChanged(el, f) {
    var was = el.getAttribute("data-old") || "", now = f.label.trim();
    el.setAttribute("data-old", now);
    if (!was || !now || was === now) { return; }
    // Un libellé repris par un autre champ désigne ce champ-là.
    if (ed.fields.some(function (g) { return g !== f && g.label.trim() === was; })) { return; }
    edRenameRefs(was, now);
    // Redessiné après coup, sur l''élément qui reçoit le focus.
    setTimeout(function () { var a = document.activeElement; edRender(a && a.id ? a.id : null); }, 0);
  }
  $("editorForm").addEventListener("input", function (e) {
    var el = e.target, k = el.getAttribute("data-k");
    ed.dirty = true;
    // Une case corrigée n''est plus signalée (le résumé reste jusqu''au prochain envoi).
    if (el.value.trim()) { el.removeAttribute("aria-invalid"); }
    if (el.id === "edTitle") { ed.title = el.value; return; }
    if (el.hasAttribute("data-sec") && el.tagName === "INPUT") {
      // Renommer une section : tous ses champs la suivent.
      var old = el.getAttribute("data-old"), now = el.value.trim();
      if (!now) { return; }
      ed.fields.forEach(function (g) { if (g.section.trim() === old) { g.section = now; } });
      ed.hiddenSections = ed.hiddenSections.map(function (s) { return s === old ? now : s; });
      el.setAttribute("data-old", now);
      ed.fields.forEach(function (g, n) { var inp = $("ed-section-" + n); if (inp && g.section === now) { inp.value = now; } });
      edPreview();
      return;
    }
    if (!k) { return; }
    var f = edField(el), i = el.getAttribute("data-i");
    if (k === "label") { f.label = el.value; $("ed-name-" + i).textContent = el.value.trim() ? " — " + el.value.trim() : ""; }
    else if (k === "section") { f.section = el.value; }
    else if (k === "description") { f.description = el.value; }
    else if (k === "options") { f.options = el.value.split("\n").map(function (o) { return o.trim(); }).filter(Boolean); }
    else if (k === "formula") { f.formula = el.value; }
    else if (k === "mask") {
      f.mask = el.value;
      var preset = $("ed-mpreset-" + el.getAttribute("data-i"));
      if (preset) { preset.value = MASKS.some(function (m) { return m[0] === el.value; }) ? el.value : ""; }
    }
    else if (k === "default" && el.tagName === "INPUT") { f.default = el.value.trim() === "" ? null : (f.type === "number" || f.type === "integer" || f.type === "money" ? Number(el.value) : el.value); }
    else if (k === "numbering") {
      f.numbering = el.value;
      var pv = $("ed-npreview-" + el.getAttribute("data-i"));
      if (pv) { pv.textContent = numberingPreview(el.value); }
    }
    else if (k.indexOf("col:") === 0) {
      var col = f.columns[Number(el.getAttribute("data-c"))], prop = k.slice(4);
      if (prop === "options") { col.options = el.value.split(",").map(function (o) { return o.trim(); }).filter(Boolean); }
      else if (prop !== "type") { col[prop] = el.value; }
    }
    else if (k.indexOf("x:") === 0) { f.explanations[k.slice(2)] = el.value; }
    else if (k === "rule:minLength" || k === "rule:maxLength") { f[k.slice(5)] = el.value === "" ? null : Math.max(0, Math.round(Number(el.value))); }
    else if (k === "rule:min" || k === "rule:max") { f[k.slice(5)] = el.value === "" ? null : (f.type === "date" ? el.value : Number(el.value)); }
    else if (k === "cond:value") { f.condition.value = el.value; }
    else if (k === "chk:message") { ed.checks[Number(el.getAttribute("data-c"))].message = el.value; }
    edPreview();
  });
  $("editorForm").addEventListener("change", function (e) {
    var el = e.target, k = el.getAttribute("data-k");
    if (el.hasAttribute("data-sechide")) {
      var s = el.getAttribute("data-sechide");
      ed.hiddenSections = ed.hiddenSections.filter(function (x) { return x !== s; });
      if (el.checked) { ed.hiddenSections.push(s); }
      ed.dirty = true;
      edPreview();
      return;
    }
    // Redessiné après coup : ce « change » peut venir du blur d''un champ que l''on retire.
    if (el.hasAttribute("data-sec")) { setTimeout(edSections, 0); return; }
    if (el.id === "edApprove") { ed.approved = el.checked; if (el.checked) { el.removeAttribute("aria-invalid"); } return; }
    if (!k) { return; }
    var f = edField(el);
    ed.dirty = true;
    if (k === "label") { edLabelChanged(el, f); }
    else if (k === "type") {
      f.type = el.value;
      f.default = null;
      if (f.type !== "string") { f.numbering = null; }
      if (f.type === "money") { f.currency = f.currency || "MGA"; }
      if (f.type !== "money" && f.type !== "computed") { f.currency = null; }
      if (f.type === "identifier" && !f.mask) { f.mask = MASKS[0][0]; }
      if (ATTACH[f.type]) { f.locked = false; }
      if (f.type === "table" && !f.columns.length) {
        f.columns = [{ label: "Désignation", type: "string", options: [], formula: "" }, { label: "Quantité", type: "number", options: [], formula: "" }];
      }
      edRender(el.id);
    } else if (k === "reference") {
      f.reference = el.value;
      f.display = [];
      f.copies = [];
      edLoadTarget(f.reference).then(function () { edRender(el.id); });
    } else if (k === "multiple") {
      f.multiple = el.value === "many";
      if (f.multiple) { f.copies = []; }
      edRender(el.id);
    } else if (k === "link") {
      f.link = el.value === "dynamique" ? "dynamique" : "copie";
      edRender(el.id);
    } else if (k === "display") {
      f.display = f.display.filter(function (l) { return l !== el.value; });
      if (el.checked) { f.display.push(el.value); }
    } else if (k === "copy:from" || k === "copy:to") {
      f.copies[Number(el.getAttribute("data-c"))][k.slice(5)] = el.value;
      if (el.value) { el.removeAttribute("aria-invalid"); }
    } else if (k === "col:type") {
      var ct = f.columns[Number(el.getAttribute("data-c"))];
      ct.type = el.value;
      ct.currency = el.value === "money" ? ct.currency || "MGA" : (el.value === "computed" ? ct.currency : null);
      edRender(el.id);
    } else if (k === "col:currency") {
      f.columns[Number(el.getAttribute("data-c"))].currency = el.value || null;
    } else if (k === "currency") {
      f.currency = el.value || null;
    } else if (k === "maskPreset") {
      if (el.value) { f.mask = el.value; edRender(el.id); } else { $("ed-mask-" + el.getAttribute("data-i")).focus(); }
    } else if (k === "default" && el.tagName === "SELECT") {
      f.default = el.value === "" ? null : (f.type === "boolean" ? el.value === "true" : el.value);
    } else if (k === "numberingOn") {
      f.numbering = el.checked ? (f.numbering || "N-{AAAA}-{0000}") : null;
      edRender(el.checked ? "ed-numbering-" + el.getAttribute("data-i") : el.id);
    } else if (k === "locked") { f.locked = el.checked;
    } else if (k === "rule:unique") { f.unique = el.checked;
    } else if (k === "cond:field") {
      f.condition = el.value ? Object.assign({ op: "rempli", value: "", effect: "visible" }, f.condition || {}, { field: el.value }) : (f.condition ? Object.assign(f.condition, { field: "" }) : null);
      edRender(el.id);
    } else if (k === "cond:op") { f.condition.op = el.value; edRender(el.id);
    } else if (k === "cond:effect") { f.condition = Object.assign({ field: "", op: "rempli", value: "" }, f.condition || {}, { effect: el.value });
    } else if (k.indexOf("chk:") === 0) { ed.checks[Number(el.getAttribute("data-c"))][k.slice(4)] = el.value;
    } else if (k === "level") { f.level = el.value; }
    else if (k === "required") { f.required = el.checked; edStatus(); }
    else if (k === "section") { edSections(); }
    else if (k === "width") { f.width = el.value === "large" ? "large" : "normal"; }
    else if (k === "active") { f.active = el.checked; edRender(el.id); }
    edPreview();
  });
  $("editorForm").addEventListener("submit", function (e) { e.preventDefault(); edSave(); });
  $("editorForm").addEventListener("click", function (e) {
    if (e.target.id === "edAddCheck") {
      ed.checks.push({ left: "", op: "<=", right: "", message: "" });
      ed.dirty = true;
      edRenderChecks();
      $("ed-chkleft-" + (ed.checks.length - 1)).focus();
      return;
    }
    var drop = e.target.closest("[data-dropcheck]");
    if (drop) {
      ed.checks.splice(Number(drop.getAttribute("data-dropcheck")), 1);
      ed.dirty = true;
      edRenderChecks();
      $("edAddCheck").focus();
      return;
    }
    var copyBtn = e.target.closest("[data-addcopy],[data-dropcopy]");
    if (copyBtn && !copyBtn.disabled) {
      var rf = edField(copyBtn);
      var ri = ed.fields.indexOf(rf);
      ed.dirty = true;
      if (copyBtn.hasAttribute("data-addcopy")) {
        rf.copies.push({ from: "", to: "" });
        edRender("ed-cpfrom-" + ri + "-" + (rf.copies.length - 1));
      } else {
        rf.copies.splice(Number(copyBtn.getAttribute("data-dropcopy")), 1);
        edRender("ed-ref-" + ri);
      }
      return;
    }
    var colBtn = e.target.closest("[data-addcol],[data-dropcol]");
    if (colBtn && !colBtn.disabled) {
      var tf = ed.fields[Number(colBtn.getAttribute(colBtn.hasAttribute("data-addcol") ? "data-addcol" : "data-i"))];
      ed.dirty = true;
      if (colBtn.hasAttribute("data-addcol")) {
        tf.columns.push({ label: "", type: "number", options: [], formula: "" });
        edRender("ed-clabel-" + ed.fields.indexOf(tf) + "-" + (tf.columns.length - 1));
      } else {
        tf.columns.splice(Number(colBtn.getAttribute("data-dropcol")), 1);
        edRender();
      }
      return;
    }
    var sm = e.target.closest("[data-secmove]");
    if (sm && !sm.disabled) { edMoveSection(Number(sm.getAttribute("data-sec")), Number(sm.getAttribute("data-secmove"))); return; }
    var pal = e.target.closest("[data-palette]");
    if (pal) { edInsert(pal.getAttribute("data-palette"), ed.fields.length); return; }
    var b = e.target.closest("[data-move],[data-drop]");
    if (!b || b.disabled) { return; }
    ed.dirty = true;
    if (b.hasAttribute("data-drop")) {
      var at = Number(b.getAttribute("data-drop"));
      var gone = ed.fields.splice(at, 1)[0];
      edRender("ed-label-" + Math.min(at, ed.fields.length - 1));
      toast("Champ « " + (gone.label || at + 1) + " » retiré. Il disparaît des dossiers à l’enregistrement du domaine.");
      return;
    }
    var i = Number(b.getAttribute("data-i")), j = i + Number(b.getAttribute("data-move"));
    var moved = ed.fields.splice(i, 1)[0];
    ed.fields.splice(j, 0, moved);
    var dir = b.getAttribute("data-move") === "-1" ? "-1" : "1";
    edRender();
    var again = document.querySelector("[data-move=\"" + dir + "\"][data-i=\"" + j + "\"]");
    (again && !again.disabled ? again : $("ed-label-" + j)).focus();
  });
  // M04 : la palette ; un clic ajoute à la fin, un glisser-déposer insère à l''endroit voulu.
  function edInsert(type, at) {
    var near = at > 0 ? ed.fields[at - 1] : null, f = emptyField();
    if (near) { f.section = near.section; f.level = near.level; }
    f.type = type;
    if (type === "money") { f.currency = "MGA"; }
    if (type === "identifier") { f.mask = MASKS[0][0]; }
    if (type === "table") { f.columns = [{ label: "Désignation", type: "string", options: [], formula: "" }, { label: "Quantité", type: "number", options: [], formula: "" }]; }
    ed.fields.splice(at, 0, f);
    ed.dirty = true;
    edRender("ed-label-" + at);
  }
  function edPalette() {
    $("edPalette").innerHTML = ED_TYPES.map(function (t) {
      return "<li><button type=\"button\" class=\"ghost small\" draggable=\"true\" data-palette=\"" + t[0] + "\">" + typeIcon(t[0], "pal-ic") + "<span>" + esc(t[1]) + "</span></button></li>";
    }).join("");
  }
  edPalette();
  var edDrag = null;
  $("editorForm").addEventListener("dragstart", function (e) {
    var p = e.target.closest && e.target.closest("[data-palette],[data-grip]");
    if (!p) { return; }
    edDrag = p.hasAttribute("data-palette") ? { type: p.getAttribute("data-palette") } : { from: Number(p.getAttribute("data-grip")) };
    e.dataTransfer.effectAllowed = "copyMove";
    e.dataTransfer.setData("text/plain", p.textContent);
  });
  function edDropIndex(e) {
    var card = e.target.closest && e.target.closest("[data-card]");
    if (!card) { return ed.fields.length; }
    var r = card.getBoundingClientRect(), k = Number(card.getAttribute("data-card"));
    return e.clientY > r.top + r.height / 2 ? k + 1 : k;
  }
  $("edFields").addEventListener("dragover", function (e) {
    if (!edDrag) { return; }
    e.preventDefault();
    document.querySelectorAll(".ed-target").forEach(function (c) { c.classList.remove("ed-target"); });
    var card = e.target.closest("[data-card]");
    if (card) { card.classList.add("ed-target"); }
  });
  $("edFields").addEventListener("drop", function (e) {
    if (!edDrag) { return; }
    e.preventDefault();
    var at = edDropIndex(e), d = edDrag;
    edDrag = null;
    if (d.type) { edInsert(d.type, at); return; }
    var moved = ed.fields.splice(d.from, 1)[0];
    if (at > d.from) { at -= 1; }
    ed.fields.splice(at, 0, moved);
    ed.dirty = true;
    edRender("ed-label-" + at);
  });
  document.addEventListener("dragend", function () {
    edDrag = null;
    document.querySelectorAll(".ed-target").forEach(function (c) { c.classList.remove("ed-target"); });
  });
  /* M15 : l''assistant propose un formulaire et relève les incohérences.
     Sa proposition remplit le studio, sans rien enregistrer : la personne
     la relit, la corrige, puis l''approuve avant d''enregistrer. */
  function edList(title, items, cls) {
    return items.length ? "<h3>" + esc(title) + "</h3><ul class=\"" + cls + "\">" + items.map(function (t) { return "<li>" + esc(t) + "</li>"; }).join("") + "</ul>" : "";
  }
  function edApplyProposal(r) {
    var p = r.proposal;
    ed.title = p.title || ed.title;
    ed.fields = (p.fields || []).map(edFieldFrom);
    ed.checks = (p.checks || []).map(function (k) { return { left: k.left || "", op: k.op || "<=", right: k.right || "", message: k.message || "" }; });
    ed.hiddenSections = (p.hiddenSections || []).slice();
    ed.assisted = true;
    ed.approved = false;
    ed.dirty = true;
    edRender();
    $("edAssistOut").innerHTML = "<p class=\"ed-assist-note\"><strong>Proposition de l’assistant :</strong> " + plural(ed.fields.length, "champ", "champs")
      + ", vérifiée par Pharo. Rien n’est enregistré : relisez les champs et l’aperçu, corrigez si besoin.</p>"
      + edList("Pourquoi ces champs", r.notes || [], "ed-notes")
      + edList("Points à vérifier", r.warnings || [], "ed-warnings")
      + "<label class=\"check\"><input type=\"checkbox\" id=\"edApprove\">J’ai relu cette proposition et je l’approuve</label>";
    $("edAssistOut").focus();
  }
  $("edAssistGo").addEventListener("click", function () {
    var text = $("edAssistText").value.trim();
    if (!text) { $("edAssistOut").innerHTML = "<p class=\"ed-assist-note\">Décrivez d’abord le formulaire en quelques mots.</p>"; $("edAssistText").focus(); return; }
    var filled = ed.fields.some(function (f) { return f.label.trim(); });
    (filled ? ask({ title: "Remplacer les champs actuels ?", text: "La proposition de l’assistant remplace les champs du studio (rien n’est encore enregistré).", submit: "Remplacer" }) : Promise.resolve(true)).then(function (ok) {
      if (!ok) { return; }
      $("edAssistGo").disabled = true;
      post("/api/assistant/propose", { description: text }).then(function (r) {
        $("edAssistGo").disabled = false;
        if (r.offline) { return; }
        if (r.error) { $("edAssistOut").innerHTML = "<p class=\"ed-assist-note err\">" + esc(r.error) + "</p>"; return; }
        edApplyProposal(r);
      });
    });
  });
  $("edReview").addEventListener("click", function () {
    post("/api/assistant/review", edPayload()).then(function (r) {
      if (r.offline) { return; }
      var warnings = r.error ? [r.error] : r.warnings || [];
      var keep = $("edApprove") ? $("edApprove").closest("label").outerHTML : "";
      $("edAssistOut").innerHTML = (warnings.length ? edList("Points à vérifier", warnings, "ed-warnings") : "<p class=\"ed-assist-note\">Aucune incohérence relevée.</p>") + keep;
      if ($("edApprove")) { $("edApprove").checked = ed.approved; }
    });
  });
  $("edAdd").addEventListener("click", function () {
    var last = ed.fields[ed.fields.length - 1], f = emptyField();
    if (last) { f.section = last.section; f.level = last.level; }
    ed.fields.push(f);
    ed.dirty = true;
    edRender("ed-label-" + (ed.fields.length - 1));
  });
  $("editorErrors").addEventListener("click", function (e) {
    var a = e.target.closest("[data-goto]");
    if (!a) { return; }
    e.preventDefault();
    var target = $(a.getAttribute("data-goto"));
    if (target) {
      var details = target.closest("details");
      if (details) { details.open = true; }
      target.focus();
    }
  });
  window.addEventListener("beforeunload", function (e) {
    if (editorView && ed.dirty) { e.preventDefault(); e.returnValue = ""; }
  });
  // EX-08-07 : archiver un document, ou le rouvrir.
  document.addEventListener("click", function (e) {
    if (!e.target.closest("#archiveDomain") || !domain) { return; }
    var archiving = !domain.archived;
    (archiving
      ? ask({ title: "Archiver le document « " + domain.title + " » ?", text: "On n’y crée plus de dossiers et sa description ne change plus. Ses dossiers restent lisibles, suivent leur circuit et s’exportent. Vous pourrez le désarchiver.", submit: "Archiver" })
      : Promise.resolve(true)).then(function (v) {
      if (!v) { return; }
      post("/api/domains/" + encodeURIComponent(domain.model) + "/archive", { archived: archiving }).then(function (r) {
        if (r.offline) { return; }
        if (r.error) { toast(r.error); return; }
        toast(archiving ? "Document « " + domain.title + " » archivé." : "Document « " + domain.title + " » désarchivé : on y crée de nouveau des dossiers.");
        loadDomain();
      });
    });
  });
  document.addEventListener("click", function (e) {
    if (!e.target.closest("#deleteDomain") || !domain) { return; }
    ask({ title: "Supprimer le document « " + domain.title + " » ?", text: "Sa description est supprimée. Ce n’est possible que s’il n’a plus de dossier.", submit: "Supprimer", danger: true }).then(function (v) {
      if (!v) { return; }
      send("DELETE", "/api/domains/" + encodeURIComponent(domain.model)).then(function (r) {
        if (r.offline) { return; }
        if (r.error) { toast(r.error); return; }
        navigate("/domaines");
      });
    });
  });


  /* En-tête imprimé d''un domaine : logo, organisation, informations. */
  var lh = { data: { name: "", lines: [], logo: null, logoPosition: "droite", infoPosition: "droite", footer: "", printTitle: "", hideEmpty: false, excluded: [], signatures: [] }, labels: [], title: "", dirty: false, saving: false };
  function lhRender() {
    var d = lh.data;
    $("lhName").value = d.name;
    $("lhLines").value = d.lines.join("\n");
    $(d.logoPosition === "gauche" ? "lhLogoLeft" : "lhLogoRight").checked = true;
    $(d.infoPosition === "gauche" ? "lhInfoLeft" : "lhInfoRight").checked = true;
    $("lhFooter").value = d.footer;
    $("lhLayoutBox").hidden = lhIsSector;
    $("lhPrintTitle").value = d.printTitle;
    $("lhHideEmpty").checked = d.hideEmpty;
    $("lhSignatures").value = d.signatures.join("\n");
    $("lhExcluded").innerHTML = lh.labels.length ? lh.labels.map(function (label, n) {
      return "<label class=\"check\"><input type=\"checkbox\" id=\"lhPrint-" + n + "\" data-print=\"" + esc(label) + "\"" + (d.excluded.indexOf(label) < 0 ? " checked" : "") + ">" + esc(label) + "</label>";
    }).join("") : "<p class=\"hint\">Aucun champ.</p>";
    lhPreview();
  }
  function lhPreview() {
    var d = lh.data;
    $("lhLogoBox").innerHTML = d.logo ? "<img src=\"" + esc(d.logo) + "\" alt=\"Logo choisi\">" : "<span>Aucun logo</span>";
    $("lhRemove").disabled = !d.logo;
    // La feuille d''aperçu n''existe que sur cette page (une seule .sheet par page).
    $("lhPaper").innerHTML = "<div class=\"sheet lh-sheet\" id=\"lhPreview\">" + sheetHead(d.printTitle || lh.title || "Titre du document",
      "Dossier <strong>exemple</strong><br>Niveau Simple<br>Imprimé le " + frDay(new Date()), d)
      + (d.footer ? "<p class=\"lh-foot-prev\">" + esc(d.footer).replace(/\n/g, "<br>") + "</p>" : "") + "</div>";
    $("lhStatus").className = "status" + (lh.dirty ? " warn" : "");
    $("lhStatus").textContent = lh.dirty ? "Modifications non enregistrées" : (hasLetterhead(d) ? "En-tête enregistré" : "Pas encore d’en-tête : la feuille montre seulement le titre");
  }
  function lhChanged() { lh.dirty = true; lhPreview(); }
  function readLogo(file) {
    return new Promise(function (resolve, reject) {
      if (!/^image\//.test(file.type)) { reject("Ce fichier n’est pas une image."); return; }
      var reader = new FileReader();
      reader.onerror = function () { reject("Image illisible."); };
      reader.onload = function () {
        var url = reader.result;
        if (file.type === "image/svg+xml") {
          if (url.length > 280000) { reject("Le logo SVG est trop lourd (200 Ko au plus)."); } else { resolve(url); }
          return;
        }
        var img = new Image();
        img.onerror = function () { reject("Ce fichier n’est pas une image lisible."); };
        img.onload = function () {
          // Réduit à 800 × 400 au plus : assez net à l''impression, léger à enregistrer.
          var scale = Math.min(1, 800 / img.naturalWidth, 400 / img.naturalHeight);
          var canvas = document.createElement("canvas");
          canvas.width = Math.max(1, Math.round(img.naturalWidth * scale));
          canvas.height = Math.max(1, Math.round(img.naturalHeight * scale));
          canvas.getContext("2d").drawImage(img, 0, 0, canvas.width, canvas.height);
          var out = canvas.toDataURL("image/png");
          if (out.length > 650000) { out = canvas.toDataURL("image/webp", 0.9); }
          if (out.length > 650000) { reject("Le logo est trop lourd, même réduit (500 Ko au plus)."); } else { resolve(out); }
        };
        img.src = url;
      };
      reader.readAsDataURL(file);
    });
  }
  function lhShowError(message) {
    var box = $("lhErrors");
    if (!message) { box.hidden = true; return; }
    box.innerHTML = "<h2>L’en-tête n’est pas enregistré</h2><ul><li>" + esc(message) + "</li></ul>";
    box.hidden = false;
    box.focus();
  }
  function loadLetterhead() {
    return Promise.all([get(lhIsSector ? "/api/sectors" : "/api/models"), get(lhApi()), get("/api/sectors")]).then(function (res) {
      if (res[0].offline || res[1].offline) { return; }
      var m = Array.isArray(res[0]) ? res[0].filter(function (x) { return (lhIsSector ? x.id : x.model) === lhModel; })[0] : null;
      if (!m || res[1].error) {
        $("lhForm").hidden = true;
        $("lhBar").hidden = true;
        $("lhTitle").textContent = "Domaine inconnu";
        lhShowError(res[1].error || "Domaine inconnu : " + lhModel);
        return;
      }
      lh.title = m.title;
      var sectors = Array.isArray(res[2]) ? res[2] : [];
      var owner = lhIsSector ? null : sectors.filter(function (x) { return x.id === m.sector; })[0];
      if (lhIsSector) {
        $("lhSub").textContent = "L’en-tête de tout le domaine : imprimé en haut de l’aperçu A4 de chacun de ses documents, sauf ceux qui ont le leur.";
        $("lhCrumbDomain").hidden = true; $("lhCrumbSep").hidden = true;
        $("lhCrumbSectorWrap").hidden = false;
        $("lhCrumbSector").textContent = m.title; $("lhCrumbSector").href = sectorUrl(lhModel);
        $("lhBack").href = sectorUrl(lhModel);
        $("lhBack").textContent = "Retour au domaine";
      } else if (owner) {
        $("lhSub").textContent = "L’en-tête de ce document seulement. Laissé vide, c’est celui du domaine « " + owner.title + " » qui s’imprime.";
        $("lhCrumbSectorWrap").hidden = false;
        $("lhCrumbSector").textContent = owner.title; $("lhCrumbSector").href = sectorUrl(owner.id);
      }
      lh.data = { name: res[1].name || "", lines: res[1].lines || [], logo: res[1].logo || null,
        logoPosition: res[1].logoPosition || "droite", infoPosition: res[1].infoPosition || "droite",
        footer: res[1].footer || "", printTitle: res[1].printTitle || "", hideEmpty: res[1].hideEmpty === true,
        excluded: (res[1].excluded || []).slice(), signatures: (res[1].signatures || []).slice() };
      lh.labels = [];
      $("lhTitle").textContent = "En-tête et logo — " + m.title;
      document.title = "En-tête et logo — " + m.title + " — AXΨL";
      $("lhCrumbDomain").textContent = m.title;
      $("lhCrumbDomain").href = domainUrl(lhModel);
      if (!lhIsSector) { $("lhBack").href = domainUrl(lhModel); $("lhBack").textContent = "Retour au document"; }
      if (lhIsSector) { lhRender(); return; }
      return get("/api/models/" + encodeURIComponent(lhModel) + "/definition").then(function (def) {
        lh.labels = def && Array.isArray(def.fields) ? def.fields.map(function (f) { return f.label; }) : [];
        lhRender();
      });
    });
  }
  $("lhPick").addEventListener("click", function () { $("lhFile").click(); });
  $("lhFile").addEventListener("change", function (e) {
    var file = e.target.files[0];
    if (!file) { return; }
    readLogo(file).then(function (url) { lh.data.logo = url; lhShowError(null); lhChanged(); }, function (message) { lhShowError(message); });
    e.target.value = "";
  });
  $("lhRemove").addEventListener("click", function () { lh.data.logo = null; lhChanged(); $("lhPick").focus(); });
  $("lhForm").addEventListener("input", function (e) {
    if (e.target.id === "lhName") { lh.data.name = e.target.value; }
    else if (e.target.id === "lhLines") { lh.data.lines = e.target.value.split("\n").map(function (l) { return l.trim(); }).filter(Boolean); }
    else if (e.target.name === "lhLogoPos") { lh.data.logoPosition = e.target.value; }
    else if (e.target.name === "lhInfoPos") { lh.data.infoPosition = e.target.value; }
    else if (e.target.id === "lhFooter") { lh.data.footer = e.target.value; }
    else if (e.target.id === "lhPrintTitle") { lh.data.printTitle = e.target.value; }
    else if (e.target.id === "lhHideEmpty") { lh.data.hideEmpty = e.target.checked; }
    else if (e.target.id === "lhSignatures") { lh.data.signatures = e.target.value.split("\n").map(function (l) { return l.trim(); }).filter(Boolean); }
    else if (e.target.hasAttribute("data-print")) {
      var label = e.target.getAttribute("data-print");
      lh.data.excluded = lh.data.excluded.filter(function (l) { return l !== label; });
      if (!e.target.checked) { lh.data.excluded.push(label); }
    }
    else { return; }
    lhChanged();
  });
  $("lhForm").addEventListener("submit", function (e) {
    e.preventDefault();
    if (lh.saving) { return; }
    lh.saving = true;
    $("lhSave").disabled = true;
    post(lhApi(), lh.data).then(function (r) {
      lh.saving = false;
      $("lhSave").disabled = false;
      if (r.offline) { return; }
      if (r.error) { lhShowError(r.error); return; }
      lhShowError(null);
      lh.dirty = false;
      lhPreview();
      toast(lhIsSector ? "En-tête enregistré : il s’imprime sur l’aperçu A4 des documents du domaine." : "En-tête enregistré : il s’imprime sur l’aperçu A4 de chaque dossier de ce document.");
    });
  });
  window.addEventListener("beforeunload", function (e) {
    if (lhModel && lh.dirty) { e.preventDefault(); e.returnValue = ""; }
  });


  /* ---- M10 : connexion, rôles, comptes ----
     La page demande d''abord qui est connecté (/api/session). Sans session :
     l''écran de connexion (ou, sans aucun compte, la première installation).
     Les droits viennent du serveur, qui les vérifie à chaque requête ; la
     page masque seulement ce que le rôle ne permet pas. */
  var me = null, authOn = false, sessionKnown = null;
  var PERMS = ["lecture", "creation", "modification", "suppression", "validation", "publication", "exportation", "administration"];
  function can(perm) { return !authOn || (!!me && me.permissions.indexOf(perm) >= 0); }
  function applyPermissions() {
    $("cmdkOpen").hidden = !document.body.classList.contains("is-app");
    PERMS.forEach(function (perm) { document.body.classList.toggle("no-" + perm, !can(perm)); });
    if (!me) { return; }
    $("userMenu").hidden = false;
    $("meName").textContent = me.name;
    $("meInitials").textContent = me.name.split(/\s+/).map(function (w) { return w.charAt(0); }).join("").slice(0, 2).toUpperCase();
    $("meRole").textContent = me.roleTitle + " · " + me.login;
    $("menuUsers").hidden = !can("administration");
    $("menuJournal").hidden = !can("administration");
    $("menuSettings").hidden = !can("administration");
    $("menuOrganisations").hidden = !me.platformAdmin;
    $("menuSite").hidden = !me.platformAdmin;
    $("menuRequests").hidden = !me.platformAdmin;
    // La même administration dans la barre latérale (grand écran).
    [["navUsers", "menuUsers"], ["navJournal", "menuJournal"], ["navSettings", "menuSettings"], ["navOrganisations", "menuOrganisations"],
      ["navRequests", "menuRequests"], ["navSite", "menuSite"]].forEach(function (p) { $(p[0]).hidden = $(p[1]).hidden; });
    $("navAdmin").hidden = !$("navAdmin").querySelector("a:not([hidden])");
    markAdminNav();
    if (me.platformAdmin) { get("/api/requests").then(function (d) { if (!d.offline && !d.error) { updateRequestCount(d.pending); } }); }
    get("/api/settings").then(function (p) { if (!p.offline && !p.error) { showOrganisation(p.organisation, p.logo); } });
  }
  // Un dossier qu''on ne peut pas modifier se lit, sans cases actives.
  // M09 : un dossier soumis, validé ou archivé aussi.
  function lockForm() {
    var note = $("readOnlyNote"), w = state.data && state.data.workflow;
    var flowLocked = !!(w && w.locked);
    document.body.classList.toggle("dossier-locked", flowLocked);
    if (!note || (can("modification") && !flowLocked)) { if (note) { note.hidden = true; } return; }
    note.hidden = false;
    note.textContent = flowLocked ? flowLockText(w)
      : "Lecture seule : votre rôle (" + me.roleTitle + ") ne permet pas de modifier ce dossier.";
    document.querySelectorAll("#sections input, #sections select, #sections textarea, #sections [data-addrow], #sections [data-delrow], #sections [data-unattach], #sections [data-sigclear], #sections [data-sigsave]")
      .forEach(function (el) { el.disabled = true; });
  }
  // Les chiffres du tableau de bord et de Mon espace se comptent jusqu''à leur valeur.
  /* Palette de commandes (Ctrl+K, comme Linear) : aller à une page, ouvrir
     un dossier, lancer une action, de n''importe où dans l''espace de travail. */
  var CMDK_ICONS = {
    page: "M9 18l6-6-6-6",
    dossier: "M14 3H7a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2V8zM14 3v5h5",
    action: "M12 5v14M5 12h14",
    search: "M11 18a7 7 0 1 0 0-14 7 7 0 0 0 0 14zM20 20l-4-4",
    theme: "M21 13A9 9 0 1 1 11 3a7 7 0 0 0 10 10z",
    lang: "M4 5h8M8 3v2M5 9c1.5 3 4 5 7 6M11 5c-1 4-3.5 7.5-7 9M13 21l4-9 4 9M14.5 18h5"
  };
  var cmdk = { items: [], active: 0, timer: 0, seq: 0, found: [] };
  function fold(s) { return String(s || "").toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, ""); }
  function cmdkBase() {
    var out = [];
    document.querySelectorAll("#mainNav a.navlink").forEach(function (a) {
      if (a.hidden || a.closest("[hidden]")) { return; }
      out.push({ group: "Pages", icon: "page", title: a.textContent.trim(), url: a.getAttribute("href") });
    });
    if (can("creation")) { out.push({ group: "Actions", icon: "action", title: "Créer un dossier", sub: "Choisir un document et le remplir", url: "/domaines" }); }
    if (can("publication")) { out.push({ group: "Actions", icon: "action", title: "Nouveau document", sub: "Concevoir un formulaire", url: "/nouveau-domaine" }); }
    var dark = document.documentElement.getAttribute("data-theme") === "dark" || (!document.documentElement.getAttribute("data-theme") && matchMedia("(prefers-color-scheme: dark)").matches);
    out.push({ group: "Actions", icon: "theme", title: dark ? "Passer au thème clair" : "Passer au thème sombre", run: function () { $("theme").value = dark ? "light" : "dark"; $("theme").dispatchEvent(new Event("change", { bubbles: true })); } });
    out.push({ group: "Actions", icon: "lang", title: lang === "en" ? "Passer en français" : "Passer en anglais", run: function () { $("lang").value = lang === "en" ? "fr" : "en"; $("lang").dispatchEvent(new Event("change", { bubbles: true })); } });
    if (me) { out.push({ group: "Actions", icon: "action", title: "Changer le mot de passe", url: "/mot-de-passe" }); }
    return out;
  }
  function cmdkRender() {
    var q = $("cmdkInput").value.trim(), words = fold(tr(q)).split(/\s+/).filter(Boolean);
    var base = cmdkBase().filter(function (it) {
      var hay = fold(tr(it.title) + " " + (it.sub ? tr(it.sub) : "") + " " + it.title);
      return words.every(function (w) { return hay.indexOf(w) >= 0; });
    });
    var items = base.concat(cmdk.found);
    if (q) { items.push({ group: "Recherche", icon: "search", title: "Rechercher « " + q + " » dans les dossiers", url: "/recherche?q=" + encodeURIComponent(q) }); }
    cmdk.items = items;
    cmdk.active = Math.max(0, Math.min(cmdk.active, items.length - 1));
    var html = "", group = null, g = 0;
    items.forEach(function (it, i) {
      if (it.group !== group) {
        if (group !== null) { html += "</div>"; }
        group = it.group; g += 1;
        html += "<div role=\"group\" aria-labelledby=\"cmdkg-" + g + "\"><div class=\"cmdk-gt\" id=\"cmdkg-" + g + "\" role=\"presentation\">" + esc(group) + "</div>";
      }
      html += "<div class=\"cmdk-opt\" role=\"option\" id=\"cmdko-" + i + "\" data-cmdk=\"" + i + "\" aria-selected=\"" + (i === cmdk.active) + "\">"
        + "<span class=\"cmdk-ic\" aria-hidden=\"true\"><svg viewBox=\"0 0 24 24\" focusable=\"false\"><path d=\"" + CMDK_ICONS[it.icon] + "\"/></svg></span>"
        + "<span class=\"cmdk-tx\"><span class=\"cmdk-t\">" + esc(it.title) + "</span>" + (it.sub ? "<span class=\"cmdk-s\">" + esc(it.sub) + "</span>" : "") + "</span></div>";
    });
    if (group !== null) { html += "</div>"; }
    $("cmdkList").innerHTML = html || "<p class=\"cmdk-empty\">Aucun résultat.</p>";
    cmdkMark();
  }
  function cmdkMark() {
    document.querySelectorAll("#cmdkList [role=option]").forEach(function (o) {
      o.setAttribute("aria-selected", String(Number(o.getAttribute("data-cmdk")) === cmdk.active));
    });
    var cur = $("cmdko-" + cmdk.active);
    if (cur) { $("cmdkInput").setAttribute("aria-activedescendant", cur.id); cur.scrollIntoView({ block: "nearest" }); } else { $("cmdkInput").removeAttribute("aria-activedescendant"); }
  }
  function cmdkOpen() {
    if ($("cmdk").open || !document.body.classList.contains("is-app")) { return; }
    $("cmdkInput").value = "";
    cmdk.found = []; cmdk.active = 0;
    cmdkRender();
    $("cmdk").showModal();
    $("cmdkInput").focus();
  }
  function cmdkChoose(i) {
    var it = cmdk.items[i];
    if (!it) { return; }
    $("cmdk").close();
    if (it.run) { it.run(); } else { navigate(it.url); }
  }
  // Les dossiers : cherchés sur le serveur pendant la frappe.
  function cmdkFetch() {
    var q = $("cmdkInput").value.trim(), seq = ++cmdk.seq;
    clearTimeout(cmdk.timer);
    if (q.length < 2) { cmdk.found = []; cmdkRender(); return; }
    cmdkRender();
    cmdk.timer = setTimeout(function () {
      get("/api/search?q=" + encodeURIComponent(q)).then(function (r) {
        if (seq !== cmdk.seq || !$("cmdk").open) { return; }
        cmdk.found = (r && r.dossiers ? r.dossiers : []).slice(0, 6).map(function (d) {
          return { group: "Dossiers", icon: "dossier", title: d.id, sub: [d.modelTitle, d.statusTitle].filter(Boolean).join(" · "), url: dossierUrl(d.id) };
        });
        cmdkRender();
      });
    }, 180);
  }
  $("cmdkOpen").addEventListener("click", cmdkOpen);
  $("cmdkClose").addEventListener("click", function () { $("cmdk").close(); });
  $("cmdkInput").addEventListener("input", function () { cmdk.active = 0; cmdkFetch(); });
  $("cmdkInput").addEventListener("keydown", function (e) {
    var n = cmdk.items.length;
    if (e.key === "ArrowDown") { e.preventDefault(); if (n) { cmdk.active = (cmdk.active + 1) % n; cmdkMark(); } }
    else if (e.key === "ArrowUp") { e.preventDefault(); if (n) { cmdk.active = (cmdk.active - 1 + n) % n; cmdkMark(); } }
    else if (e.key === "Home") { e.preventDefault(); cmdk.active = 0; cmdkMark(); }
    else if (e.key === "End") { e.preventDefault(); cmdk.active = Math.max(0, n - 1); cmdkMark(); }
    else if (e.key === "Enter") { e.preventDefault(); cmdkChoose(cmdk.active); }
  });
  $("cmdkList").addEventListener("click", function (e) {
    var o = e.target.closest("[data-cmdk]");
    if (o) { cmdkChoose(Number(o.getAttribute("data-cmdk"))); }
  });
  $("cmdkList").addEventListener("mousemove", function (e) {
    var o = e.target.closest("[data-cmdk]");
    if (o && Number(o.getAttribute("data-cmdk")) !== cmdk.active) { cmdk.active = Number(o.getAttribute("data-cmdk")); cmdkMark(); }
  });
  // Un clic hors de la boîte la ferme.
  $("cmdk").addEventListener("click", function (e) { if (e.target === $("cmdk")) { $("cmdk").close(); } });
  document.addEventListener("keydown", function (e) {
    if ((e.ctrlKey || e.metaKey) && !e.altKey && !e.shiftKey && (e.key === "k" || e.key === "K")) {
      if (!document.body.classList.contains("is-app")) { return; }
      e.preventDefault();
      if ($("cmdk").open) { $("cmdk").close(); } else { cmdkOpen(); }
    }
  });
  function countUp(el) {
    var end = Number(el.textContent);
    el.setAttribute("data-counted", "");
    // Une mise à jour en direct montre le nouveau nombre tout de suite, sans recompter depuis 0.
    if (!(end > 0) || live.quiet || matchMedia("(prefers-reduced-motion: reduce)").matches) { return; }
    var t0 = performance.now(), dur = Math.min(900, 300 + end * 40);
    (function step(now) {
      var k = Math.min(1, (now - t0) / dur);
      el.textContent = String(Math.round(end * (1 - Math.pow(1 - k, 3))));
      if (k < 1) { requestAnimationFrame(step); }
    })(t0);
  }
  ["dashboardView", "portalView"].forEach(function (id) {
    new MutationObserver(function () {
      $(id).querySelectorAll(".tile .n:not([data-counted])").forEach(countUp);
      // Les barres (part d''un total) : posées par le script, la politique de contenu interdit l''attribut style.
      var bars = $(id).querySelectorAll("[data-pct]:not([data-sized])");
      bars.forEach(function (b) { b.setAttribute("data-sized", ""); });
      if (bars.length) {
        requestAnimationFrame(function () { bars.forEach(function (b) { b.style.setProperty("--pct", b.getAttribute("data-pct") + "%"); }); });
      }
    }).observe($(id), { childList: true, subtree: true });
  });
  // Le lien d''administration de la page ouverte.
  function markAdminNav() {
    var path = location.pathname.replace(/\/$/, "");
    $("navAdmin").querySelectorAll("a").forEach(function (a) {
      if (a.getAttribute("href") === path) { a.setAttribute("aria-current", "page"); } else { a.removeAttribute("aria-current"); }
    });
  }
  function hideViews() {
    markAdminNav();
    ["homeView", "editorView", "letterheadView", "formView", "a4View", "usersView", "authView", "journalView", "versionsView", "dashboardView", "searchView", "settingsView", "organisationsView", "portalView", "portalEditView", "publicView", "siteEditView", "requestsView"].forEach(function (id) { $(id).hidden = true; });
    ["bar", "editorBar", "lhBar"].forEach(function (id) { $(id).hidden = true; });
    if (document.body.classList.contains("is-public")) { showPublicChrome(false); }
  }
  var lost = false;
  function sessionLost() {
    if (lost || !authOn) { return; }
    lost = true;
    me = null;
    $("userMenu").hidden = true;
    showAuth("login", "Votre session a pris fin : reconnectez-vous pour continuer.");
  }
  function authField(id, label, type, autocomplete, hint) {
    return "<div class=\"fld\"><label for=\"" + id + "\">" + esc(label) + "</label>"
      + (hint ? "<p class=\"hint\" id=\"" + id + "-hint\">" + esc(hint) + "</p>" : "")
      + "<input class=\"in\" id=\"" + id + "\" name=\"" + id + "\" type=\"" + type + "\" autocomplete=\"" + autocomplete + "\""
      + (hint ? " aria-describedby=\"" + id + "-hint\"" : "") + " required></div>";
  }
  /* mode : "login", "setup" (aucun compte : créer l''administrateur),
     "password" (changer le sien ; forced : avant toute autre chose). */
  function showAuth(mode, message, forced) {
    hideViews();
    var v = $("authView");
    v.hidden = false;
    var titles = { login: "Connexion", setup: "Installation d’AXΨL", password: "Changer votre mot de passe" };
    var intro = {
      login: "Connectez-vous pour ouvrir vos domaines et vos dossiers.",
      setup: "Aucun compte n’existe encore. Créez le compte administrateur : il pourra ensuite créer les comptes des autres personnes.",
      password: forced ? "Votre mot de passe a été donné par un administrateur : choisissez le vôtre avant de continuer." : "Votre nouveau mot de passe remplace l’actuel ; vos autres sessions sont fermées."
    }[mode];
    var fields = {
      login: authField("auLogin", "Identifiant", "text", "username") + authField("auPassword", "Mot de passe", "password", "current-password"),
      setup: authField("auName", "Votre nom", "text", "name") + authField("auLogin", "Identifiant", "text", "username", "Lettres minuscules sans accent, chiffres, . _ - ; par exemple : doris.")
        + authField("auPassword", "Mot de passe", "password", "new-password", "Au moins 12 caractères.") + authField("auConfirm", "Confirmer le mot de passe", "password", "new-password"),
      password: authField("auCurrent", "Mot de passe actuel", "password", "current-password")
        + authField("auPassword", "Nouveau mot de passe", "password", "new-password", "Au moins 12 caractères, différent de l’actuel.") + authField("auConfirm", "Confirmer le nouveau mot de passe", "password", "new-password")
    }[mode];
    var submit = { login: "Se connecter", setup: "Créer le compte administrateur", password: "Changer le mot de passe" }[mode];
    document.title = titles[mode] + " — AXΨL";
    v.setAttribute("aria-label", titles[mode]);
    v.innerHTML = "<section class=\"card auth-card\"><div class=\"auth-logo\" aria-hidden=\"true\">Ψ</div><h1>" + titles[mode] + "</h1>"
      + "<p class=\"sub\">" + esc(intro) + "</p>"
      + (message ? "<p class=\"auth-msg\" role=\"status\">" + esc(message) + "</p>" : "")
      + "<p class=\"auth-err\" id=\"authError\" role=\"alert\" tabindex=\"-1\" hidden></p>"
      + "<form id=\"authForm\" novalidate>" + fields
      + "<button type=\"submit\" class=\"primary wide\" id=\"authSubmit\">" + submit + "</button>"
      + (mode === "password" && !forced ? "<a class=\"ghost linkbtn wide\" href=\"/espace\">Annuler</a>" : "")
      + "</form>"
      // Sans compte, ou sans mot de passe : où s''adresser.
      + (mode === "login" ? "<p class=\"auth-alt\">Pas encore de compte ? <a href=\"/demande-de-compte\">Demander un compte</a></p>"
        + "<p class=\"auth-alt\">Mot de passe oublié ? Un administrateur de votre organisation peut le réinitialiser.</p>" : "")
      + "</section>";
    // Le bouton « Se connecter » de l''en-tête mènerait ici même.
    $("navLogin").hidden = true;
    var form = $("authForm");
    form.querySelector("input").focus();
    form.addEventListener("submit", function (e) {
      e.preventDefault();
      var val = function (id) { var el = $(id); return el ? el.value : ""; };
      var fail = function (text, id) {
        $("authError").textContent = text;
        $("authError").hidden = false;
        if (id && $(id)) { $(id).setAttribute("aria-invalid", "true"); $(id).focus(); } else { $("authError").focus(); }
      };
      form.querySelectorAll("[aria-invalid]").forEach(function (el) { el.removeAttribute("aria-invalid"); });
      var empty = Array.prototype.filter.call(form.querySelectorAll("input"), function (el) { return !el.value; })[0];
      if (empty) { return fail("À remplir : " + form.querySelector("label[for=\"" + empty.id + "\"]").textContent + ".", empty.id); }
      if ($("auConfirm") && val("auConfirm") !== val("auPassword")) { return fail("Les deux mots de passe ne sont pas identiques.", "auConfirm"); }
      var call = mode === "login" ? post("/api/session", { login: val("auLogin"), password: val("auPassword") })
        : mode === "setup" ? post("/api/setup", { name: val("auName"), login: val("auLogin"), password: val("auPassword") })
          : post("/api/me/password", { current: val("auCurrent"), password: val("auPassword") });
      $("authSubmit").disabled = true;
      call.then(function (r) {
        $("authSubmit").disabled = false;
        if (r.offline) { return fail("Pharo ne répond pas : réessayez dans un instant."); }
        if (r.error) { return fail(r.error, mode === "login" ? "auPassword" : (mode === "password" && /actuel/.test(r.error) ? "auCurrent" : "auPassword")); }
        if (mode === "password") {
          try { sessionStorage.setItem("axpl-toast", "Mot de passe changé."); } catch { /* stockage indisponible */ }
        }
        // Retour à la page demandée, désormais avec la session.
        var suite = new URLSearchParams(location.search).get("suite");
        if (/^\/(connexion|mot-de-passe)\/?$/.test(location.pathname)) { location.replace(suite && /^\/[^/]/.test(suite) ? suite : "/espace"); } else { location.reload(); }
      });
    });
  }
  $("logout").addEventListener("click", function () {
    send("DELETE", "/api/session").then(function () { location.href = "/connexion"; });
  });
  // Échap ou un clic ailleurs ferme le menu (celui du compte, ou un « Plus d’actions »).
  var OPEN_MENUS = "details.usermenu[open],details.more[open]";
  document.addEventListener("keydown", function (e) {
    if (e.key !== "Escape") { return; }
    document.querySelectorAll(OPEN_MENUS).forEach(function (d) {
      d.open = false;
      d.querySelector("summary").focus();
    });
  });
  document.addEventListener("click", function (e) {
    document.querySelectorAll(OPEN_MENUS).forEach(function (d) {
      // Un choix fait dans le menu le referme aussi.
      if (!d.contains(e.target) || e.target.closest(".menu a, .menu button")) { d.open = false; }
    });
  });

  /* Page Utilisateurs (administration) : comptes, rôles, sessions. */
  var adm = { users: [], roles: [], sectors: [], sessions: [], editing: null, created: null };
  function roleTitle(id) { var r = adm.roles.filter(function (x) { return x.id === id; })[0]; return r ? r.title : id; }
  function sectorTitles(ids) {
    if (!ids.length) { return "Tous les domaines"; }
    return ids.map(function (id) { var s = adm.sectors.filter(function (x) { return x.id === id; })[0]; return s ? s.title : id; }).join(", ");
  }
  function frStamp(iso) {
    if (!iso) { return "jamais"; }
    var d = new Date(iso);
    return isNaN(d) ? iso : frClock(d);
  }
  function shortAgent(a) {
    if (!a) { return "Appareil inconnu"; }
    var browser = /Edg\//.test(a) ? "Edge" : /Firefox\//.test(a) ? "Firefox" : /Chrome\//.test(a) ? "Chrome" : /Safari\//.test(a) ? "Safari" : "Navigateur";
    var os = /Android/.test(a) ? "Android" : /iPhone|iPad/.test(a) ? "iOS" : /Windows/.test(a) ? "Windows" : /Mac OS/.test(a) ? "macOS" : /Linux/.test(a) ? "Linux" : "";
    return browser + (os ? " · " + os : "");
  }
  function loadUsers() {
    hideViews();
    $("usersView").hidden = false;
    document.title = "Utilisateurs — AXΨL";
    return Promise.all([get("/api/users"), get("/api/sectors"), get("/api/sessions")]).then(function (res) {
      if (res.some(function (r) { return r.offline; })) { return; }
      var bad = res.filter(function (r) { return r.error; })[0];
      if (bad) { $("usersView").innerHTML = "<div class=\"empty\"><h1>Utilisateurs</h1><p>" + esc(bad.error) + "</p><a class=\"ghost linkbtn\" href=\"/domaines\">Retour aux domaines</a></div>"; return; }
      adm.users = res[0].users; adm.roles = res[0].roles; adm.sectors = res[1]; adm.sessions = res[2];
      adm.weakRandom = res[0].strongRandom === false;
      renderUsers();
    });
  }
  function userForm(u) {
    var isNew = !u;
    u = u || { login: "", name: "", role: "agent", sectors: [], active: true };
    var restricted = u.sectors.length > 0;
    return "<section class=\"card ed-card\" aria-labelledby=\"ufTitle\"><header><h2 id=\"ufTitle\">" + (isNew ? "Nouveau compte" : "Modifier « " + esc(u.name) + " »") + "</h2></header>"
      + "<form id=\"userForm\" class=\"ed-body\" novalidate>"
      + "<p class=\"err-summary\" id=\"ufError\" role=\"alert\" tabindex=\"-1\" hidden></p>"
      + "<div class=\"ed-fld\"><label for=\"ufName\">Nom</label><input class=\"in\" id=\"ufName\" type=\"text\" maxlength=\"80\" autocomplete=\"off\" value=\"" + esc(u.name) + "\"></div>"
      + (isNew ? "<div class=\"ed-fld\"><label for=\"ufLogin\">Identifiant</label><p class=\"hint\" id=\"ufLoginHint\">Lettres minuscules sans accent, chiffres, . _ -</p>"
        + "<input class=\"in\" id=\"ufLogin\" type=\"text\" maxlength=\"40\" autocomplete=\"off\" spellcheck=\"false\" aria-describedby=\"ufLoginHint\"></div>" : "")
      + "<div class=\"ed-fld\"><label for=\"ufRole\">Rôle</label><select class=\"in\" id=\"ufRole\" aria-describedby=\"ufRoleHint\">"
      + adm.roles.map(function (r) { return "<option value=\"" + esc(r.id) + "\"" + (r.id === u.role ? " selected" : "") + ">" + esc(r.title) + "</option>"; }).join("")
      + "</select><p class=\"hint below\" id=\"ufRoleHint\"></p></div>"
      + "<fieldset class=\"ed-fld wide uf-sectors\"><legend>Domaines accessibles</legend>"
      + "<label class=\"check\"><input type=\"radio\" name=\"ufScope\" value=\"all\"" + (restricted ? "" : " checked") + "> Tous les domaines</label>"
      + "<label class=\"check\"><input type=\"radio\" name=\"ufScope\" value=\"some\"" + (restricted ? " checked" : "") + (adm.sectors.length ? "" : " disabled") + "> Seulement certains domaines</label>"
      + "<div class=\"uf-list\" id=\"ufSectors\"" + (restricted ? "" : " hidden") + ">" + adm.sectors.map(function (sec) {
        return "<label class=\"check\"><input type=\"checkbox\" value=\"" + esc(sec.id) + "\"" + (u.sectors.indexOf(sec.id) >= 0 ? " checked" : "") + "> " + esc(sec.title) + "</label>";
      }).join("") + "</div></fieldset>"
      + (isNew ? "<div class=\"ed-fld\"><label for=\"ufPassword\">Mot de passe initial (facultatif)</label><p class=\"hint\" id=\"ufPwHint\">Laissez vide : AXΨL en tire un au hasard. La personne le change à sa première connexion.</p>"
        + "<input class=\"in\" id=\"ufPassword\" type=\"password\" autocomplete=\"new-password\" aria-describedby=\"ufPwHint\"></div>"
        : "<div class=\"ed-fld\"><label class=\"switch\"><input type=\"checkbox\" role=\"switch\" id=\"ufActive\"" + (u.active ? " checked" : "") + (me.login === u.login ? " disabled" : "") + ">Compte actif</label>"
          + (me.login === u.login ? "<p class=\"hint below\">Vous ne pouvez pas désactiver votre propre compte.</p>" : "") + "</div>")
      + "<div class=\"uf-actions\"><button type=\"button\" class=\"ghost\" id=\"ufCancel\">Annuler</button><button type=\"submit\" class=\"primary\" id=\"ufSave\">" + (isNew ? "Créer le compte" : "Enregistrer") + "</button></div>"
      + "</form></section>";
  }
  function renderUsers() {
    var v = $("usersView");
    var active = adm.users.filter(function (u) { return u.active; }).length;
    v.innerHTML = "<div class=\"crumb\"><a href=\"/espace\">Mon espace</a> <span aria-hidden=\"true\">/</span> <span>Utilisateurs</span></div>"
      + "<div class=\"head\"><div class=\"grow head-title\"><h1 id=\"usersTitle\">Utilisateurs</h1><p class=\"sub\">" + plural(adm.users.length, "compte", "comptes") + " · " + plural(active, "actif", "actifs")
      + " · " + plural(adm.sessions.length, "session ouverte", "sessions ouvertes") + "</p></div>"
      + "<div class=\"head-actions\"><button type=\"button\" class=\"primary\" id=\"newUser\"" + (adm.editing === "" ? " hidden" : "") + ">Nouveau compte</button></div></div>"
      + (adm.weakRandom ? "<p class=\"readonly-note\">Ce système n’offre pas /dev/urandom : les jetons de session sont tirés d’une source moins sûre.</p>" : "")
      + (adm.created ? "<div class=\"created-note\" role=\"status\" id=\"createdNote\" tabindex=\"-1\"><p><strong>" + esc(adm.created.text) + "</strong></p>"
        + "<p>Mot de passe temporaire : <code class=\"temp-pw\" id=\"tempPassword\">" + esc(adm.created.password) + "</code></p>"
        + "<p class=\"small\">Donnez-le à la personne : il ne sera plus affiché. Elle le changera à sa première connexion.</p></div>" : "")
      + (adm.editing !== null ? userForm(adm.editing === "" ? null : adm.users.filter(function (u) { return u.login === adm.editing; })[0]) : "")
      + "<section class=\"card\" aria-labelledby=\"accountsTitle\"><header><h2 id=\"accountsTitle\">Comptes</h2></header><ul class=\"ulist\">"
      + adm.users.map(function (u) {
        return "<li class=\"" + (u.active ? "" : "off") + "\"><div class=\"u-main\"><p class=\"u-name\">" + esc(u.name) + (u.login === me.login ? " <span class=\"badge\">vous</span>" : "") + "</p>"
          + "<p class=\"u-meta\"><span class=\"mono\">" + esc(u.login) + "</span> · " + esc(roleTitle(u.role)) + " · " + esc(sectorTitles(u.sectors)) + "</p>"
          + "<p class=\"u-meta\">" + (u.active ? "" : "<strong>Désactivé</strong> · ") + (u.mustChange ? "Mot de passe à changer · " : "") + "Dernière connexion : " + esc(frStamp(u.lastLogin)) + "</p></div>"
          + "<div class=\"u-actions\"><button type=\"button\" class=\"ghost small\" data-uedit=\"" + esc(u.login) + "\" aria-label=\"Modifier le compte de " + esc(u.name) + "\">Modifier</button>"
          + "<button type=\"button\" class=\"ghost small\" data-ureset=\"" + esc(u.login) + "\" aria-label=\"Réinitialiser le mot de passe de " + esc(u.name) + "\">Réinitialiser le mot de passe</button></div></li>";
      }).join("") + "</ul></section>"
      + "<section class=\"card\" aria-labelledby=\"sessionsTitle\"><header><h2 id=\"sessionsTitle\">Sessions ouvertes</h2></header>"
      + (adm.sessions.length ? "<ul class=\"ulist\">" + adm.sessions.map(function (x) {
        return "<li><div class=\"u-main\"><p class=\"u-name\">" + esc(x.name) + (x.current ? " <span class=\"badge\">cette session</span>" : "") + "</p>"
          + "<p class=\"u-meta\">" + esc(shortAgent(x.agent)) + " · connecté le " + esc(frStamp(x.created)) + " · dernière activité " + esc(frStamp(x.lastSeen)) + "</p></div>"
          + "<div class=\"u-actions\">" + (x.current ? "" : "<button type=\"button\" class=\"ghost small\" data-urevoke=\"" + esc(x.id) + "\" aria-label=\"Fermer la session de " + esc(x.name) + "\">Fermer la session</button>") + "</div></li>";
      }).join("") + "</ul>" : "<p class=\"small pad\">Aucune session ouverte.</p>") + "</section>"
      + "<section class=\"card\" aria-labelledby=\"rolesTitle\"><header><h2 id=\"rolesTitle\">Ce que permet chaque rôle</h2></header><dl class=\"roles\">"
      + adm.roles.map(function (r) { return "<dt>" + esc(r.title) + "</dt><dd>" + esc(r.description) + "</dd>"; }).join("") + "</dl></section>";
    if ($("ufRole")) { roleHint(); }
  }
  function roleHint() {
    var r = adm.roles.filter(function (x) { return x.id === $("ufRole").value; })[0];
    $("ufRoleHint").textContent = r ? r.description : "";
  }
  function usersAction(e) {
    var t = e.target;
    if (t.closest("#newUser")) { adm.editing = ""; adm.created = null; renderUsers(); $("ufName").focus(); return; }
    if (t.closest("#ufCancel")) { adm.editing = null; renderUsers(); $("newUser").focus(); return; }
    var b = t.closest("[data-uedit]");
    if (b) { adm.editing = b.getAttribute("data-uedit"); adm.created = null; renderUsers(); $("ufName").focus(); return; }
    b = t.closest("[data-ureset]");
    if (b) {
      var login = b.getAttribute("data-ureset"), u = adm.users.filter(function (x) { return x.login === login; })[0];
      ask({ title: "Réinitialiser le mot de passe de « " + u.name + " » ?", text: "Un mot de passe temporaire remplace le sien ; ses sessions sont fermées. Il le changera à sa prochaine connexion.", submit: "Réinitialiser", danger: true }).then(function (ok) {
        if (!ok) { return; }
        post("/api/users/" + encodeURIComponent(login) + "/password", {}).then(function (r) {
          if (r.error) { toast(r.error); return; }
          adm.created = { text: "Mot de passe de « " + u.name + " » réinitialisé.", password: r.temporaryPassword };
          loadUsers().then(function () { if ($("createdNote")) { $("createdNote").focus(); } });
        });
      });
      return;
    }
    b = t.closest("[data-urevoke]");
    if (b) {
      send("DELETE", "/api/sessions/" + encodeURIComponent(b.getAttribute("data-urevoke"))).then(function (r) {
        if (r.error) { toast(r.error); return; }
        toast("Session fermée.");
        loadUsers().then(function () { $("sessionsTitle").focus(); });
      });
    }
  }
  $("usersView").addEventListener("click", usersAction);
  $("usersView").addEventListener("change", function (e) {
    if (e.target.id === "ufRole") { roleHint(); }
    if (e.target.name === "ufScope") { $("ufSectors").hidden = e.target.value !== "some"; }
  });
  $("usersView").addEventListener("submit", function (e) {
    e.preventDefault();
    var isNew = adm.editing === "";
    var some = $("usersView").querySelector("input[name=ufScope][value=some]").checked;
    var sectors = some ? Array.prototype.map.call($("ufSectors").querySelectorAll("input:checked"), function (c) { return c.value; }) : [];
    var fail = function (text) { $("ufError").textContent = text; $("ufError").hidden = false; $("ufError").focus(); };
    if (some && !sectors.length) { return fail("Cochez au moins un domaine, ou choisissez « Tous les domaines »."); }
    var body = { name: $("ufName").value.trim(), role: $("ufRole").value, sectors: sectors };
    if (isNew) {
      body.login = $("ufLogin").value.trim();
      if (!body.login) { return fail("L’identifiant est à remplir."); }
      if ($("ufPassword").value) { body.password = $("ufPassword").value; }
    } else if ($("ufActive") && !$("ufActive").disabled) {
      body.active = $("ufActive").checked;
    }
    post(isNew ? "/api/users" : "/api/users/" + encodeURIComponent(adm.editing), body).then(function (r) {
      if (r.offline) { return; }
      if (r.error) { return fail(r.error); }
      adm.editing = null;
      adm.created = isNew && r.temporaryPassword && !body.password
        ? { text: "Compte « " + r.user.name + " » créé.", password: r.temporaryPassword } : null;
      toast(isNew ? "Compte « " + r.user.name + " » créé." : "Compte « " + r.user.name + " » enregistré.");
      loadUsers().then(function () { if ($("createdNote")) { $("createdNote").focus(); } else { $("accountsTitle").focus(); } });
    });
  });

  /* Thème : celui du système, ou clair / sombre choisi et mémorisé. */
  function applyTheme(choice) {
    if (choice === "light" || choice === "dark") { document.documentElement.setAttribute("data-theme", choice); }
    else { document.documentElement.removeAttribute("data-theme"); }
  }
  var savedTheme = "system";
  try { savedTheme = localStorage.getItem("axpl-theme") || "system"; } catch { savedTheme = "system"; }
  $("theme").value = savedTheme;
  applyTheme(savedTheme);
  $("theme").addEventListener("change", function (e) {
    applyTheme(e.target.value);
    try { localStorage.setItem("axpl-theme", e.target.value); } catch { /* stockage indisponible */ }
  });

  /* M13 — le journal : qui a fait quoi, quand, sur quoi, et le résultat. */
  var JOURNAL_KINDS = [["", "Toutes les actions"], ["connexion", "Connexions"], ["compte.", "Comptes"], ["session.", "Sessions"],
    ["dossier.", "Dossiers : saisies, enregistrements"], ["circuit.", "Circuit : soumissions, validations"], ["document.", "Documents"], ["domaine.", "Domaines"]];
  var JOURNAL_FIELDS = ["q", "by", "action", "result", "from", "to", "object"];
  function journalObject(e) {
    if (!e.object) { return ""; }
    // Ce qui a été supprimé n''a plus de page : son nom seul, sans lien.
    var gone = /\.supprimer$/.test(e.action || "");
    var href = gone ? null : e.objectType === "dossier" ? dossierUrl(e.object) : e.objectType === "document" ? domainUrl(e.object) : null;
    return href ? "<a href=\"" + esc(href) + "\">" + esc(e.object) + "</a>" : esc(e.object);
  }
  /* Le détail d''un événement, écrit par Pharo avec ses clés techniques
     (« title : Facture, role : agent, active : non ») : chaque clé connue
     devient un libellé de l''interface, et un rôle, son nom. */
  var JOURNAL_KEYS = { label: "Champ", oldLabel: "Ancien nom", newLabel: "Nouveau nom", title: "Titre", name: "Nom", role: "Rôle",
    active: "Actif", sectors: "Domaines", action: "Action", level: "Niveau", type: "Type", sector: "Domaine", model: "Document",
    template: "Modèle", organisation: "Organisation", country: "Pays", currency: "Monnaie", category: "Catégorie", state: "État" };
  var JOURNAL_VALUES = { administrateur: "Administrateur", concepteur: "Concepteur", valideur: "Valideur", agent: "Agent de saisie",
    lecteur: "Lecteur", oui: "Oui", non: "Non" };
  var JOURNAL_KEY_RE = new RegExp("(^|, |; )(" + Object.keys(JOURNAL_KEYS).join("|") + ") : ", "g");
  function journalDetail(text) {
    var marks = [], m;
    text = String(text);
    JOURNAL_KEY_RE.lastIndex = 0;
    while ((m = JOURNAL_KEY_RE.exec(text)) !== null) { marks.push({ sep: m[1], from: m.index + m[1].length, start: m.index + m[0].length, key: m[2] }); }
    if (!marks.length) { return esc(text); }
    var html = esc(text.slice(0, marks[0].from));
    marks.forEach(function (k, i) {
      var value = text.slice(k.start, i + 1 < marks.length ? marks[i + 1].from - marks[i + 1].sep.length : text.length);
      if ((k.key === "role" || k.key === "active") && JOURNAL_VALUES[value]) { value = JOURNAL_VALUES[value]; }
      html += (i ? k.sep : "") + "<span class=\"j-k\">" + JOURNAL_KEYS[k.key] + " :</span> " + esc(value);
    });
    return html;
  }
  function journalItem(e, withObject) {
    var who = e.name ? e.name + (e.by ? " (" + e.by + ")" : "") : (e.by || "Visiteur non connecté");
    // Une valeur vide n''est pas barrée ; une date seule s''écrit jj/mm/aaaa.
    var value = function (x, cls) {
      return x == null || x === "" ? "<span class=\"j-none\">(vide)</span>"
        : "<span class=\"" + cls + "\">" + esc(/^\d{4}-\d{2}-\d{2}$/.test(x) ? frDate(x) : x) + "</span>";
    };
    var change = e.before != null || e.after != null
      ? "<p class=\"j-change\">" + value(e.before, "j-old") + " <span aria-hidden=\"true\">→</span><span class=\"sr-only\">devient</span> " + value(e.after, "j-new") + "</p>" : "";
    return "<li" + (e.result === "refuse" ? " class=\"refused\"" : "") + "><p class=\"j-head\"><strong>" + esc(e.actionTitle || e.action) + "</strong>"
      + (withObject && e.object ? " <span class=\"muted\">· " + journalObject(e) + "</span>" : "")
      + (e.result === "refuse" ? " <span class=\"wf bad\">Refusé</span>" : "") + "</p>"
      + "<p class=\"ev-meta\">" + esc(who) + " · " + esc(frStamp(e.at)) + "</p>"
      + change
      + (e.detail ? "<p class=\"j-detail\">" + journalDetail(e.detail) + "</p>" : "")
      + (e.message ? "<p class=\"j-detail\">" + esc(e.message) + "</p>" : "") + "</li>";
  }
  function loadJournal() {
    hideViews();
    $("journalView").hidden = false;
    document.title = "Journal — AXΨL";
    var params = new URLSearchParams(location.search), f = {};
    JOURNAL_FIELDS.forEach(function (k) { f[k] = params.get(k) || ""; });
    var input = function (id, label, type, value, extra) {
      return "<div class=\"ed-fld\"><label for=\"" + id + "\">" + label + "</label><input class=\"in\" id=\"" + id + "\" name=\"" + id + "\" type=\"" + type + "\" value=\"" + esc(value) + "\"" + (extra || "") + "></div>";
    };
    $("journalView").innerHTML = "<div class=\"crumb\"><a href=\"/espace\">Mon espace</a> <span aria-hidden=\"true\">/</span> <span>Journal</span></div>"
      + "<div class=\"head\"><div class=\"grow head-title\"><h1>Journal</h1><p class=\"sub\">Ce qui a été fait, par qui, quand et avec quel résultat. Les mots de passe n’y figurent jamais.</p></div></div>"
      + "<form class=\"card jfilter\" id=\"journalFilter\" role=\"search\" aria-label=\"Filtrer le journal\" novalidate>"
      + input("jq", "Rechercher", "search", f.q, " autocomplete=\"off\"")
      + input("jBy", "Identifiant de la personne", "text", f.by, " autocomplete=\"off\" spellcheck=\"false\"")
      + "<div class=\"ed-fld\"><label for=\"jAction\">Type d’action</label><select class=\"in\" id=\"jAction\">" + JOURNAL_KINDS.map(function (k) {
        return "<option value=\"" + k[0] + "\"" + (k[0] === f.action ? " selected" : "") + ">" + esc(k[1]) + "</option>"; }).join("") + "</select></div>"
      + "<div class=\"ed-fld\"><label for=\"jResult\">Résultat</label><select class=\"in\" id=\"jResult\">"
      + [["", "Tous"], ["ok", "Faits"], ["refuse", "Refusés"]].map(function (k) {
        return "<option value=\"" + k[0] + "\"" + (k[0] === f.result ? " selected" : "") + ">" + k[1] + "</option>"; }).join("") + "</select></div>"
      + input("jFrom", "Du", "date", f.from) + input("jTo", "Au", "date", f.to)
      + "<div class=\"jf-actions\"><button type=\"button\" class=\"ghost\" id=\"jClear\">Effacer</button><button type=\"submit\" class=\"primary\">Filtrer</button></div></form>"
      + "<p class=\"sub\" id=\"journalCount\" role=\"status\"></p>"
      + "<section class=\"card\" aria-labelledby=\"journalListTitle\"><header><h2 id=\"journalListTitle\">Événements</h2></header><ol class=\"jlist\" id=\"journalList\"></ol></section>";
    fetchJournal(f);
  }
  function fetchJournal(f) {
    var q = new URLSearchParams();
    JOURNAL_FIELDS.forEach(function (k) { if (f[k]) { q.set(k, f[k]); } });
    history.replaceState(null, "", "/journal" + (q.toString() ? "?" + q.toString() : ""));
    $("journalCount").textContent = "Chargement…";
    get("/api/journal?" + q.toString()).then(function (events) {
      if (events.offline) { return; }
      if (events.error) { $("journalCount").textContent = events.error; $("journalList").innerHTML = ""; return; }
      $("journalCount").textContent = events.length ? plural(events.length, "événement", "événements") + (events.length >= 200 ? " (les 200 plus récents)" : "") : "Aucun événement ne correspond.";
      $("journalList").innerHTML = events.map(function (e) { return journalItem(e, true); }).join("");
    });
  }
  $("journalView").addEventListener("submit", function (e) {
    e.preventDefault();
    var f = { q: $("jq").value.trim(), by: $("jBy").value.trim().toLowerCase(), action: $("jAction").value, result: $("jResult").value,
      from: $("jFrom").value, to: $("jTo").value, object: new URLSearchParams(location.search).get("object") || "" };
    fetchJournal(f);
  });
  $("journalView").addEventListener("click", function (e) {
    if (e.target.id !== "jClear") { return; }
    history.replaceState(null, "", "/journal");
    loadJournal();
  });

  /* M13 — les versions d''un document décrit en données. */
  var PROP_FR = { type: "type", required: "obligatoire", level: "niveau", explanations: "explications", options: "choix", section: "section",
    "default": "valeur par défaut", locked: "verrouillage", numbering: "numérotation", currency: "devise", mask: "masque", columns: "colonnes",
    formula: "calcul", target: "document cité", label: "libellé" };
  function versionsDiff(d) {
    var parts = [];
    if (d.title) { parts.push("titre : « " + esc(d.title.before) + " » → « " + esc(d.title.after) + " »"); }
    if (d.added.length) { parts.push("ajoutés depuis : " + d.added.map(esc).join(", ")); }
    if (d.removed.length) { parts.push("retirés depuis : " + d.removed.map(esc).join(", ")); }
    if (d.changed.length) {
      parts.push("modifiés depuis : " + d.changed.map(function (c) {
        return esc(c.label) + " (" + c.properties.map(function (p) { return esc(PROP_FR[p] || p); }).join(", ") + ")";
      }).join(" ; "));
    }
    return parts.length ? "<ul class=\"v-diff\">" + parts.map(function (p) { return "<li>" + p + "</li>"; }).join("") + "</ul>"
      : "<p class=\"v-diff\">Identique à la description actuelle.</p>";
  }
  // EX-08-04 : qui a publié la version, quand (inconnu pour une version d''avant le suivi).
  function versionPublished(p) {
    if (!p) { return ""; }
    var by = p.byName || p.by;
    if (!p.at) { return by ? "Publiée par " + esc(by) : "Publiée à une date inconnue"; }
    return "Publiée le " + esc(frStamp(p.at)) + (by ? " par " + esc(by) : "");
  }
  var versionsOf = null;
  function loadVersions(id) {
    versionsOf = id;
    hideViews();
    $("versionsView").hidden = false;
    document.title = "Versions — AXΨL";
    get("/api/domains/" + encodeURIComponent(id) + "/versions").then(function (r) {
      if (r.offline) { return; }
      var v = $("versionsView");
      if (r.error) {
        v.innerHTML = "<div class=\"empty\"><h1>Versions</h1><p>" + esc(r.error) + "</p><a class=\"ghost linkbtn\" href=\"/domaines\">Retour aux domaines</a></div>";
        return;
      }
      document.title = "Versions de « " + r.title + " » — AXΨL";
      v.innerHTML = "<div class=\"crumb\"><a href=\"/domaines\">Domaines</a> <span aria-hidden=\"true\">/</span> <a href=\"" + esc(domainUrl(id)) + "\">" + esc(r.title) + "</a> <span aria-hidden=\"true\">/</span> <span>Versions</span></div>"
        + "<div class=\"head\"><div class=\"grow head-title\"><h1>Versions de « " + esc(r.title) + " »</h1>"
        + (r.version ? "<p class=\"sub v-current\">Version actuelle : <strong>" + r.version + "</strong>" + (r.publication ? " · " + versionPublished(r.publication) : "") + "</p>" : "")
        + "<p class=\"sub\">Description actuelle : " + plural(r.fields, "champ", "champs")
        + ". Chaque enregistrement du document publie une version numérotée, protégée par son empreinte : comparez une ancienne version, ou remettez-la en place. Les dossiers en brouillon suivent la version actuelle ; les dossiers soumis, validés ou archivés gardent la leur.</p>"
        + (r.intact === false ? "<p class=\"v-altered\" role=\"alert\">La description actuelle ne correspond plus à son empreinte : elle a été modifiée en dehors d’AXΨL.</p>" : "")
        + "</div></div>"
        + (r.versions.length ? "<ol class=\"vlist\">" + r.versions.map(function (ver) {
          return "<li class=\"card\"><div class=\"v-main\"><h2>Version " + ver.number + " · « " + esc(ver.title) + " », " + plural(ver.fields, "champ", "champs") + "</h2>"
            + "<p class=\"ev-meta\">" + (ver.publication ? versionPublished(ver.publication) + " · " : "") + "Remplacée le " + esc(frStamp(ver.replacedAt)) + (ver.replacedByName ? " par " + esc(ver.replacedByName) : "") + "</p>"
            + (ver.publication && ver.publication.note ? "<p class=\"ev-comment\">" + esc(ver.publication.note) + "</p>" : "")
            + (ver.intact === false ? "<p class=\"v-altered\" role=\"alert\">Cette version a été modifiée depuis sa publication (son empreinte SHA-256 ne correspond plus) : elle ne peut plus être restaurée.</p>" : "")
            + versionsDiff(ver.diff) + "</div>"
            + (ver.intact === false ? "" : "<button type=\"button\" class=\"ghost\" data-restore=\"" + ver.number + "\">Restaurer la version " + ver.number + "</button>") + "</li>";
        }).join("") + "</ol>"
          : "<div class=\"empty\"><p>Aucune version pour l’instant : la première sera gardée à la prochaine modification du document.</p></div>");
    });
  }
  $("versionsView").addEventListener("click", function (e) {
    var b = e.target.closest("[data-restore]");
    if (!b) { return; }
    var n = b.getAttribute("data-restore");
    ask({ title: "Restaurer la version " + n + " ?", text: "Elle redevient la description du document. La description actuelle est gardée comme nouvelle version : rien ne se perd.", submit: "Restaurer" })
      .then(function (ok) {
        if (!ok) { return; }
        post("/api/domains/" + encodeURIComponent(versionsOf) + "/versions/" + n + "/restore").then(function (r) {
          if (r.offline) { return; }
          if (r.error) { toast(r.error); return; }
          toast("Version " + n + " restaurée.");
          loadVersions(versionsOf);
        });
      });
  });

  /* M11 — tableau de bord et recherche. Les nombres et les listes viennent
     du serveur, qui ne compte que les dossiers que la personne peut voir. */
  var SEARCH_FIELDS = ["q", "model", "status", "by", "from", "to", "sort"];
  function setNav(id) {
    ["navHome", "navDomaines", "navDashboard", "navSearch"].forEach(function (n) {
      if (n === id) { $(n).setAttribute("aria-current", "page"); } else { $(n).removeAttribute("aria-current"); }
    });
  }
  function resultItem(r) {
    var who = r.changedByName || r.changedBy;
    return "<li><a class=\"rname\" href=\"" + esc(dossierUrl(r.id)) + "\">" + esc(r.id) + "</a>"
      + (r.statusTitle ? flowBadge(r.status, r.statusTitle) : "")
      + (r.unsaved ? "<span class=\"wf wait\">Non enregistré</span>" : "")
      + "<p class=\"ev-meta\">" + esc(r.modelTitle || r.model || "Document inconnu")
      + (r.updated ? " · modifié le " + esc(frStamp(r.updated)) + (who ? " par " + esc(who) : "") : "") + "</p></li>";
  }
  function resultList(rows, empty) {
    return rows.length ? "<ul class=\"rlist\">" + rows.map(resultItem).join("") + "</ul>"
      : "<ul class=\"rlist\"><li class=\"empty-line\">" + esc(empty) + "</li></ul>";
  }
  // Tableau de bord et accueil : une couleur par statut, une icône par carte.
  var STATUS_TONES = { brouillon: "draft", soumis: "sent", "en-correction": "bad", valide: "ok", rejete: "bad", archive: "arch" };
  var DASH_ICONS = {
    validate: "M9 12l2 2 4-4M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18z",
    rejected: "M12 8v5M12 16.5v.5M10.3 3.9L2.6 17.3A2 2 0 0 0 4.3 20h15.4a2 2 0 0 0 1.7-2.7L13.7 3.9a2 2 0 0 0-3.4 0z",
    recent: "M12 7v5l3 2M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18z",
    models: "M4 20V10M10 20V4M16 20v-7M22 20H2",
    activity: "M3 12h4l3-8 4 16 3-8h4"
  };
  function dashIcon(name) {
    return "<span class=\"hic\" aria-hidden=\"true\"><svg viewBox=\"0 0 24 24\" focusable=\"false\"><path d=\"" + DASH_ICONS[name] + "\"/></svg></span>";
  }
  function pct(n, total) { return total ? Math.round(n * 1000 / total) / 10 : 0; }
  function statusTiles(byStatus, unsaved) {
    var total = byStatus.reduce(function (a, s) { return a + s.count; }, 0);
    return "<ul class=\"tiles stiles\" aria-label=\"Dossiers par statut\">" + byStatus.map(function (s) {
      return "<li><a class=\"tile tone-" + (STATUS_TONES[s.status] || "draft") + "\" href=\"/recherche?status=" + encodeURIComponent(s.status) + "\"><span class=\"n\">" + s.count + "</span>"
        + "<span class=\"t\"><span class=\"tdot\" aria-hidden=\"true\"></span>" + esc(s.title) + "</span>"
        + "<span class=\"tbar\" aria-hidden=\"true\"><i data-pct=\"" + pct(s.count, total) + "\"></i></span></a></li>";
    }).join("") + (unsaved ? "<li><span class=\"tile tone-wait\"><span class=\"n\">" + unsaved + "</span><span class=\"t\"><span class=\"tdot\" aria-hidden=\"true\"></span>Non enregistré</span></span></li>" : "") + "</ul>";
  }
  function dashCard(id, title, body, icon, count) {
    return "<section class=\"card dcard\" aria-labelledby=\"" + id + "\"><header>" + (icon ? dashIcon(icon) : "") + "<h2 id=\"" + id + "\">" + title + "</h2>"
      + (count ? "<span class=\"cpill\">" + count + "</span>" : "") + "</header>" + body + "</section>";
  }
  function loadDashboard() {
    hideViews();
    setNav("navDashboard");
    $("dashboardView").hidden = false;
    document.title = "Tableau de bord — AXΨL";
    $("dashboardView").innerHTML = "<div class=\"head\"><div class=\"grow head-title\"><h1>Tableau de bord</h1><p class=\"sub\" id=\"dashSub\">Chargement…</p></div></div><div id=\"dashBody\"></div>";
    get("/api/dashboard").then(function (d) {
      if (d.offline) { return; }
      if (d.error) { $("dashSub").textContent = d.error; return; }
      $("dashSub").textContent = d.total ? plural(d.total, "dossier", "dossiers") + " que vous pouvez consulter." : "Aucun dossier pour l’instant.";
      var main = [], side = [];
      if (d.canValidate) { main.push(dashCard("dashValidate", "À valider", resultList(d.toValidate, "Aucun dossier n’attend de validation."), "validate", d.toValidate.length)); }
      main.push(dashCard("dashRejected", "Vos dossiers à reprendre", resultList(d.rejected, "Aucun dossier rejeté ni à corriger."), "rejected", d.rejected.length));
      main.push(dashCard("dashRecent", "Modifiés récemment", resultList(d.recent, "Aucun dossier."), "recent"));
      var most = d.byModel.reduce(function (a, m) { return Math.max(a, m.count); }, 0);
      side.push(dashCard("dashModels", "Par document", d.byModel.length ? "<ul class=\"rlist mbars\">" + d.byModel.map(function (m) {
        return "<li><a class=\"rname\" href=\"/recherche?model=" + encodeURIComponent(m.model) + "\">" + esc(m.title) + "</a><span class=\"muted\">" + plural(m.count, "dossier", "dossiers") + "</span>"
          + "<span class=\"mbar\" aria-hidden=\"true\"><i data-pct=\"" + pct(m.count, most) + "\"></i></span></li>";
      }).join("") + "</ul>" : "<ul class=\"rlist\"><li class=\"empty-line\">Aucun dossier.</li></ul>", "models"));
      if (d.activity && d.activity.length) {
        side.push(dashCard("dashActivity", "Activité récente", "<ol class=\"jlist\">" + d.activity.map(function (e) { return journalItem(e, true); }).join("") + "</ol>"
          + "<p class=\"sub dash-more\"><a href=\"/journal\">Tout le journal</a></p>", "activity"));
      }
      $("dashBody").innerHTML = statusTiles(d.byStatus, d.unsaved) + "<div class=\"dash\"><div class=\"dash-col\">" + main.join("") + "</div><div class=\"dash-col\">" + side.join("") + "</div></div>";
    });
  }
  var searchOptions = null;
  function loadSearch() {
    hideViews();
    setNav("navSearch");
    $("searchView").hidden = false;
    document.title = "Recherche — AXΨL";
    var params = new URLSearchParams(location.search), f = {};
    SEARCH_FIELDS.forEach(function (k) { f[k] = params.get(k) || ""; });
    var opts = searchOptions ? Promise.resolve(searchOptions) : get("/api/dashboard").then(function (d) {
      if (d.offline || d.error) { return { byStatus: [], byModel: [] }; }
      searchOptions = d;
      return d;
    });
    opts.then(function (o) {
      var sel = function (id, label, list, value) {
        return "<div class=\"ed-fld\"><label for=\"" + id + "\">" + label + "</label><select class=\"in\" id=\"" + id + "\">" + list.map(function (k) {
          return "<option value=\"" + esc(k[0]) + "\"" + (k[0] === value ? " selected" : "") + ">" + esc(k[1]) + "</option>"; }).join("") + "</select></div>";
      };
      var input = function (id, label, type, value, extra) {
        return "<div class=\"ed-fld\"><label for=\"" + id + "\">" + label + "</label><input class=\"in\" id=\"" + id + "\" type=\"" + type + "\" value=\"" + esc(value) + "\"" + (extra || "") + "></div>";
      };
      var models = [["", "Tous"]].concat(o.byModel.map(function (m) { return [m.model, m.title]; }));
      if (f.model && !o.byModel.some(function (m) { return m.model === f.model; })) { models.push([f.model, f.model]); }
      $("searchView").innerHTML = "<div class=\"head\"><div class=\"grow head-title\"><h1>Recherche</h1><p class=\"sub\">Dans le nom des dossiers, leur document et la valeur de leurs champs.</p></div></div>"
        + "<form class=\"card jfilter\" id=\"searchForm\" role=\"search\" aria-label=\"Rechercher des dossiers\" novalidate>"
        + input("sq", "Rechercher", "search", f.q, " autocomplete=\"off\"")
        + sel("sModel", "Document", models, f.model)
        + sel("sStatus", "Statut", [["", "Tous"]].concat(o.byStatus.map(function (s) { return [s.status, s.title]; })), f.status)
        + input("sBy", "Créé ou modifié par (identifiant)", "text", f.by, " autocomplete=\"off\" spellcheck=\"false\"")
        + input("sFrom", "Modifié à partir du", "date", f.from) + input("sTo", "Modifié jusqu’au", "date", f.to)
        + sel("sSort", "Trier par", [["", "Dernière modification"], ["id", "Nom du dossier"], ["model", "Document"], ["status", "Statut"]], f.sort)
        + "<div class=\"jf-actions\"><button type=\"button\" class=\"ghost\" id=\"sClear\">Effacer</button><button type=\"submit\" class=\"primary\">Rechercher</button></div></form>"
        + "<div class=\"sresults-head\"><p class=\"sub\" id=\"searchCount\" role=\"status\"></p><a class=\"ghost linkbtn\" id=\"exportCsv\" href=\"/api/export.csv\" download>Exporter en CSV</a></div>"
        + "<section class=\"card\" aria-labelledby=\"searchListTitle\"><header><h2 id=\"searchListTitle\">Dossiers trouvés</h2></header><div id=\"searchList\"></div></section>";
      fetchSearch(f);
    });
  }
  var searchSeq = 0;
  function fetchSearch(f) {
    var seq = ++searchSeq;
    var q = new URLSearchParams();
    SEARCH_FIELDS.forEach(function (k) { if (f[k]) { q.set(k, f[k]); } });
    var qs = q.toString() ? "?" + q.toString() : "";
    history.replaceState(null, "", "/recherche" + qs);
    renderedKey = location.pathname + location.search;
    $("exportCsv").href = "/api/export.csv" + qs;
    $("exportCsv").title = f.model ? "Une colonne par champ du document choisi" : "Choisissez un document pour avoir aussi ses champs";
    $("searchCount").textContent = "Recherche…";
    get("/api/search" + qs).then(function (r) {
      // Une réponse plus ancienne que la dernière recherche est ignorée.
      if (r.offline || seq !== searchSeq) { return; }
      if (r.error) { $("searchCount").textContent = r.error; $("searchList").innerHTML = ""; return; }
      $("searchCount").textContent = r.total ? plural(r.total, "dossier trouvé", "dossiers trouvés") + (r.total > r.dossiers.length ? " (les " + r.dossiers.length + " premiers affichés)" : "") : "Aucun dossier ne correspond.";
      $("searchList").innerHTML = resultList(r.dossiers, "Aucun dossier ne correspond. Essayez moins de filtres.");
    });
  }
  $("searchView").addEventListener("submit", function (e) {
    e.preventDefault();
    fetchSearch({ q: $("sq").value.trim(), model: $("sModel").value, status: $("sStatus").value, by: $("sBy").value.trim().toLowerCase(),
      from: $("sFrom").value, to: $("sTo").value, sort: $("sSort").value });
  });
  // Les listes et les dates filtrent dès qu''on les change ; le texte, dès
  // qu''on s''arrête de taper.
  var searchTyping = 0;
  function searchNow() { var form = $("searchForm"); if (form) { form.requestSubmit(); } }
  $("searchView").addEventListener("change", function (e) {
    if (e.target.matches("select,input[type=date]")) { searchNow(); }
  });
  $("searchView").addEventListener("input", function (e) {
    if (!e.target.matches("#sq,#sBy")) { return; }
    clearTimeout(searchTyping);
    searchTyping = setTimeout(searchNow, 250);
  });
  $("searchView").addEventListener("click", function (e) {
    if (e.target.id !== "sClear") { return; }
    history.replaceState(null, "", "/recherche");
    loadSearch();
  });

  /* M14 — paramètres de l''organisation, sauvegarde et restauration, état
     du serveur (administrateur). */
  function octets(n) {
    if (n < 1024) { return n + " o"; }
    if (n < 1024 * 1024) { return (n / 1024).toLocaleString("fr-FR", { maximumFractionDigits: 1 }) + " Ko"; }
    return (n / 1024 / 1024).toLocaleString("fr-FR", { maximumFractionDigits: 1 }) + " Mo";
  }
  function loadSettings() {
    hideViews();
    setNav(null);
    $("settingsView").hidden = false;
    document.title = "Paramètres — AXΨL";
    get("/api/settings").then(function (p) {
      if (p.offline) { return; }
      var v = $("settingsView");
      if (p.error) { v.innerHTML = "<div class=\"empty\"><h1>Paramètres</h1><p>" + esc(p.error) + "</p></div>"; return; }
      var input = function (id, label, value, max) {
        return "<div class=\"ed-fld\"><label for=\"" + id + "\">" + label + "</label><input class=\"in\" id=\"" + id + "\" name=\"" + id + "\" value=\"" + esc(value) + "\" maxlength=\"" + max + "\" autocomplete=\"off\"></div>";
      };
      v.innerHTML = "<div class=\"crumb\"><a href=\"/espace\">Mon espace</a> <span aria-hidden=\"true\">/</span> <span>Paramètres</span></div>"
        + "<div class=\"head\"><div class=\"grow head-title\"><h1>Paramètres</h1><p class=\"sub\">L’organisation, la sauvegarde des données et l’état du serveur.</p></div></div>"
        + "<div class=\"settings\">"
        + "<form class=\"card set-card\" id=\"settingsForm\" aria-labelledby=\"setOrgTitle\" novalidate><header><h2 id=\"setOrgTitle\">Organisation</h2></header><div class=\"set-body\">"
        + input("setOrganisation", "Nom de l’organisation", p.organisation, 120)
        + "<div class=\"ed-fld\"><label for=\"setAddress\">Adresse</label><textarea class=\"in\" id=\"setAddress\" maxlength=\"300\">" + esc(p.address) + "</textarea></div>"
        + input("setCountry", "Pays", p.country, 60)
        + input("setPhone", "Téléphone", p.phone, 40)
        + input("setEmail", "Courriel", p.email, 120)
        + "<div class=\"ed-fld\"><label for=\"setLanguage\">Langue</label><select class=\"in\" id=\"setLanguage\" aria-describedby=\"setLanguageHint\">" + p.languages.map(function (l) {
          return "<option value=\"" + esc(l.id) + "\"" + (l.id === p.language ? " selected" : "") + ">" + esc(l.title) + "</option>"; }).join("") + "</select>"
        + "<p class=\"hint\" id=\"setLanguageHint\">La langue des documents de l’organisation. Chacun choisit la langue de son interface (FR/EN en haut de la page).</p></div>"
        + "<div class=\"ed-fld\"><label for=\"setLogo\">Logo</label><div class=\"set-logo\"><img id=\"setLogoPreview\" alt=\"Logo actuel\"" + (p.logo ? " src=\"" + esc(p.logo) + "\"" : " hidden") + ">"
        + "<input class=\"in\" id=\"setLogo\" type=\"file\" accept=\"image/png,image/jpeg,image/webp,image/svg+xml\" aria-describedby=\"setLogoHint\">"
        + "<button type=\"button\" class=\"ghost\" id=\"setLogoRemove\"" + (p.logo ? "" : " hidden") + ">Retirer le logo</button></div>"
        + "<p class=\"hint\" id=\"setLogoHint\">Affiché en haut de chaque page, à côté du nom (PNG, JPEG, WebP ou SVG, 500 Ko au plus).</p></div>"
        + "<div class=\"ed-fld\"><label for=\"setCurrency\">Devise par défaut</label><select class=\"in\" id=\"setCurrency\" aria-describedby=\"setCurrencyHint\">" + p.currencies.map(function (c) {
          return "<option value=\"" + esc(c.code) + "\"" + (c.code === p.currency ? " selected" : "") + ">" + esc(c.name + " (" + c.symbol + ")") + "</option>"; }).join("") + "</select>"
        + "<p class=\"hint\" id=\"setCurrencyHint\">Pour les nouveaux montants. Un document garde la devise choisie pour chacun de ses champs.</p></div>"
        + "<p class=\"merr\" id=\"settingsErr\" role=\"alert\"></p>"
        + "<div class=\"jf-actions\"><button type=\"submit\" class=\"primary\">Enregistrer</button></div></div></form>"
        // À droite, les cartes courtes l''une sous l''autre (l''organisation, longue, à gauche).
        + "<div class=\"set-col\"><form class=\"card set-card\" id=\"taxesForm\" aria-labelledby=\"setTaxTitle\" novalidate><header><h2 id=\"setTaxTitle\">Taux de taxe</h2></header><div class=\"set-body\">"
        + "<p class=\"hint\" id=\"taxHint\">Les calculs les citent entre accolades : <code>arrondi([Total HT] * {TVA}; 0)</code>. Changer un taux ici change le calcul de tous les documents, sans les modifier.</p>"
        + "<div id=\"taxRows\"></div>"
        + "<p><button type=\"button\" class=\"ghost\" id=\"addTax\">+ Ajouter un taux</button></p>"
        + "<p class=\"merr\" id=\"taxesErr\" role=\"alert\"></p>"
        + "<div class=\"jf-actions\"><button type=\"submit\" class=\"primary\">Enregistrer les taux</button></div></div></form>"
        + "<section class=\"card set-card\" aria-labelledby=\"setBackupTitle\"><header><h2 id=\"setBackupTitle\">Sauvegarde</h2></header><div class=\"set-body\">"
        + "<p class=\"hint\">Un seul fichier avec tous les dossiers (et leurs statuts), les documents décrits sur le web (avec leurs versions, en-têtes et domaines) et ces paramètres. Les comptes et le journal n’y sont pas.</p>"
        + "<p><a class=\"primary linkbtn\" id=\"backupLink\" href=\"/api/backup\" download>Télécharger une sauvegarde</a></p>"
        + "<h3 class=\"set-h3\">Restaurer</h3>"
        + "<p class=\"hint\">Remplace les dossiers, les documents et les paramètres actuels par ceux de la sauvegarde. L’état actuel est d’abord gardé sur le serveur.</p>"
        + "<div class=\"ed-fld\"><label for=\"restoreFile\">Fichier de sauvegarde (.json)</label><input class=\"in\" id=\"restoreFile\" type=\"file\" accept=\".json,application/json\"></div>"
        + "<p class=\"merr\" id=\"restoreErr\" role=\"alert\"></p>"
        + "<div class=\"jf-actions\"><button type=\"button\" class=\"danger\" id=\"restoreBtn\">Restaurer…</button></div></div></section>"
        + "<section class=\"card set-card\" aria-labelledby=\"setStatusTitle\"><header><h2 id=\"setStatusTitle\">État du serveur</h2></header><div class=\"set-body\" id=\"statusBody\"><p class=\"sub\">Chargement…</p></div></section>"
        + "</div></div>";
      taxRows(p.taxes || []);
      settingsLogo = p.logo || "";
      loadStatus();
    });
  }
  var settingsLogo = "";
  $("settingsView").addEventListener("change", function (e) {
    if (e.target.id !== "setLogo" || !e.target.files[0]) { return; }
    var file = e.target.files[0];
    if (file.size > 500 * 1024) { $("settingsErr").textContent = "Le logo est trop lourd (500 Ko au plus)."; e.target.value = ""; return; }
    var reader = new FileReader();
    reader.onload = function () {
      settingsLogo = String(reader.result);
      $("setLogoPreview").src = settingsLogo;
      $("setLogoPreview").hidden = false;
      $("setLogoRemove").hidden = false;
    };
    reader.readAsDataURL(file);
  });
  // M08 : les taux nommés, une ligne chacun (nom, pourcentage).
  function taxRows(taxes) {
    $("taxRows").innerHTML = taxes.length ? taxes.map(function (t, i) {
      return "<div class=\"tax-row\" data-tax=\"" + i + "\"><div class=\"ed-fld\"><label for=\"taxName-" + i + "\">Nom</label><input class=\"in\" id=\"taxName-" + i + "\" maxlength=\"30\" autocomplete=\"off\" value=\"" + esc(t.name) + "\"></div>"
        + "<div class=\"ed-fld\"><label for=\"taxRate-" + i + "\">Taux (%)</label><input class=\"in\" id=\"taxRate-" + i + "\" inputmode=\"decimal\" autocomplete=\"off\" value=\"" + esc(t.rate == null ? "" : String(t.rate).replace(".", ",")) + "\"></div>"
        + "<button type=\"button\" class=\"ghost\" data-droptax=\"" + i + "\" aria-label=\"Retirer le taux " + esc(t.name || String(i + 1)) + "\">Retirer</button></div>";
    }).join("") : "<p class=\"sub\">Aucun taux : un calcul qui cite {TVA} reste vide.</p>";
  }
  function taxValues() {
    return Array.prototype.map.call(document.querySelectorAll("#taxRows .tax-row"), function (row) {
      var i = row.getAttribute("data-tax");
      return { name: $("taxName-" + i).value.trim(), rate: $("taxRate-" + i).value.trim() };
    });
  }
  function loadStatus() {
    get("/api/status").then(function (s) {
      if (s.offline || !$("statusBody")) { return; }
      if (s.error) { $("statusBody").innerHTML = "<p>" + esc(s.error) + "</p>"; return; }
      var row = function (k, val) { return "<div><dt>" + k + "</dt><dd>" + val + "</dd></div>"; };
      $("statusBody").innerHTML = "<dl class=\"status-dl\">"
        + row("Démarré le", esc(s.startedAt ? frStamp(s.startedAt) : "—"))
        + row("Version de Pharo", esc(s.pharo))
        + row("Dossiers enregistrés", String(s.dossiers) + (s.unsaved ? " (+ " + s.unsaved + " non enregistré" + (s.unsaved > 1 ? "s" : "") + ")" : ""))
        + row("Documents", String(s.documents))
        + row("Comptes", String(s.accounts))
        + row("Événements au journal", String(s.journal))
        + row("Dernière sauvegarde", esc(s.lastBackup ? frStamp(s.lastBackup) : "aucune"))
        // Le dossier sur le disque, sur sa propre ligne sous l''espace et sa taille.
        + s.storage.map(function (d) {
          return "<div><dt>Espace : " + esc(d.title) + "</dt><dd>" + esc(octets(d.bytes)) + "</dd><dd class=\"status-path\">" + esc(d.path) + "</dd></div>";
        }).join("")
        + "</dl>";
    });
  }
  $("settingsView").addEventListener("submit", function (e) {
    if (e.target.id === "taxesForm") {
      e.preventDefault();
      $("taxesErr").textContent = "";
      post("/api/settings", { taxes: taxValues() }).then(function (r) {
        if (r.offline) { return; }
        if (r.error) { $("taxesErr").textContent = r.error; return; }
        taxRows(r.taxes || []);
        toast("Taux enregistrés.");
      });
      return;
    }
    if (e.target.id !== "settingsForm") { return; }
    e.preventDefault();
    $("settingsErr").textContent = "";
    post("/api/settings", { organisation: $("setOrganisation").value, address: $("setAddress").value, country: $("setCountry").value, currency: $("setCurrency").value,
      phone: $("setPhone").value, email: $("setEmail").value, language: $("setLanguage").value, logo: settingsLogo })
      .then(function (r) {
        if (r.offline) { return; }
        if (r.error) { $("settingsErr").textContent = r.error; return; }
        showOrganisation(r.organisation, r.logo);
        toast("Paramètres enregistrés.");
      });
  });
  $("settingsView").addEventListener("click", function (e) {
    if (e.target.id === "backupLink") { setTimeout(loadStatus, 1500); return; }
    if (e.target.id === "setLogoRemove") {
      settingsLogo = "";
      $("setLogoPreview").hidden = true;
      $("setLogoPreview").removeAttribute("src");
      e.target.hidden = true;
      $("setLogo").value = "";
      return;
    }
    if (e.target.id === "addTax") {
      var list = taxValues();
      list.push({ name: "", rate: "" });
      taxRows(list);
      $("taxName-" + (list.length - 1)).focus();
      return;
    }
    if (e.target.hasAttribute("data-droptax")) {
      var keep = taxValues();
      keep.splice(Number(e.target.getAttribute("data-droptax")), 1);
      taxRows(keep);
      $("addTax").focus();
      return;
    }
    if (e.target.id !== "restoreBtn") { return; }
    var file = $("restoreFile").files[0], err = $("restoreErr");
    err.textContent = "";
    if (!file) { err.textContent = "Choisissez d’abord un fichier de sauvegarde."; $("restoreFile").focus(); return; }
    file.text().then(function (text) {
      var data;
      try { data = JSON.parse(text); } catch { data = null; }
      if (!data || data.format !== "axpl-sauvegarde") { err.textContent = "Ce fichier n’est pas une sauvegarde AXΨL."; return; }
      var n = Object.keys(data.files || {}).length;
      ask({ title: "Restaurer cette sauvegarde ?", danger: true, submit: "Restaurer",
        text: "Sauvegarde du " + frStamp(data.createdAt) + (data.organisation ? " (" + data.organisation + ")" : "") + ", " + plural(n, "fichier", "fichiers")
          + ". Les dossiers, documents et paramètres actuels seront remplacés ; l’état actuel est gardé sur le serveur." })
        .then(function (ok) {
          if (!ok) { return; }
          post("/api/backup/restore", data).then(function (r) {
            if (r.offline) { return; }
            if (r.error) { err.textContent = r.error; return; }
            try { sessionStorage.setItem("axpl-toast", "Sauvegarde restaurée : " + plural(r.restored, "fichier", "fichiers") + ". L’état d’avant est gardé (" + r.kept + ")."); } catch { /* stockage indisponible */ }
            location.reload();
          });
        });
    });
  });
  function showOrganisation(name, logo) {
    $("orgName").textContent = name || "";
    $("orgName").hidden = !name;
    if (logo !== undefined) {
      $("orgLogo").innerHTML = logo ? "<img class=\"org-logo\" src=\"" + esc(logo) + "\" alt=\"" + (name ? "" : "Logo de l’organisation") + "\">" : "";
      $("orgLogo").hidden = !logo;
    }
  }

  /* M01 : les organisations (espaces de travail), pour les administrateurs
     de la plateforme. Chacune a ses données à elle : le serveur ne sert à
     un compte que celles de son organisation. */
  function loadOrganisations() {
    hideViews();
    setNav(null);
    $("organisationsView").hidden = false;
    document.title = "Organisations — AXΨL";
    get("/api/organisations").then(function (r) {
      if (r.offline) { return; }
      var v = $("organisationsView");
      var head = "<div class=\"crumb\"><a href=\"/espace\">Mon espace</a> <span aria-hidden=\"true\">/</span> <span>Organisations</span></div>"
        + "<div class=\"head\"><div class=\"grow head-title\"><h1>Organisations</h1><p class=\"sub\">"
        + (r.error ? "" : plural(r.organisations.length, "organisation", "organisations") + ". Chacune a ses propres dossiers, documents, paramètres, comptes et journal.") + "</p></div>"
        + (r.error ? "" : "<div class=\"head-actions\"><button type=\"button\" class=\"primary\" id=\"newOrganisation\">Nouvelle organisation</button></div>") + "</div>";
      if (r.error) { v.innerHTML = head + "<div class=\"empty\"><p>" + esc(r.error) + "</p></div>"; return; }
      orgsData = r;
      v.innerHTML = head + "<ul class=\"org-list\">" + r.organisations.map(function (o) {
        var admins = o.admins.length ? o.admins.map(function (a) { return esc(a.name || a.login) + " (" + esc(a.login) + ")"; }).join(", ") : "aucun";
        return "<li class=\"card org-card" + (o.state === "suspendu" ? " suspended" : "") + "\" data-org=\"" + esc(o.id) + "\"><div class=\"org-main\">"
          + "<h2 class=\"org-title\">" + esc(o.name) + (o.platform ? " <span class=\"badge\">Plateforme</span>" : "") + " <span class=\"badge" + (o.state === "suspendu" ? " warn" : "") + "\">" + esc(o.stateTitle) + "</span></h2>"
          + "<p class=\"sub\">" + plural(o.users, "compte", "comptes") + " · " + plural(o.dossiers, "dossier", "dossiers") + (o.created ? " · créée le " + esc(frStamp(o.created)) : "") + "</p>"
          + "<p class=\"org-admins\">Administrateurs : " + admins + "</p></div>"
          + "<div class=\"org-actions\"><button type=\"button\" class=\"ghost\" data-orgrename=\"" + esc(o.id) + "\">Renommer</button>"
          + "<button type=\"button\" class=\"ghost\" data-orgadmin=\"" + esc(o.id) + "\">Ajouter un administrateur</button>"
          + (o.platform ? "" : "<button type=\"button\" class=\"" + (o.state === "suspendu" ? "primary" : "danger") + "\" data-orgstate=\"" + esc(o.id) + "\">" + (o.state === "suspendu" ? "Réactiver" : "Suspendre") + "</button>")
          + "</div></li>";
      }).join("") + "</ul>";
    });
  }
  var orgsData = null;
  function orgById(id) { return orgsData.organisations.filter(function (o) { return o.id === id; })[0]; }
  function showPassword(title, r) {
    var text = r.temporaryPassword ? "Mot de passe temporaire de « " + r.user.login + " », à lui transmettre (il ne sera plus affiché) : " + r.temporaryPassword + ". Il le changera à sa première connexion."
      : "Le compte « " + r.user.login + " » changera son mot de passe à sa première connexion.";
    return ask({ title: title, text: text, submit: "J’ai noté" });
  }
  $("organisationsView").addEventListener("click", function (e) {
    var t = e.target;
    if (t.id === "newOrganisation") {
      ask({ title: "Nouvelle organisation", submit: "Créer", fields: [
        { name: "name", label: "Nom de l’organisation", required: true },
        { name: "currency", label: "Devise", kind: "select", value: "MGA", options: orgsData.currencies.map(function (c) { return [c.code, c.name + " (" + c.symbol + ")"]; }) },
        { name: "language", label: "Langue", kind: "select", value: "fr", options: orgsData.languages.map(function (l) { return [l.id, l.title]; }) },
        { name: "login", label: "Identifiant du premier administrateur", required: true },
        { name: "adminName", label: "Son nom", required: true },
        { name: "password", label: "Mot de passe (facultatif)", hint: "Vide : un mot de passe temporaire est tiré au hasard. Dans les deux cas, il le change à sa première connexion." }] })
        .then(function (v) {
          if (!v) { return; }
          post("/api/organisations", { name: v.name, currency: v.currency, language: v.language,
            admin: { login: v.login, name: v.adminName, password: v.password } }).then(function (r) {
            if (r.offline) { return; }
            if (r.error) { toast(r.error); return; }
            showPassword("Organisation créée", r).then(loadOrganisations);
          });
        });
    } else if (t.hasAttribute("data-orgrename")) {
      var o = orgById(t.getAttribute("data-orgrename"));
      ask({ title: "Renommer « " + o.name + " »", submit: "Renommer", fields: [{ name: "name", label: "Nom de l’organisation", value: o.name, required: true }] })
        .then(function (v) {
          if (!v) { return; }
          post("/api/organisations/" + encodeURIComponent(o.id), { name: v.name }).then(function (r) {
            if (r.offline) { return; }
            if (r.error) { toast(r.error); return; }
            toast("Organisation renommée.");
            loadOrganisations();
          });
        });
    } else if (t.hasAttribute("data-orgadmin")) {
      var oa = orgById(t.getAttribute("data-orgadmin"));
      ask({ title: "Administrateur de « " + oa.name + " »", submit: "Créer le compte", fields: [
        { name: "login", label: "Identifiant", required: true },
        { name: "name", label: "Nom", required: true },
        { name: "password", label: "Mot de passe (facultatif)", hint: "Vide : un mot de passe temporaire est tiré au hasard." }] })
        .then(function (v) {
          if (!v) { return; }
          post("/api/organisations/" + encodeURIComponent(oa.id) + "/admins", v).then(function (r) {
            if (r.offline) { return; }
            if (r.error) { toast(r.error); return; }
            showPassword("Administrateur ajouté", r).then(loadOrganisations);
          });
        });
    } else if (t.hasAttribute("data-orgstate")) {
      var os = orgById(t.getAttribute("data-orgstate"));
      var suspend = os.state !== "suspendu";
      ask({ title: (suspend ? "Suspendre" : "Réactiver") + " « " + os.name + " » ?", danger: suspend, submit: suspend ? "Suspendre" : "Réactiver",
        text: suspend ? "Ses comptes sont déconnectés et ne peuvent plus se connecter. Ses données restent intactes." : "Ses comptes peuvent de nouveau se connecter." })
        .then(function (ok) {
          if (!ok) { return; }
          post("/api/organisations/" + encodeURIComponent(os.id), { state: suspend ? "suspendu" : "actif" }).then(function (r) {
            if (r.offline) { return; }
            if (r.error) { toast(r.error); return; }
            toast(suspend ? "Organisation suspendue." : "Organisation réactivée.");
            loadOrganisations();
          });
        });
    }
  });

  function route() {
  if (lhModel) {
    $("letterheadView").hidden = false;
    $("lhBar").hidden = false;
    lhUsed = true;
    loadLetterhead();
  } else if (editorView) {
    $("editorView").hidden = false;
    $("editorBar").hidden = false;
    edUsed = true;
    loadEditor();
  } else if (a4View) {
    $("a4View").hidden = false;
    readA4Options();
    loadA4();
  } else if (dossierId) {
    $("formView").hidden = false;
    $("bar").hidden = false;
    $("crumbName").textContent = dossierId;
    var params = new URLSearchParams(location.search);
    state.level = params.get("level") || "simple";
    state.display = DISPLAYS[params.get("affichage")] ? params.get("affichage") : null;
    load();
  } else {
    $("homeView").hidden = false;
    $("domainArchived").hidden = true;
    if (sectorId) {
      loadSector();
    } else if (domainId) {
      $("homeCrumb").hidden = false;
      loadDomain();
    } else {
      $("navDomaines").setAttribute("aria-current", "page");
      document.title = "Domaines métier — AXΨL";
      loadDomains();
    }
  }
  }

  /* Portail d''accueil : des blocs prédéfinis, réglés par l''administrateur
     (/accueil/modifier), montrés à chacun selon son rôle et ses droits. */
  var MONTHS = ["janv.", "févr.", "mars", "avr.", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."];
  function pMeta(item) {
    var parts = [];
    if (item.author) { parts.push(esc(item.author)); }
    if (item.date) { parts.push(esc(frDate(item.date))); }
    return parts.length ? "<p class=\"ev-meta\">" + parts.join(" · ") + "</p>" : "";
  }
  function pRows(rows, empty) {
    return rows && rows.length ? "<ul class=\"rlist\">" + rows.map(function (r) {
      return "<li><a class=\"rname\" href=\"" + esc(dossierUrl(r.id)) + "\">" + esc(r.id) + "</a>"
        + (r.statusTitle ? flowBadge(r.status, r.statusTitle) : "")
        + "<p class=\"ev-meta\">" + esc(r.modelTitle || "") + (r.updated ? " · modifié le " + esc(frStamp(r.updated)) : "") + "</p></li>";
    }).join("") + "</ul>" : "<p class=\"pempty\">" + esc(empty) + "</p>";
  }
  function portalBlock(b, k) {
    var id = "pb-" + k, head = "<header><h2 id=\"" + id + "\">" + esc(b.title) + "</h2></header>";
    var open = function (cls, inner) { return "<section class=\"card pblock " + cls + "\" aria-labelledby=\"" + id + "\" data-block=\"" + esc(b.type) + "\">" + inner + "</section>"; };
    if (b.type === "welcome") {
      return open("pwelcome wide", "<span class=\"pbeam\" aria-hidden=\"true\"></span><div class=\"pbody\"><p class=\"plabel\" id=\"" + id + "\">" + esc(b.title) + "</p>"
        + (b.heading ? "<p class=\"pheading\">" + esc(b.heading) + "</p>" : "") + (b.text ? "<p class=\"ptext\">" + esc(b.text) + "</p>" : "") + "</div>");
    }
    if (b.type === "announcements") {
      if (!b.items.length) { return ""; }
      return open("pannounces wide", head + "<ul class=\"plist\">" + b.items.map(function (a) {
        return "<li class=\"pannounce" + (a.level === "important" ? " important" : "") + "\">"
          + (a.level === "important" ? "<span class=\"wf wait\">Important</span> " : "") + "<strong>" + esc(a.title) + "</strong>"
          + (a.text ? "<p class=\"ptext\">" + esc(a.text) + "</p>" : "") + pMeta(a) + "</li>";
      }).join("") + "</ul>");
    }
    if (b.type === "news") {
      return open("pnews", head + (b.items.length ? "<ul class=\"plist\">" + b.items.map(function (n) {
        return "<li><h3>" + esc(n.title) + "</h3>" + (n.text ? "<p class=\"ptext\">" + esc(n.text) + "</p>" : "") + pMeta(n) + "</li>";
      }).join("") + "</ul>" : "<p class=\"pempty\">Aucune actualité pour l’instant.</p>"));
    }
    if (b.type === "quick") {
      return open("pquick wide", head + (b.items.length ? "<ul class=\"tiles pquick-list\">" + b.items.map(function (q) {
        return "<li><a class=\"tile qtile\" href=\"" + esc(q.url) + "\" data-quick=\"" + esc(q.id) + "\"><span class=\"qic\" aria-hidden=\"true\"><svg viewBox=\"0 0 24 24\" focusable=\"false\"><path d=\"" + (QUICK_ICONS[q.id] || QUICK_ICONS.domains) + "\"/></svg></span>"
          + "<span class=\"qtx\"><span class=\"qt\">" + esc(q.title) + "</span><span class=\"t\">" + esc(q.text) + "</span></span><span class=\"qgo\" aria-hidden=\"true\">→</span></a></li>";
      }).join("") + "</ul>" : "<p class=\"pempty\">Aucun raccourci.</p>"));
    }
    if (b.type === "events") {
      return open("pevents", head + (b.items.length ? "<ul class=\"plist\">" + b.items.map(function (e) {
        var d = (e.day || "").split("-");
        return "<li class=\"pevent\"><span class=\"pday\" aria-hidden=\"true\"><span class=\"n\">" + esc(String(Number(d[2]))) + "</span>" + esc(MONTHS[Number(d[1]) - 1] || "") + "</span>"
          + "<div><h3>" + esc(e.title) + "</h3><p class=\"ev-meta\">" + esc(frDate(e.day)) + (e.time ? ", " + esc(e.time) : "") + (e.place ? " · " + esc(e.place) : "") + "</p>"
          + (e.text ? "<p class=\"ptext\">" + esc(e.text) + "</p>" : "") + "</div></li>";
      }).join("") + "</ul>" : "<p class=\"pempty\">Aucun événement à venir.</p>"));
    }
    if (b.type === "tasks") {
      var none = !(b.toValidate || []).length && !(b.rejected || []).length;
      return open("ptasks", head + (none ? "<p class=\"pempty\">Rien à faire pour l’instant.</p>"
        : ((b.toValidate || []).length ? "<h3 class=\"psub\">À valider</h3>" + pRows(b.toValidate, "") : "")
        + ((b.rejected || []).length ? "<h3 class=\"psub\">À corriger</h3>" + pRows(b.rejected, "") : "")));
    }
    if (b.type === "statistics") {
      var all = (b.byStatus || []).reduce(function (a, s) { return a + s.count; }, 0);
      return open("pstats", head + "<div class=\"pbody\"><p class=\"pbig\"><span class=\"n\">" + (b.total || 0) + "</span> " + ((b.total || 0) > 1 ? "dossiers au total" : "dossier au total") + "</p><ul class=\"srows\">"
        + (b.byStatus || []).map(function (s) {
          return "<li><a class=\"tone-" + (STATUS_TONES[s.status] || "draft") + "\" href=\"/recherche?status=" + encodeURIComponent(s.status) + "\"><span class=\"tdot\" aria-hidden=\"true\"></span>"
            + "<span class=\"st\">" + esc(s.title) + "</span><span class=\"mbar\" aria-hidden=\"true\"><i data-pct=\"" + pct(s.count, all) + "\"></i></span><span class=\"sn\">" + s.count + "</span></a></li>";
        }).join("") + "</ul></div>");
    }
    if (b.type === "documents") {
      return open("pdocs", head + "<h3 class=\"psub\">Modifiés récemment</h3>" + pRows(b.recent, "Aucun dossier.")
        + ((b.links || []).length ? "<h3 class=\"psub\">Liens utiles</h3><ul class=\"rlist\">" + b.links.map(function (l) {
          var external = /^https?:/.test(l.url);
          return "<li><a class=\"rname\" href=\"" + esc(l.url) + "\"" + (external ? " rel=\"noopener\" target=\"_blank\"" : "") + ">" + esc(l.title) + (external ? " <span class=\"sr-only\">(nouvel onglet)</span>" : "") + "</a></li>";
        }).join("") + "</ul>" : ""));
    }
    return "";
  }
  var QUICK_ICONS = {
    create: "M12 5v14M5 12h14",
    dossiers: "M3 7a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z",
    tasks: "M9 11l3 3 8-8M20 12v6a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2h9",
    search: "M11 4a7 7 0 1 0 0 14 7 7 0 0 0 0-14zM21 21l-4.3-4.3",
    domains: "M4 4h7v7H4zM13 4h7v7h-7zM4 13h7v7H4zM13 13h7v7h-7z",
    studio: "M12 20h9M16.5 3.5a2.1 2.1 0 0 1 3 3L7 19l-4 1 1-4z",
    users: "M16 19v-1a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v1M9 10a3 3 0 1 0 0-6 3 3 0 0 0 0 6zM22 19v-1a4 4 0 0 0-3-3.9M16 4.1a3 3 0 0 1 0 5.8",
    settings: "M4 6h10M18 6h2M4 12h4M12 12h8M4 18h12M20 18h0M14 4v4M8 10v4M16 16v4"
  };
  // Les blocs larges prennent toute la ligne ; les autres se rangent en colonnes, sans trous.
  function portalHtml(d) {
    var out = "", run = [];
    var flush = function () { if (run.length) { out += "<div class=\"pcols\">" + run.join("") + "</div>"; run = []; } };
    d.blocks.forEach(function (b, k) {
      var html = portalBlock(b, k);
      if (!html) { return; }
      if (/^<section class="card pblock [^"]*\bwide\b/.test(html)) { flush(); out += html; } else { run.push(html); }
    });
    flush();
    return out ? "<div class=\"portal\">" + out + "</div>" : "<div class=\"empty\"><p>L’accueil n’a encore aucun bloc.</p></div>";
  }
  function loadPortal() {
    hideViews();
    setNav("navHome");
    var v = $("portalView");
    v.hidden = false;
    document.title = "Mon espace — AXΨL";
    v.innerHTML = "<div class=\"head\"><div class=\"grow head-title\"><h1 id=\"portalTitle\">Accueil</h1><p class=\"sub\" id=\"portalSub\">Chargement…</p></div></div><div id=\"portalBody\"></div>";
    get("/api/portal").then(function (d) {
      if (d.offline) { return; }
      if (d.error) { $("portalSub").textContent = d.error; return; }
      $("portalTitle").textContent = d.userName ? "Bonjour, " + d.userName : "Accueil";
      $("portalSub").textContent = "Le portail de votre organisation.";
      if (d.canEdit) {
        v.querySelector(".head").insertAdjacentHTML("beforeend", "<a class=\"ghost linkbtn\" id=\"editPortal\" href=\"/espace/modifier\">Modifier l’accueil</a>");
      }
      $("portalBody").innerHTML = portalHtml(d);
    });
  }
  // L''administration de l''accueil.
  var PE_KINDS = {
    announcements: { title: "Annonces importantes", one: "une annonce", fields: [["title", "Titre", "text"], ["level", "Niveau", "select", [["info", "Information"], ["important", "Important"]]],
      ["from", "Publiée du", "date"], ["until", "au", "date"], ["text", "Texte", "textarea"]] },
    news: { title: "Actualités", one: "une actualité", fields: [["title", "Titre", "text"], ["from", "Publiée du", "date"], ["until", "au", "date"], ["text", "Texte", "textarea"]] },
    events: { title: "Événements", one: "un événement", fields: [["title", "Titre", "text"], ["day", "Date", "date"], ["time", "Heure", "time"], ["place", "Lieu", "text"], ["text", "Description", "textarea"]] },
    links: { title: "Liens utiles (bloc « Documents »)", one: "un lien", fields: [["title", "Titre", "text"], ["url", "Adresse (/… ou https://…)", "text"]] }
  };
  var pe = null;
  function peField(kind, i, f, item) {
    var id = "pe-" + kind + "-" + i + "-" + f[0], at = " id=\"" + id + "\" data-kind=\"" + kind + "\" data-i=\"" + i + "\" data-f=\"" + f[0] + "\"", value = item[f[0]] == null ? "" : item[f[0]];
    var ctl = f[2] === "textarea" ? "<textarea class=\"in\" rows=\"2\"" + at + " maxlength=\"2000\">" + esc(value) + "</textarea>"
      : f[2] === "select" ? "<select class=\"in\"" + at + ">" + opts(f[3], value || f[3][0][0]) + "</select>"
        : "<input class=\"in\" type=\"" + f[2] + "\"" + at + (f[2] === "text" ? " maxlength=\"" + (f[0] === "url" ? 500 : 120) + "\" autocomplete=\"off\"" : "") + " value=\"" + esc(value) + "\">";
    return "<div class=\"ed-fld" + (f[2] === "textarea" ? " wide" : "") + "\"><label for=\"" + id + "\">" + esc(f[1]) + "</label>" + ctl + "</div>";
  }
  function peItems(kind) {
    var k = PE_KINDS[kind], list = pe.config[kind];
    return "<section class=\"card ed-card\" aria-labelledby=\"pe-h-" + kind + "\"><header><h2 id=\"pe-h-" + kind + "\">" + esc(k.title) + "</h2></header><div class=\"ed-body ed-wide\">"
      + list.map(function (item, i) {
        return "<fieldset class=\"pe-item\"><legend>" + esc(cap(k.one.replace(/^une? /, ""))) + " " + (i + 1) + "</legend><div class=\"ed-mgrid\">"
          + k.fields.map(function (f) { return peField(kind, i, f, item); }).join("") + "</div>"
          + "<button type=\"button\" class=\"ghost small\" data-pedrop=\"" + kind + "\" data-i=\"" + i + "\">Retirer</button></fieldset>";
      }).join("")
      + "<button type=\"button\" class=\"ghost small\" data-peadd=\"" + kind + "\">+ Ajouter " + esc(k.one) + "</button></div></section>";
  }
  function peBlocks() {
    var types = {};
    pe.blockTypes.forEach(function (t) { types[t.type] = t; });
    return pe.config.blocks.map(function (b, i) {
      var t = types[b.type] || { title: b.type, description: "" };
      return "<li class=\"pe-block\"><div class=\"pe-bhead\"><label class=\"check\"><input type=\"checkbox\" data-block=\"" + i + "\" data-bf=\"active\" id=\"pe-active-" + i + "\"" + (b.active ? " checked" : "") + ">" + esc(t.title) + "</label>"
        + "<span class=\"pe-bmove\"><button type=\"button\" class=\"ghost small\" data-bmove=\"-1\" data-i=\"" + i + "\"" + (i ? "" : " disabled") + " aria-label=\"Monter le bloc " + esc(t.title) + "\">↑</button>"
        + "<button type=\"button\" class=\"ghost small\" data-bmove=\"1\" data-i=\"" + i + "\"" + (i < pe.config.blocks.length - 1 ? "" : " disabled") + " aria-label=\"Descendre le bloc " + esc(t.title) + "\">↓</button></span></div>"
        + "<p class=\"hint\">" + esc(t.description) + "</p><div class=\"ed-mgrid\">"
        + "<div class=\"ed-fld\"><label for=\"pe-btitle-" + i + "\">Titre affiché</label><input class=\"in\" type=\"text\" id=\"pe-btitle-" + i + "\" data-block=\"" + i + "\" data-bf=\"title\" maxlength=\"60\" autocomplete=\"off\" value=\"" + esc(b.title) + "\"></div>"
        + "<fieldset class=\"ed-names\"><legend>Visible par <span class=\"opt\">(aucun coché : tout le monde)</span></legend><div class=\"ed-checks\">"
        + pe.roles.map(function (r) {
          return "<label class=\"check\"><input type=\"checkbox\" data-block=\"" + i + "\" data-bf=\"role\" value=\"" + esc(r.id) + "\"" + (b.roles.indexOf(r.id) >= 0 ? " checked" : "") + ">" + esc(r.title) + "</label>";
        }).join("") + "</div></fieldset></div></li>";
    }).join("");
  }
  function peRender(focusId) {
    var c = pe.config;
    $("peBody").innerHTML = "<section class=\"card ed-card\" aria-labelledby=\"pe-h-blocks\"><header><h2 id=\"pe-h-blocks\">Blocs de l’accueil</h2></header><div class=\"ed-body ed-wide\">"
      + "<p class=\"hint\">Activez, ordonnez et réservez chaque bloc à certains rôles.</p><ol class=\"pe-blocks\">" + peBlocks() + "</ol></div></section>"
      + "<section class=\"card ed-card\" aria-labelledby=\"pe-h-welcome\"><header><h2 id=\"pe-h-welcome\">Message de bienvenue</h2></header><div class=\"ed-body ed-wide\">"
      + "<div class=\"ed-fld\"><label for=\"pe-wtitle\">Titre</label><input class=\"in\" type=\"text\" id=\"pe-wtitle\" data-welcome=\"title\" maxlength=\"120\" autocomplete=\"off\" value=\"" + esc(c.welcome.title || "") + "\"></div>"
      + "<div class=\"ed-fld\"><label for=\"pe-wtext\">Texte</label><textarea class=\"in\" rows=\"3\" id=\"pe-wtext\" data-welcome=\"text\" maxlength=\"2000\">" + esc(c.welcome.text || "") + "</textarea></div></div></section>"
      + peItems("announcements") + peItems("news") + peItems("events")
      + "<section class=\"card ed-card\" aria-labelledby=\"pe-h-quick\"><header><h2 id=\"pe-h-quick\">Accès rapide</h2></header><div class=\"ed-body ed-wide\">"
      + "<fieldset class=\"ed-names\"><legend>Raccourcis proposés <span class=\"opt\">(chacun ne voit que ceux que ses droits permettent)</span></legend><div class=\"ed-checks\">"
      + pe.quickChoices.map(function (q) {
        return "<label class=\"check\"><input type=\"checkbox\" data-quick=\"" + esc(q.id) + "\"" + (c.quick.indexOf(q.id) >= 0 ? " checked" : "") + ">" + esc(q.title) + "</label>";
      }).join("") + "</div></fieldset></div></section>"
      + peItems("links");
    if (focusId && $(focusId)) { $(focusId).focus(); }
  }
  function peStatus(d) {
    $("peSub").textContent = (d.publishedAt ? "Publié le " + frDateTime(d.publishedAt) + (d.publishedBy ? " par " + d.publishedBy : "") + "." : "Jamais publié : chacun voit l’accueil par défaut.")
      + (d.unpublished ? " Des modifications ne sont pas encore publiées." : "");
  }
  function peError(text) {
    var box = $("peErrors");
    box.hidden = !text;
    box.textContent = text || "";
    if (text) { box.focus(); }
  }
  function peSave() {
    return post("/api/portal/draft", pe.config).then(function (r) {
      if (r.offline) { return false; }
      if (r.error) { peError(r.error); return false; }
      peError("");
      pe.config = r.draft;
      pe.dirty = false;
      peStatus(r);
      return true;
    });
  }
  function loadPortalEditor() {
    hideViews();
    setNav("navHome");
    var v = $("portalEditView");
    v.hidden = false;
    document.title = "Modifier l’accueil — AXΨL";
    if (!can("administration")) {
      v.innerHTML = "<div class=\"empty\"><h1>Modifier l’accueil</h1><p>Réservé à l’administrateur.</p><a class=\"ghost linkbtn\" href=\"/espace\">Retour à mon espace</a></div>";
      return;
    }
    v.innerHTML = "<div class=\"crumb\"><a href=\"/espace\">Mon espace</a> <span aria-hidden=\"true\">/</span> <span>Modifier l’accueil</span></div>"
      + "<div class=\"head\"><div class=\"grow head-title\"><h1>Modifier l’accueil</h1><p class=\"sub\" id=\"peSub\">Chargement…</p></div>"
      + "<div class=\"pe-actions\"><button type=\"button\" class=\"ghost\" id=\"peSave\">Enregistrer le brouillon</button><button type=\"button\" class=\"primary\" id=\"pePublish\">Publier</button></div></div>"
      + "<div class=\"err-summary\" id=\"peErrors\" role=\"alert\" tabindex=\"-1\" hidden></div>"
      + "<form id=\"peForm\" class=\"ed-fields\" novalidate><div id=\"peBody\" class=\"ed-fields\"></div></form>"
      + "<section class=\"card ed-card pe-preview\" aria-labelledby=\"pe-h-preview\"><header><h2 id=\"pe-h-preview\">Aperçu avant publication</h2></header><div class=\"ed-body ed-wide\">"
      + "<div class=\"pe-pvbar\"><div class=\"ed-fld\"><label for=\"pePreviewRole\">Vu par</label><select class=\"in\" id=\"pePreviewRole\"></select></div>"
      + "<button type=\"button\" class=\"ghost\" id=\"pePreviewGo\">Voir l’aperçu</button></div>"
      + "<p class=\"hint\">Les blocs de dossiers (tâches, indicateurs, récents) montrent ici vos propres dossiers.</p><div id=\"pePreview\" aria-live=\"polite\"></div></div></section>";
    get("/api/portal/draft").then(function (d) {
      if (d.offline) { return; }
      if (d.error) { $("peSub").textContent = d.error; return; }
      pe = { config: d.draft, blockTypes: d.blockTypes, roles: d.roles, quickChoices: d.quickChoices, dirty: false };
      $("pePreviewRole").innerHTML = "<option value=\"\">Tous les blocs actifs</option>" + d.roles.map(function (r) { return "<option value=\"" + esc(r.id) + "\">" + esc(r.title) + "</option>"; }).join("");
      peStatus(d);
      peRender();
    });
  }
  document.addEventListener("input", function (e) {
    if (!pe || !e.target.closest("#peForm")) { return; }
    var el = e.target;
    pe.dirty = true;
    if (el.hasAttribute("data-kind")) { pe.config[el.getAttribute("data-kind")][Number(el.getAttribute("data-i"))][el.getAttribute("data-f")] = el.value; }
    else if (el.hasAttribute("data-welcome")) { pe.config.welcome[el.getAttribute("data-welcome")] = el.value; }
    else if (el.getAttribute("data-bf") === "title") { pe.config.blocks[Number(el.getAttribute("data-block"))].title = el.value; }
  });
  document.addEventListener("change", function (e) {
    if (!pe || !e.target.closest("#peForm")) { return; }
    var el = e.target, bf = el.getAttribute("data-bf");
    pe.dirty = true;
    if (el.tagName === "SELECT" && el.hasAttribute("data-kind")) { pe.config[el.getAttribute("data-kind")][Number(el.getAttribute("data-i"))][el.getAttribute("data-f")] = el.value; }
    else if (bf === "active") { pe.config.blocks[Number(el.getAttribute("data-block"))].active = el.checked; }
    else if (bf === "role") {
      var b = pe.config.blocks[Number(el.getAttribute("data-block"))];
      b.roles = b.roles.filter(function (r) { return r !== el.value; });
      if (el.checked) { b.roles.push(el.value); }
    } else if (el.hasAttribute("data-quick")) {
      var id = el.getAttribute("data-quick");
      pe.config.quick = pe.config.quick.filter(function (q) { return q !== id; });
      if (el.checked) { pe.config.quick.push(id); }
    }
  });
  document.addEventListener("click", function (e) {
    if (!pe || !e.target.closest) { return; }
    var t = e.target;
    var add = t.closest("[data-peadd]"), drop = t.closest("[data-pedrop]"), move = t.closest("[data-bmove]");
    if (add) {
      var kind = add.getAttribute("data-peadd"), item = {};
      PE_KINDS[kind].fields.forEach(function (f) { item[f[0]] = f[2] === "select" ? f[3][0][0] : ""; });
      pe.config[kind].push(item);
      pe.dirty = true;
      peRender("pe-" + kind + "-" + (pe.config[kind].length - 1) + "-title");
    } else if (drop) {
      pe.config[drop.getAttribute("data-pedrop")].splice(Number(drop.getAttribute("data-i")), 1);
      pe.dirty = true;
      peRender("pe-h-" + drop.getAttribute("data-pedrop"));
    } else if (move && !move.disabled) {
      var i = Number(move.getAttribute("data-i")), j = i + Number(move.getAttribute("data-bmove"));
      var moved = pe.config.blocks.splice(i, 1)[0];
      pe.config.blocks.splice(j, 0, moved);
      pe.dirty = true;
      peRender();
      var again = document.querySelector("[data-bmove=\"" + move.getAttribute("data-bmove") + "\"][data-i=\"" + j + "\"]");
      (again && !again.disabled ? again : $("pe-active-" + j)).focus();
    } else if (t.id === "peSave") {
      peSave().then(function (ok) { if (ok) { toast("Brouillon enregistré : l’accueil publié ne change pas."); } });
    } else if (t.id === "pePublish") {
      peSave().then(function (ok) {
        if (!ok) { return; }
        post("/api/portal/publish", {}).then(function (r) {
          if (r.offline) { return; }
          if (r.error) { peError(r.error); return; }
          peStatus(r);
          toast("Accueil publié : chacun le voit désormais.");
        });
      });
    } else if (t.id === "pePreviewGo") {
      post("/api/portal/preview", { config: pe.config, role: $("pePreviewRole").value }).then(function (r) {
        if (r.offline) { return; }
        if (r.error) { peError(r.error); return; }
        peError("");
        $("pePreview").innerHTML = portalHtml(r);
      });
    }
  });
  /* La page publique d''AXΨL Platform : ce qu''un visiteur voit sans compte
     (/, /a-propos, /aide, /confidentialite, /contact, /demande-de-compte),
     son éditeur (/site/modifier) et les demandes reçues (/demandes).
     Le visiteur choisit la langue de l''interface (français ou anglais) ;
     le contenu écrit par l''administrateur reste tel qu''il l''a écrit. */
  var PUBLIC_PAGES = { "/a-propos": "about", "/aide": "help", "/confidentialite": "privacy" };
  var PUBLIC_PATHS = ["", "/a-propos", "/aide", "/confidentialite", "/contact", "/demande-de-compte"];
  var LANGS = {
    fr: {
      solutions: "Solutions", news: "Actualités", contact: "Contact", login: "Se connecter", publicNav: "Navigation publique",
      discover: "Découvrir la plateforme", ask: "Demander un compte", space: "Mon espace", announce: "Annonce", article: "Actualité",
      by: "Publié par ", more: "En savoir plus", newTab: " (nouvel onglet)", noNews: "Aucune actualité pour le moment.", at: " à ",
      info: "Informations", home: "Accueil", loading: "Chargement…", edit: "Modifier la page publique",
      contactTitle: "Nous contacter", contactIntro: "Une question sur la plateforme ? Écrivez-nous. Pour obtenir un accès, utilisez plutôt ",
      email: "E-mail", phone: "Téléphone", address: "Adresse", hours: "Horaires",
      askIntro: "Remplissez ce formulaire : l’administrateur étudie chaque demande et vous transmet vos identifiants. Aucun compte n’est créé automatiquement.",
      already: "Vous êtes déjà connecté : ", openSpace: "ouvrir mon espace",
      fName: "Nom et prénom", fEmail: "Adresse e-mail", fEmailHint: "Nous vous répondrons à cette adresse.", fPhone: "Téléphone", fOrg: "Organisation",
      fWhy: "Pourquoi souhaitez-vous un compte ?", fWhyHint: "Votre service, votre fonction, ce que vous souhaitez faire sur la plateforme.", fMsg: "Votre message",
      optional: "(facultatif)", trap: "Ne pas remplir", consent: "J’accepte que ces informations servent à me répondre (voir ", privacy: "Confidentialité",
      sendAsk: "Envoyer ma demande", sendMsg: "Envoyer le message", fill: "À remplir : ", badEmail: "Adresse e-mail invalide : par exemple nom@exemple.mg.",
      needConsent: "Cochez la case qui autorise l’usage de vos données pour vous répondre.", offline: "Le serveur ne répond pas : réessayez dans un instant.",
      askSent: "Demande envoyée", msgSent: "Message envoyé", askThanks: "Merci. L’administrateur étudie votre demande et vous transmettra vos identifiants à l’adresse indiquée.",
      msgThanks: "Merci. Nous vous répondrons à l’adresse indiquée.", back: "Retour à l’accueil",
      lang: "Langue", theme: "Thème", system: "Système", light: "Clair", dark: "Sombre",
      months: ["janv.", "févr.", "mars", "avr.", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."]
    },
    en: {
      solutions: "Solutions", news: "News", contact: "Contact", login: "Sign in", publicNav: "Public navigation",
      discover: "Discover the platform", ask: "Request an account", space: "My workspace", announce: "Announcement", article: "News",
      by: "Published by ", more: "Read more", newTab: " (new tab)", noNews: "No news at the moment.", at: " at ",
      info: "Information", home: "Home", loading: "Loading…", edit: "Edit the public page",
      contactTitle: "Contact us", contactIntro: "A question about the platform? Write to us. To get access, please use ",
      email: "Email", phone: "Phone", address: "Address", hours: "Opening hours",
      askIntro: "Fill in this form: the administrator reviews every request and sends you your credentials. No account is created automatically.",
      already: "You are already signed in: ", openSpace: "open my workspace",
      fName: "Full name", fEmail: "Email address", fEmailHint: "We will reply to this address.", fPhone: "Phone", fOrg: "Organisation",
      fWhy: "Why do you need an account?", fWhyHint: "Your department, your role, what you want to do on the platform.", fMsg: "Your message",
      optional: "(optional)", trap: "Leave empty", consent: "I agree that this information is used to reply to me (see ", privacy: "Privacy",
      sendAsk: "Send my request", sendMsg: "Send the message", fill: "Required: ", badEmail: "Invalid email address: for example name@example.com.",
      needConsent: "Tick the box that allows us to use your data to reply to you.", offline: "The server is not responding: try again in a moment.",
      askSent: "Request sent", msgSent: "Message sent", askThanks: "Thank you. The administrator will review your request and send your credentials to the address you gave.",
      msgThanks: "Thank you. We will reply to the address you gave.", back: "Back to home",
      lang: "Language", theme: "Theme", system: "System", light: "Light", dark: "Dark",
      months: ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
    }
  };
  // Les titres proposés par défaut, traduits tant que l''administrateur ne les a pas changés.
  var DEFAULT_TITLES_EN = { "Nos solutions": "Our solutions", "Actualités et annonces": "News and announcements", "Événements publics": "Public events",
    "Nos secteurs d''activité": "Our sectors", "À propos": "About", "Aide": "Help", "Confidentialité": "Privacy" };
  function L(key) { return LANGS[lang][key]; }
  function defTitle(title) { return lang === "en" && DEFAULT_TITLES_EN[title] ? DEFAULT_TITLES_EN[title] : title; }
  function pubDate(iso) {
    var m = /^(\d{4})-(\d{2})-(\d{2})/.exec(iso || "");
    if (!m) { return iso || ""; }
    return lang === "en" ? Number(m[3]) + " " + L("months")[Number(m[2]) - 1] + " " + m[1] : m[3] + "/" + m[2] + "/" + m[1];
  }
  function spParas(text) {
    return String(text || "").split(/\n\s*\n/).map(function (p) { return p.trim(); }).filter(Boolean).map(function (p) {
      return "<p>" + esc(p).replace(/\n/g, "<br>") + "</p>";
    }).join("");
  }
  function spImg(name, cls) {
    return name ? "<img class=\"" + cls + "\" src=\"/api/public/images/" + encodeURIComponent(name) + "\" alt=\"\" loading=\"lazy\" decoding=\"async\">" : "";
  }
  function spLink(url, text) {
    var external = /^https?:/.test(url);
    return "<a href=\"" + esc(url) + "\"" + (external ? " rel=\"noopener\" target=\"_blank\"" : "") + ">" + esc(text) + (external ? "<span class=\"sr-only\">" + L("newTab") + "</span>" : "") + "</a>";
  }
  // Les icônes des solutions, chacune sur sa tuile de couleur (décoratives).
  var SP_ICONS = ["M7 3h7l5 5v13H7zM14 3v5h5M10 13h6M10 17h6", "M4 4h7v7H4zM13 4h7v7h-7zM4 13h7v7H4zM13 13h7v7h-7z",
    "M6 20c0-3.3 2.7-6 6-6s6 2.7 6 6M12 11a3.5 3.5 0 1 0 0-7 3.5 3.5 0 0 0 0 7", "M5 20v-9M11 20V5M17 20v-6M3 20h18",
    "M12 3l8 3v6c0 5-3.5 8-8 9-4.5-1-8-4-8-9V6zM9 12l2 2 4-4", "M13 2 4 14h7l-1 8 9-12h-7z"];
  // Une icône par métier, reconnue d''après son nom (français ou anglais).
  var SECTOR_ICONS = [
    [/educ|ecole|enseign|scol|univers|formation|school|training/, "M2 9l10-5 10 5-10 5zM6 11v5c0 1.7 2.7 3 6 3s6-1.3 6-3v-5M22 9v6"],
    [/sante|medic|hopit|clinique|soin|pharma|health|hospital|care/, "M9 3h6v6h6v6h-6v6H9v-6H3V9h6z"],
    [/commerce|vente|boutique|magasin|retail|shop|trade|sales/, "M5 8h14l-1 13H6zM9 8V6a3 3 0 0 1 6 0v2"],
    [/admin|public|gouvern|mairie|etat|collectiv|government/, "M3 10l9-6 9 6M5 10v8M9 10v8M15 10v8M19 10v8M3 21h18"],
    [/financ|banq|bank|compta|assur|account|insurance|microfin/, "M12 8c4.4 0 8-1.3 8-3s-3.6-3-8-3-8 1.3-8 3 3.6 3 8 3zM4 5v6c0 1.7 3.6 3 8 3s8-1.3 8-3V5M4 11v6c0 1.7 3.6 3 8 3s8-1.3 8-3v-6"],
    [/transport|logist|livraison|fret|delivery|shipping/, "M2 6h11v10H2zM13 9h4l3 3v4h-7M6 19a2 2 0 1 0 0-4 2 2 0 0 0 0 4zM17 19a2 2 0 1 0 0-4 2 2 0 0 0 0 4z"],
    [/agri|elevage|peche|farm|food|aliment/, "M5 21c0-9 5-15 15-16-1 10-7 15-15 16zM5 21l8-8"],
    [/industr|usine|btp|construct|batiment|manufact/, "M3 21V10l6 4V10l6 4V6h6v15zM3 21h18"],
    [/touris|hotel|voyage|travel|hospitality/, "M21 15l-9-4V5a1.5 1.5 0 0 0-3 0v6l-7 4v2l7-2v4l-2 1.5V22l3.5-1 3.5 1v-1.5L12 19v-4l9 2z"],
    [/droit|juridi|justice|avocat|notaire|legal|law/, "M12 3v18M5 21h14M6 7h12M6 7l-3 7a3 3 0 0 0 6 0zM18 7l-3 7a3 3 0 0 0 6 0z"],
    [/informat|numeri|tech|digital|telecom|software/, "M3 4h18v12H3zM8 20h8M12 16v4"],
    [/associa|ong|humanit|social|ngo|nonprofit|communaut/, "M9 11a4 4 0 1 0 0-8 4 4 0 0 0 0 8zM2 21c0-3.9 3.1-7 7-7s7 3.1 7 7M16 3.5a4 4 0 0 1 0 7.5M18 14.5c2.4.8 4 3.1 4 6.5"],
    [/immobil|logement|real estate|housing/, "M3 11 12 4l9 7M5 10v10h14V10M10 20v-6h4v6"],
    [/energ|electri|mine|petrol|power/, "M13 2 4 14h7l-1 8 9-12h-7z"],
    [/rh|ressources humaines|emploi|recrut|human|hr\b/, "M16 7a4 4 0 1 1-8 0 4 4 0 0 1 8 0zM4 21c0-4.4 3.6-8 8-8s8 3.6 8 8"],
    [/art|cultur|media|communic|evenement|event/, "M4 4h16v12H8l-4 4zM8 9h8M8 12h5"]
  ];
  var SECTOR_DEFAULT = "M3 7h18v13H3zM8 7V4h8v3M3 12h18";
  function sectorIcon(name, i) {
    var key = String(name || "").toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "");
    var hit = SECTOR_ICONS.filter(function (s) { return s[0].test(key); })[0];
    return "<span class=\"sp-ic sp-ic-" + (i % 6) + "\" aria-hidden=\"true\"><svg viewBox=\"0 0 24 24\" focusable=\"false\"><path d=\"" + (hit ? hit[1] : SECTOR_DEFAULT) + "\"/></svg></span>";
  }
  function spIcon(i) {
    return "<span class=\"sp-ic sp-ic-" + (i % 6) + "\" aria-hidden=\"true\"><svg viewBox=\"0 0 24 24\" focusable=\"false\"><path d=\"" + SP_ICONS[i % 6] + "\"/></svg></span>";
  }
  /* Des captures animées de l''application (HTML et CSS, décoratives) :
     dans le bandeau sans image, un dossier qu''on remplit, qui se calcule,
     part en validation et revient validé ; sur chaque solution, une
     mini-capture choisie d''après son titre. Figées si l''utilisateur préfère
     moins d''animations. */
  function spHeroMock() {
    return "<div class=\"sp-mock\" aria-hidden=\"true\"><div class=\"mk-win\">"
      + "<div class=\"mk-bar\"><i></i><i></i><i></i><span class=\"mk-url\">axpl · Facture</span></div>"
      + "<div class=\"mk-body\"><div class=\"mk-side\"><b></b><b></b><b></b><b></b><b></b></div><div class=\"mk-main\">"
      + "<div class=\"mk-head\"><span class=\"mk-id\">FAC-2026-014</span><span class=\"mk-roll\"><span class=\"mk-rail\">"
      + "<span class=\"mk-st mk-draft\">Brouillon</span><span class=\"mk-st mk-sent\">Soumis</span><span class=\"mk-st mk-ok\">Validé</span></span></span></div>"
      + "<div class=\"mk-steps\"><i></i><i></i><i></i><i></i></div>"
      + "<div class=\"mk-f\"><span class=\"mk-l\">Client</span><span class=\"mk-in\"><span class=\"mk-t mk-t1\">Rakoto SARL</span></span></div>"
      + "<div class=\"mk-f\"><span class=\"mk-l\">Montant HT</span><span class=\"mk-in\"><span class=\"mk-t mk-t2\">1 250 000 Ar</span></span></div>"
      + "<div class=\"mk-f\"><span class=\"mk-l\">Total TTC</span><span class=\"mk-in mk-calc\"><span class=\"mk-t mk-t3\">1 500 000 Ar</span></span></div>"
      + "<span class=\"mk-btn\">Soumettre</span></div></div></div>"
      + "<div class=\"mk-float mk-chart\"><span class=\"mk-cap\">Dossiers du mois</span><span class=\"mk-bars\"><i></i><i></i><i></i><i></i><i></i><i></i></span></div>"
      + "<div class=\"mk-float mk-toast\"><span class=\"mk-check\"><svg viewBox=\"0 0 24 24\" focusable=\"false\"><path d=\"M5 12l5 5 9-10\"/></svg></span>Dossier validé</div></div>";
  }
  var SP_SHOTS = [
    [/team|equipe|collabor|validation|approb/, "<span class=\"ms-team\"><span class=\"ms-av a1\">R</span><span class=\"ms-line\"><i></i></span><span class=\"ms-av a2\">H</span><span class=\"ms-line l2\"><i></i></span><span class=\"ms-av a3\">L</span>"
      + "<span class=\"ms-ok\"><svg viewBox=\"0 0 24 24\" focusable=\"false\"><path d=\"M5 12l5 5 9-10\"/></svg></span></span>"],
    [/statist|indicat|chiffre|tableau de bord|dashboard|report|kpi/, "<span class=\"ms-chart\"><span class=\"ms-tiles\"><b></b><b></b><b></b></span><span class=\"ms-cols\"><i></i><i></i><i></i><i></i><i></i><i></i><i></i></span>"
      + "<svg class=\"ms-trend\" viewBox=\"0 0 100 40\" preserveAspectRatio=\"none\" focusable=\"false\"><path pathLength=\"100\" d=\"M0 34 L16 28 L32 30 L48 18 L64 22 L80 10 L100 6\"/></svg></span>"],
    [/document|factur|devis|formulaire|dossier|invoice|form/, "<span class=\"ms-doc\"><span class=\"ms-sheet\"><b class=\"w1\"></b><b class=\"w2\"></b><span class=\"ms-rows\"><i></i><i></i><i></i></span><b class=\"w3\"></b></span>"
      + "<span class=\"ms-stamp\"><svg viewBox=\"0 0 24 24\" focusable=\"false\"><path d=\"M5 12l5 5 9-10\"/></svg></span></span>"],
    [/applica|metier|processus|activit|studio|business|process/, "<span class=\"ms-app\"><span class=\"ms-pal\"><i></i><i></i><i></i></span><span class=\"ms-canvas\"><b></b><b></b><b class=\"ms-drop\"></b></span><i class=\"ms-drag\"></i></span>"]
  ];
  function spShot(s, i) {
    var key = (String(s.title || "") + " " + String(s.text || "")).toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "");
    var title = String(s.title || "").toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "");
    var hit = SP_SHOTS.filter(function (x) { return x[0].test(title); })[0] || SP_SHOTS.filter(function (x) { return x[0].test(key); })[0];
    return hit ? "<span class=\"sp-shot sp-shot-" + (i % 6) + "\" aria-hidden=\"true\">" + hit[1] + "</span>" : spIcon(i);
  }
  // Le grand titre : ses derniers mots en dégradé (3 mots au moins).
  function spTitle(t) {
    // En anglais, la phrase entière d''abord traduite (coupée, elle ne le serait plus).
    if (lang === "en" && !I18N) { return esc(t); }
    t = tr(String(t || ""));
    var w = t.split(" ");
    if (w.length < 3) { return esc(t); }
    var n = w.length > 5 ? 3 : 2;
    return esc(w.slice(0, -n).join(" ")) + " <span class=\"sp-grad\">" + esc(w.slice(-n).join(" ")) + "</span>";
  }
  // Les cartes apparaissent en glissant quand elles arrivent à l''écran.
  function spReveal(root) {
    var items = root.querySelectorAll(".sp-card, .sp-events li, .sp-chips li, .sp-h");
    if (!("IntersectionObserver" in window) || matchMedia("(prefers-reduced-motion: reduce)").matches) { return; }
    var io = new IntersectionObserver(function (list) {
      list.forEach(function (e) { if (e.isIntersecting) { e.target.classList.add("rv-in"); io.unobserve(e.target); } });
    }, { rootMargin: "0px 0px -40px 0px" });
    items.forEach(function (el, i) { el.classList.add("rv"); el.style.setProperty("--rv-d", (i % 6) * 70 + "ms"); io.observe(el); });
  }
  // Les blocs de la page ; h : le niveau du grand titre (1 sur la page, 3 dans l''aperçu).
  function siteBlocks(d, k, h) {
    var hs = "h" + Math.min(h + 1, 6), hc = "h" + Math.min(h + 2, 6);
    var has = function (type) { return d.blocks.some(function (b) { return b.type === type; }); };
    var account = d.signedIn ? "<a class=\"primary linkbtn\" href=\"/espace\">" + L("space") + "</a>"
      : "<a class=\"primary linkbtn\" href=\"/demande-de-compte\">" + L("ask") + "</a><a class=\"ghost linkbtn\" href=\"/connexion\">" + L("login") + "</a>";
    return d.blocks.map(function (b) {
      var id = k + "-" + b.type, head = "<" + hs + " id=\"" + id + "\" class=\"sp-h\">" + esc(defTitle(b.title)) + "</" + hs + ">";
      if (b.type === "hero") {
        return "<section class=\"sp-hero\" aria-labelledby=\"" + id + "\" data-block=\"hero\"><div class=\"sp-beam\" aria-hidden=\"true\"></div><div class=\"sp-in sp-hero-in" + (b.image ? " with-image" : " with-mock") + "\"><div class=\"sp-hero-text\">"
          + (b.eyebrow ? "<p class=\"sp-eyebrow\">" + esc(b.eyebrow) + "</p>" : "")
          + "<h" + h + " id=\"" + id + "\" class=\"sp-title\">" + spTitle(b.title) + "</h" + h + ">"
          + (b.text ? "<p class=\"sp-lead\">" + esc(b.text) + "</p>" : "")
          + "<div class=\"sp-actions\">" + (has("solutions") ? "<a class=\"primary linkbtn\" href=\"#solutions\">" + L("discover") + "</a>" : "")
          + (d.signedIn ? "<a class=\"ghost linkbtn\" href=\"/espace\">" + L("space") + "</a>" : "<a class=\"ghost linkbtn\" href=\"/demande-de-compte\">" + L("ask") + "</a>") + "</div></div>"
          + (b.image ? spImg(b.image, "sp-hero-img") : spHeroMock()) + "</div></section>";
      }
      if (b.type === "solutions") {
        if (!b.items.length) { return ""; }
        return "<section class=\"sp-sec\" id=\"" + (h === 1 ? "solutions" : id + "-s") + "\" aria-labelledby=\"" + id + "\" data-block=\"solutions\"><div class=\"sp-in\">" + head
          + "<ul class=\"sp-grid\">" + b.items.map(function (s, i) {
            return "<li class=\"sp-card sp-sol\">" + spShot(s, i) + "<" + hc + ">" + esc(s.title) + "</" + hc + ">" + (s.text ? "<p>" + esc(s.text) + "</p>" : "") + "</li>";
          }).join("") + "</ul></div></section>";
      }
      if (b.type === "news") {
        return "<section class=\"sp-sec sp-alt\" id=\"" + (h === 1 ? "actualites" : id + "-s") + "\" aria-labelledby=\"" + id + "\" data-block=\"news\"><div class=\"sp-in\">" + head
          + (b.items.length ? "<ul class=\"sp-grid sp-news\">" + b.items.map(function (n) {
            var meta = [n.author ? L("by") + esc(n.author) : "", n.date ? esc(pubDate(n.date)) : ""].filter(Boolean).join(" · ");
            return "<li class=\"sp-card sp-" + esc(n.kind) + "\">" + spImg(n.image, "sp-news-img")
              + "<span class=\"sp-badge\">" + (n.kind === "annonce" ? L("announce") : L("article")) + "</span>"
              + "<" + hc + ">" + esc(n.title) + "</" + hc + ">" + spParas(n.text)
              + (n.link ? "<p>" + spLink(n.link, L("more")) + "</p>" : "")
              + (meta ? "<p class=\"sp-meta\">" + meta + "</p>" : "") + "</li>";
          }).join("") + "</ul>" : "<p class=\"sp-empty\">" + L("noNews") + "</p>") + "</div></section>";
      }
      if (b.type === "events") {
        if (!b.items.length) { return ""; }
        return "<section class=\"sp-sec\" id=\"" + (h === 1 ? "evenements" : id + "-s") + "\" aria-labelledby=\"" + id + "\" data-block=\"events\"><div class=\"sp-in\">" + head
          + "<ul class=\"sp-events\">" + b.items.map(function (e) {
            var p = (e.day || "").split("-");
            return "<li class=\"pevent\"><span class=\"pday\" aria-hidden=\"true\"><span class=\"n\">" + esc(String(Number(p[2]))) + "</span>" + esc(L("months")[Number(p[1]) - 1] || "") + "</span>"
              + "<div><" + hc + ">" + esc(e.title) + "</" + hc + "><p class=\"sp-meta\">" + esc(pubDate(e.day)) + (e.time ? L("at") + esc(e.time) : "") + (e.place ? " · " + esc(e.place) : "") + "</p>"
              + (e.text ? "<p>" + esc(e.text) + "</p>" : "") + "</div></li>";
          }).join("") + "</ul></div></section>";
      }
      if (b.type === "sectors") {
        if (!b.items.length) { return ""; }
        return "<section class=\"sp-sec sp-alt sp-sectors\" aria-labelledby=\"" + id + "\" data-block=\"sectors\"><div class=\"sp-in\">" + head
          + "<ul class=\"sp-chips\">" + b.items.map(function (s, i) { return "<li>" + sectorIcon(s, i) + "<span>" + esc(s) + "</span></li>"; }).join("") + "</ul></div></section>";
      }
      if (b.type === "cta") {
        return "<section class=\"sp-cta\" aria-labelledby=\"" + id + "\" data-block=\"cta\"><div class=\"sp-in\"><" + hs + " id=\"" + id + "\" class=\"sp-h\">" + esc(b.title || "") + "</" + hs + ">"
          + (b.text ? "<p>" + esc(b.text) + "</p>" : "") + "<div class=\"sp-actions\">" + account + "</div></div></section>";
      }
      return "";
    }).join("");
  }
  function siteFooter(d) {
    var c = d.contact || {}, info = [];
    if (c.email) { info.push("<a href=\"mailto:" + esc(c.email) + "\">" + esc(c.email) + "</a>"); }
    if (c.phone) { info.push("<a href=\"tel:" + esc(c.phone.replace(/[^\d+]/g, "")) + "\">" + esc(c.phone) + "</a>"); }
    if (c.address) { info.push(esc(c.address)); }
    if (c.hours) { info.push(esc(c.hours)); }
    return "<footer class=\"sp-foot\"><div class=\"sp-in\"><nav aria-label=\"" + L("info") + "\"><ul class=\"sp-foot-links\">"
      + [["/a-propos", defTitle(d.pages.about.title)], ["/contact", L("contact")], ["/aide", defTitle(d.pages.help.title)], ["/confidentialite", defTitle(d.pages.privacy.title)]].map(function (l) {
        return "<li><a href=\"" + l[0] + "\">" + esc(l[1]) + "</a></li>";
      }).join("") + "</ul></nav>"
      + (info.length ? "<p class=\"sp-foot-info\">" + info.join(" · ") + "</p>" : "")
      + "<p class=\"sp-copy\">© " + new Date().getFullYear() + " " + esc(d.name) + "</p></div></footer>";
  }
  // L''en-tête d''une page publique : navigation, langue, thème, connexion.
  function showPublicChrome(onPublic) {
    var anonymous = authOn && !me;
    document.body.classList.toggle("is-public", !!onPublic);
    // L''espace de travail (barre latérale) : connecté, hors des pages publiques.
    document.body.classList.toggle("is-app", !onPublic && !anonymous);
    $("cmdkOpen").hidden = !!onPublic || anonymous;
    document.documentElement.lang = lang;
    $("mainNav").hidden = anonymous;
    $("publicNav").hidden = !anonymous;
    $("navLogin").hidden = !anonymous;
    chromeLabels();
  }
  // Les libellés de l''en-tête, dans la langue choisie.
  function chromeLabels() {
    var dict = LANGS[lang];
    $("publicNav").setAttribute("aria-label", dict.publicNav);
    $("navSolutions").textContent = dict.solutions;
    $("navNews").textContent = dict.news;
    $("navContact").textContent = dict.contact;
    $("navLogin").textContent = dict.login;
    $("langLabel").textContent = dict.lang;
    $("themeLabel").textContent = dict.theme;
    ["system", "light", "dark"].forEach(function (v) { $("theme").querySelector("option[value=\"" + v + "\"]").textContent = dict[v]; });
    $("lang").value = lang;
  }
  $("lang").value = lang;
  $("lang").addEventListener("change", function (e) { setLanguage(e.target.value); });
  function requestForm(kind) {
    var account = kind === "compte";
    var f = function (id, label, type, auto, hint, optional) {
      return "<div class=\"fld\"><label for=\"" + id + "\">" + label + (optional ? " <span class=\"opt\">" + L("optional") + "</span>" : "") + "</label>"
        + (hint ? "<p class=\"hint\" id=\"" + id + "Hint\">" + hint + "</p>" : "")
        + (type === "textarea" ? "<textarea class=\"in\" id=\"" + id + "\" rows=\"5\" maxlength=\"3000\"" + (hint ? " aria-describedby=\"" + id + "Hint\"" : "") + "></textarea>"
          : "<input class=\"in\" id=\"" + id + "\" type=\"" + type + "\" autocomplete=\"" + auto + "\" maxlength=\"" + (type === "tel" ? 40 : 200) + "\"" + (hint ? " aria-describedby=\"" + id + "Hint\"" : "") + ">")
        + "</div>";
    };
    return "<form id=\"rqForm\" class=\"card sp-form\" novalidate data-kind=\"" + kind + "\">"
      + "<p class=\"auth-err\" id=\"rqError\" role=\"alert\" tabindex=\"-1\" hidden></p>"
      + f("rqName", L("fName"), "text", "name") + f("rqEmail", L("fEmail"), "email", "email", L("fEmailHint"))
      + f("rqPhone", L("fPhone"), "tel", "tel", "", true) + f("rqOrg", L("fOrg"), "text", "organization", "", true)
      + f("rqMessage", account ? L("fWhy") : L("fMsg"), "textarea", "", account ? L("fWhyHint") : "")
      + "<div class=\"hp\" aria-hidden=\"true\"><label for=\"rqWebsite\">" + L("trap") + "</label><input id=\"rqWebsite\" type=\"text\" tabindex=\"-1\" autocomplete=\"off\"></div>"
      + "<label class=\"check sp-consent\"><input type=\"checkbox\" id=\"rqConsent\"> <span>" + L("consent") + "<a href=\"/confidentialite\">" + L("privacy") + "</a>).</span></label>"
      + "<button type=\"submit\" class=\"primary\" id=\"rqSubmit\">" + (account ? L("sendAsk") : L("sendMsg")) + "</button></form>";
  }
  function bindRequestForm() {
    var form = $("rqForm");
    if (!form) { return; }
    form.addEventListener("submit", function (e) {
      e.preventDefault();
      var kind = form.getAttribute("data-kind");
      var fail = function (text, id) {
        $("rqError").textContent = text;
        $("rqError").hidden = false;
        if (id) { $(id).setAttribute("aria-invalid", "true"); $(id).focus(); } else { $("rqError").focus(); }
      };
      form.querySelectorAll("[aria-invalid]").forEach(function (el) { el.removeAttribute("aria-invalid"); });
      var need = [["rqName", L("fName")], ["rqEmail", L("fEmail")], ["rqMessage", kind === "compte" ? L("fWhy") : L("fMsg")]];
      for (var i = 0; i < need.length; i++) {
        if (!$(need[i][0]).value.trim()) { return fail(L("fill") + need[i][1] + (lang === "fr" ? "." : ""), need[i][0]); }
      }
      if (!/^[^\s@<>",;]+@[^\s@<>",;]+\.[^\s@<>",;]+$/.test($("rqEmail").value.trim())) { return fail(L("badEmail"), "rqEmail"); }
      if (!$("rqConsent").checked) { return fail(L("needConsent"), "rqConsent"); }
      $("rqSubmit").disabled = true;
      post("/api/public/contact", { kind: kind, name: $("rqName").value, email: $("rqEmail").value.trim(), phone: $("rqPhone").value,
        organisation: $("rqOrg").value, message: $("rqMessage").value, consent: true, website: $("rqWebsite").value }).then(function (r) {
        $("rqSubmit").disabled = false;
        if (r.offline) { return fail(L("offline")); }
        if (r.error) { return fail(r.error); }
        form.outerHTML = "<div class=\"card sp-done\" id=\"rqDone\" role=\"status\" tabindex=\"-1\"><h2>" + (kind === "compte" ? L("askSent") : L("msgSent")) + "</h2>"
          + "<p>" + (kind === "compte" ? L("askThanks") : L("msgThanks")) + "</p><a class=\"ghost linkbtn\" href=\"/\">" + L("back") + "</a></div>";
        $("rqDone").focus();
      });
    });
  }
  var pubLast = null;
  function loadPublic(path) {
    hideViews();
    showPublicChrome(true);
    setNav("");
    var v = $("publicView");
    v.hidden = false;
    v.innerHTML = "<div class=\"sp-in\"><p class=\"sub\">" + L("loading") + "</p></div>";
    get("/api/public").then(function (d) {
      if (d.offline) { return; }
      if (d.error) { v.innerHTML = "<div class=\"sp-in\"><p class=\"sub\">" + esc(d.error) + "</p></div>"; return; }
      pubLast = { path: path, d: d };
      renderPublic(path, d);
    });
  }
  function renderPublic(path, d) {
    var v = $("publicView");
      var edit = d.canEdit ? "<div class=\"sp-in sp-editbar\"><a class=\"ghost linkbtn small\" id=\"editSite\" href=\"/site/modifier\">" + L("edit") + "</a></div>" : "";
      var page = function (title, body) {
        document.title = title + " — " + d.name;
        v.setAttribute("aria-label", title);
        return "<div class=\"sp-in sp-page\"><p class=\"crumb\"><a href=\"/\">" + L("home") + "</a> <span aria-hidden=\"true\">/</span> <span>" + esc(title) + "</span></p><h1>" + esc(title) + "</h1>" + body + "</div>";
      };
      var body;
      if (path === "") {
        document.title = d.name;
        v.setAttribute("aria-label", L("home"));
        body = siteBlocks(d, "sp", 1);
      } else if (PUBLIC_PAGES[path]) {
        var p = d.pages[PUBLIC_PAGES[path]];
        body = page(defTitle(p.title), "<div class=\"sp-prose\">" + spParas(p.text) + "</div>");
      } else if (path === "/contact") {
        var c = d.contact || {}, rows = [];
        if (c.email) { rows.push([L("email"), "<a href=\"mailto:" + esc(c.email) + "\">" + esc(c.email) + "</a>"]); }
        if (c.phone) { rows.push([L("phone"), esc(c.phone)]); }
        if (c.address) { rows.push([L("address"), esc(c.address)]); }
        if (c.hours) { rows.push([L("hours"), esc(c.hours)]); }
        body = page(L("contactTitle"), "<p class=\"sp-lead\">" + L("contactIntro") + "<a href=\"/demande-de-compte\">" + L("ask") + "</a>.</p>"
          + "<div class=\"sp-two\">" + requestForm("contact")
          + (rows.length ? "<dl class=\"card sp-coords\">" + rows.map(function (r) { return "<dt>" + r[0] + "</dt><dd>" + r[1] + "</dd>"; }).join("") + "</dl>" : "") + "</div>");
      } else {
        body = page(L("ask"), "<p class=\"sp-lead\">" + (d.signedIn ? L("already") + "<a href=\"/espace\">" + L("openSpace") + "</a>." : L("askIntro")) + "</p>"
          + (d.signedIn ? "" : requestForm("compte")));
      }
      v.innerHTML = edit + body + siteFooter(d);
      spReveal(v);
      bindRequestForm();
  }
  /* Après un changement de langue : l''en-tête, et la page publique refaite
     depuis ses données (sans les redemander), en gardant ce qui était saisi. */
  function languageChanged() {
    chromeLabels();
    var v = $("publicView");
    if (pubLast && !v.hidden) {
      var typed = {};
      v.querySelectorAll("input[id],textarea[id],select[id]").forEach(function (el) {
        typed[el.id] = el.type === "checkbox" ? el.checked : el.value;
      });
      var focused = document.activeElement && v.contains(document.activeElement) ? document.activeElement.id : null;
      var y = window.scrollY;
      renderPublic(pubLast.path, pubLast.d);
      Object.keys(typed).forEach(function (id) {
        var el = $(id);
        if (!el) { return; }
        if (el.type === "checkbox") { el.checked = typed[id]; } else { el.value = typed[id]; }
      });
      v.querySelectorAll(".rv").forEach(function (el) { el.classList.add("rv-in"); });
      if (focused && $(focused)) { $(focused).focus({ preventScroll: true }); }
      window.scrollTo(0, y);
    }
  }

  // L''éditeur de la page publique (administrateur de la plateforme).
  var SP_KINDS = {
    solutions: { title: "Nos solutions", one: "une solution", fields: [["title", "Titre", "text", 80], ["text", "Texte", "textarea", 300]] },
    news: { title: "Actualités et annonces", one: "une actualité", fields: [["kind", "Genre", "select", [["actualite", "Actualité"], ["annonce", "Annonce officielle"]]], ["title", "Titre", "text", 120],
      ["from", "Publiée du", "date"], ["until", "au", "date"], ["link", "Lien : vidéo, article (https://…)", "text", 500], ["text", "Texte", "textarea", 2000], ["image", "Image", "image"]] },
    events: { title: "Événements publics", one: "un événement", fields: [["title", "Titre", "text", 120], ["day", "Date", "date"], ["time", "Heure", "time"], ["place", "Lieu", "text", 120],
      ["from", "Annoncé à partir du", "date"], ["text", "Description", "textarea", 2000]] }
  };
  var sp = null;
  function spImageField(id, name, at) {
    return "<div class=\"ed-fld wide\"><label for=\"" + id + "\">Image <span class=\"opt\">(PNG, JPEG ou WebP, 500 Ko au plus)</span></label>"
      + (name ? "<div class=\"sp-thumb\">" + spImg(name, "sp-thumb-img") + "<button type=\"button\" class=\"ghost small\" data-spimgdrop" + at + ">Retirer l’image</button></div>" : "")
      + "<input class=\"in\" type=\"file\" id=\"" + id + "\" accept=\"image/png,image/jpeg,image/webp\" data-spimg" + at + "></div>";
  }
  function spInput(id, label, value, type, max, at) {
    var ctl = type === "textarea" ? "<textarea class=\"in\" rows=\"" + (max > 2000 ? 8 : 3) + "\" id=\"" + id + "\" maxlength=\"" + max + "\"" + at + ">" + esc(value || "") + "</textarea>"
      : "<input class=\"in\" type=\"" + type + "\" id=\"" + id + "\"" + (max ? " maxlength=\"" + max + "\" autocomplete=\"off\"" : "") + at + " value=\"" + esc(value || "") + "\">";
    return "<div class=\"ed-fld" + (type === "textarea" ? " wide" : "") + "\"><label for=\"" + id + "\">" + esc(label) + "</label>" + ctl + "</div>";
  }
  function spCard(key, title, inner) {
    return "<section class=\"card ed-card\" aria-labelledby=\"sp-h-" + key + "\"><header><h2 id=\"sp-h-" + key + "\">" + esc(title) + "</h2></header><div class=\"ed-body ed-wide\">" + inner + "</div></section>";
  }
  function spItems(kind) {
    var k = SP_KINDS[kind];
    return spCard(kind, k.title, sp.config[kind].map(function (item, i) {
      return "<fieldset class=\"pe-item\"><legend>" + esc(cap(k.one.replace(/^une? /, ""))) + " " + (i + 1) + "</legend><div class=\"ed-mgrid\">"
        + k.fields.map(function (f) {
          var id = "sp-" + kind + "-" + i + "-" + f[0], at = " data-skind=\"" + kind + "\" data-i=\"" + i + "\" data-f=\"" + f[0] + "\"";
          if (f[2] === "image") { return spImageField(id, item.image, at); }
          if (f[2] === "select") {
            return "<div class=\"ed-fld\"><label for=\"" + id + "\">" + esc(f[1]) + "</label><select class=\"in\" id=\"" + id + "\"" + at + ">" + opts(f[3], item[f[0]] || f[3][0][0]) + "</select></div>";
          }
          return spInput(id, f[1], item[f[0]], f[2], f[3], at);
        }).join("") + "</div><button type=\"button\" class=\"ghost small\" data-spdrop=\"" + kind + "\" data-i=\"" + i + "\">Retirer</button></fieldset>";
    }).join("") + "<button type=\"button\" class=\"ghost small\" data-spadd=\"" + kind + "\">+ Ajouter " + esc(k.one) + "</button>");
  }
  function spRender(focusId) {
    var c = sp.config, types = {};
    sp.blockTypes.forEach(function (t) { types[t.type] = t; });
    var at = function (path) { return " data-sp=\"" + path + "\""; };
    $("spBody").innerHTML = spCard("general", "Général", spInput("sp-name", "Nom de la plateforme", c.name, "text", 60, at("name")))
      + spCard("blocks", "Rubriques de la page", "<p class=\"hint\">Activez et ordonnez les rubriques. Le pied de page (À propos, Contact, Aide, Confidentialité) est toujours affiché.</p><ol class=\"pe-blocks\">"
        + c.blocks.map(function (b, i) {
          var t = types[b.type] || { title: b.type, description: "" };
          return "<li class=\"pe-block\"><div class=\"pe-bhead\"><label class=\"check\"><input type=\"checkbox\" data-sblock=\"" + i + "\" id=\"sp-active-" + i + "\"" + (b.active ? " checked" : "") + ">" + esc(t.title) + "</label>"
            + "<span class=\"pe-bmove\"><button type=\"button\" class=\"ghost small\" data-smove=\"-1\" data-i=\"" + i + "\"" + (i ? "" : " disabled") + " aria-label=\"Monter la rubrique " + esc(t.title) + "\">↑</button>"
            + "<button type=\"button\" class=\"ghost small\" data-smove=\"1\" data-i=\"" + i + "\"" + (i < c.blocks.length - 1 ? "" : " disabled") + " aria-label=\"Descendre la rubrique " + esc(t.title) + "\">↓</button></span></div>"
            + "<p class=\"hint\">" + esc(t.description) + "</p>"
            + (b.type === "hero" || b.type === "cta" ? "" : spInput("sp-btitle-" + i, "Titre affiché", b.title, "text", 60, " data-sbtitle=\"" + i + "\""))
            + "</li>";
        }).join("") + "</ol>")
      + spCard("hero", "Présentation (bandeau du haut)", "<div class=\"ed-mgrid two\">" + spInput("sp-hero-eyebrow", "Accroche", c.hero.eyebrow, "text", 80, at("hero.eyebrow"))
        + spInput("sp-hero-title", "Titre", c.hero.title, "text", 120, at("hero.title")) + spInput("sp-hero-text", "Texte", c.hero.text, "textarea", 600, at("hero.text"))
        + spImageField("sp-hero-image", c.hero.image, " data-sp=\"hero.image\"") + "</div>")
      + spItems("solutions") + spItems("news") + spItems("events")
      + spCard("sectors", "Nos secteurs d’activité", "<div class=\"ed-fld wide\"><label for=\"sp-sectors\">Un secteur par ligne</label><textarea class=\"in\" rows=\"6\" id=\"sp-sectors\" data-splines=\"sectors\">" + esc(c.sectors.join("\n")) + "</textarea></div>")
      + spCard("cta", "Appel à l’action", "<div class=\"ed-mgrid\">" + spInput("sp-cta-title", "Titre", c.cta.title, "text", 120, at("cta.title")) + spInput("sp-cta-text", "Texte", c.cta.text, "textarea", 400, at("cta.text")) + "</div>")
      + spCard("contact", "Coordonnées (page Contact et pied de page)", "<div class=\"ed-mgrid\">" + spInput("sp-contact-email", "Adresse e-mail", c.contact.email, "email", 200, at("contact.email"))
        + spInput("sp-contact-phone", "Téléphone", c.contact.phone, "tel", 40, at("contact.phone")) + spInput("sp-contact-address", "Adresse", c.contact.address, "text", 300, at("contact.address"))
        + spInput("sp-contact-hours", "Horaires", c.contact.hours, "text", 200, at("contact.hours")) + "</div>")
      + [["about", "Page « À propos »"], ["help", "Page « Aide »"], ["privacy", "Page « Confidentialité »"]].map(function (p) {
        return spCard("page-" + p[0], p[1], "<div class=\"ed-mgrid\">" + spInput("sp-page-" + p[0] + "-title", "Titre", c.pages[p[0]].title, "text", 80, at("pages." + p[0] + ".title"))
          + spInput("sp-page-" + p[0] + "-text", "Texte (une ligne vide sépare les paragraphes)", c.pages[p[0]].text, "textarea", 10000, at("pages." + p[0] + ".text")) + "</div>"
          + (p[0] === "privacy" ? "<p class=\"hint\">Texte juridique : à faire valider avant publication.</p>" : ""));
      }).join("");
    if (focusId && $(focusId)) { $(focusId).focus(); }
  }
  function spPath(path, value) {
    var parts = path.split("."), o = sp.config;
    for (var i = 0; i < parts.length - 1; i++) { o = o[parts[i]]; }
    if (arguments.length > 1) { o[parts[parts.length - 1]] = value; }
    return o[parts[parts.length - 1]];
  }
  function spStatus(d) {
    $("spSub").textContent = (d.publishedAt ? "Publiée le " + frDateTime(d.publishedAt) + (d.publishedBy ? " par " + d.publishedBy : "") + "." : "Jamais publiée : les visiteurs voient la page par défaut.")
      + (d.unpublished ? " Des modifications ne sont pas encore publiées." : "");
  }
  function spError(text) {
    var box = $("spErrors");
    box.hidden = !text;
    box.textContent = text || "";
    if (text) { box.focus(); }
  }
  function spSave() {
    return post("/api/public-site/draft", sp.config).then(function (r) {
      if (r.offline) { return false; }
      if (r.error) { spError(r.error); return false; }
      spError("");
      sp.config = r.draft;
      spStatus(r);
      return true;
    });
  }
  function loadSiteEditor() {
    hideViews();
    setNav("");
    var v = $("siteEditView");
    v.hidden = false;
    document.title = "Modifier la page publique — AXΨL";
    if (!(me ? me.platformAdmin : !authOn)) {
      v.innerHTML = "<div class=\"empty\"><h1>Modifier la page publique</h1><p>Réservé aux administrateurs de la plateforme (organisation principale).</p><a class=\"ghost linkbtn\" href=\"/\">Voir la page publique</a></div>";
      return;
    }
    v.innerHTML = "<div class=\"crumb\"><a href=\"/\">Page publique</a> <span aria-hidden=\"true\">/</span> <span>Modifier</span></div>"
      + "<div class=\"head\"><div class=\"grow head-title\"><h1>Modifier la page publique</h1><p class=\"sub\" id=\"spSub\">Chargement…</p></div>"
      + "<div class=\"pe-actions\"><button type=\"button\" class=\"ghost\" id=\"spSave\">Enregistrer le brouillon</button><button type=\"button\" class=\"primary\" id=\"spPublish\">Publier</button></div></div>"
      + "<p class=\"hint\">Tout ce qui est écrit ici est visible par n’importe qui, sans compte : n’y mettez rien d’interne.</p>"
      + "<div class=\"err-summary\" id=\"spErrors\" role=\"alert\" tabindex=\"-1\" hidden></div>"
      + "<form id=\"spForm\" class=\"ed-fields\" novalidate><div id=\"spBody\" class=\"ed-fields\"></div></form>"
      + "<section class=\"card ed-card pe-preview\" aria-labelledby=\"sp-h-preview\"><header><h2 id=\"sp-h-preview\">Aperçu avant publication</h2></header><div class=\"ed-body ed-wide\">"
      + "<button type=\"button\" class=\"ghost\" id=\"spPreviewGo\">Voir l’aperçu</button><div id=\"spPreview\" class=\"sp-preview\" aria-live=\"polite\"></div></div></section>";
    get("/api/public-site/draft").then(function (d) {
      if (d.offline) { return; }
      if (d.error) { $("spSub").textContent = d.error; return; }
      sp = { config: d.draft, blockTypes: d.blockTypes };
      spStatus(d);
      spRender();
    });
  }
  document.addEventListener("input", function (e) {
    if (!sp || !e.target.closest("#spForm")) { return; }
    var el = e.target;
    if (el.hasAttribute("data-skind") && el.type !== "file") { sp.config[el.getAttribute("data-skind")][Number(el.getAttribute("data-i"))][el.getAttribute("data-f")] = el.value; }
    else if (el.hasAttribute("data-sp") && el.type !== "file") { spPath(el.getAttribute("data-sp"), el.value); }
    else if (el.hasAttribute("data-splines")) { sp.config.sectors = el.value.split("\n").map(function (s) { return s.trim(); }).filter(Boolean); }
    else if (el.hasAttribute("data-sbtitle")) { sp.config.blocks[Number(el.getAttribute("data-sbtitle"))].title = el.value; }
  });
  document.addEventListener("change", function (e) {
    if (!sp || !e.target.closest("#spForm")) { return; }
    var el = e.target;
    if (el.tagName === "SELECT" && el.hasAttribute("data-skind")) { sp.config[el.getAttribute("data-skind")][Number(el.getAttribute("data-i"))][el.getAttribute("data-f")] = el.value; }
    else if (el.hasAttribute("data-sblock")) { sp.config.blocks[Number(el.getAttribute("data-sblock"))].active = el.checked; }
    else if (el.hasAttribute("data-spimg") && el.files && el.files[0]) {
      var file = el.files[0], reader = new FileReader();
      if (file.size > 500 * 1024) { spError("Image trop lourde : 500 Ko au plus."); el.value = ""; return; }
      reader.onload = function () {
        post("/api/public-site/images", { data: reader.result }).then(function (r) {
          if (r.offline) { return; }
          if (r.error) { spError(r.error); el.value = ""; return; }
          spError("");
          if (el.hasAttribute("data-skind")) { sp.config.news[Number(el.getAttribute("data-i"))].image = r.image; } else { spPath("hero.image", r.image); }
          spRender(el.id);
        });
      };
      reader.readAsDataURL(file);
    }
  });
  document.addEventListener("click", function (e) {
    if (!sp || !e.target.closest) { return; }
    var t = e.target;
    var add = t.closest("[data-spadd]"), drop = t.closest("[data-spdrop]"), move = t.closest("[data-smove]"), imgDrop = t.closest("[data-spimgdrop]");
    if (add) {
      var kind = add.getAttribute("data-spadd"), item = {};
      SP_KINDS[kind].fields.forEach(function (f) { item[f[0]] = f[2] === "select" ? f[3][0][0] : (f[2] === "image" ? null : ""); });
      sp.config[kind].push(item);
      spRender("sp-" + kind + "-" + (sp.config[kind].length - 1) + "-" + (kind === "news" ? "kind" : "title"));
    } else if (drop) {
      sp.config[drop.getAttribute("data-spdrop")].splice(Number(drop.getAttribute("data-i")), 1);
      spRender("sp-h-" + drop.getAttribute("data-spdrop"));
    } else if (imgDrop) {
      if (imgDrop.hasAttribute("data-skind")) { sp.config.news[Number(imgDrop.getAttribute("data-i"))].image = null; } else { spPath("hero.image", null); }
      var input = imgDrop.closest(".ed-fld").querySelector("input[type=file]");
      spRender(input && input.id);
    } else if (move && !move.disabled) {
      var i = Number(move.getAttribute("data-i")), j = i + Number(move.getAttribute("data-smove"));
      sp.config.blocks.splice(j, 0, sp.config.blocks.splice(i, 1)[0]);
      spRender();
      var again = document.querySelector("[data-smove=\"" + move.getAttribute("data-smove") + "\"][data-i=\"" + j + "\"]");
      (again && !again.disabled ? again : $("sp-active-" + j)).focus();
    } else if (t.id === "spSave") {
      spSave().then(function (ok) { if (ok) { toast("Brouillon enregistré : la page publique ne change pas encore."); } });
    } else if (t.id === "spPublish") {
      spSave().then(function (ok) {
        if (!ok) { return; }
        post("/api/public-site/publish", {}).then(function (r) {
          if (r.offline) { return; }
          if (r.error) { spError(r.error); return; }
          spStatus(r);
          toast("Page publique publiée : tous les visiteurs la voient.");
        });
      });
    } else if (t.id === "spPreviewGo") {
      post("/api/public-site/preview", { config: sp.config }).then(function (r) {
        if (r.offline) { return; }
        if (r.error) { spError(r.error); return; }
        spError("");
        r.signedIn = false;
        $("spPreview").innerHTML = "<div class=\"sp-site\">" + siteBlocks(r, "spv", 3) + "</div>";
      });
    }
  });

  // Les demandes reçues (administrateur de la plateforme).
  function suggestLogin(name) {
    var parts = String(name || "").normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase().replace(/[^a-z0-9 ]/g, " ").trim().split(/\s+/).filter(Boolean);
    return parts.length > 1 ? parts[parts.length - 1] + "." + parts[0] : (parts[0] || "");
  }
  function requestCard(r, roles) {
    var account = r.kind === "compte", open = r.status === "nouvelle", id = esc(r.id);
    return "<li class=\"card rq-card\" data-request=\"" + id + "\"><div class=\"rq-head\"><span class=\"wf" + (open ? " wait" : "") + "\">" + esc(r.statusTitle) + "</span> "
      + "<strong>" + (account ? "Demande de compte" : "Message") + "</strong> · " + esc(frStamp(r.date)) + "</div>"
      + "<h3>" + esc(r.name) + (r.organisation ? " <span class=\"opt\">— " + esc(r.organisation) + "</span>" : "") + "</h3>"
      + "<p class=\"ev-meta\"><a href=\"mailto:" + esc(r.email) + "\">" + esc(r.email) + "</a>" + (r.phone ? " · " + esc(r.phone) : "") + "</p>"
      + "<div class=\"rq-msg\">" + spParas(r.message) + "</div>"
      + (!open ? "<p class=\"ev-meta\">" + esc(r.statusTitle) + (r.handledBy ? " par " + esc(r.handledBy) : "") + (r.handledAt ? " le " + esc(frStamp(r.handledAt)) : "") + (r.login ? " · compte « " + esc(r.login) + " »" : "") + "</p>"
        : account ? "<div class=\"rq-accept ed-mgrid\"><div class=\"ed-fld\"><label for=\"rq-login-" + id + "\">Identifiant du compte</label><input class=\"in\" id=\"rq-login-" + id + "\" autocomplete=\"off\" value=\"" + esc(suggestLogin(r.name)) + "\"></div>"
          + "<div class=\"ed-fld\"><label for=\"rq-role-" + id + "\">Rôle</label><select class=\"in\" id=\"rq-role-" + id + "\">" + opts(roles.map(function (x) { return [x.id, x.title]; }), "lecteur") + "</select></div></div>"
          + "<div class=\"rq-actions\"><button type=\"button\" class=\"primary\" data-rqaccept=\"" + id + "\">Accepter et créer le compte</button><button type=\"button\" class=\"ghost danger\" data-rqrefuse=\"" + id + "\">Refuser</button></div>"
          : "<div class=\"rq-actions\"><button type=\"button\" class=\"ghost\" data-rqdone=\"" + id + "\">Marquer comme traité</button></div>")
      + "</li>";
  }
  function loadRequests(notice) {
    hideViews();
    setNav("");
    var v = $("requestsView");
    v.hidden = false;
    document.title = "Demandes — AXΨL";
    if (!(me ? me.platformAdmin : !authOn)) {
      v.innerHTML = "<div class=\"empty\"><h1>Demandes</h1><p>Réservé aux administrateurs de la plateforme (organisation principale).</p></div>";
      return;
    }
    get("/api/requests").then(function (d) {
      if (d.offline) { return; }
      if (d.error) { v.innerHTML = "<div class=\"empty\"><h1>Demandes</h1><p>" + esc(d.error) + "</p></div>"; return; }
      var waiting = d.requests.filter(function (r) { return r.status === "nouvelle"; }), done = d.requests.filter(function (r) { return r.status !== "nouvelle"; });
      v.innerHTML = "<div class=\"head\"><div class=\"grow head-title\"><h1>Demandes</h1><p class=\"sub\">Les messages et les demandes de compte envoyés depuis la page publique. "
        + plural(waiting.length, "en attente", "en attente") + ".</p></div></div>"
        + (notice ? "<div class=\"card rq-notice\" id=\"rqNotice\" role=\"status\" tabindex=\"-1\">" + notice + "</div>" : "")
        + "<section aria-labelledby=\"rqWaiting\"><h2 id=\"rqWaiting\">En attente</h2>"
        + (waiting.length ? "<ul class=\"rq-list\">" + waiting.map(function (r) { return requestCard(r, d.roles); }).join("") + "</ul>" : "<p class=\"pempty\">Aucune demande en attente.</p>") + "</section>"
        + (done.length ? "<section aria-labelledby=\"rqDoneHead\"><h2 id=\"rqDoneHead\">Déjà traitées</h2><ul class=\"rq-list\">" + done.map(function (r) { return requestCard(r, d.roles); }).join("") + "</ul></section>" : "");
      if (notice) { $("rqNotice").focus(); }
      updateRequestCount(d.pending);
    });
  }
  function updateRequestCount(n) {
    var link = $("menuRequests");
    if (link) { link.textContent = n ? "Demandes (" + n + ")" : "Demandes"; }
    var side = $("navRequests").querySelector(".nav-text");
    side.textContent = "Demandes";
    if (n) { var c = document.createElement("span"); c.className = "nav-count"; c.textContent = n; side.append(" ", c); }
  }
  document.addEventListener("click", function (e) {
    var t = e.target.closest && e.target.closest("[data-rqaccept],[data-rqrefuse],[data-rqdone]");
    if (!t || !t.closest("#requestsView")) { return; }
    var id = t.getAttribute("data-rqaccept") || t.getAttribute("data-rqrefuse") || t.getAttribute("data-rqdone");
    var path = "/api/requests/" + encodeURIComponent(id) + "/";
    if (t.hasAttribute("data-rqaccept")) {
      post(path + "accept", { login: $("rq-login-" + id).value.trim(), role: $("rq-role-" + id).value }).then(function (r) {
        if (r.offline) { return; }
        if (r.error) { toast(r.error); $("rq-login-" + id).focus(); return; }
        loadRequests("Compte « " + esc(r.user.login) + " » créé. Mot de passe temporaire, à lui transmettre (il ne sera plus affiché) : <strong class=\"rq-pw\">" + esc(r.temporaryPassword) + "</strong>. Il le changera à sa première connexion.");
      });
    } else if (t.hasAttribute("data-rqrefuse")) {
      ask({ title: "Refuser cette demande de compte ?", text: "Aucun compte ne sera créé. Pensez à prévenir la personne.", submit: "Refuser", danger: true }).then(function (ok) {
        if (!ok) { return; }
        post(path + "refuse", {}).then(function (r) { if (!r.offline && !r.error) { loadRequests("Demande refusée."); } else if (r.error) { toast(r.error); } });
      });
    } else {
      post(path + "done", {}).then(function (r) { if (!r.offline && !r.error) { loadRequests("Message marqué comme traité."); } else if (r.error) { toast(r.error); } });
    }
  });

  /* Navigation instantanée : un lien de l''application ne recharge plus la
     page. L''adresse change (historique compris), chaque écran revient à son
     état d''origine (relevé au démarrage), puis l''écran demandé se charge.
     Pharo ne renvoie que les données. Restent des chargements complets : la
     connexion, les fichiers, et quitter le studio ou l''en-tête (ils gardent
     leur avertissement « modifications non enregistrées »). */
  var edUsed = false, lhUsed = false;
  var viewSnap = [], viewTitle = document.title, sessionReady = false, renderedKey = location.pathname + location.search;
  function snapshotViews() {
    viewTitle = document.title;
    var roots = Array.prototype.slice.call(document.querySelectorAll("main[id]")).concat([$("bar"), $("editorBar"), $("lhBar")]);
    roots.forEach(function (root) {
      [root].concat(Array.prototype.slice.call(root.querySelectorAll("*"))).forEach(function (el) {
        var s = { el: el, attrs: [] };
        for (var i = 0; i < el.attributes.length; i++) { s.attrs.push([el.attributes[i].name, el.attributes[i].value]); }
        if (/^(INPUT|TEXTAREA)$/.test(el.nodeName)) {
          if (/^(checkbox|radio)$/.test(el.type)) { s.checked = el.checked; } else { s.value = el.value; }
        } else if (el.id && !el.querySelector("[id]")) { s.html = el.innerHTML; if (el.nodeName === "SELECT") { s.value = el.value; } }
        viewSnap.push(s);
      });
    });
  }
  function restoreViews() {
    // D''abord le contenu des éléments sans descendant nommé, puis les attributs de tous.
    viewSnap.forEach(function (s) { if (s.html !== undefined && s.el.innerHTML !== s.html) { s.el.innerHTML = s.html; } });
    viewSnap.forEach(function (s) {
      var el = s.el, keep = {};
      if (!el.isConnected) { return; }
      s.attrs.forEach(function (a) { keep[a[0]] = true; if (el.getAttribute(a[0]) !== a[1]) { el.setAttribute(a[0], a[1]); } });
      Array.prototype.slice.call(el.attributes).forEach(function (a) { if (!keep[a.name]) { el.removeAttribute(a.name); } });
      if (s.value !== undefined) { el.value = s.value; }
      if (s.checked !== undefined) { el.checked = s.checked; }
    });
    document.title = viewTitle;
  }
  var FILE_PATH = /^\/(api|i18n)\/|\.[a-z0-9]{2,5}$/i;
  function canSoftNav(u) {
    if (u.origin !== location.origin || !sessionReady || lost || FILE_PATH.test(u.pathname)) { return false; }
    var p = u.pathname.replace(/\/$/, "");
    if (p === "/connexion" || p === "/mot-de-passe" || (me && me.mustChange)) { return false; }
    if (authOn && !me && PUBLIC_PATHS.indexOf(p) < 0) { return false; }
    // Le studio et l''en-tête : quittés avec des modifications non enregistrées,
    // un vrai chargement (et son avertissement) ; rouverts, un état neuf.
    if ((editorView && ed.dirty) || (lhModel && lh.dirty)) { return false; }
    if ((edUsed && /^\/(nouveau-domaine|domaines\/[^/]+\/modifier)$/.test(p)) || (lhUsed && /\/en-tete$/.test(p))) { return false; }
    // Une ancre vers une autre page : le navigateur sait y défiler une fois chargée.
    if (u.hash && u.pathname !== location.pathname) { return false; }
    return true;
  }
  function navigate(url, opts) {
    opts = opts || {};
    var u = new URL(url, location.href);
    if (!canSoftNav(u)) {
      if (opts.pop) { location.reload(); } else if (opts.replace) { location.replace(u.href); } else { location.assign(u.href); }
      return;
    }
    var t0 = performance.now();
    if (!opts.pop) {
      history.replaceState({ y: window.scrollY }, "");
      history[opts.replace ? "replaceState" : "pushState"]({ y: 0 }, "", u.pathname + u.search + u.hash);
    }
    renderedKey = location.pathname + location.search;
    navGen++;
    live.pending = null;
    psiBefore = [];
    if ($("modal").open) { $("modal").close(); }
    if ($("cmdk").open) { $("cmdk").close(); }
    parseLocation();
    state = freshState();
    lastWrite = Promise.resolve();
    tableQueue = Promise.resolve();
    domain = null;
    pubLast = null;
    document.body.classList.remove("dossier-locked");
    restoreViews();
    hideViews();
    setNav("");
    if (me) { applyPermissions(); }
    dispatch();
    var y = opts.pop && history.state && history.state.y || 0;
    window.scrollTo(0, y);
    // Le lecteur d''écran annonce le nouvel écran (son nom), comme un chargement.
    var view = document.querySelector("main:not([hidden])");
    if (view && !u.hash) { view.setAttribute("tabindex", "-1"); view.focus({ preventScroll: true }); }
    if (u.hash) { var target = document.getElementById(u.hash.slice(1)); if (target) { target.scrollIntoView(); } }
    document.documentElement.setAttribute("data-nav-ms", String(Math.round(performance.now() - t0)));
    navReady(t0, navGen);
  }
  // Le temps jusqu''à l''écran rempli (les données de Pharo arrivées).
  function navReady(t0, gen) {
    requestAnimationFrame(function check() {
      if (gen !== navGen) { return; }
      if (busy > 0) { requestAnimationFrame(check); return; }
      document.documentElement.setAttribute("data-nav-ready-ms", String(Math.round(performance.now() - t0)));
    });
  }
  window.addEventListener("click", function (e) {
    if (e.defaultPrevented || e.button !== 0 || e.metaKey || e.ctrlKey || e.shiftKey || e.altKey) { return; }
    var a = e.target.closest && e.target.closest("a[href]");
    if (!a || (a.target && a.target !== "_self") || a.hasAttribute("download")) { return; }
    var u = new URL(a.href, location.href);
    if (u.pathname === location.pathname && u.search === location.search && u.hash) { return; }
    if (!canSoftNav(u)) { return; }
    e.preventDefault();
    navigate(u.href);
  });
  if ("scrollRestoration" in history) { history.scrollRestoration = "manual"; }
  window.addEventListener("popstate", function () {
    if (location.pathname + location.search === renderedKey) { return; }
    navigate(location.href, { pop: true });
  });

  // M10 : d''abord, qui est connecté ?
  snapshotViews();
  sessionKnown = get("/api/session");
  sessionKnown.then(function (s) {
    if (s.offline || s.error) { route(); return; }
    authOn = !!s.authentication;
    me = s.user;
    // La langue gardée avec le compte l''emporte sur celle du navigateur.
    // Elle s''applique sur place, sans recharger la page.
    if (me && me.language && me.language !== lang) { applyLanguage(me.language); }
    if (authOn && !me) {
      if (!s.setup && PUBLIC_PATHS.indexOf(path) >= 0) { loadPublic(path); return; }
      showPublicChrome();
      showAuth(s.setup ? "setup" : "login");
      return;
    }
    if (me && me.mustChange) { showAuth("password", null, true); return; }
    applyPermissions();
    sessionReady = true;
    dispatch();
    liveStart();
  });
  /* Le canal en direct. Pharo prévient la page dès que quelque chose
     change : une autre personne, un autre onglet, ou vous-même dans le
     Playground (moteur Ψ, code recompilé, AXPLLive changed). L''écran se
     remet à jour seul, sans clic et sans recharger la page. Pendant une
     saisie (champ actif, fenêtre ouverte, modification pas enregistrée),
     il attend qu''elle soit finie : on ne touche pas à ce que vous tapez.
     Un onglet caché n''écoute pas (le navigateur limite les connexions) :
     il rattrape tout en revenant. */
  var live = { v: -1, epoch: null, ctl: null, pending: null, timer: 0, failures: 0, gen: 0 };
  // Les pages qui sont des éditeurs : on ne les remplace pas sous vos yeux.
  var LIVE_EDITORS = ["/espace/modifier", "/site/modifier", "/parametres"];
  function liveStart() {
    if (live.ctl || document.visibilityState === "hidden" || lost || (authOn && !me)) { return; }
    var ctl = live.ctl = new AbortController();
    fetch("/api/live?since=" + live.v, { signal: ctl.signal, cache: "no-store", headers: { "X-AXPL-Tab": TAB } }).then(function (r) {
      if (!r.ok) { throw r.status; }
      return r.json();
    }).then(function (r) {
      live.ctl = null;
      live.failures = 0;
      var first = live.epoch === null, restarted = !first && r.epoch !== live.epoch;
      live.v = r.version;
      live.epoch = r.epoch;
      document.documentElement.setAttribute("data-live", "on");
      if (!first) {
        if (restarted || r.missed) { liveQueue({ kind: "pharo" }); }
        (r.events || []).forEach(function (e) { if (e.origin !== TAB) { liveQueue(e); } });
      }
      // La première réponse donne la version ; l''écoute commence quand la
      // page a fini de charger (rien n''est perdu : elle reprend à cette version).
      if (first) { setTimeout(liveStart, 1500); } else { liveStart(); }
    }, function (err) {
      live.ctl = null;
      if (ctl.signal.aborted) { return; }
      document.documentElement.setAttribute("data-live", "off");
      // 401 : la session a pris fin (géré ailleurs) ; 404 : un Pharo sans canal en direct.
      if (err === 401 || err === 404) { return; }
      live.failures++;
      setTimeout(liveStart, Math.min(30000, 500 * Math.pow(2, live.failures)));
    });
  }
  document.addEventListener("visibilitychange", function () {
    if (document.visibilityState === "hidden") {
      if (live.ctl) { live.ctl.abort(); live.ctl = null; }
    } else if (sessionReady) {
      liveStart();
    }
  });
  // Cet événement concerne-t-il l''écran ouvert ?
  function liveRelevant(e) {
    if (e.kind !== "web" || !e.path) { return true; }
    if (dossierId) {
      var m = /^\/api\/dossiers\/([^/]+)/.exec(e.path);
      if (m) { return m[1] === dossierId; }
      return /^\/api\/(domains|models|sectors|settings|currencies)\b/.test(e.path);
    }
    return true;
  }
  function liveQueue(e) {
    if (!liveRelevant(e)) { return; }
    (live.pending = live.pending || []).push(e);
    liveApply();
  }
  function liveBlocked() {
    if ($("modal").open || $("cmdk").open || busy > 0) { return true; }
    if ((editorView && ed.dirty) || (lhModel && lh.dirty)) { return true; }
    var a = document.activeElement;
    return !!(a && a.closest && a.closest("main") && a.matches("input,textarea,select,[contenteditable=true]"));
  }
  function liveApply() {
    clearTimeout(live.timer);
    if (!live.pending) { return; }
    if (liveBlocked()) { live.timer = setTimeout(liveApply, 300); return; }
    var events = live.pending, last = events[events.length - 1];
    live.pending = null;
    if (LIVE_EDITORS.indexOf(path) >= 0) { return; }
    // Le dossier ouvert vient d''être supprimé ailleurs : on le dit, sans le redemander à Pharo.
    var gone = dossierId && events.filter(function (e) { return e.method === "DELETE" && e.path === "/api/dossiers/" + dossierId; })[0];
    if (gone) {
      if (a4View) { $("a4View").innerHTML = ""; $("a4View").hidden = true; $("formView").hidden = false; }
      showMissing(gone.by ? "Ce dossier vient d’être supprimé par " + gone.by + "." : "Ce dossier vient d’être supprimé.");
      return;
    }
    var t0 = performance.now(), y = window.scrollY, gen = navGen;
    // Le bouton qui avait le focus le retrouve, s''il existe encore.
    var focusId = document.activeElement && document.activeElement !== document.body ? document.activeElement.id : "";
    live.quiet = true;
    if (PUBLIC_PATHS.indexOf(path) >= 0 || LIVE_DISPATCH.indexOf(path) >= 0 || /^\/domaines\/[^/]+\/versions$/.test(path)) {
      dispatch();
    } else {
      reloadView();
    }
    requestAnimationFrame(function done() {
      if (gen !== navGen) { live.quiet = false; return; }
      if (busy > 0) { requestAnimationFrame(done); return; }
      live.quiet = false;
      if (Math.abs(window.scrollY - y) > 2) { window.scrollTo(0, y); }
      if (focusId && (!document.activeElement || document.activeElement === document.body) && $(focusId)) { $(focusId).focus({ preventScroll: true }); }
      document.documentElement.setAttribute("data-live-ms", String(Math.round(performance.now() - t0)));
      document.documentElement.setAttribute("data-live-v", String(last.v || live.v));
      liveNote(last.text ? "Pharo, en direct : " + last.text
        : last.by ? "Mis à jour en direct : modification de " + last.by + "."
        : "Mis à jour en direct depuis Pharo.");
    });
  }
  // Une pastille discrète, à part des messages : elle ne les remplace pas.
  // text : un texte, ou plusieurs (chacun traduit à part).
  function liveNote(text) {
    var n = $("liveNote");
    n.innerHTML = [].concat(text).filter(Boolean).map(function (t) { return "<span>" + esc(t) + "</span>"; }).join(" ");
    n.hidden = false;
    clearTimeout(liveNote.timer);
    liveNote.timer = setTimeout(function () { n.hidden = true; }, 3500);
  }
  // Les écrans de dispatch() qui se rechargent tels quels.
  var LIVE_DISPATCH = ["/espace", "/demandes", "/utilisateurs", "/journal", "/tableau-de-bord", "/recherche", "/organisations"];

  // L''écran de l''adresse courante (au chargement, puis à chaque navigation sur place).
  function dispatch() {
    try {
      var t = sessionStorage.getItem("axpl-toast");
      if (t) { sessionStorage.removeItem("axpl-toast"); toast(t); }
    } catch { /* stockage indisponible */ }
    if (authOn && !me) { loadPublic(path); return; }
    if (path === "/connexion") { location.replace("/espace"); return; }
    if (path === "/mot-de-passe") { showAuth("password"); return; }
    if (PUBLIC_PATHS.indexOf(path) >= 0) { loadPublic(path); return; }
    if (path === "/espace") { loadPortal(); return; }
    if (path === "/espace/modifier") { loadPortalEditor(); return; }
    if (path === "/site/modifier") { loadSiteEditor(); return; }
    if (path === "/demandes") { loadRequests(); return; }
    if (path === "/utilisateurs") { loadUsers(); return; }
    if (path === "/journal") { loadJournal(); return; }
    if (path === "/tableau-de-bord") { loadDashboard(); return; }
    if (path === "/recherche") { loadSearch(); return; }
    if (path === "/parametres") { loadSettings(); return; }
    if (path === "/organisations") { loadOrganisations(); return; }
    var versionsMatch = /^\/domaines\/([^/]+)\/versions$/.exec(path);
    if (versionsMatch) { loadVersions(decodeURIComponent(versionsMatch[1])); return; }
    route();
  }
})();
'
]

{ #category : 'page' }
AXPLWebServer class >> appStyle [
	"La feuille de style de l'application web (GET /app.css). Source : web/app.css (npm run sync)."
	^ ':root{--bg:#f4f8fb;--card:#fff;--input-bg:#fff;--line:#dfe7ef;--soft:#ebf1f6;--hover:#eef4f9;--seg:#e8eef4;--text:#10233a;--text2:#2d3f55;--text3:#46586d;--label:#1b2f45;--muted:#56687c;--faint:#8796a7;--strong:#0e2a47;--on-strong:#fff;--on-accent:#fff;--accent:#1f6fa8;--accent-solid:#1f6fa8;--accent-strong:#175a8a;--accent-bg:#eaf4fb;--accent-text:#0e2a47;--accent-label:#1d6aa1;--sel-bg:#f1f8fd;--sel-line:#b5d7ef;--input-line:#cfdae5;--input-line-hover:#a9bccf;--disabled:#c3d7e8;--psi:#6d28d9;--psi-bg:#f3e8ff;--err:#b91c1c;--err-bg:#fef2f2;--danger:#dc2626;--danger-strong:#b91c1c;--star:#dc2626;--ok:#047857;--ok-bg:#ecfdf5;--ok-dot:#059669;--warn-bg:#fffbeb;--warn-line:#fde68a;--warn-text:#92400e;--warn-strong:#78350f;--warn-dot:#d97706;--brand:#3d9bd8;--brand-2:#5bc0eb;--navy:#0e2a47;--beacon:#f5b82e;--lighthouse:#d6342c;--grad:linear-gradient(120deg,#1f6fa8,#3d9bd8 55%,#5bc0eb);--grad-deep:linear-gradient(135deg,#0e2a47,#1f6fa8);--shadow:0 1px 2px rgba(14,42,71,.06),0 8px 24px rgba(14,42,71,.06);--shadow-lg:0 2px 4px rgba(14,42,71,.06),0 18px 40px rgba(14,42,71,.12);color-scheme:light}
@media (prefers-color-scheme:dark){:root:not([data-theme=light]){--bg:#0a1828;--card:#0f2236;--input-bg:#0c1d30;--line:#1e3650;--soft:#173049;--hover:#173049;--seg:#173049;--text:#e6eef6;--text2:#c5d3e1;--text3:#a7b8c9;--label:#d3dfea;--muted:#93a7bb;--faint:#7b90a5;--strong:#e6eef6;--on-strong:#0e2a47;--on-accent:#fff;--accent:#6cb8ea;--accent-solid:#1f6fa8;--accent-strong:#175a8a;--accent-bg:#12304b;--accent-text:#cbe6f8;--accent-label:#8cc8f0;--sel-bg:#11304b;--sel-line:#2c5a82;--input-line:#2a4561;--input-line-hover:#3b5c7d;--disabled:#23405c;--psi:#c4b5fd;--psi-bg:#2a2140;--err:#fca5a5;--err-bg:#2a1719;--danger:#dc2626;--danger-strong:#b91c1c;--star:#f87171;--ok:#6ee7b7;--ok-bg:#10291f;--ok-dot:#34d399;--warn-bg:#2a2210;--warn-line:#5c4813;--warn-text:#fcd34d;--warn-strong:#fde68a;--warn-dot:#f59e0b;--grad:linear-gradient(120deg,#3d9bd8,#5bc0eb 60%,#9ad8f5);--shadow:0 1px 2px rgba(0,0,0,.3),0 8px 24px rgba(0,0,0,.25);--shadow-lg:0 2px 4px rgba(0,0,0,.3),0 18px 40px rgba(0,0,0,.4);color-scheme:dark}}
:root[data-theme=dark]{--bg:#0a1828;--card:#0f2236;--input-bg:#0c1d30;--line:#1e3650;--soft:#173049;--hover:#173049;--seg:#173049;--text:#e6eef6;--text2:#c5d3e1;--text3:#a7b8c9;--label:#d3dfea;--muted:#93a7bb;--faint:#7b90a5;--strong:#e6eef6;--on-strong:#0e2a47;--on-accent:#fff;--accent:#6cb8ea;--accent-solid:#1f6fa8;--accent-strong:#175a8a;--accent-bg:#12304b;--accent-text:#cbe6f8;--accent-label:#8cc8f0;--sel-bg:#11304b;--sel-line:#2c5a82;--input-line:#2a4561;--input-line-hover:#3b5c7d;--disabled:#23405c;--psi:#c4b5fd;--psi-bg:#2a2140;--err:#fca5a5;--err-bg:#2a1719;--danger:#dc2626;--danger-strong:#b91c1c;--star:#f87171;--ok:#6ee7b7;--ok-bg:#10291f;--ok-dot:#34d399;--warn-bg:#2a2210;--warn-line:#5c4813;--warn-text:#fcd34d;--warn-strong:#fde68a;--warn-dot:#f59e0b;--grad:linear-gradient(120deg,#3d9bd8,#5bc0eb 60%,#9ad8f5);--shadow:0 1px 2px rgba(0,0,0,.3),0 8px 24px rgba(0,0,0,.25);--shadow-lg:0 2px 4px rgba(0,0,0,.3),0 18px 40px rgba(0,0,0,.4);color-scheme:dark}
*{box-sizing:border-box}
html{scrollbar-gutter:stable}
[hidden]{display:none!important}
body{margin:0;background:var(--bg);color:var(--text);font:15px/1.45 Inter,system-ui,-apple-system,"Segoe UI",Roboto,sans-serif}
button{font:inherit}
.top{position:sticky;top:0;z-index:3;background:var(--card);background:color-mix(in srgb,var(--card) 86%,transparent);-webkit-backdrop-filter:saturate(1.6) blur(14px);backdrop-filter:saturate(1.6) blur(14px);border-bottom:1px solid var(--line)}
#navLogin{background:linear-gradient(120deg,#175a8a,#1f6fa8 50%,#2577b3);border-color:transparent;box-shadow:0 6px 16px rgba(31,111,168,.28)}
.wrap{max-width:1280px;margin:0 auto;padding:0 32px}
.top .wrap{height:64px;display:flex;align-items:center;gap:12px}
.logo{display:flex;align-items:center;gap:10px;font-weight:700;font-size:16px;color:var(--text);text-decoration:none}
.logo-mark{width:34px;height:34px;flex:none;border-radius:9px;box-shadow:0 4px 14px rgba(31,111,168,.35);transition:transform .3s ease}
.logo:hover .logo-mark{transform:rotate(-6deg) scale(1.05)}
.logo-word{font-size:18px;font-weight:800;letter-spacing:-.02em;color:var(--strong)}
.logo-psi{color:var(--accent)}
.logo-beacon{transform-origin:25.5px 6.5px;animation:beacon 2.8s ease-in-out infinite}
@keyframes beacon{0%,100%{opacity:1;transform:scale(1)}50%{opacity:.55;transform:scale(.8)}}
.grow{flex:1}
.dossier{display:flex;align-items:center;gap:8px;font-size:13px;color:var(--muted)}
.dot{width:8px;height:8px;border-radius:4px;background:var(--warn-dot)}
main.wrap{padding-top:32px;padding-bottom:120px}
.head{display:flex;align-items:center;gap:16px;flex-wrap:wrap;margin-bottom:24px}
h1{margin:0;font-size:28px;font-weight:800;letter-spacing:-.025em;color:var(--strong)}
.sub{margin:4px 0 0;color:var(--muted);font-size:14px}
.ctl{display:flex;flex-direction:column;gap:10px}
.seg{display:flex;background:var(--seg);border-radius:10px;padding:4px;gap:4px}
.seg button{flex:1;min-height:40px;min-width:88px;border:0;border-radius:7px;background:transparent;color:var(--text3);font-size:14px;font-weight:500;padding:0 16px;cursor:pointer}
.seg button[aria-pressed=true]{background:var(--card);color:var(--text);font-weight:600;box-shadow:0 1px 2px rgba(17,24,39,.12),0 0 0 1px rgba(17,24,39,.06)}
.switch{display:flex;align-items:center;gap:10px;min-height:44px;font-size:14px;color:var(--label);cursor:pointer}
.switch input{width:18px;height:18px;margin:0;accent-color:var(--accent)}
.body{display:grid;grid-template-columns:minmax(0,1fr) 340px;gap:24px;align-items:start}
.sections{display:flex;flex-direction:column;gap:16px;min-width:0}
section.card,form.card{background:var(--card);border:1px solid var(--line);border-radius:16px;box-shadow:var(--shadow)}
/* Les cartes en liste (organisations, demandes) et les messages en carte. */
li.card,div.card{background:var(--card);border:1px solid var(--line);border-radius:16px;box-shadow:var(--shadow)}
/* Un lien sans couleur à lui : celle de la marque, jamais le bleu du navigateur (spécificité nulle : toute règle propre l''emporte). */
:where(a){color:var(--accent)}
.card h2{margin:0;font-size:16px;font-weight:600}
.card header{display:flex;align-items:baseline;gap:10px;padding:16px 20px 4px}
.count{font-size:13px;color:var(--muted)}
.grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(240px,1fr));gap:12px 16px;padding:8px 12px 12px}
.cell{padding:10px 8px;border-radius:12px;transition:background-color .15s ease,box-shadow .15s ease}
.cell:hover{background:var(--hover)}
.cell.sel{background:var(--sel-bg);box-shadow:inset 3px 0 0 var(--brand),inset 0 0 0 1px var(--sel-line)}
.cell:focus-within .lrow label{color:var(--accent-label)}
.card header .sec-n{align-self:center;flex:none;width:28px;height:28px;border-radius:9px;display:grid;place-items:center;background:var(--grad-deep);color:#fff;font-size:13px;font-weight:700;box-shadow:0 4px 10px rgba(31,111,168,.25)}
.head-title.with-ic{position:relative;padding-left:64px}
.doc-ic{position:absolute;left:0;top:4px;width:48px;height:48px;border-radius:14px;display:grid;place-items:center;background:var(--grad);box-shadow:0 8px 20px rgba(31,111,168,.28)}
.doc-ic svg{width:24px;height:24px;fill:none;stroke:#fff;stroke-width:1.8;stroke-linecap:round;stroke-linejoin:round}
.fill{display:inline-flex;align-items:center;gap:8px;margin:8px 0 0;padding:4px 12px 4px 4px;border-radius:999px;background:var(--accent-bg);color:var(--accent-text);font-size:13px;font-weight:600}
.fill .ring{width:24px;height:24px;transform:rotate(-90deg)}
.ring circle{fill:none;stroke-width:4}
.ring-bg{stroke:var(--sel-line)}
.ring-fg{stroke:var(--accent);stroke-linecap:round;transition:stroke-dasharray .5s ease}
.fill.full{background:var(--ok-bg);color:var(--ok)}
.fill.full .ring-fg{stroke:var(--ok-dot)}
.lrow{display:flex;align-items:center;gap:6px;margin-bottom:6px}
.lrow label{font-size:14px;font-weight:500;color:var(--label)}
.req{color:var(--star)}
.why{margin-left:auto;min-height:32px;min-width:44px;justify-content:flex-end;display:inline-flex;align-items:center;gap:4px;background:transparent;border:0;color:var(--accent);font-size:13px;font-weight:500;padding:0 2px;cursor:pointer}
.why:hover{text-decoration:underline}
.in{min-height:44px;width:100%;background:var(--input-bg);color:var(--text);border:1px solid var(--input-line);border-radius:10px;padding:8px 12px;font:inherit;font-size:15px;transition:border-color .15s ease,box-shadow .15s ease}
.in:hover{border-color:var(--input-line-hover)}
.in:hover{border-color:var(--input-line-hover)}
.in:focus{outline:none;border-color:var(--accent);box-shadow:0 0 0 4px rgba(61,155,216,.22)}
.in.err{border-color:var(--danger);background:var(--err-bg)}
.check{min-height:44px;display:flex;align-items:center;gap:10px;cursor:pointer;font-size:14px;color:var(--text2)}
.check input{width:20px;height:20px;margin:0;accent-color:var(--accent)}
.help{margin:6px 0 0;font-size:13px;color:var(--muted)}
.error{margin:6px 0 0;font-size:13px;color:var(--err)}
.inline{display:none;margin-top:8px;padding:10px 12px;border-radius:8px;background:var(--accent-bg);font-size:13.5px;color:var(--accent-text)}
.hidden-notes{display:flex;flex-direction:column;gap:6px;padding:12px 20px 16px}
.hidden-notes.sep{border-top:1px solid var(--soft)}
.note{margin:0;display:flex;gap:8px;align-items:flex-start;font-size:13.5px;color:var(--muted)}
.note b{color:var(--label);font-weight:500}
.note svg{flex:none;margin-top:2px}
aside.side{position:sticky;top:88px;background:var(--card);border:1px solid var(--line);border-radius:12px;overflow:hidden}
.blk{padding:16px 20px;border-bottom:1px solid var(--soft)}
.blk:last-child{border-bottom:0}
.over{margin:0 0 6px;font-size:12px;font-weight:600;letter-spacing:.06em;text-transform:uppercase;color:var(--muted)}
.over.psi{color:var(--psi)}
.fname{margin:0;font-size:18px;font-weight:600}
.badges{display:flex;gap:6px;flex-wrap:wrap;margin-top:10px}
.badge{font-size:12.5px;font-weight:500;padding:2px 9px;border-radius:999px;background:var(--hover);color:var(--text2)}
.badge.req{background:var(--err-bg);color:var(--err)}
.badge.psi{background:var(--psi-bg);color:var(--psi)}
.expl{padding:10px 12px;border-radius:8px}
.expl.cur{background:var(--accent-bg)}
.expl p{margin:0}
.expl .lv{font-size:12.5px;font-weight:600;color:var(--muted);margin-bottom:2px}
.expl.cur .lv{color:var(--accent-label)}
.expl .tx{font-size:14px;color:var(--text2)}
.expl.cur .tx{color:var(--text)}
.expl .tx.none{color:var(--muted)}
.cmd{display:flex;align-items:center;gap:10px;width:100%;min-height:44px;background:transparent;border:0;border-radius:8px;color:var(--text);font-size:14px;padding:0 10px;text-align:left;cursor:pointer}
.cmd:hover{background:var(--hover)}
.cmd:disabled{color:var(--faint);cursor:not-allowed;background:transparent}
.cmd i{width:24px;height:24px;display:grid;place-items:center;border-radius:6px;font-size:12px;font-weight:700;font-style:normal;flex:none;background:var(--psi-bg);color:var(--psi)}
.cmd:disabled i{background:var(--hover);color:var(--faint)}
/* Un petit texte (pas un petit bouton : ceux-là ont leurs propres règles). */
p.small{margin:6px 10px 0;font-size:13px;color:var(--muted)}
.bar{position:sticky;bottom:0;z-index:3;background:var(--card);border-top:1px solid var(--line);box-shadow:0 -4px 12px rgba(17,24,39,.04)}
.bar .wrap{padding-top:12px;padding-bottom:12px;display:flex;align-items:center;gap:12px;flex-wrap:wrap;justify-content:flex-end}
.status{margin:0 auto 0 0;font-size:14px;font-weight:500;color:var(--ok)}
.status.bad{color:var(--err)}
.ghost{min-height:44px;background:var(--card);color:var(--label);border:1px solid var(--input-line);border-radius:10px;transition:background .15s ease,border-color .15s ease;font-size:15px;font-weight:500;padding:0 16px;cursor:pointer}
.ghost:hover{background:var(--hover);border-color:var(--input-line-hover)}
.ghost:disabled{color:var(--faint);cursor:not-allowed;background:var(--card)}
.primary{min-height:44px;background:var(--accent-solid);color:var(--on-accent);border:1px solid var(--accent-solid);border-radius:10px;font-size:15px;font-weight:600;padding:0 22px;cursor:pointer;box-shadow:0 4px 12px rgba(31,111,168,.22);transition:background .15s ease,transform .15s ease,box-shadow .15s ease}
.primary:not(:disabled):active{transform:translateY(1px)}
.primary:hover{background:var(--accent-strong);box-shadow:0 6px 16px rgba(31,111,168,.30)}
.primary:disabled{background:var(--disabled);border-color:var(--disabled);cursor:not-allowed}
.toast{position:fixed;left:50%;bottom:88px;transform:translateX(-50%);z-index:5;max-width:min(560px,calc(100% - 32px));background:var(--strong);color:var(--on-strong);border-radius:10px;padding:12px 16px;font-size:14px;box-shadow:0 10px 30px rgba(0,0,0,.2);white-space:pre-line}
.toast[hidden]{display:none}
.live-note{position:fixed;right:16px;top:64px;z-index:5;max-width:min(420px,calc(100% - 32px));margin:0;display:flex;align-items:center;gap:8px;background:var(--card);color:var(--text2);border:1px solid var(--line);border-radius:999px;padding:7px 14px 7px 12px;font-size:13px;box-shadow:var(--shadow-lg);animation:live-in .18s ease-out}
.live-note::before{content:"";flex:none;width:8px;height:8px;border-radius:50%;background:var(--ok-dot);box-shadow:0 0 0 3px var(--ok-bg)}
.live-note[hidden]{display:none}
@keyframes live-in{from{opacity:0;transform:translateY(-6px)}}
dialog.modal{width:min(480px,calc(100% - 32px));border:0;border-radius:14px;padding:0;background:var(--card);color:var(--text);box-shadow:0 24px 60px rgba(17,24,39,.25)}
dialog.modal::backdrop{background:rgba(17,24,39,.45)}
.modal form{display:flex;flex-direction:column}
.modal .mh{padding:20px 24px 4px}
.modal .mh h2{margin:0;font-size:18px;font-weight:600}
.modal .mh p{margin:4px 0 0;font-size:14px;color:var(--muted)}
.modal .mb{padding:12px 24px 8px;display:flex;flex-direction:column;gap:14px}
.modal .fld label{display:block;font-size:14px;font-weight:500;color:var(--label);margin-bottom:6px}
.modal .fld .hint{margin:6px 0 0;font-size:13px;color:var(--muted)}
.modal textarea.in{min-height:88px;resize:vertical}
.modal .mf{display:flex;justify-content:flex-end;gap:10px;padding:16px 24px 20px}
.modal .merr{margin:0;font-size:13px;color:var(--err)}
.danger{min-height:44px;background:var(--danger);color:var(--on-accent);border:1px solid var(--danger);border-radius:8px;font-size:15px;font-weight:600;padding:0 22px;cursor:pointer}
.danger:hover{background:var(--danger-strong)}
.sm-only{display:none}
@media (max-width:900px){
 .wrap{padding-left:16px;padding-right:16px}
 .body{grid-template-columns:minmax(0,1fr)}
 aside.side{position:static}
 .ctl,.seg{width:100%}
 .lg-only{display:none}
 .cell.sel .inline{display:block}
 .bar .wrap{justify-content:stretch}
 .bar button{flex:1}
 .status{flex-basis:100%;margin:0}
}
.head-title{min-width:220px}
.bi{display:none;width:20px;height:20px;fill:none;stroke:currentColor;stroke-width:1.8;stroke-linecap:round;stroke-linejoin:round}
@media (max-width:600px){
 /* Sur téléphone, l''en-tête (trois rangées) défile avec la page : l''écran
    reste au formulaire, et un saut vers une section ne la cache pas dessous. */
 .top{position:relative}
 .head-title.with-ic{padding-left:54px}
 .doc-ic{width:42px;height:42px;border-radius:12px}
 /* La barre du dossier sur une rangée : deux icônes (leur nom reste lu par
    les lecteurs d''écran), « Aperçu A4 » et « Enregistrer ». */
 #bar .wrap{gap:8px;padding-top:8px;padding-bottom:8px}
 #bar .wrap>*{min-width:0;justify-content:center;text-align:center}
 #bar .status{font-size:13px}
 #bar .bar-ic{flex:0 0 44px;padding:0;display:inline-flex;align-items:center}
 #bar .bar-ic .bi{display:block}
 #bar .bar-ic .bl{position:absolute;width:1px;height:1px;margin:-1px;overflow:hidden;clip:rect(0 0 0 0);white-space:nowrap}
 #bar .wrap>a,#bar #save{flex:1 1 0}
}
.blk.tight{padding:12px}
.blk.list{padding:12px 10px}
.blk.list .over{margin-left:10px}
.small.flush{margin:0}
.navlink{display:inline-flex;align-items:center;min-height:44px;padding:0 10px;border-radius:8px;color:var(--text2);text-decoration:none;font-size:14px;font-weight:500}
.navlink:hover{background:var(--hover)}
.navlink[aria-current=page]{color:var(--text);font-weight:600}
.nav-ic{display:none;width:20px;height:20px;flex:none;fill:none;stroke:currentColor;stroke-width:1.8;stroke-linecap:round;stroke-linejoin:round}
@media (min-width:1100px){
  body.is-app{padding-left:248px}
  body.is-app .top{margin-left:-248px;-webkit-backdrop-filter:none;backdrop-filter:none;background:var(--card)}
  body.is-app .top .wrap{max-width:none;padding:0 24px}
  body.is-app #mainNav{position:fixed;top:65px;left:0;bottom:0;width:248px;display:flex;flex-direction:column;gap:4px;padding:20px 14px;background:var(--card);border-right:1px solid var(--line);overflow-y:auto;z-index:2}
  body.is-app #mainNav .navlink{gap:12px;padding:0 14px;border-radius:10px;font-size:15px;transition:background .2s ease,color .2s ease}
  body.is-app #mainNav .nav-ic{display:block;color:var(--muted);transition:color .2s ease,transform .2s ease}
  body.is-app #mainNav .navlink:hover .nav-ic{color:var(--accent);transform:translateX(2px)}
  body.is-app #mainNav .navlink[aria-current=page]{background:var(--accent-bg);color:var(--accent-text);box-shadow:inset 3px 0 0 var(--accent)}
  body.is-app #mainNav .navlink[aria-current=page] .nav-ic{color:var(--accent)}
  body.is-app .nav-group:not([hidden]){display:flex;flex-direction:column;gap:4px;margin-top:20px;padding-top:16px;border-top:1px solid var(--line)}
  .nav-title{margin:0 0 6px;padding:0 14px;font-size:12px;font-weight:700;letter-spacing:.08em;text-transform:uppercase;color:var(--muted)}
  .nav-count{display:inline-grid;place-items:center;min-width:22px;height:22px;padding:0 6px;margin-left:4px;border-radius:999px;background:var(--lighthouse);color:#fff;font-size:12px;font-weight:700}
}
.nav-group{display:none}
.dossier .dot.ok{background:var(--ok-dot)}
.crumb{margin:0 0 8px;font-size:14px;color:var(--muted);display:flex;align-items:center;gap:6px;flex-wrap:wrap}
.crumb .dossier{margin-left:10px}
#crumbName{overflow-wrap:anywhere}
.crumb a{display:inline-flex;max-width:100%;overflow-wrap:anywhere;align-items:center;min-height:32px;color:var(--accent);text-decoration:underline;text-underline-offset:2px}
.crumb a:hover{text-decoration-thickness:2px}
.dlist{list-style:none;margin:0;padding:0;background:var(--card);border:1px solid var(--line);border-radius:12px;overflow:hidden}
.dlist li{display:flex;align-items:center;gap:12px;padding:14px 20px;border-top:1px solid var(--soft)}
.dlist li:first-child{border-top:0}
.dlist a.dname{flex:1;min-width:0;color:var(--text);font-weight:600;text-decoration:none;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;min-height:44px;display:flex;align-items:center}
.dlist a.dname:hover{color:var(--accent);text-decoration:underline}
.state{font-size:12.5px;font-weight:500;padding:2px 9px;border-radius:999px;background:var(--ok-bg);color:var(--ok);white-space:nowrap}
.state.warn{background:var(--warn-bg);color:var(--warn-text)}
.ghost.small{min-height:36px;font-size:14px;padding:0 12px}
.empty{background:var(--card);border:1px dashed var(--input-line);border-radius:12px;padding:40px 20px;text-align:center;color:var(--muted)}
.empty p{margin:0 0 16px}
.linkbtn{display:inline-flex;align-items:center;text-decoration:none}
.busy{position:fixed;top:0;left:0;right:0;height:3px;z-index:10;overflow:hidden;background:rgba(61,155,216,.18)}
.busy::before{content:"";position:absolute;top:0;bottom:0;width:30%;background:var(--grad);animation:busy 1.1s ease-in-out infinite}
@keyframes busy{from{left:-30%}to{left:100%}}
.offline{background:var(--warn-bg);border-bottom:1px solid var(--warn-line);color:var(--warn-strong);font-size:14px}
.offline .wrap{display:flex;align-items:center;gap:12px;padding-top:8px;padding-bottom:8px;flex-wrap:wrap}
.offline span{flex:1;min-width:220px}
.pending{margin:6px 0 0;font-size:13px;color:var(--warn-text)}
.status.warn{color:var(--warn-text)}
.skeleton{height:180px;border-radius:12px;background:linear-gradient(90deg,var(--seg) 25%,var(--bg) 50%,var(--seg) 75%);background-size:200% 100%;animation:shimmer 1.4s linear infinite}
.skeleton.short{height:96px}
@keyframes shimmer{from{background-position:200% 0}to{background-position:-200% 0}}
@media (prefers-reduced-motion:reduce){.busy::before,.skeleton{animation:none}.busy::before{left:0;width:100%;opacity:.6}}

.theme{min-height:36px;background:var(--input-bg);color:var(--text2);border:1px solid var(--input-line);border-radius:8px;padding:0 8px;font:inherit;font-size:13px}
.sr-only{position:absolute;width:1px;height:1px;padding:0;margin:-1px;overflow:hidden;clip:rect(0 0 0 0);white-space:nowrap;border:0}
#formLoading{display:flex;flex-direction:column;gap:16px}
.skeleton.head-skel{height:72px;max-width:520px}
.model{font-size:12.5px;font-weight:500;padding:2px 9px;border-radius:999px;background:var(--hover);color:var(--text2);white-space:nowrap;overflow:hidden;text-overflow:ellipsis;max-width:40%}
.filter{display:flex;align-items:center;gap:10px;margin:0 0 16px;max-width:420px}
.filter label{font-size:14px;font-weight:500;color:var(--label)}
.filter .in{min-height:40px}
.empty .primary{margin-top:4px}
@media (max-width:900px){.dlist li{flex-wrap:wrap}.dlist a.dname{flex-basis:100%}}
.domains{list-style:none;margin:0;padding:0;display:grid;grid-template-columns:repeat(auto-fill,minmax(280px,1fr));gap:16px}
.domain{display:flex;flex-direction:column;gap:6px;height:100%;padding:22px;background:var(--card);border:1px solid var(--line);border-radius:16px;box-shadow:var(--shadow);transition:transform .2s ease,box-shadow .2s ease,border-color .2s ease;color:var(--text);text-decoration:none;min-height:44px}
.domain:hover{border-color:var(--sel-line);box-shadow:var(--shadow-lg);transform:translateY(-3px)}
.domain:focus-visible{outline:3px solid var(--accent);outline-offset:2px}
.dtitle{font-size:17px;font-weight:600}
.dclass{font-size:13px;color:var(--muted);font-family:ui-monospace,SFMono-Regular,Menlo,Consolas,monospace}
.dmeta{margin-top:auto;padding-top:10px;font-size:13.5px;color:var(--text2)}
.note-unread{margin:16px 0 0;font-size:13.5px;color:var(--muted)}

/* ---- Aperçu A4 : la feuille est toujours noir sur blanc, même en mode sombre ---- */
.a4-tools{display:flex;flex-wrap:wrap;align-items:center;gap:12px 24px;margin:8px 0 24px;padding:16px;background:var(--card);border:1px solid var(--line);border-radius:12px}
.a4-tools .seg{flex:0 1 auto}
.a4-opts{display:flex;flex-wrap:wrap;gap:0 20px}
.a4-actions{display:flex;gap:10px;margin-left:auto;flex-wrap:wrap}
.a4-hint{flex-basis:100%;margin:0;font-size:13px;color:var(--muted)}
.paper{display:flex;justify-content:safe center;overflow-x:auto;padding-bottom:24px}
.sheet{--cols:2;--rgap:10pt;--cgap:24pt;--val:10.5pt;--lab:8pt;--sec:14pt;--h2gap:8pt;--sig:30mm;--fill:20pt;--h1:18pt;--head:16pt;width:210mm;min-height:297mm;box-sizing:border-box;padding:14mm 12mm 16mm;background:#fff;color:#111;box-shadow:0 2px 12px rgba(17,24,39,.18);font:10pt/1.45 Inter,system-ui,-apple-system,"Segoe UI",Roboto,sans-serif;-webkit-print-color-adjust:exact;print-color-adjust:exact}
/* Crans de resserrement, choisis par le script pour tenir sur une page. */
.sheet.fit-1{--rgap:7pt;--sec:10pt;--h2gap:6pt;--sig:22mm;--head:12pt}
.sheet.fit-2{--cols:3;--rgap:6pt;--cgap:18pt;--sec:9pt;--h2gap:6pt;--sig:20mm;--head:12pt}
.sheet.fit-3{--cols:3;--rgap:4pt;--cgap:16pt;--val:9.5pt;--lab:7.5pt;--sec:7pt;--h2gap:4pt;--sig:16mm;--fill:16pt;--h1:15pt;--head:9pt}
.sheet.fit-4,.sheet.fit-5{--cols:4;--rgap:3pt;--cgap:12pt;--val:9pt;--lab:7pt;--sec:5pt;--h2gap:3pt;--sig:14mm;--fill:14pt;--h1:14pt;--head:8pt}
.sheet.measure{position:absolute;left:-10000px;top:0;width:186mm;min-height:0;padding:0;box-shadow:none;visibility:hidden}
.sheet .shead{display:flex;justify-content:space-between;align-items:flex-end;gap:16pt;padding-bottom:calc(var(--head) * .6);margin-bottom:var(--head);border-bottom:2pt solid #111}
.sheet .brand{margin:0 0 3pt;font-size:8pt;font-weight:700;letter-spacing:.14em;color:#555}
.sheet h1{margin:0;font-size:var(--h1);line-height:1.2;letter-spacing:-.01em;color:#111}
.sheet .meta{margin:0;text-align:right;font-size:8.5pt;line-height:1.5;color:#444;white-space:nowrap}
.sheet .meta strong{color:#111}
.sheet section{break-inside:avoid;page-break-inside:avoid;margin:0 0 var(--sec)}
.sheet h2{margin:0 0 var(--h2gap);padding:3.5pt 8pt;background:#eef0f3;border-radius:3pt;font-size:8.5pt;font-weight:700;letter-spacing:.08em;text-transform:uppercase;color:#111}
.sheet .fields{display:grid;grid-template-columns:repeat(var(--cols),minmax(0,1fr));gap:var(--rgap) var(--cgap);margin:0;padding:0 8pt}
.sheet .fld{margin:0;min-width:0}
.sheet dt{font-size:var(--lab);font-weight:500;color:#5b6472;margin:0 0 1pt}
.sheet dd{margin:0;font-size:var(--val);font-weight:500;color:#111;overflow-wrap:anywhere}
.sheet .empty-val{color:#5b6472;font-weight:400;font-style:italic}
.sheet .fill{display:block;height:var(--fill);border-radius:3pt;background:#f1f3f5}
.sheet .fill.tall{height:var(--sig)}
.sheet .fill.date{display:flex;gap:4pt;background:none}
.sheet .fill.date span{flex:1;display:flex;align-items:center;justify-content:center;border-radius:3pt;background:#f1f3f5;font-size:7pt;color:#5b6472}
.sheet .fill.date span:last-child{flex:2}
.sheet .box{display:inline-block;margin-right:10pt;white-space:nowrap;font-weight:500}
.sheet .hidden-line{margin:4pt 8pt 0;font-size:7.5pt;font-style:italic;color:#666}
.sheet .sgrid{display:grid;grid-template-columns:1fr 1fr;gap:var(--rgap) var(--cgap);padding:0 8pt}
.sheet.fit-3 .sgrid,.sheet.fit-4 .sgrid,.sheet.fit-5 .sgrid{grid-template-columns:1fr 1fr 1fr 1fr}
.sheet .sl{margin:0 0 2pt;font-size:var(--lab);font-weight:500;color:#5b6472}
.sheet .annex{break-before:page;page-break-before:always;margin-top:24pt}
.sheet .annex table{width:100%;border-collapse:collapse;font-size:9pt}
.sheet .annex th{text-align:left;font-size:8pt;font-weight:600;color:#5b6472;padding:4pt 8pt}
.sheet .annex td{padding:5pt 8pt;vertical-align:top;color:#111}
.sheet .annex tr:nth-child(even) td{background:#f5f6f8}
.sheet .annex td:first-child{white-space:nowrap;width:28%}
@page{size:A4;margin:14mm 12mm 16mm;@bottom-right{content:"Page " counter(page) " / " counter(pages);font:8pt Inter,system-ui,sans-serif;color:#555}}
@media print{
  :root{color-scheme:light}
  body{background:#fff!important}
  .top,.bar,.busy,.offline,.toast,.live-note,dialog,.a4-noprint,#mainNav{display:none!important}
  body.is-app{padding-left:0!important}
  main.wrap{padding:0!important;max-width:none}
  .paper{display:block;padding:0}
  .sheet{width:auto;min-height:0;padding:0;box-shadow:none}
}
@media (max-width:900px){.a4-actions{margin-left:0;width:100%}.a4-actions>*{flex:1}}
/* Sur téléphone, l''un sous l''autre (dans l''ordre du clavier) : « Imprimer / Enregistrer en PDF » tient sur une ligne. */
@media (max-width:480px){.a4-actions{flex-direction:column}.a4-actions>*{flex:none;width:100%;justify-content:center}}
@media screen and (max-width:900px){.paper .sheet{width:100%;min-height:0;padding:20px 16px}.paper .sheet .shead{flex-direction:column;align-items:flex-start}.paper .sheet .meta{text-align:left;white-space:normal}.paper .sheet .fields,.paper .sheet .sgrid{grid-template-columns:1fr}}

/* ---- Formes du formulaire : une page (sommaire), étapes, une question ---- */
.ctl-row{display:flex;align-items:center;gap:8px 20px;flex-wrap:wrap}
.pick{display:flex;align-items:center;gap:8px;min-height:44px;font-size:14px;color:var(--label)}
.pick select{min-height:40px;font-size:14px}
section.card{scroll-margin-top:84px}
.toc{display:none}
@media (min-width:1200px){
 .body[data-display=page]{grid-template-columns:190px minmax(0,1fr) 320px}
 .toc{display:block;position:sticky;top:88px}
}
.toc ol{list-style:none;margin:0;padding:0;display:flex;flex-direction:column;gap:2px}
.toc ol{position:relative}
.toc ol::before{content:"";position:absolute;left:22px;top:12px;bottom:12px;width:2px;background:var(--line)}
.toc a{position:relative;display:flex;align-items:center;gap:10px;min-height:40px;padding:4px 10px;border-radius:10px;color:var(--text2);text-decoration:none;font-size:14px;transition:background-color .15s ease,color .15s ease}
.toc .toc-t{flex:1}
.toc .toc-n{flex:none;width:24px;height:24px;border-radius:12px;display:grid;place-items:center;background:var(--card);border:2px solid var(--line);color:var(--text3);font-size:12px;font-weight:700;transition:all .2s ease}
.toc a:hover{background:var(--hover);color:var(--text)}
.toc a[aria-current]{color:var(--text);font-weight:600;background:var(--accent-bg)}
.toc a[aria-current] .toc-n{background:var(--accent-solid);border-color:var(--accent-solid);color:#fff}
.toc .over{margin-left:10px}
.body[data-display=question]{grid-template-columns:minmax(0,720px);justify-content:center}
.steps{list-style:none;margin:0;padding:0;display:flex;gap:8px;flex-wrap:wrap}
.steps button{display:inline-flex;align-items:center;gap:8px;min-height:40px;padding:0 14px 0 6px;border:1px solid var(--line);border-radius:999px;background:var(--card);color:var(--text2);font-size:14px;cursor:pointer}
.steps button:hover{border-color:var(--input-line-hover)}
.steps .num{width:26px;height:26px;border-radius:13px;display:grid;place-items:center;background:var(--seg);color:var(--text3);font-size:13px;font-weight:600}
.steps button[aria-current=step]{border-color:var(--accent);color:var(--text);font-weight:600}
.steps button[aria-current=step] .num{background:var(--accent-solid);color:var(--on-accent)}
.steps button.done .num{background:var(--ok-bg);color:var(--ok)}
.progress{display:flex;flex-direction:column;gap:6px}
.plabel{margin:0;font-size:14px;font-weight:500;color:var(--text2)}
.progress progress{width:100%;height:6px;border:0;border-radius:3px;background:var(--seg);overflow:hidden;appearance:none}
.progress progress::-webkit-progress-bar{background:var(--seg);border-radius:3px}
.progress progress::-webkit-progress-value{background:var(--grad);border-radius:3px;transition:width .4s ease}
.progress progress::-moz-progress-bar{background:var(--grad);border-radius:3px}
.qcard,.body[data-display=etapes] #sections>section.card{animation:qin .35s cubic-bezier(.2,.7,.2,1)}
@keyframes qin{from{transform:translateY(10px)}to{transform:none}}
.steps button{transition:border-color .15s ease,box-shadow .15s ease}
.steps button[aria-current=step]{box-shadow:0 0 0 3px rgba(61,155,216,.18)}
.steps button[aria-current=step] .num{background:var(--grad-deep)}
@media (min-width:1100px){body.is-app #formView:not([hidden]),body.is-app #editorView:not([hidden]){min-height:calc(100vh - 134px)}}
.stepnav{display:flex;justify-content:space-between;gap:12px;flex-wrap:wrap}
.stepnav .primary{margin-left:auto}
#stepTitle:focus{outline:none}
#stepTitle:focus-visible{outline:3px solid var(--accent);outline-offset:2px;border-radius:4px}
.qcard{display:flex;flex-direction:column;gap:18px;padding:24px 28px}
.qcard .over{margin:0}
.review .rv-title{margin:0;font-size:22px;font-weight:700;letter-spacing:-.01em}
.rv-title:focus{outline:none}
.rv-title:focus-visible{outline:3px solid var(--accent);outline-offset:2px;border-radius:4px}
.review .sub{margin:-8px 0 0}
.rv-list{margin:0;border-top:1px solid var(--line)}
.rv-row{display:grid;grid-template-columns:minmax(0,38%) minmax(0,1fr) auto;gap:8px 16px;align-items:center;padding:12px 0;border-bottom:1px solid var(--line)}
.rv-row dt{font-weight:600;color:var(--label)}
.rv-row dd{margin:0;min-width:0;overflow-wrap:anywhere}
.rv-val{color:var(--text);white-space:pre-line}
.rv-none{color:var(--muted)}
.rv-miss{color:var(--err);font-weight:600}
.rv-row.missing{box-shadow:inset 3px 0 0 var(--danger);padding-left:12px}
.rv-act .ghost.small{min-height:40px;min-width:44px}
@media (max-width:600px){.rv-row{grid-template-columns:minmax(0,1fr) auto}.rv-row dt{grid-column:1 / -1}}
.cell.big{padding:0}
.cell.big .lrow{margin-bottom:12px}
.cell.big .lrow label{font-size:22px;font-weight:600;color:var(--text);letter-spacing:-.01em}
.cell.big .in{min-height:52px;font-size:17px}
.cell.big .help{margin-top:12px;padding:12px 14px;border-radius:8px;background:var(--accent-bg);color:var(--accent-text);font-size:14.5px}
.cell.big .check{font-size:17px}
.hidden-notes.card{background:var(--card);border:1px solid var(--line);border-radius:12px}
@media (max-width:900px){
 .qcard{padding:18px 16px}
 .cell.big .lrow label{font-size:19px}
 .stepnav button{flex:1}
 .steps{flex-wrap:nowrap;overflow-x:auto;padding-bottom:4px}
 .steps button{white-space:nowrap}
}

/* ---- Domaines créés sur le web : boutons, badge, éditeur ---- */
.head-actions{display:flex;flex-wrap:wrap;align-items:center;gap:10px}
/* « Plus d’actions » : les actions moins courantes, dans un menu. */
.more{position:relative}
.more>summary{list-style:none;cursor:pointer;gap:10px}
.more>summary::-webkit-details-marker{display:none}
.more>summary::after{content:"";width:7px;height:7px;border-right:2px solid currentColor;border-bottom:2px solid currentColor;transform:translateY(-2px) rotate(45deg);transition:transform .15s ease}
.more[open]>summary::after{transform:translateY(2px) rotate(-135deg)}
.more .menu .danger-item{color:var(--danger)}
.more .menu .danger-item:hover{background:var(--err-bg)}
.dkind{align-self:flex-start;font-size:12px;font-weight:500;padding:2px 9px;border-radius:999px;background:var(--psi-bg);color:var(--psi)}
.err-summary{margin:0 0 20px;padding:16px 20px;border:2px solid var(--danger);border-radius:12px;background:var(--card)}
.err-summary:focus{outline:3px solid var(--accent);outline-offset:2px}
.err-summary h2{margin:0 0 8px;font-size:17px;color:var(--err)}
.err-summary ul{margin:0;padding-left:20px}
.err-summary a{color:var(--err);font-weight:500;text-decoration:underline;display:inline-flex;min-height:32px;align-items:center}
#editorForm{display:flex;flex-direction:column;gap:16px}
/* Grand écran : l''aperçu reste visible à droite pendant qu''on compose. */
@media (min-width:1360px){
  #editorForm{display:grid;grid-template-columns:minmax(0,1fr) minmax(340px,420px);column-gap:24px;row-gap:0;align-items:start}
  #editorForm>*{grid-column:1;margin-bottom:16px}
  #editorForm>section[aria-labelledby=edPreviewHead]{grid-column:2;grid-row:1 / span 40;position:sticky;top:84px;max-height:calc(100vh - 180px);overflow:auto}
  #editorForm>.ed-add{justify-self:start}
}
.ed-body{padding:8px 20px 20px;max-width:560px}
.ed-fields{display:flex;flex-direction:column;gap:16px}
.ed-field header{flex-wrap:wrap;align-items:center;padding:12px 16px 4px 20px}
.ed-field h2{flex:1;min-width:0;overflow-wrap:anywhere}
.ed-field h2 .count{font-weight:400}
.ed-actions{display:flex;gap:6px;margin-left:auto}
.ed-actions .ghost.small{min-width:44px;min-height:40px}
.ed-grid{display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:14px 16px;padding:8px 20px 18px;align-items:end}
.ed-grid .wide{grid-column:1 / -1}
.ed-fld label{display:block;font-size:14px;font-weight:500;color:var(--label);margin-bottom:6px}
.hint{margin:-2px 0 6px;font-size:13px;color:var(--muted)}
.opt{font-weight:400;color:var(--muted)}
textarea.in{resize:vertical;min-height:64px;line-height:1.4}
.in[aria-invalid=true]{border-color:var(--danger);background:var(--err-bg)}
.ed-expl{border-top:1px solid var(--soft);padding-top:10px}
.ed-expl summary{cursor:pointer;min-height:40px;display:flex;align-items:center;gap:6px;font-size:14px;font-weight:500;color:var(--accent)}
.ed-xgrid{display:grid;grid-template-columns:repeat(auto-fit,minmax(200px,1fr));gap:12px 16px;padding-top:8px}
.ed-add{align-self:flex-start;border-style:dashed}
.ed-wide{max-width:none}
.ed-assist-actions{display:flex;flex-wrap:wrap;gap:8px;margin-top:10px}
.ed-assist-out:empty{display:none}
.ed-assist-out{margin-top:12px;display:flex;flex-direction:column;gap:6px}
.ed-assist-out h3{margin:8px 0 0;font-size:14px}
.ed-assist-out ul{margin:0;padding-left:20px;font-size:14px}
.ed-assist-note{margin:0;font-size:14px}
.ed-assist-note.err{color:var(--err)}
.ed-warnings li{color:var(--warn-text)}
.ed-palette{list-style:none;margin:0;padding:0;display:grid;grid-template-columns:repeat(auto-fill,minmax(178px,1fr));gap:10px}
.ed-palette .ghost.small{width:100%;min-height:48px;display:flex;align-items:center;gap:10px;padding:0 12px;text-align:left;border-radius:12px;cursor:grab;background:var(--bg);transition:transform .15s ease,box-shadow .15s ease,border-color .15s ease,background .15s ease}
.ed-palette .ghost.small:hover{transform:translateY(-2px);background:var(--card);border-color:var(--sel-line);box-shadow:var(--shadow)}
.ed-palette .ghost.small span{flex:1;line-height:1.25}
.pal-ic{flex:none;width:30px;height:30px;padding:6px;border-radius:9px;background:var(--accent-bg);color:var(--accent);fill:none;stroke:currentColor;stroke-width:1.9;stroke-linecap:round;stroke-linejoin:round}
.ed-tic{display:inline-grid;place-items:center;flex:none;width:32px;height:32px;margin-right:10px;border-radius:9px;background:var(--grad);color:#fff;box-shadow:0 4px 10px rgba(31,111,168,.25)}
.ed-tic svg{width:18px;height:18px;fill:none;stroke:currentColor;stroke-width:2;stroke-linecap:round;stroke-linejoin:round}
.ed-field{border-left:4px solid transparent;transition:border-color .2s ease,box-shadow .2s ease}
.ed-field:focus-within{border-left-color:var(--brand);box-shadow:var(--shadow-lg)}
.ed-off .ed-tic{background:var(--soft);color:var(--muted);box-shadow:none}
.ed-grip{cursor:grab;font-size:20px;color:var(--muted);margin-right:8px;user-select:none}
.ed-target{outline:2px dashed var(--accent);outline-offset:2px}
.ed-off{border-style:dashed}
.ed-key{margin:0;min-height:40px;display:flex;align-items:center;overflow-wrap:anywhere}
.ed-seclist{list-style:none;margin:0;padding:0;display:flex;flex-direction:column;gap:8px}
.ed-sec{display:flex;flex-wrap:wrap;align-items:center;gap:8px}
.ed-sec .in{flex:1;min-width:160px}
.ed-sec .ghost.small{min-width:44px;min-height:40px}
.ed-preview h3{margin:14px 0 6px;font-size:15px}
.ed-pvgrid{display:grid;grid-template-columns:repeat(auto-fit,minmax(200px,1fr));gap:10px 16px}
.ed-pvgrid .wide{grid-column:1 / -1}
.ed-pvf{display:flex;flex-direction:column;gap:4px}
.ed-pvin{border:1px solid var(--line);border-radius:8px;padding:8px 10px;color:var(--muted);font-size:14px;background:var(--bg)}
@media (max-width:900px){
 .ed-grid{grid-template-columns:minmax(0,1fr)}
 .ed-field h2{flex-basis:100%}
 .ed-actions{margin-left:0;width:100%}
 .ed-actions .ghost.small:last-child{margin-left:auto}
 .head-actions{width:100%}
 .head-actions>*{flex:1 1 auto}
 .head-actions .more>summary{width:100%;justify-content:center}
 .head-actions .more .menu{left:0;min-width:0}
}
.domain-add{display:flex;flex-direction:column;align-items:center;justify-content:center;gap:6px;height:100%;min-height:150px;padding:20px;border:2px dashed var(--input-line);border-radius:12px;color:var(--text2);text-decoration:none;text-align:center}
.domain-add:hover{border-color:var(--accent);color:var(--accent);background:var(--card)}
.domain-add:focus-visible{outline:3px solid var(--accent);outline-offset:2px}
.domain-add .plus{width:44px;height:44px;border-radius:22px;display:grid;place-items:center;border:2px solid currentColor;font-size:26px;line-height:1;font-weight:400}
.domain-add .dhint{font-size:13px;color:var(--muted)}

/* ---- En-tête imprimé d''un domaine : logo, organisation, informations ---- */
.sheet .shead.lh{align-items:center;gap:20pt}
.sheet .lh-side{display:flex;align-items:center;gap:12pt;min-width:0}
.sheet .lh-side.right{margin-left:auto;justify-content:flex-end;text-align:right}
.sheet .logo-img{display:block;max-height:24mm;max-width:48mm;object-fit:contain}
.sheet .issuer-text{min-width:0;font-size:8.5pt;line-height:1.5;color:#333;overflow-wrap:anywhere}
.sheet .issuer-text p{margin:0}
.sheet .issuer-text .org{font-size:12.5pt;font-weight:700;color:#111;margin-bottom:3pt;letter-spacing:-.01em}
.sheet .issuer-text b{font-weight:600;color:#111}
.lh-sides{display:grid;grid-template-columns:1fr 1fr;gap:12px}
.lh-layout{display:grid;grid-template-columns:minmax(0,420px) minmax(0,1fr);gap:24px;align-items:start}
.lh-form{display:flex;flex-direction:column;gap:18px;padding:20px}
.lbl{margin:0 0 6px;font-size:14px;font-weight:500;color:var(--label)}
.lh-logo{display:flex;gap:14px;align-items:center;flex-wrap:wrap}
.lh-logo-box{width:120px;height:72px;border:1px dashed var(--input-line);border-radius:8px;display:grid;place-items:center;background:#fff;overflow:hidden}
.lh-logo-box img{max-width:100%;max-height:100%;object-fit:contain}
.lh-logo-box span{font-size:12.5px;color:#5b6472}
.lh-logo-actions{display:flex;flex-direction:column;gap:8px}
.lh-pos{border:0;margin:0;padding:0}
.lh-pos legend{padding:0;margin-bottom:4px;font-size:14px;font-weight:500;color:var(--label)}
.lh-preview{position:sticky;top:88px;min-width:0}
.lh-paper{overflow:hidden;border-radius:12px;border:1px solid var(--line);background:var(--bg);padding:16px}
.sheet.lh-sheet{width:100%;min-height:0;padding:12mm 10mm 6mm;box-shadow:0 2px 12px rgba(17,24,39,.18)}
@media (max-width:900px){
 .lh-layout{grid-template-columns:minmax(0,1fr)}
 .lh-preview{position:static}
 .lh-paper{padding:8px}
 .sheet.lh-sheet{padding:16px 12px}
}

/* ---- Tableaux (lignes répétées) et calculs ---- */
.cell.wide{grid-column:1 / -1}
.tlabel{font-size:14px;font-weight:500;color:var(--label)}
.cell.big .tlabel{font-size:22px;font-weight:600;color:var(--text)}
.tbl{display:flex;flex-direction:column;gap:8px}
.tbl-scroll{position:relative;overflow-x:auto;border:1px solid var(--line);border-radius:10px}
.tbl-scroll:focus-visible{outline:3px solid var(--accent);outline-offset:2px}
.tbl table{width:100%;border-collapse:collapse;font-size:14px}
.tbl th{text-align:left;font-size:12.5px;font-weight:600;color:var(--muted);padding:8px 8px;background:var(--hover);white-space:nowrap}
.tbl td{padding:4px 6px;border-top:1px solid var(--soft);vertical-align:middle}
.tbl td .in{min-height:40px;min-width:90px;padding:6px 8px;font-size:14px}
.tbl .num{text-align:right}
.tbl td.num .in{text-align:right}
.tbl output{display:block;padding:0 6px;font-variant-numeric:tabular-nums;font-weight:500;white-space:nowrap}
.tbl .act{width:52px;text-align:center}
.tbl .act .ghost.small{min-width:40px;min-height:40px;padding:0}
.tbl .no-row td{padding:14px 10px;color:var(--muted);font-size:13.5px}
.add-row{align-self:flex-start}
output.computed{display:flex;align-items:center;min-height:44px;padding:8px 12px;border-radius:8px;background:var(--hover);font-size:16px;font-weight:600;font-variant-numeric:tabular-nums;color:var(--text)}
.sheet .fld.wide{grid-column:1 / -1}
.sheet .fld.total dd{font-size:calc(var(--val) + 1pt)}
.sheet table.lines{width:100%;border-collapse:collapse;font-size:calc(var(--val) - .5pt);margin-top:2pt}
.sheet table.lines th{text-align:left;font-size:var(--lab);font-weight:600;color:#5b6472;padding:3pt 6pt;background:#eef0f3}
.sheet table.lines td{padding:3.5pt 6pt;color:#111;vertical-align:top;height:calc(var(--fill) - 4pt)}
.sheet table.lines tbody tr:nth-child(even) td{background:#f6f7f9}
.sheet table.lines .num{text-align:right;font-variant-numeric:tabular-nums;white-space:nowrap}
.in.mono{font-family:ui-monospace,SFMono-Regular,Menlo,Consolas,monospace;font-size:14px}
.hint code,.ed-col code{font-family:ui-monospace,SFMono-Regular,Menlo,Consolas,monospace;font-size:12.5px;background:var(--hover);padding:1px 5px;border-radius:4px;color:var(--text2)}
.hint.below{margin:6px 0 0}
.ed-cols{display:flex;flex-direction:column;gap:10px}
.ed-col{display:grid;grid-template-columns:minmax(0,1.2fr) minmax(0,.8fr) minmax(0,1.6fr) auto;gap:10px 12px;align-items:end;padding:12px;border:1px solid var(--soft);border-radius:10px;background:var(--bg)}
.ed-col .ed-dropcol{min-height:44px;grid-column:4}
.ed-cols>.ghost.small{align-self:flex-start}
@media (max-width:900px){.ed-col{grid-template-columns:minmax(0,1fr)}.ed-col .ed-dropcol{grid-column:auto;justify-self:start}}
.sheet table.totals{width:46%;margin-left:auto;border-collapse:collapse;font-size:var(--val)}
.sheet table.totals th{text-align:left;font-weight:500;color:#333;padding:3pt 8pt}
.sheet table.totals td{text-align:right;padding:3pt 8pt;font-variant-numeric:tabular-nums;color:#111;min-width:30mm}
.sheet table.totals tr+tr th,.sheet table.totals tr+tr td{border-top:.5pt solid #d5d9e0}
.sheet table.totals tr.grand th,.sheet table.totals tr.grand td{font-weight:700;font-size:calc(var(--val) + 1.5pt);border-top:1.25pt solid #111}
.cell,.tbl{min-width:0}

/* ---- Domaines d''activité (Hôpital, École…) et leurs documents ---- */
.sec-title{margin:28px 0 12px;font-size:13px;font-weight:600;letter-spacing:.06em;text-transform:uppercase;color:var(--muted)}
#dossierList>.sec-title:first-child{margin-top:4px}
.sector{display:flex;flex-direction:column;gap:6px;height:100%;padding:20px;background:var(--card);border:1px solid var(--line);border-left:4px solid var(--accent-solid);border-radius:12px;color:var(--text);text-decoration:none;min-height:44px;box-shadow:var(--shadow);transition:transform .2s ease,box-shadow .2s ease,border-color .2s ease}
.sector:hover{border-color:var(--sel-line);box-shadow:var(--shadow-lg);transform:translateY(-3px)}
.sector:focus-visible{outline:3px solid var(--accent);outline-offset:2px}
.sector .dtitle{font-size:18px}
.dnames{font-size:13.5px;color:var(--text2)}
button.domain-add{width:100%;font:inherit;background:transparent;cursor:pointer}
.domain.tpl{gap:8px}
.domain.tpl .tdesc{font-size:13.5px;color:var(--text2);line-height:1.45}
.domain.tpl .primary{align-self:flex-start;margin-top:auto}
.dkind.cat{background:var(--accent-bg);color:var(--accent-text)}
.tpl-filter{display:flex;align-items:center;gap:10px;margin:0 0 4px}
.tpl-filter .in{width:auto;min-width:200px}
.tpl-actions{display:flex;gap:8px;margin-top:auto;flex-wrap:wrap}
.domain.tpl .tpl-actions .primary{margin-top:0}
.primary.small{min-height:40px;font-size:14px;padding:0 16px}
.dname.static{flex:1;min-width:0;font-weight:600;color:var(--text);overflow:hidden;text-overflow:ellipsis;white-space:nowrap}

/* ---- Étape C : numéros attribués, champs verrouillés, options d''un champ ---- */
.in.ro,.in[readonly]{background:var(--hover);color:var(--text2);font-variant-numeric:tabular-nums;cursor:default}
.lockinfo{margin:6px 0 0;font-size:12.5px;color:var(--muted)}
.ed-more{border-top:1px solid var(--soft);padding-top:10px}
.ed-more summary{cursor:pointer;min-height:40px;display:flex;align-items:center;font-size:14px;font-weight:500;color:var(--accent)}
.ed-mgrid{display:grid;grid-template-columns:repeat(auto-fit,minmax(220px,1fr));gap:12px 16px;padding-top:8px;align-items:start}
.ed-mgrid .check{min-height:40px}
/* Des textes longs (le bandeau de la page publique) : deux colonnes au plus. */
.ed-mgrid.two{grid-template-columns:repeat(auto-fit,minmax(min(100%,400px),1fr))}
.sub-label{display:block;font-size:13px;color:var(--muted);margin:4px 0 4px}
.ed-fld label.check{display:flex;margin-bottom:0}
/* Étape B : référence à une autre fiche */
.reflink{margin:6px 0 0;font-size:13px;color:var(--muted)}
.refsearch{margin-bottom:6px}
.fdesc{margin:0 0 6px;font-size:13px;color:var(--muted)}
.refmulti{border:1px solid var(--line);border-radius:8px;padding:6px 10px;max-height:220px;overflow:auto;background:#fff}
.refmulti.err{border-color:var(--danger,#b91c1c)}
.refchecks{list-style:none;margin:0;padding:0}
.refchecks li{padding:3px 0}
.reflink a,.backlinks a{color:var(--accent);font-weight:500}
.backlinks{margin-top:4px}
.backlinks .muted{color:var(--muted)}
.ed-names{border:0;padding:0;margin:0;min-width:0}
.ed-names legend{font-size:14px;font-weight:500;color:var(--label);margin-bottom:6px;padding:0}
.ed-checks{display:flex;flex-wrap:wrap;gap:4px 18px}
.ed-checks .check{min-height:40px}
.ed-copies{display:flex;flex-direction:column;gap:10px}
.ed-copies>.ghost.small{align-self:flex-start}
.ed-copy{display:grid;grid-template-columns:minmax(0,1fr) auto minmax(0,1fr) auto;gap:10px 12px;align-items:end;padding:12px;border:1px solid var(--soft);border-radius:10px;background:var(--bg)}
.ed-copy .arrow{padding-bottom:12px;color:var(--muted)}
.ed-copy .ghost{min-height:44px}
@media (max-width:900px){.ed-copy{grid-template-columns:minmax(0,1fr)}.ed-copy .arrow{display:none}.ed-copy .ghost{justify-self:start}}

/* ---- Étape D : montant, identifiant, texte long, fichiers, signature ---- */
.money{display:flex;align-items:stretch}
.money .in{border-top-right-radius:0;border-bottom-right-radius:0;text-align:right;font-variant-numeric:tabular-nums}
.money .cur{display:flex;align-items:center;padding:0 12px;border:1px solid var(--input-line);border-left:0;border-radius:0 8px 8px 0;background:var(--soft);color:var(--text2);font-size:14px;font-weight:600;white-space:nowrap}
.cur-h{font-weight:400;color:var(--muted)}
textarea.in{min-height:96px;resize:vertical;line-height:1.45}
.mono,.in.mono{font-family:ui-monospace,SFMono-Regular,Menlo,Consolas,monospace}
.maskinfo{margin:6px 0 0;font-size:12.5px;color:var(--muted)}
.maskinfo .mono{color:var(--text2)}
.att{display:flex;flex-direction:column;gap:8px}
.att .in.file{padding:8px;cursor:pointer}
.att-file{margin:0;font-size:14px}
.att-file a{color:var(--accent);font-weight:500;overflow-wrap:anywhere}
.att-size{color:var(--muted)}
.att-img{display:block;max-width:100%;max-height:160px;width:auto;height:auto;border:1px solid var(--line);border-radius:8px;background:#fff;object-fit:contain}
.sig-img{display:block;max-width:100%;height:90px;width:auto;border:1px solid var(--line);border-radius:8px;background:#fff}
.att-actions{display:flex;gap:8px;flex-wrap:wrap}
.att-actions .ghost.small,.att-actions .primary.small{margin:0;min-height:40px;font-size:14px;padding:0 14px}
.sig{display:flex;flex-direction:column;gap:8px}
.sig-pad{display:block;width:100%;max-width:600px;height:auto;aspect-ratio:10/3;border:1px dashed var(--input-line-hover);border-radius:8px;background:#fff;touch-action:none;cursor:crosshair}
.sig .sub-label{font-size:13px;color:var(--muted);margin:0}
.sheet .multiline{white-space:pre-line;font-weight:400}
.sheet .ident{font-variant-numeric:tabular-nums;letter-spacing:.02em}
.sheet .a4-sig{display:block;height:var(--sig);width:auto;max-width:100%;object-fit:contain}
.sheet .a4-img{display:block;max-height:35mm;width:auto;max-width:100%;object-fit:contain}

/* ---- M10 : connexion, menu de l''utilisateur, comptes ---- */
.usermenu{position:relative}
.usermenu summary{list-style:none;display:flex;align-items:center;gap:8px;min-height:44px;padding:0 8px;border-radius:8px;cursor:pointer;color:var(--text2);font-size:14px;font-weight:500}
.usermenu summary::-webkit-details-marker{display:none}
/* Un nom long se coupe (…) au lieu de passer à la ligne ou de pousser la barre. */
.usermenu,.usermenu summary{min-width:0}
.me-name{max-width:200px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.usermenu summary:hover{background:var(--hover)}
.usermenu summary:focus-visible{outline:3px solid var(--accent);outline-offset:2px}
.avatar{width:30px;height:30px;border-radius:15px;background:var(--accent-bg);color:var(--accent-text);display:grid;place-items:center;font-size:12px;font-weight:700}
.usermenu .menu,.more .menu{position:absolute;right:0;top:calc(100% + 6px);min-width:240px;background:var(--card);border:1px solid var(--line);border-radius:12px;box-shadow:0 8px 24px rgba(17,24,39,.14);padding:8px;display:flex;flex-direction:column;z-index:5}
.usermenu .menu a,.usermenu .menu button,.more .menu a,.more .menu button{display:flex;align-items:center;min-height:44px;padding:0 12px;border-radius:8px;color:var(--text);text-decoration:none;font-size:14px;text-align:left;border:0;background:transparent;width:100%}
.usermenu .menu a:hover,.usermenu .menu button:hover,.more .menu a:hover,.more .menu button:hover{background:var(--hover)}
.me-role{margin:4px 12px 8px;font-size:12.5px;color:var(--muted)}
main.auth{max-width:480px;padding-top:56px}
.auth-card{padding:28px 28px 24px}
.auth-card h1{font-size:24px}
.auth-card form{display:flex;flex-direction:column;gap:16px;margin-top:20px}
.auth-card .fld label{display:block;font-size:14px;font-weight:500;color:var(--label);margin-bottom:6px}
.auth-card .hint{margin:0 0 6px;font-size:13px;color:var(--muted)}
.auth-card .in[aria-invalid=true]{border-color:var(--danger)}
.auth-logo{width:44px;height:44px;border-radius:12px;background:var(--strong);color:var(--on-strong);display:grid;place-items:center;font-size:22px;font-weight:700;margin-bottom:16px}
.auth-msg{margin:16px 0 0;padding:10px 12px;border-radius:8px;background:var(--accent-bg);color:var(--accent-text);font-size:14px}
.auth-err{margin:16px 0 0;padding:10px 12px;border-radius:8px;background:var(--err-bg);color:var(--err);font-size:14px;font-weight:500}
.auth-err:focus{outline:3px solid var(--accent);outline-offset:2px}
.auth-alt{margin:16px 0 0;font-size:14px;color:var(--muted);text-align:center}
.auth-alt+.auth-alt{margin-top:6px}
/* Liens au fil du texte (connexion, pages publiques) : la couleur de la marque, soulignés. */
.auth-alt a,.sp-lead a,.sp-consent a,.sp-coords a,.sp-card p a{color:var(--accent);font-weight:500;text-underline-offset:2px}
.primary.wide,.linkbtn.wide{width:100%;justify-content:center}
.readonly-note{margin:10px 0 0;padding:10px 12px;border-radius:8px;background:var(--accent-bg);color:var(--accent-text);font-size:14px}
.ulist{list-style:none;margin:0;padding:4px 12px 12px}
.ulist li{display:flex;align-items:center;gap:12px;flex-wrap:wrap;padding:12px 8px;border-bottom:1px solid var(--soft)}
.ulist li:last-child{border-bottom:0}
.ulist li.off .u-name{color:var(--muted)}
.u-main{flex:1;min-width:220px}
.u-name{margin:0;font-weight:600}
.u-meta{margin:2px 0 0;font-size:13px;color:var(--muted);overflow-wrap:anywhere}
.u-actions{display:flex;gap:8px;flex-wrap:wrap}
.u-actions .ghost.small{margin:0;min-height:40px}
#usersView section.card{margin-bottom:16px}
.created-note{margin:0 0 16px;padding:16px 20px;border-radius:12px;border:2px solid var(--accent);background:var(--card)}
.created-note p{margin:0 0 6px}
.created-note:focus{outline:3px solid var(--accent);outline-offset:2px}
.temp-pw{font-size:17px;font-weight:700;letter-spacing:.06em;padding:2px 8px;border-radius:6px;background:var(--soft);user-select:all}
.uf-sectors{border:0;padding:0;margin:0}
.uf-sectors legend{font-size:14px;font-weight:500;color:var(--label);margin-bottom:6px;padding:0}
.uf-list{padding-left:30px}
.uf-actions{display:flex;gap:8px;justify-content:flex-end;margin-top:8px}
.roles{margin:0;padding:4px 20px 16px}
.roles dt{font-weight:600;margin-top:10px}
.roles dd{margin:2px 0 0;color:var(--muted);font-size:14px}
.small.pad{padding:4px 20px 16px;margin:0}
/* Ce que le rôle ne permet pas n''est pas proposé (le serveur le refuserait). */
.no-creation #newDossier,.no-creation [data-new],.no-creation #saveAs,
.no-suppression [data-delete],
.no-modification #save,.no-modification #reset,.no-modification .sig-pad,
.no-exportation #a4Link,.no-exportation #a4Print,
.no-publication #newSector,.no-publication #newDocument,.no-publication #addDocument,.no-publication #sectorLetterhead,
.no-publication #renameSector,.no-publication #deleteSector,.no-publication #editDomain,.no-publication #letterheadLink,
.no-publication #copyDomain,.no-publication #moveDocument,.no-publication #deleteDomain{display:none!important}
@media (max-width:640px){.me-name{position:absolute;width:1px;height:1px;margin:-1px;overflow:hidden;clip:rect(0 0 0 0);white-space:nowrap}.usermenu summary{padding:0 4px}main.auth{padding-top:24px}.auth-card{padding:22px 18px 18px}}
#userForm{display:flex;flex-direction:column;gap:16px}
#userForm .ed-fld{margin:0}
.usermenu .menu button,.more .menu button{margin:0;cursor:pointer;font:inherit;font-size:14px}
#sections .in:disabled{background:var(--soft);color:var(--text2);cursor:default}
/* M09 — circuit du dossier */
.wf{font-size:12.5px;font-weight:600;padding:2px 10px;border-radius:999px;background:var(--soft);color:var(--text2);white-space:nowrap}
.wf.wait{background:var(--accent-bg);color:var(--accent-text)}
.wf.ok{background:var(--ok-bg);color:var(--ok)}
.wf.bad{background:var(--err-bg);color:var(--err)}
.flow{margin:0 0 16px;padding:14px 16px;background:var(--card);border:1px solid var(--line);border-radius:12px;display:flex;flex-direction:column;gap:12px}
.flow-head{display:flex;flex-wrap:wrap;align-items:center;gap:8px 10px}
.flow-title{margin:0;font-size:14px;font-weight:600;color:var(--label)}
.flow-who{font-size:13.5px;color:var(--muted)}
.v-altered{margin:.5rem 0;padding:.5rem .75rem;border-left:3px solid var(--danger);background:var(--err-bg);color:var(--err);font-size:14px}
.nc-hint{margin:0;font-size:14px;color:var(--muted)}
.nc-list{list-style:none;margin:0;padding:0;display:flex;flex-direction:column;gap:10px}
.nc-list li{padding:10px 12px;border:1px solid var(--line);border-radius:10px;display:flex;flex-wrap:wrap;align-items:center;gap:8px 12px}
.nc-main{flex:1 1 16rem;min-width:0}
.nc-main p{margin:0}
.nc-value{font-weight:600;overflow-wrap:anywhere;white-space:pre-wrap}
.nc-meta{font-size:13px;color:var(--muted)}
.nc-acts{display:flex;gap:8px}
.flow-version{margin:.25rem 0 0;font-size:13.5px;color:var(--muted)}
.upgrade-list,.impact-list{list-style:none;margin:0;padding:0;display:flex;flex-direction:column;gap:6px;font-size:14px}
.upgrade-list li,.impact-list li{display:flex;flex-wrap:wrap;align-items:baseline;gap:6px 8px}
.upgrade-list li.confirm{font-weight:600}
.impact-sum{margin:.75rem 0 0;font-size:13.5px;color:var(--muted)}
.flow-version strong{color:var(--text)}
.flow-actions{display:flex;flex-wrap:wrap;gap:8px;align-items:center}
.flow-actions button{margin:0}
.flow-actions button:disabled{opacity:.6;cursor:not-allowed}
.flow-why{flex-basis:100%;margin:0;font-size:13px;color:var(--text3)}
.flow-history summary{cursor:pointer;min-height:32px;display:flex;align-items:center;font-size:14px;font-weight:500;color:var(--accent)}
.flow-events{list-style:none;margin:8px 0 0;padding:0;display:flex;flex-direction:column;gap:10px}
.flow-events li{padding-left:12px;border-left:2px solid var(--line)}
.flow-events p{margin:0}
.ev-head{font-size:14px;color:var(--text)}
.ev-head .muted{color:var(--muted)}
.ev-meta{font-size:12.5px;color:var(--muted)}
.ev-comment{margin-top:4px!important;font-size:14px;color:var(--text2);white-space:pre-wrap;overflow-wrap:anywhere}
.flow-comment{margin-top:12px;display:flex;flex-direction:column;gap:6px}
.flow-comment label{font-size:14px;font-weight:500;color:var(--label)}
.flow-comment .merr{margin:0;font-size:13px;color:var(--err)}
.flow-comment .merr:empty{display:none}
.flow-comment button{align-self:flex-start;margin:0}
.dossier-locked #save,.dossier-locked #reset,.dossier-locked .sig-pad{display:none}
/* M13 — journal et versions */
.jfilter{display:grid;grid-template-columns:repeat(auto-fit,minmax(220px,1fr));align-items:end;gap:12px 16px;padding:16px 20px;margin-bottom:12px}
/* Les boutons dans la dernière colonne de la dernière ligne, jamais une case seule à la ligne. */
.jfilter .jf-actions{grid-column-end:-1}
.jfilter .ed-fld{margin:0}
.j-k{color:var(--text2);font-weight:500}
.jf-actions{display:flex;gap:8px;align-items:flex-end;justify-content:flex-end}
.jf-actions button{margin:0}
.jlist{list-style:none;margin:0;padding:4px 20px 16px;display:flex;flex-direction:column}
.jlist li{padding:12px 0;border-bottom:1px solid var(--soft)}
.jlist li:last-child{border-bottom:0}
.jlist p{margin:0}
.jlist.compact{padding:8px 0 0}
.jlist.compact li{padding:8px 0 8px 12px;border-bottom:0;border-left:2px solid var(--line);margin-bottom:8px}
.jlist li.refused{border-left:3px solid var(--err);padding-left:10px}
.j-head{font-size:14px;color:var(--text);overflow-wrap:anywhere}
.j-head .muted{color:var(--muted)}
.j-head a{color:var(--accent)}
.j-change{margin-top:4px!important;font-size:14px;overflow-wrap:anywhere}
.j-old{color:var(--muted);text-decoration:line-through}
.j-none{color:var(--muted);font-style:italic}
.j-new{color:var(--text);font-weight:500}
.j-detail{margin-top:2px!important;font-size:13px;color:var(--text3);overflow-wrap:anywhere}
.vlist{list-style:none;margin:0;padding:0;display:flex;flex-direction:column;gap:12px}
.vlist>li{display:flex;gap:16px;align-items:flex-start;flex-wrap:wrap;padding:16px 20px;background:var(--card);border:1px solid var(--line);border-radius:12px}
.v-diff li{margin:2px 0}
.v-main{flex:1;min-width:240px}
.v-main h2{margin:0 0 2px;font-size:15px}
.v-diff{margin:8px 0 0;padding-left:18px;font-size:14px;color:var(--text2)}
p.v-diff{padding-left:0}
.vlist button{margin:0}
.no-publication [data-restore]{display:none}
/* M11 : tableau de bord et recherche */
.top nav{display:flex;gap:2px}
/* Sans barre latérale (moins de 1100 px), la navigation de l''espace a sa propre
   rangée, qui défile de côté : la première garde le logo, la recherche, la
   langue, le thème et le compte, sans rien écraser ni déborder. */
@media (max-width:1099px){.top .wrap{flex-wrap:wrap;height:auto;min-height:64px;padding-top:5px;padding-bottom:5px;row-gap:2px}#mainNav{order:5;flex-basis:100%;overflow-x:auto;margin:0 -6px;scrollbar-width:none}#mainNav .navlink{white-space:nowrap}}
/* L''en-tête y fait deux rangées : ce qui colle sous lui descend d''autant. */
@media (min-width:641px) and (max-width:1099px){aside.side,.lh-preview{top:124px}section.card{scroll-margin-top:120px}}
/* En trois rangées (640 px et moins), l''en-tête défile avec la page au lieu de rester collé. */
@media (max-width:640px){.top{position:relative}}
@media (max-width:640px){.top .wrap{flex-wrap:wrap;height:auto;min-height:56px;padding-top:6px;padding-bottom:4px;row-gap:0}.top nav{order:5;flex-basis:100%;overflow-x:auto;margin:0 -6px}.top nav .navlink{white-space:nowrap}}
/* Sur téléphone, un fondu à droite montre que la navigation défile. */
@media (max-width:640px){#mainNav{-webkit-mask-image:linear-gradient(90deg,#000 calc(100% - 28px),transparent);mask-image:linear-gradient(90deg,#000 calc(100% - 28px),transparent)}}
.tiles{display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:12px;margin:0 0 16px;padding:0;list-style:none}
.tile{display:flex;flex-direction:column;gap:4px;padding:14px 16px;border-radius:12px;background:var(--card);border:1px solid var(--line);color:var(--text);text-decoration:none;min-height:44px;box-shadow:var(--shadow);transition:transform .2s ease,box-shadow .2s ease}
.tile:hover{transform:translateY(-2px);box-shadow:var(--shadow-lg)}
a.tile:hover{border-color:var(--input-line-hover)}
.tile .n{font-size:30px;font-weight:800;line-height:1.1;letter-spacing:-.02em;color:var(--strong);font-variant-numeric:tabular-nums}
.tile .t{font-size:13.5px;color:var(--text2)}
.dash{display:grid;grid-template-columns:minmax(0,1.6fr) minmax(0,1fr);gap:16px;align-items:start}
.dash-col{display:flex;flex-direction:column;gap:16px;min-width:0}
@media (max-width:1000px){.dash{grid-template-columns:minmax(0,1fr)}}
.tone-draft{--tone:#8a9bb0}.tone-sent{--tone:#3d9bd8}.tone-ok{--tone:#10b981}.tone-bad{--tone:#e5484d}.tone-arch{--tone:#0e2a47}.tone-wait{--tone:#f5b82e}
:root[data-theme=dark] .tone-arch{--tone:#6b86a3}
@media (prefers-color-scheme:dark){:root:not([data-theme=light]) .tone-arch{--tone:#6b86a3}}
.tile[class*=tone-]{position:relative;overflow:hidden}
.tile[class*=tone-]::before{content:"";position:absolute;left:0;top:0;right:0;height:3px;background:var(--tone)}
.tile .t{display:flex;align-items:center;gap:6px}
.tdot{flex:none;width:8px;height:8px;border-radius:50%;background:var(--tone)}
.tbar{display:block;height:4px;margin-top:6px;border-radius:2px;background:var(--seg);overflow:hidden}
.tbar i,.mbar i{display:block;height:100%;width:var(--pct,0);border-radius:inherit;background:var(--tone);transition:width .9s cubic-bezier(.2,.7,.2,1)}
.dcard header{align-items:center;padding-top:16px}
.hic{flex:none;width:32px;height:32px;border-radius:10px;display:grid;place-items:center;background:var(--accent-bg)}
.hic svg,.qic svg{width:18px;height:18px;fill:none;stroke:var(--accent);stroke-width:2;stroke-linecap:round;stroke-linejoin:round}
.cpill{margin-left:auto;min-width:26px;height:24px;padding:0 8px;border-radius:999px;display:inline-grid;place-items:center;background:var(--seg);color:var(--text2);font-size:12.5px;font-weight:700;font-variant-numeric:tabular-nums}
.mbar{display:block;height:6px;border-radius:3px;background:var(--seg);overflow:hidden}
.mbars .mbar{flex-basis:100%}
.mbars .mbar i{background:var(--grad)}
.rlist{list-style:none;margin:0;padding:4px 20px 12px}
.rlist li{display:flex;flex-wrap:wrap;align-items:center;gap:4px 10px;padding:10px 0;border-bottom:1px solid var(--soft)}
.rlist li:last-child{border-bottom:0}
.rlist a.rname{font-weight:600;color:var(--text);min-height:24px;display:inline-flex;align-items:center;overflow-wrap:anywhere}
.rlist .ev-meta{flex-basis:100%;margin:0}
.rlist .empty-line{color:var(--muted)}
.sresults-head{display:flex;flex-wrap:wrap;align-items:center;gap:8px 12px;margin:0 0 12px}
.sresults-head .sub{margin:0;flex:1}
.no-exportation #exportCsv{display:none}
.dash-more{padding:0 20px 16px;margin:0}
/* M14 : paramètres */
.org-name{font-size:13px;color:var(--muted);padding-left:12px;border-left:1px solid var(--line);max-width:240px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
@media (max-width:900px){.org-name{display:none}}
.settings{display:grid;grid-template-columns:repeat(auto-fit,minmax(340px,1fr));gap:16px;align-items:start}
@media (max-width:640px){.settings{grid-template-columns:minmax(0,1fr)}}
.set-body{padding:4px 20px 20px;display:flex;flex-direction:column;gap:12px}
.set-body p{margin:0}
.set-body .ed-fld{margin:0}
.set-h3{font-size:15px;margin:8px 0 0}
.set-body .jf-actions{display:flex;justify-content:flex-end}
.status-dl{margin:0;display:flex;flex-direction:column}
.status-dl>div{display:flex;flex-wrap:wrap;justify-content:space-between;gap:2px 12px;padding:8px 0;border-bottom:1px solid var(--soft)}
.status-dl>div:last-child{border-bottom:0}
.status-dl dt{color:var(--text2)}
.status-dl dd{margin:0;font-weight:600;text-align:right;overflow-wrap:anywhere}
.status-dl dd.status-path{flex-basis:100%;text-align:left;font-weight:400;font-size:12px;color:var(--muted)}
.set-col{display:flex;flex-direction:column;gap:16px;min-width:0}
.set-body .merr{font-size:13px;color:var(--err)}
.set-body .merr:empty{display:none}
.set-body .hint{font-size:13px;color:var(--muted);margin:4px 0 0}
/* M02 : domaines décrits, catégorie, état */
.dbadges{display:flex;flex-wrap:wrap;gap:6px}
.dbadges:empty{display:none}
.sector-desc{margin:0 0 12px;color:var(--text2);max-width:70ch}
.sector-note{margin:0 0 16px;padding:10px 14px;border-radius:8px;background:var(--warn-bg);border:1px solid var(--warn-line);color:var(--text)}
details.archived{margin:8px 0 16px}
details.archived>summary{cursor:pointer;min-height:44px;display:flex;align-items:center;color:var(--text2);font-weight:600}
.sector .tdesc{font-size:13.5px;color:var(--text2);line-height:1.45}
/* M08 : règles et contrôles */
.ed-cond{border:1px solid var(--line);border-radius:8px;padding:10px 12px 12px;margin:0;display:grid;grid-template-columns:repeat(auto-fit,minmax(160px,1fr));gap:10px 12px}
.ed-cond legend{font-weight:600;font-size:13.5px;padding:0 4px}
.ed-cond .ed-fld{margin:0}
/* La liste des contrôles de cohérence (pas les groupes de cases à cocher, plus haut). */
ol.ed-checks{list-style:none;margin:0 0 12px;padding:0;display:flex;flex-direction:column;gap:12px}
ol.ed-checks fieldset{border:1px solid var(--line);border-radius:8px;padding:10px 12px 12px;margin:0}
ol.ed-checks legend{font-weight:600;font-size:13.5px;padding:0 4px}
.ed-chk-row{display:grid;grid-template-columns:repeat(auto-fit,minmax(170px,1fr));gap:10px 12px;margin-bottom:8px}
.ed-chk-row .ed-fld{margin:0}
.ed-chk-row .wide{grid-column:1/-1}
/* M12 : modèle d''impression */
.lh-layout-box,.lh-excl{border:1px solid var(--line);border-radius:8px;padding:10px 14px 14px;margin:4px 0 0;display:flex;flex-direction:column;gap:10px}
.lh-layout-box legend,.lh-excl legend{font-weight:600;font-size:14px;padding:0 4px}
.lh-excl-list{display:grid;grid-template-columns:repeat(auto-fill,minmax(180px,1fr));gap:2px 12px}
.lh-foot-prev{margin:12px 0 0;padding-top:6px;border-top:1px solid #ccc;font-size:8pt;color:#555;text-align:center}
.sheet .sheet-foot{margin-top:14pt;padding-top:5pt;border-top:.5pt solid #bbb;font-size:7.5pt;line-height:1.35;color:#555;text-align:center}
@media print{.sheet.has-foot{padding-bottom:16mm}.sheet .sheet-foot{position:fixed;left:0;right:0;bottom:0;margin:0;background:#fff}}
.sheet .doc-title{margin:10pt 0 8pt;text-align:center;font-size:16pt;letter-spacing:.06em;text-transform:uppercase}
/* M08 : taux de taxe */
.tax-row{display:grid;grid-template-columns:1fr 8rem auto;gap:8px 12px;align-items:end;margin-bottom:8px}
@media (max-width:480px){.tax-row{grid-template-columns:1fr 6rem}.tax-row button{grid-column:1/-1;justify-self:start}}
/* M01 : organisations */
.top .org-logo-box{display:inline-flex;align-items:center}.top .org-logo{height:28px;width:auto;max-width:96px;object-fit:contain;border-radius:4px;margin-left:8px}
.org-list{list-style:none;margin:0;padding:0;display:flex;flex-direction:column;gap:12px}
.org-card{display:flex;flex-wrap:wrap;gap:12px;align-items:center;justify-content:space-between;padding:14px 18px}
.org-card.suspended{border-style:dashed}
.org-title{margin:0 0 4px;font-size:17px;display:flex;flex-wrap:wrap;gap:6px;align-items:center}
.org-admins{margin:4px 0 0;font-size:14px}
.org-actions{display:flex;flex-wrap:wrap;gap:8px}
.badge.warn{background:var(--warn-bg);color:var(--warn-text)}
.set-logo{display:flex;flex-wrap:wrap;gap:10px;align-items:center}
.set-logo img{height:48px;width:auto;max-width:160px;object-fit:contain;border:1px solid var(--line);border-radius:6px;padding:4px;background:#fff}
.portal{display:flex;flex-direction:column;gap:16px}
.pcols{columns:3 300px;column-gap:16px;margin-bottom:-16px}
.pcols>section{break-inside:avoid;margin:0 0 16px;width:100%}
.pblock h3{margin:0;font-size:15px}
.pbody{padding:8px 20px 18px}
section.card.pwelcome{position:relative;overflow:hidden;background:linear-gradient(120deg,#0e2a47 0%,#123a5f 55%,#175a8a 100%);border:0;box-shadow:var(--shadow-lg)}
/* Le texte s''arrête avant le point lumineux (170 px du bord droit) : il ne passe jamais dessous. */
.pwelcome .pbody{position:relative;padding:28px 32px;max-width:760px;margin-right:200px}
.pwelcome .plabel{color:#9ad8f5}
.pwelcome .pheading{color:#fff;font-size:24px;letter-spacing:-.01em}
.pwelcome .ptext{color:#d7e7f5;font-size:15px}
.pbeam{position:absolute;right:-60px;top:-140px;width:460px;height:460px;border-radius:50%;background:conic-gradient(from 180deg,transparent 0 40deg,rgba(91,192,235,.22) 60deg,transparent 80deg,transparent 360deg);animation:pbeam 14s linear infinite;pointer-events:none}
.pbeam::after{content:"";position:absolute;left:50%;top:50%;width:18px;height:18px;margin:-9px;border-radius:50%;background:#f5b82e;box-shadow:0 0 24px 8px rgba(245,184,46,.45)}
@keyframes pbeam{to{transform:rotate(360deg)}}
/* Sur téléphone, le point dans le coin, au-dessus du titre : le texte garde toute la largeur. */
@media (max-width:640px){.pwelcome .pbody{padding:22px 20px;margin-right:0}.pwelcome .pheading{font-size:20px}.pbeam{right:-206px;top:-206px}}
.plabel{margin:0;font-size:13px;font-weight:600;color:var(--accent-text);text-transform:uppercase;letter-spacing:.04em}
.pheading{margin:6px 0 4px;font-size:20px;font-weight:700;color:var(--text)}
.ptext{margin:4px 0 0;font-size:14px;color:var(--text2);white-space:pre-line}
.pempty{margin:0;padding:4px 20px 16px;font-size:14px;color:var(--muted)}
.plist{list-style:none;margin:0;padding:4px 20px 14px;display:flex;flex-direction:column;gap:12px}
.pannounce{padding:10px 12px;border-radius:10px;border:1px solid var(--line);background:var(--bg)}
.pannounce.important{border-color:var(--warn-line);background:var(--warn-bg)}
.pannounce.important strong,.pannounce.important .ptext{color:var(--warn-strong)}
.pevent{display:flex;gap:12px;align-items:flex-start}
.pday{display:flex;flex-direction:column;align-items:center;min-width:52px;padding:6px 4px;border-radius:12px;background:var(--grad-deep);color:#fff;font-size:12px;font-weight:600;text-transform:uppercase;box-shadow:0 6px 14px rgba(14,42,71,.2)}
.pday .n{font-size:22px;line-height:1.1}
.pblock h3.psub{margin:6px 20px 0;font-size:14px;color:var(--label)}
.pquick-list{padding:4px 20px 8px;grid-template-columns:repeat(auto-fill,minmax(min(100%,240px),1fr))}
.dash-more a{color:var(--accent);font-weight:600}
.pquick-list .qt{font-weight:600;color:var(--accent-label)}
.tile.qtile{flex-direction:row;align-items:center;gap:12px}
.qic{flex:none;width:42px;height:42px;border-radius:12px;display:grid;place-items:center;background:var(--accent-bg);transition:background .2s ease}
.qic svg{width:20px;height:20px}
.qtile:hover .qic{background:var(--grad)}
.qtile:hover .qic svg{stroke:#fff}
.qtx{flex:1;display:flex;flex-direction:column;gap:2px;min-width:0}
.qgo{color:var(--faint);font-size:18px;transition:transform .2s ease,color .2s ease}
.qtile:hover .qgo{transform:translateX(3px);color:var(--accent)}
.pbig{margin:0;font-size:14px;color:var(--muted)}
.pbig .n{font-size:32px;font-weight:800;color:var(--strong);letter-spacing:-.02em;margin-right:4px;font-variant-numeric:tabular-nums}
.srows{list-style:none;margin:10px 0 0;padding:0;display:flex;flex-direction:column;gap:2px}
.srows a{display:flex;align-items:center;gap:10px;min-height:40px;padding:4px 8px;margin:0 -8px;border-radius:8px;color:var(--text);text-decoration:none;font-size:14px}
.srows a:hover{background:var(--hover)}
.srows .st{width:92px;flex:none}
.srows .mbar{flex:1}
.srows .sn{min-width:28px;text-align:right;font-weight:700;font-variant-numeric:tabular-nums}
.pe-actions{display:flex;gap:8px;flex-wrap:wrap}
.pe-blocks{list-style:none;margin:0;padding:0;display:flex;flex-direction:column;gap:12px}
.pe-block{border:1px solid var(--soft);border-radius:10px;padding:12px;background:var(--bg)}
.pe-bhead{display:flex;align-items:center;gap:8px;flex-wrap:wrap}
.pe-bhead .check{flex:1;font-weight:600;min-height:40px}
.pe-bmove{display:flex;gap:6px}
.pe-bmove .ghost.small,.pe-item>.ghost.small{min-width:44px;min-height:40px}
.pe-item{border:1px solid var(--soft);border-radius:10px;padding:12px;margin:0 0 12px;min-width:0}
.pe-item legend{font-size:14px;font-weight:600;color:var(--label);padding:0 4px}
.pe-item>.ghost.small{margin-top:10px}
.pe-pvbar{display:flex;align-items:flex-end;gap:12px;flex-wrap:wrap;margin-bottom:8px}
.pe-preview{margin-top:16px}
.pe-preview #pePreview{border:1px dashed var(--line);border-radius:12px;padding:12px;background:var(--bg)}
/* Page publique (sans compte) */
main.public{padding:0 0 0}
.sp-in{max-width:1440px;margin:0 auto;padding:0 32px}
.is-public .top .wrap{max-width:1440px}
.hbreak{display:none}
#langBox{display:contents}
.sp-editbar{padding-top:12px;display:flex;justify-content:flex-end}
.sp-hero{position:relative;overflow:hidden;background:radial-gradient(60% 80% at 15% 0%,rgba(61,155,216,.16),transparent 60%),radial-gradient(50% 70% at 90% 10%,rgba(91,192,235,.14),transparent 60%),radial-gradient(40% 50% at 70% 100%,rgba(245,184,46,.10),transparent 70%),var(--bg);border-bottom:1px solid var(--line)}
.sp-beam{position:absolute;left:50%;top:-40%;width:160%;height:180%;transform:translateX(-50%);background:conic-gradient(from 200deg at 50% 0%,transparent 0deg,rgba(91,192,235,.14) 12deg,rgba(245,184,46,.10) 18deg,transparent 30deg);pointer-events:none;animation:sweep 14s ease-in-out infinite alternate}
@keyframes sweep{from{transform:translateX(-50%) rotate(-18deg)}to{transform:translateX(-50%) rotate(18deg)}}
.sp-hero-in{position:relative}
.sp-hero-in.centered{text-align:center;justify-items:center}
.sp-hero-in.centered .sp-title{margin-inline:auto}
.sp-hero-in.centered .sp-lead{margin-inline:auto}
.sp-hero-in.centered .sp-actions{justify-content:center}
.sp-hero-text{animation:rise .7s cubic-bezier(.2,.7,.2,1) both}
@keyframes rise{from{transform:translateY(18px)}to{transform:none}}
.sp-grad{background:var(--grad);-webkit-background-clip:text;background-clip:text;color:transparent;background-size:200% 100%;animation:shine 6s ease-in-out infinite alternate}
@keyframes shine{from{background-position:0 0}to{background-position:100% 0}}
.sp-hero-in{padding-top:72px;padding-bottom:80px;display:grid;gap:40px;align-items:center}
.sp-hero-in.with-image{grid-template-columns:minmax(0,1.1fr) minmax(0,1fr)}
.sp-eyebrow{display:inline-flex;align-items:center;gap:8px;margin:0 0 18px;padding:6px 14px;border-radius:999px;background:var(--card);border:1px solid var(--line);box-shadow:var(--shadow);font-size:13px;font-weight:600;letter-spacing:.06em;text-transform:uppercase;color:var(--accent-label)}
.sp-eyebrow::before{content:"";width:8px;height:8px;border-radius:50%;background:var(--beacon);box-shadow:0 0 0 4px rgba(245,184,46,.25);animation:beacon 2.8s ease-in-out infinite}
.sp-title{margin:0;font-size:clamp(34px,5.2vw,60px);line-height:1.06;letter-spacing:-.035em;font-weight:800;color:var(--strong);max-width:20ch}
.sp-lead{margin:20px 0 0;font-size:19px;line-height:1.6;color:var(--text2);max-width:62ch}
.sp-actions{display:flex;flex-wrap:wrap;gap:12px;margin-top:32px}
.sp-site .primary,.public .primary{background:linear-gradient(120deg,#175a8a,#1f6fa8 50%,#2577b3);border-color:transparent;box-shadow:0 8px 20px rgba(31,111,168,.30);transition:transform .2s ease,box-shadow .2s ease}
.sp-site .primary:hover,.public .primary:hover{transform:translateY(-2px);box-shadow:0 12px 28px rgba(31,111,168,.38)}
.sp-hero-img{width:100%;aspect-ratio:4/3;object-fit:cover;border-radius:20px;border:1px solid var(--line);background:var(--soft);box-shadow:var(--shadow-lg)}
.sp-sec{padding:72px 0;scroll-margin-top:64px}
.sp-alt{background:var(--card);border-top:1px solid var(--line);border-bottom:1px solid var(--line)}
.sp-h{margin:0 0 28px;font-size:clamp(26px,3.2vw,36px);letter-spacing:-.025em;font-weight:800;color:var(--strong)}
.sp-grid{list-style:none;margin:0;padding:0;display:grid;grid-template-columns:repeat(auto-fill,minmax(280px,1fr));gap:24px}
.sp-card{background:var(--card);border:1px solid var(--line);border-radius:18px;padding:28px;box-shadow:var(--shadow);transition:transform .25s ease,box-shadow .25s ease,border-color .25s ease}
.sp-card:hover{transform:translateY(-4px);box-shadow:var(--shadow-lg);border-color:var(--sel-line)}
.sp-alt .sp-card{background:var(--bg)}
.sp-card h3,.sp-card h4,.sp-card h5{margin:14px 0 8px;font-size:19px;letter-spacing:-.01em;color:var(--strong)}
.sp-card p{margin:6px 0 0;color:var(--text3);line-height:1.6}
.sp-ic{display:inline-grid;place-items:center;width:56px;height:56px;border-radius:16px;color:#fff;transition:transform .3s ease}
.sp-ic svg{width:28px;height:28px;fill:none;stroke:currentColor;stroke-width:1.8;stroke-linecap:round;stroke-linejoin:round}
.sp-card:hover .sp-ic{transform:scale(1.08) rotate(-4deg)}
.sp-ic-0{background:linear-gradient(135deg,#1f6fa8,#3d9bd8);box-shadow:0 8px 18px rgba(31,111,168,.35)}
.sp-ic-1{background:linear-gradient(135deg,#6d28d9,#8b5cf6);box-shadow:0 8px 18px rgba(109,40,217,.30)}
.sp-ic-2{background:linear-gradient(135deg,#047857,#10b981);box-shadow:0 8px 18px rgba(4,120,87,.30)}
.sp-ic-3{background:linear-gradient(135deg,#b45309,#f59e0b);box-shadow:0 8px 18px rgba(180,83,9,.30)}
.sp-ic-4{background:linear-gradient(135deg,#be185d,#ec4899);box-shadow:0 8px 18px rgba(190,24,93,.30)}
.sp-ic-5{background:linear-gradient(135deg,#0e7490,#06b6d4);box-shadow:0 8px 18px rgba(14,116,144,.30)}
.rv{transform:translateY(26px);transition:transform .6s cubic-bezier(.2,.7,.2,1) var(--rv-d,0ms)}
.rv.rv-in{transform:none}
.sp-card.rv{transition:transform .6s cubic-bezier(.2,.7,.2,1) var(--rv-d,0ms),box-shadow .25s ease,border-color .25s ease}
.sp-card.rv-in:hover{transform:translateY(-4px)}
.sp-news{grid-template-columns:repeat(auto-fill,minmax(300px,1fr))}
.sp-news-img{display:block;width:calc(100% + 44px);margin:-22px -22px 14px;aspect-ratio:16/9;object-fit:cover;border-radius:14px 14px 0 0;background:var(--soft)}
.sp-badge{display:inline-block;font-size:12px;font-weight:600;padding:3px 10px;border-radius:999px;background:var(--accent-bg);color:var(--accent-text)}
.sp-annonce .sp-badge{background:var(--warn-bg);color:var(--warn-text)}
.sp-annonce{border-color:var(--warn-line)}
.sp-meta{font-size:13px;color:var(--muted)!important}
.sp-empty{color:var(--muted)}
.sp-events{list-style:none;margin:0;padding:0;display:grid;gap:12px;grid-template-columns:repeat(auto-fill,minmax(320px,1fr))}
.sp-events li{background:var(--card);border:1px solid var(--line);border-radius:14px;padding:16px}
.sp-events h3,.sp-events h4,.sp-events h5{margin:0 0 4px;font-size:16px}
.sp-events p{margin:4px 0 0}
.sp-chips{list-style:none;margin:0;padding:0;display:flex;flex-wrap:wrap;justify-content:center;gap:16px}
.sp-chips li{display:flex;flex-direction:column;align-items:center;gap:12px;width:168px;padding:22px 14px 18px;border-radius:18px;border:1px solid var(--line);background:var(--card);box-shadow:var(--shadow);font-weight:600;font-size:15px;color:var(--strong);text-align:center;transition:transform .25s ease,box-shadow .25s ease,border-color .25s ease}
.sp-chips li:hover{transform:translateY(-4px);box-shadow:var(--shadow-lg);border-color:var(--sel-line)}
.sp-chips li:hover .sp-ic{transform:scale(1.08) rotate(-4deg)}
.sp-chips .sp-ic{width:52px;height:52px;border-radius:15px}
.sp-chips .sp-ic svg{width:26px;height:26px}
.sp-chips li.rv-in:hover{transform:translateY(-4px)}
.sp-sectors{padding:56px 0}
.sp-sectors .sp-h{text-align:center;margin-bottom:32px}
.sp-cta{padding:56px 24px 80px;text-align:center}
.sp-cta .sp-in{max-width:1200px;background:linear-gradient(120deg,#0e2a47,#175a8a 55%,#1f6fa8);border-radius:28px;padding:56px 32px;color:#fff;box-shadow:var(--shadow-lg);position:relative;overflow:hidden}
.sp-cta .sp-in::after{content:"";position:absolute;right:-80px;top:-80px;width:260px;height:260px;border-radius:50%;background:radial-gradient(circle,rgba(245,184,46,.35),transparent 70%);pointer-events:none}
.sp-cta .sp-h{color:#fff}
.sp-cta p{color:#dcecf8!important}
.sp-cta .primary{background:#fff!important;color:#0e2a47;border-color:#fff;box-shadow:0 8px 20px rgba(0,0,0,.25)}
.sp-cta .ghost{background:transparent;color:#fff;border-color:rgba(255,255,255,.6)}
.sp-cta .ghost:hover{background:rgba(255,255,255,.12)}
.sp-cta .sp-in{display:flex;flex-direction:column;align-items:center}
.sp-cta .sp-h{margin-bottom:8px}
.sp-cta p{margin:0;color:var(--text2);font-size:17px}
.sp-cta .sp-actions{justify-content:center}
.sp-foot{background:var(--card);border-top:1px solid var(--line);padding:28px 0 40px;font-size:14px;color:var(--muted)}
.sp-foot-links{list-style:none;margin:0;padding:0;display:flex;flex-wrap:wrap;gap:4px 20px}
.sp-foot a{color:var(--text2);display:inline-flex;min-height:44px;align-items:center}
.sp-foot-info,.sp-copy{margin:8px 0 0}
.sp-page{padding-top:32px;padding-bottom:64px}
.sp-page h1{margin-bottom:12px}
.sp-page .crumb{margin:0 0 12px}
.sp-prose{max-width:70ch;font-size:16px;color:var(--text2)}
.sp-prose p{margin:0 0 14px}
.sp-two{display:grid;grid-template-columns:minmax(0,1.4fr) minmax(0,1fr);gap:24px;align-items:start;margin-top:24px}
.sp-form{padding:24px;display:flex;flex-direction:column;gap:16px;max-width:720px;margin-top:24px}
.sp-two .sp-form{margin-top:0}
.sp-form .fld{display:flex;flex-direction:column;gap:6px}
.sp-form label{font-size:14px;font-weight:500;color:var(--label)}
.sp-form .hint{margin:0;font-size:13px;color:var(--muted)}
.sp-form .primary{align-self:flex-start}
.sp-consent{align-items:flex-start;line-height:1.5}
.sp-consent input{margin-top:2px;flex:none}
.hp{position:absolute;left:-10000px;width:1px;height:1px;overflow:hidden}
.sp-coords{background:var(--card);border:1px solid var(--line);border-radius:12px;padding:20px 24px;margin:0}
.sp-coords dt{font-size:13px;color:var(--muted);margin-top:10px}
.sp-coords dt:first-child{margin-top:0}
.sp-coords dd{margin:2px 0 0;font-weight:500}
.sp-done{padding:24px;max-width:720px;margin-top:24px}
.sp-done h2{margin:0 0 8px}
.sp-done p{margin:0 0 16px}
.sp-preview{margin-top:16px;border:1px dashed var(--input-line);border-radius:12px;overflow:hidden}
.sp-preview:empty{display:none}
.sp-preview .sp-title{font-size:30px}
.sp-preview .sp-hero-in{padding-top:32px;padding-bottom:32px}
.sp-preview .sp-sec,.sp-preview .sp-cta{padding:32px 0}
.sp-preview .sp-in{padding-left:20px;padding-right:20px}
.sp-thumb{display:flex;align-items:center;gap:12px;margin-bottom:8px}
.sp-thumb-img{width:120px;height:72px;object-fit:cover;border-radius:8px;border:1px solid var(--line)}
.rq-list{list-style:none;margin:0 0 24px;padding:0;display:flex;flex-direction:column;gap:12px}
.rq-card{padding:18px 20px}
.rq-card h3{margin:8px 0 2px;font-size:17px}
.rq-head{font-size:14px;color:var(--text2)}
.rq-msg{margin-top:8px;color:var(--text2)}
.rq-msg p{margin:0 0 8px}
.rq-actions{display:flex;flex-wrap:wrap;gap:10px;margin-top:12px}
.rq-notice{padding:16px 20px;margin-bottom:20px;background:var(--ok-bg);color:var(--text)}
.rq-pw{font-family:ui-monospace,monospace;font-size:16px}
#requestsView h2{font-size:18px;margin:0 0 12px}
@media (max-width:820px){
  .sp-in{padding-left:16px;padding-right:16px}
  .sp-hero-in{padding-top:48px;padding-bottom:52px}
  .sp-hero-in.with-image,.sp-two{grid-template-columns:1fr}
  .sp-title{font-size:34px}
  .sp-lead{font-size:17px}
  .sp-sec{padding:48px 0}
  .sp-cta{padding:40px 16px 56px}
  .sp-cta .sp-in{padding:40px 20px;border-radius:22px}
  .sp-h{font-size:26px;margin-bottom:20px}
  .sp-card{padding:24px}
  .sp-chips{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:12px}
  .sp-chips li{width:auto}
  .sp-sectors{padding:44px 0}
  .sp-events,.sp-news{grid-template-columns:1fr}
  #publicNav{display:none}
}
@media (max-width:640px){.top .wrap{column-gap:8px}#navLogin{padding:0 12px;font-size:14px}}
@media (max-width:640px){#navLogin,#userMenu{order:1}.hbreak{display:block;order:2;flex-basis:100%;height:0}#langBox>*,#theme{order:3}.top .wrap{padding-bottom:8px;row-gap:6px}}
html.i18n-wait body{visibility:hidden}
@media (prefers-reduced-motion:reduce){*,*::before,*::after{animation:none!important;transition:none!important}.rv{transform:none}}
/* Les marges de côté seulement : le haut et le bas (bandeau, pages) restent. */
@media (max-width:900px){.sp-in{padding-left:16px;padding-right:16px}}
#editorForm>section[aria-labelledby=edPreviewHead]:focus-visible{outline:3px solid var(--accent);outline-offset:2px}
/* Palette de commandes (Ctrl+K) */
.cmdk-btn{display:inline-flex;align-items:center;gap:8px;min-height:40px;min-width:44px;padding:0 8px 0 12px;border:1px solid var(--input-line);border-radius:10px;background:var(--input-bg);color:var(--muted);font:inherit;font-size:14px;cursor:pointer;margin-right:4px;transition:border-color .15s ease,box-shadow .15s ease}
.cmdk-btn:hover{border-color:var(--input-line-hover);color:var(--text2)}
.cmdk-btn:focus-visible{outline:none;border-color:var(--accent);box-shadow:0 0 0 4px rgba(61,155,216,.22)}
.cmdk-btn svg,.cmdk-in svg,.cmdk-ic svg{width:18px;height:18px;fill:none;stroke:currentColor;stroke-width:2;stroke-linecap:round;stroke-linejoin:round;flex:none}
.cmdk-lbl{min-width:96px;text-align:left}
kbd{font:600 11.5px/1 ui-monospace,SFMono-Regular,Menlo,monospace;padding:4px 6px;border-radius:6px;border:1px solid var(--line);background:var(--soft);color:var(--text3)}
@media (max-width:820px){.cmdk-btn kbd{display:none}.cmdk-btn .cmdk-lbl{position:absolute;width:1px;height:1px;min-width:0;overflow:hidden;clip:rect(0 0 0 0);white-space:nowrap}.cmdk-btn{padding:0 10px}}
dialog.cmdk{width:min(640px,calc(100vw - 24px));max-height:min(560px,calc(100vh - 120px));margin:12vh auto auto;padding:0;border:1px solid var(--line);border-radius:16px;background:var(--card);color:var(--text);box-shadow:0 30px 80px rgba(14,42,71,.35);overflow:hidden;flex-direction:column}
dialog.cmdk[open]{display:flex;animation:cmdkin .18s cubic-bezier(.2,.7,.2,1)}
@keyframes cmdkin{from{transform:translateY(-8px) scale(.98)}to{transform:none}}
dialog.cmdk::backdrop{background:rgba(10,24,40,.45);backdrop-filter:blur(3px)}
.cmdk-in{display:flex;align-items:center;gap:10px;padding:0 12px 0 16px;border-bottom:1px solid var(--line);color:var(--muted)}
.cmdk-in input{flex:1;min-width:0;min-height:56px;border:0;background:transparent;color:var(--text);font:inherit;font-size:17px;outline:none}
.cmdk-esc{min-height:32px;min-width:44px;border:1px solid var(--line);border-radius:6px;background:var(--soft);color:var(--text3);font:600 12px/1 inherit;cursor:pointer}
.cmdk-list{flex:1;overflow:auto;padding:6px 8px 8px}
.cmdk-gt{padding:10px 10px 4px;font-size:12px;font-weight:700;letter-spacing:.05em;text-transform:uppercase;color:var(--muted)}
.cmdk-opt{display:flex;align-items:center;gap:12px;min-height:44px;padding:6px 10px;border-radius:10px;cursor:pointer}
.cmdk-opt[aria-selected=true]{background:var(--accent-bg);box-shadow:inset 3px 0 0 var(--brand)}
.cmdk-ic{flex:none;width:30px;height:30px;border-radius:8px;display:grid;place-items:center;background:var(--soft);color:var(--accent)}
.cmdk-opt[aria-selected=true] .cmdk-ic{background:var(--grad-deep);color:#fff}
.cmdk-tx{display:flex;flex-direction:column;min-width:0}
.cmdk-t{font-size:15px;font-weight:500;color:var(--text);overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.cmdk-s{font-size:13px;color:var(--muted);overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.cmdk-empty{margin:0;padding:24px;text-align:center;color:var(--muted)}
.cmdk-foot{margin:0;padding:10px 16px;border-top:1px solid var(--line);font-size:12.5px;color:var(--muted);display:flex;gap:16px;align-items:center;flex-wrap:wrap}
@media print{.cmdk-btn{display:none}}
/* Frise du circuit d''un dossier */
.flow-line{list-style:none;margin:14px 0 6px;padding:0;display:flex;gap:0;counter-reset:fl}
.flow-line li{position:relative;flex:1;min-width:0;display:flex;flex-direction:column;align-items:center;text-align:center;gap:4px;padding:0 4px}
.flow-line li::before{content:"";position:absolute;top:15px;left:calc(-50% + 18px);right:calc(50% + 18px);height:3px;border-radius:2px;background:var(--line)}
.flow-line li:first-child::before{display:none}
.flow-line li.fl-done::before,.flow-line li.fl-now::before,.flow-line li.fl-bad::before{background:var(--grad)}
.fl-dot{position:relative;z-index:1;width:32px;height:32px;border-radius:50%;display:grid;place-items:center;font-size:13px;font-weight:700;background:var(--card);border:2px solid var(--line);color:var(--muted)}
.fl-done .fl-dot{background:#047857;border-color:#047857;color:#fff}
.fl-now .fl-dot{background:var(--grad-deep);border-color:transparent;color:#fff;box-shadow:0 0 0 5px rgba(61,155,216,.2)}
.fl-bad .fl-dot{background:var(--danger);border-color:var(--danger);color:#fff;box-shadow:0 0 0 5px rgba(220,38,38,.15)}
.fl-t{font-size:13.5px;font-weight:600;color:var(--text2)}
.fl-now .fl-t{color:var(--text)}
.fl-bad .fl-t{color:var(--err)}
.fl-next .fl-t{color:var(--muted);font-weight:500}
.fl-d{font-size:12px;color:var(--muted);font-variant-numeric:tabular-nums}
@media (max-width:600px){.fl-t{font-size:12px}.fl-d{display:none}.flow-line li{padding:0 2px}}
/* Les dossiers d''un document : liste, tableau triable, colonnes par statut */
.viewseg{display:inline-flex;margin:0 0 14px}
.viewseg button{flex:0 0 auto;min-width:0}
.dtable-wrap{overflow:auto;background:var(--card);border:1px solid var(--line);border-radius:12px;max-height:70vh}
.dtable-wrap:focus-visible,.kboard:focus-visible{outline:3px solid var(--accent);outline-offset:2px}
.dtable{border-collapse:separate;border-spacing:0;width:100%;font-size:14px}
.dtable th,.dtable td{padding:10px 14px;text-align:left;border-bottom:1px solid var(--soft);white-space:nowrap;max-width:280px;overflow:hidden;text-overflow:ellipsis;vertical-align:middle}
.dtable thead th{position:sticky;top:0;background:var(--card);z-index:1;padding:0;border-bottom:1px solid var(--line)}
.dtable tbody tr:last-child>*{border-bottom:0}
.dtable tbody tr:hover>*{background:var(--soft)}
.dtable tbody th{font-weight:600;position:sticky;left:0;background:var(--card)}
.dtable tbody tr:hover th{background:var(--soft)}
.dtable .dname{color:var(--text);text-decoration:none;min-height:32px;display:inline-flex;align-items:center}
.dtable .dname:hover{color:var(--accent);text-decoration:underline}
.th-sort{display:flex;align-items:center;gap:6px;width:100%;min-height:44px;padding:0 14px;border:0;background:transparent;color:var(--text3);font:inherit;font-size:12px;font-weight:600;text-transform:uppercase;letter-spacing:.04em;cursor:pointer;text-align:left}
.th-sort:hover,[aria-sort=ascending] .th-sort,[aria-sort=descending] .th-sort{color:var(--text)}
.sort-ic{font-size:10px;opacity:.7}
.dtable td.num{text-align:right;font-variant-numeric:tabular-nums}
.dtable th.num .th-sort{justify-content:flex-end}
.kboard{display:grid;grid-auto-flow:column;grid-auto-columns:minmax(200px,1fr);gap:14px;overflow-x:auto;padding-bottom:6px}
.kcol{background:var(--seg);border-radius:12px;border-top:3px solid var(--tone);padding:10px;display:flex;flex-direction:column;gap:8px;min-width:0}
.kcol header{display:flex;align-items:center;gap:8px;padding:4px 6px}
.kcol h2{font-size:14px;margin:0;flex:1}
.kcards{list-style:none;margin:0;padding:0;display:flex;flex-direction:column;gap:8px}
.kcard{background:var(--card);border:1px solid var(--line);border-radius:10px;padding:10px 12px;box-shadow:0 1px 2px rgba(17,24,39,.06);transition:transform .15s,box-shadow .15s}
.kcard:hover{transform:translateY(-1px);box-shadow:0 4px 12px rgba(17,24,39,.1)}
.kcard .dname{color:var(--text);font-weight:600;text-decoration:none;display:block;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;min-height:28px}
.kcard .dname:hover{color:var(--accent);text-decoration:underline}
.kcard .kmeta{margin:2px 0 0;font-size:13px;color:var(--text2);overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.kcard .ev-meta{margin:4px 0 0}
.kempty{font-size:13px;color:var(--text3);padding:10px 6px;text-align:center;border:1px dashed var(--line);border-radius:10px}
@media (prefers-reduced-motion:reduce){.kcard{transition:none}.kcard:hover{transform:none}}
@media (max-width:600px){.viewseg{display:flex}.viewseg button{flex:1}.kboard{grid-auto-columns:84%;scroll-snap-type:x mandatory}.kcol{scroll-snap-align:start}}
/* Page publique : captures animées de l''application (décoratives) */
.sp-hero-in.with-mock{grid-template-columns:minmax(0,1fr) minmax(0,1.05fr)}
.sp-mock{position:relative;padding:28px 28px 44px 36px;font-size:14px;color:var(--text);text-align:left}
.sp-mock svg,.sp-shot svg{fill:none;stroke:currentColor;stroke-width:3;stroke-linecap:round;stroke-linejoin:round}
.mk-win{background:var(--card);border:1px solid var(--line);border-radius:16px;box-shadow:var(--shadow-lg),0 30px 60px -20px rgba(14,42,71,.25);overflow:hidden;transform:perspective(1600px) rotateY(-7deg) rotateX(3deg);animation:mkfloat 7s ease-in-out infinite alternate}
@keyframes mkfloat{from{transform:perspective(1600px) rotateY(-7deg) rotateX(3deg)}to{transform:perspective(1600px) rotateY(-4deg) rotateX(2deg) translateY(-8px)}}
.mk-bar{display:flex;align-items:center;gap:7px;height:38px;padding:0 14px;background:var(--soft);border-bottom:1px solid var(--line)}
.mk-bar i{width:11px;height:11px;border-radius:50%;background:#ff5f57}
.mk-bar i:nth-child(2){background:#febc2e}.mk-bar i:nth-child(3){background:#28c840}
.mk-url{margin:0 auto;padding:3px 14px;border-radius:999px;background:var(--card);color:var(--muted);font-size:12px}
.mk-body{display:grid;grid-template-columns:58px minmax(0,1fr);min-height:330px}
.mk-side{background:var(--grad-deep);padding:16px 12px;display:flex;flex-direction:column;gap:12px}
.mk-side b{height:10px;border-radius:4px;background:rgba(255,255,255,.28)}
.mk-side b:first-child{height:26px;border-radius:8px;background:rgba(255,255,255,.9);margin-bottom:6px}
.mk-main{padding:20px 22px;display:flex;flex-direction:column;gap:12px}
.mk-head{display:flex;align-items:center;justify-content:space-between;gap:10px}
.mk-id{font-weight:800;font-size:16px;color:var(--strong);letter-spacing:-.01em}
.mk-roll{height:26px;overflow:hidden;border-radius:999px}
.mk-rail{display:flex;flex-direction:column;align-items:stretch;transform:translateY(-52px);animation:mkroll 10s ease-in-out infinite}
.mk-st{height:26px;line-height:26px;padding:0 12px;border-radius:999px;font-size:12.5px;font-weight:700;text-align:center}
.mk-draft{background:var(--seg);color:var(--text2)}.mk-sent{background:var(--accent-bg);color:var(--accent-text)}.mk-ok{background:var(--ok-bg);color:var(--ok)}
@keyframes mkroll{0%,47%{transform:translateY(0)}51%,71%{transform:translateY(-26px)}75%,96%{transform:translateY(-52px)}100%{transform:translateY(0)}}
.mk-steps{display:grid;grid-template-columns:repeat(4,1fr);gap:6px;margin-bottom:4px}
.mk-steps i{height:5px;border-radius:3px;background:var(--line);overflow:hidden}
.mk-steps i::after{content:"";display:block;height:100%;background:var(--grad);transform-origin:left}
.mk-steps i:nth-child(2)::after{animation:mkfill2 10s ease-in-out infinite}
.mk-steps i:nth-child(3)::after{animation:mkfill3 10s ease-in-out infinite}
.mk-steps i:nth-child(4)::after{transform:scaleX(0)}
@keyframes mkfill2{0%,47%{transform:scaleX(0)}51%,96%{transform:scaleX(1)}100%{transform:scaleX(0)}}
@keyframes mkfill3{0%,71%{transform:scaleX(0)}75%,96%{transform:scaleX(1)}100%{transform:scaleX(0)}}
.mk-f{display:grid;gap:5px}
.mk-l{font-size:12px;font-weight:600;color:var(--text3)}
.mk-in{display:flex;align-items:center;height:36px;padding:0 12px;border:1px solid var(--input-line);border-radius:9px;background:var(--input-bg)}
.mk-calc{border-style:dashed;animation:mkflash 10s ease-in-out infinite}
@keyframes mkflash{0%,35%,48%,100%{background:var(--input-bg)}38%{background:var(--accent-bg)}}
.mk-t{white-space:nowrap;font-weight:500}
.mk-t1{animation:mktype1 10s steps(11,end) infinite}
.mk-t2{animation:mktype2 10s steps(12,end) infinite}
.mk-t3{font-weight:700;animation:mktype3 10s ease-out infinite}
@keyframes mktype1{0%,4%{clip-path:inset(0 100% 0 0)}17%,96%{clip-path:inset(0 0 0 0)}100%{clip-path:inset(0 100% 0 0)}}
@keyframes mktype2{0%,19%{clip-path:inset(0 100% 0 0)}31%,96%{clip-path:inset(0 0 0 0)}100%{clip-path:inset(0 100% 0 0)}}
@keyframes mktype3{0%,35%{clip-path:inset(0 100% 0 0)}38%,96%{clip-path:inset(0 0 0 0)}100%{clip-path:inset(0 100% 0 0)}}
.mk-btn{align-self:flex-start;margin-top:6px;padding:9px 16px;border-radius:9px;background:var(--accent-solid);color:#fff;font-size:13px;font-weight:700;box-shadow:0 6px 14px rgba(31,111,168,.3);animation:mkpress 10s ease-in-out infinite}
@keyframes mkpress{0%,44%,50%,100%{transform:none}46%{transform:scale(.92)}}
.mk-float{position:absolute;background:var(--card);border:1px solid var(--line);border-radius:14px;box-shadow:var(--shadow-lg)}
.mk-chart{right:0;bottom:0;width:190px;padding:12px 14px;display:grid;gap:8px;animation:mkbob 6s ease-in-out infinite alternate}
@keyframes mkbob{from{transform:translateY(0)}to{transform:translateY(-10px)}}
.mk-cap{font-size:11.5px;font-weight:700;color:var(--text3)}
.mk-bars,.ms-cols{display:flex;align-items:flex-end;gap:6px;height:56px}
.mk-bars i,.ms-cols i{flex:1;border-radius:4px 4px 1px 1px;background:var(--grad);transform-origin:bottom;animation:mkgrow 3.2s ease-in-out infinite alternate}
.mk-bars i:nth-child(1),.ms-cols i:nth-child(1){height:38%}
.mk-bars i:nth-child(2),.ms-cols i:nth-child(2){height:62%;animation-delay:-.6s}
.mk-bars i:nth-child(3),.ms-cols i:nth-child(3){height:48%;animation-delay:-1.2s}
.mk-bars i:nth-child(4),.ms-cols i:nth-child(4){height:84%;animation-delay:-1.8s}
.mk-bars i:nth-child(5),.ms-cols i:nth-child(5){height:70%;animation-delay:-2.4s}
.mk-bars i:nth-child(6),.ms-cols i:nth-child(6){height:100%;animation-delay:-3s}
.ms-cols i:nth-child(7){height:90%;animation-delay:-1.5s}
@keyframes mkgrow{from{transform:scaleY(.45)}to{transform:scaleY(1)}}
.mk-toast{left:0;bottom:22px;display:flex;align-items:center;gap:10px;padding:11px 16px 11px 12px;font-size:13.5px;font-weight:700;color:var(--text);transform-origin:left center;animation:mktoast 10s cubic-bezier(.2,.8,.2,1.2) infinite}
@keyframes mktoast{0%,74%{transform:translateX(-12px) scale(0)}79%,94%{transform:none}98%,100%{transform:scale(0)}}
.mk-check{display:grid;place-items:center;width:26px;height:26px;border-radius:50%;background:#047857;color:#fff}
.mk-check svg{width:16px;height:16px}
/* Les mini-captures des solutions */
.sp-shot{position:relative;display:grid;place-items:center;height:136px;margin:-6px -6px 4px;border-radius:14px;border:1px solid var(--line);overflow:hidden;background:linear-gradient(135deg,rgba(31,111,168,.14),rgba(61,155,216,.03))}
.sp-shot-1{background:linear-gradient(135deg,rgba(109,40,217,.14),rgba(139,92,246,.03))}
.sp-shot-2{background:linear-gradient(135deg,rgba(4,120,87,.14),rgba(16,185,129,.03))}
.sp-shot-3{background:linear-gradient(135deg,rgba(180,83,9,.14),rgba(245,158,11,.03))}
.sp-shot-4{background:linear-gradient(135deg,rgba(190,24,93,.12),rgba(236,72,153,.03))}
.sp-shot-5{background:linear-gradient(135deg,rgba(14,116,144,.14),rgba(6,182,212,.03))}
.ms-doc{position:relative}
.ms-sheet{display:flex;flex-direction:column;gap:7px;width:104px;height:112px;padding:12px 11px;margin-top:8px;background:var(--card);border-radius:6px;box-shadow:var(--shadow-lg);transform:rotate(-3deg);transition:transform .4s ease}
.sp-card:hover .ms-sheet{transform:rotate(0) translateY(-4px)}
.ms-sheet b,.ms-rows i{display:block;height:6px;border-radius:3px;background:var(--line);transform-origin:left;animation:msdraw 4.5s ease-out infinite}
.ms-sheet b.w1{width:62%;height:8px;background:var(--accent)}
.ms-sheet b.w2{width:40%;animation-delay:.15s}
.ms-rows{display:grid;gap:5px;padding:6px 0;border-block:1px solid var(--soft)}
.ms-rows i{height:5px;background:var(--soft)}
.ms-rows i:nth-child(1){animation-delay:.3s}.ms-rows i:nth-child(2){animation-delay:.45s;width:80%}.ms-rows i:nth-child(3){animation-delay:.6s;width:90%}
.ms-sheet b.w3{width:46%;align-self:flex-end;background:var(--text3);animation-delay:.75s}
@keyframes msdraw{0%{transform:scaleX(0)}25%,92%{transform:scaleX(1)}100%{transform:scaleX(0)}}
.ms-stamp{position:absolute;right:-18px;bottom:6px;display:grid;place-items:center;width:40px;height:40px;border-radius:50%;border:3px solid #047857;background:var(--card);color:#047857;animation:msstamp 4.5s ease-out infinite}
.ms-stamp svg{width:20px;height:20px}
@keyframes msstamp{0%,52%{transform:scale(0) rotate(-40deg)}60%{transform:scale(1.25) rotate(-8deg)}66%,92%{transform:scale(1) rotate(-12deg)}100%{transform:scale(0)}}
.ms-app{position:relative;display:flex;align-items:center;gap:14px}
.ms-pal{display:grid;gap:8px}
.ms-pal i,.ms-drag{display:block;width:46px;height:14px;border-radius:5px;background:var(--card);border:1px solid var(--input-line)}
.ms-pal i:nth-child(2){border-color:var(--accent)}
.ms-canvas{display:flex;flex-direction:column;gap:7px;width:128px;padding:10px;background:var(--card);border-radius:9px;box-shadow:var(--shadow)}
.ms-canvas b{height:18px;border:1px solid var(--input-line);border-radius:5px}
.ms-canvas b.ms-drop{border:1.5px dashed var(--accent);background:var(--accent-bg);transform-origin:top;animation:msdrop 4.5s ease-in-out infinite}
.ms-drag{position:absolute;left:0;top:calc(50% - 7px);background:var(--accent);border-color:var(--accent);box-shadow:0 6px 14px rgba(31,111,168,.35);animation:msdrag 4.5s ease-in-out infinite}
@keyframes msdrag{0%,12%{transform:none}48%{transform:translate(72px,24px) rotate(-4deg)}54%,100%{transform:translate(72px,24px) scale(0)}}
@keyframes msdrop{0%,50%{transform:scaleY(0)}58%,92%{transform:scaleY(1)}100%{transform:scaleY(0)}}
.ms-team{position:relative;display:flex;align-items:center}
.ms-av{display:grid;place-items:center;width:38px;height:38px;border-radius:50%;color:#fff;font-weight:800;font-size:14px;border:3px solid var(--card);box-shadow:var(--shadow)}
.ms-av.a1{background:#1f6fa8}.ms-av.a2{background:#6d28d9;animation:mspulse 4.5s ease-in-out infinite}.ms-av.a3{background:#047857;animation:mspulse 4.5s ease-in-out 1.35s infinite}
@keyframes mspulse{0%,30%,44%,100%{transform:none}37%{transform:scale(1.15)}}
.ms-line{position:relative;width:38px;height:4px;border-radius:2px;background:var(--line);overflow:hidden}
.ms-line i{position:absolute;inset:0;background:var(--accent);transform-origin:left;animation:msline 4.5s ease-in-out infinite}
.ms-line.l2 i{animation-name:msline2}
@keyframes msline{0%,8%{transform:scaleX(0)}30%,92%{transform:scaleX(1)}100%{transform:scaleX(0)}}
@keyframes msline2{0%,38%{transform:scaleX(0)}60%,92%{transform:scaleX(1)}100%{transform:scaleX(0)}}
.ms-ok{position:absolute;right:-10px;top:-10px;display:grid;place-items:center;width:22px;height:22px;border-radius:50%;background:#047857;color:#fff;animation:msok 4.5s ease-out infinite}
.ms-ok svg{width:14px;height:14px}
@keyframes msok{0%,66%{transform:scale(0)}72%{transform:scale(1.25)}76%,92%{transform:scale(1)}100%{transform:scale(0)}}
.ms-chart{position:relative;display:grid;gap:10px;width:176px}
.ms-tiles{display:grid;grid-template-columns:repeat(3,1fr);gap:6px}
.ms-tiles b{height:20px;border-radius:5px;background:var(--card);box-shadow:var(--shadow);border-left:3px solid #3d9bd8}
.ms-tiles b:nth-child(2){border-left-color:#10b981}.ms-tiles b:nth-child(3){border-left-color:#f5b82e}
.ms-trend{position:absolute;left:0;bottom:0;width:100%;height:56px;overflow:visible}
.ms-trend path{stroke:#f5b82e;stroke-width:2.5;vector-effect:non-scaling-stroke;stroke-dasharray:100;animation:msdash 4.5s ease-in-out infinite}
@keyframes msdash{0%{stroke-dashoffset:100}45%,92%{stroke-dashoffset:0}100%{stroke-dashoffset:100}}
@media (max-width:900px){.sp-hero-in.with-mock{grid-template-columns:minmax(0,1fr)}.sp-mock{padding:8px 0 40px}.mk-win{transform:none;animation:none}.mk-chart{right:-6px}.mk-toast{left:-6px}}
@media (max-width:520px){.mk-body{grid-template-columns:minmax(0,1fr)}.mk-side{display:none}.mk-chart{display:none}}
@media (prefers-reduced-motion:reduce){.sp-mock,.sp-mock *,.sp-shot *{animation:none!important}}
'
]

{ #category : 'dossiers' }
AXPLWebServer >> createDossier: aName [
	^ self createDossier: aName model: nil
]

{ #category : 'dossiers' }
AXPLWebServer >> createDossier: aName model: aClassNameOrNil [
	"Un dossier vide — un objet neuf du modèle choisi (sinon du modèle par
	défaut) —, en mémoire tant qu'il n'est pas enregistré."
	| id dossier |
	id := aName trimBoth.
	(self canSeeModel: (aClassNameOrNil ifNil: [ self targetClass name asString ])) ifFalse: [
		Error signal: 'Ce document appartient à un domaine qui ne vous est pas ouvert.' ].
	(self refusalToCreateIn: (aClassNameOrNil ifNil: [ self targetClass name asString ])) ifNotNil: [ :message |
		Error signal: message ].
	((self fileForDossier: id) exists or: [ dossiers includesKey: id ])
		ifTrue: [ Error signal: 'Le dossier « ' , id , ' » existe déjà.' ].
	"Un nouveau dossier est un Brouillon, sans l'historique d'un ancien du même nom."
	self workflows forget: id.
	dossier := AXPLFramework for: (aClassNameOrNil
		ifNil: [ self targetClass new ]
		ifNotNil: [ :name | self newObjectFor: name ]).
	"Étape C : valeurs par défaut et numéro attribué dès la création."
	self applyDefaultsTo: dossier.
	(self nextNumberFor: dossier consume: true) ifNotNil: [ :number |
		(self numberingFieldOf: dossier) write: number to: dossier targetObject ].
	dossiers at: id put: dossier.
	unsaved add: id.
	^ self ok
		at: #id put: id;
		at: #model put: dossier modelName;
		yourself
]

{ #category : 'dossiers' }
AXPLWebServer >> deleteDossier: anId [
	"Supprime le fichier et l'exemplaire en mémoire."
	| file found |
	file := self fileForDossier: anId.
	found := file exists or: [ dossiers includesKey: anId ].
	found ifFalse: [ ^ self errorResponse: 'Dossier introuvable : ' , anId status: 404 ].
	(self lockRefusalOf: anId) ifNotNil: [ :refusal | ^ refusal ].
	file ensureDelete.
	self workflows forget: anId.
	dossiers removeKey: anId ifAbsent: [ ].
	unsaved remove: anId ifAbsent: [ ].
	^ self ok
]

{ #category : 'dossiers' }
AXPLWebServer >> dossier: anId change: aBlock [
	"Comme dossier:do:, et le dossier a désormais des modifications non
	enregistrées (sauf si la requête a été refusée)."
	| result |
	"M09 : un dossier soumis, validé ou archivé ne se modifie plus."
	result := self dossier: anId do: [
		(self lockRefusalOf: anId) ifNil: aBlock ].
	((result isKindOf: Dictionary) and: [ (result includesKey: #error) not ])
		ifTrue: [ lock critical: [ unsaved add: anId ] ].
	^ result
]

{ #category : 'dossiers' }
AXPLWebServer >> dossier: anId do: aBlock [
	"Exécute aBlock sur ce dossier (framework le désigne pendant aBlock),
	une requête à la fois ; 404 si le dossier n'existe pas."
	^ lock critical: [
		| dossier |
		dossier := self dossierNamed: anId.
		dossier ifNil: [ ^ self errorResponse: 'Dossier introuvable : ' , anId status: 404 ].
		(self canSeeModel: dossier modelName) ifFalse: [
			^ self errorResponse: 'Ce dossier appartient à un domaine qui ne vous est pas ouvert.' status: 403 ].
		framework := dossier.
		[ aBlock value ] ensure: [
			dossiers at: anId put: framework.
			framework := self defaultFramework ] ]
]

{ #category : 'dossiers' }
AXPLWebServer >> dossierInfo: anId [
	"Avec son modèle : la classe de l'objet et son titre (nil si le fichier
	ne se lit pas)."
	| info dossier |
	info := Dictionary new
		at: #id put: anId;
		at: #saved put: (self fileForDossier: anId) exists;
		at: #unsaved put: (unsaved includes: anId);
		yourself.
	dossier := [ self dossierNamed: anId ] on: Error do: [ nil ].
	dossier ifNotNil: [
		info
			at: #model put: dossier modelName;
			at: #modelTitle put: (self titleOf: dossier);
			"EX-08-03 : la version du modèle avec laquelle il s'affiche, et l'actuelle."
			at: #modelVersion put: dossier modelVersion;
			at: #modelLatest put: ((self domains at: dossier modelName ifAbsent: [ nil ]) ifNotNil: [ :domain | domain version ]).
		(self sectorOf: dossier modelName) ifNotNil: [ :sector |
			info
				at: #sector put: sector id;
				at: #sectorTitle put: sector title ] ].
	"M09 : son statut (Brouillon, Soumis, Validé…)."
	[ info addAll: (self workflows statusJsonOf: anId) ] on: Error do: [ ].
	^ info
]

{ #category : 'dossiers' }
AXPLWebServer >> dossierNamed: anId [
	"Le dossier en mémoire, sinon lu dans son fichier, sinon nil."
	| file |
	dossiers at: anId ifPresent: [ :each | ^ each ].
	file := self fileForDossier: anId.
	file exists ifFalse: [ ^ nil ].
	^ dossiers at: anId put: (self frameworkFor: anId fromStonString: file contents)
]

{ #category : 'versions' }
AXPLWebServer >> writeDossier: anId [
	"Écrit le fichier du dossier (framework). EX-08-03 : s'il passe ainsi
	à une autre version de son modèle, son historique le dit."
	| file before after pending user |
	file := self fileForDossier: anId.
	before := [ file exists
		ifTrue: [ ((STON fromString: file contents) at: #domain ifAbsent: [ nil ]) ifNotNil: [ :domain |
			(AXPLDomain valueOf: #publication in: domain) ifNotNil: [ :publication |
				AXPLDomain valueOf: #number in: publication ] ] ]
		ifFalse: [ nil ] ] on: Error do: [ nil ].
	after := framework modelVersion.
	"EX-08-08 : ses migrations en attente sont datées, avec la personne."
	pending := framework pendingMigrations.
	user := AXPLCurrentUser value.
	framework
		stampMigrationsAt: DateAndTime now printString
		by: (user ifNotNil: [ :each | each login ])
		name: (user ifNotNil: [ :each | each name ]).
	framework saveTo: file.
	(before notNil and: [ after notNil and: [ before ~= after ] ]) ifTrue: [
		self workflows
			note: 'version'
			title: 'Version ' , after printString , ' du modèle'
			comment: 'Le dossier passe de la version ' , before printString , ' à la version ' , after printString , ' de son modèle.'
				, (self summaryOfMigrations: pending)
			on: anId
			by: user ]
]

{ #category : 'migrations' }
AXPLWebServer >> summaryOfMigrations: aCollection [
	"EX-08-08, pour l'historique : combien de champs repris, lesquels
	modifiés (ancien → nouveau libellé), lesquels non repris."
	| fields kept changed lost parts |
	fields := aCollection inject: OrderedCollection new into: [ :all :each | all addAll: (each at: #fields); yourself ].
	fields isEmpty ifTrue: [ ^ '' ].
	kept := fields select: [ :each | (each at: #result) = 'repris' ].
	changed := fields select: [ :each | (each at: #result) = 'modifié' ].
	lost := fields select: [ :each | (each at: #result) = 'non repris' and: [ each at: #hadValue ] ].
	parts := OrderedCollection new.
	parts add: 'Repris : ' , kept size printString.
	changed ifNotEmpty: [
		parts add: 'modifiés : ' , ((changed collect: [ :each |
			(each at: #label) = (each at: #newLabel)
				ifTrue: [ '« ' , (each at: #label) , ' »' ]
				ifFalse: [ '« ' , (each at: #label) , ' » → « ' , (each at: #newLabel) , ' »' ] ]) asArray
			inject: '' into: [ :text :each | text isEmpty ifTrue: [ each ] ifFalse: [ text , ', ' , each ] ]) ].
	lost ifNotEmpty: [
		parts add: 'non repris (voir « Valeurs non reprises ») : ' , ((lost collect: [ :each | '« ' , (each at: #label) , ' »' ]) asArray
			inject: '' into: [ :text :each | text isEmpty ifTrue: [ each ] ifFalse: [ text , ', ' , each ] ]) ].
	^ ' ' , (parts inject: '' into: [ :text :each | text isEmpty ifTrue: [ each ] ifFalse: [ text , ' ; ' , each ] ]) , '.'
]

{ #category : 'migrations' }
AXPLWebServer >> notCarriedJsonIgnored: aBoolean [
	"EX-08-09 : les valeurs non reprises de ce dossier (framework), en
	texte lisible ; ignorées comprises si aBoolean."
	^ ((framework notCarried select: [ :each | aBoolean or: [ (each at: #ignoredAt) isNil ] ]) collect: [ :each |
		Dictionary new
			at: #id put: (each at: #id);
			at: #label put: (each at: #label);
			at: #text put: (self csvValue: (each at: #value));
			at: #reason put: (each at: #reason);
			at: #from put: (each at: #from);
			at: #to put: (each at: #to);
			at: #at put: (each at: #at);
			at: #pending put: (each at: #at) isNil;
			at: #ignoredAt put: (each at: #ignoredAt);
			at: #ignoredByName put: ((each at: #ignoredByName) ifNil: [ each at: #ignoredBy ]);
			yourself ]) asArray
]

{ #category : 'migrations' }
AXPLWebServer >> migrationsJson [
	"EX-08-08 et 08-09 : les migrations du dossier ouvert (framework) et
	toutes ses valeurs non reprises, ignorées comprises."
	^ Dictionary new
		at: #migrations put: (framework migrations collect: [ :each | each copy ]) asArray;
		at: #notCarried put: (self notCarriedJsonIgnored: true);
		yourself
]

{ #category : 'migrations' }
AXPLWebServer >> ignoreNotCarried: aNumber of: anId [
	"EX-08-09 : la valeur quitte le panneau, avec qui l'a ignorée et quand ;
	elle reste dans le dossier. Comme une saisie : refusé sur un dossier
	verrouillé. Sans autre modification en cours, le fichier est réécrit."
	| user |
	(self lockRefusalOf: anId) ifNotNil: [ :refusal | ^ refusal ].
	(aNumber asString notEmpty and: [ aNumber asString allSatisfy: [ :each | each isDigit ] ]) ifFalse: [
		^ self errorResponse: 'Valeur non reprise introuvable : ' , aNumber asString status: 404 ].
	(framework notCarried anySatisfy: [ :each | (each at: #id) = aNumber asString asInteger ]) ifFalse: [
		^ self errorResponse: 'Valeur non reprise introuvable : ' , aNumber asString status: 404 ].
	user := AXPLCurrentUser value.
	framework
		ignoreNotCarried: aNumber asString asInteger
		at: DateAndTime now printString
		by: (user ifNotNil: [ :each | each login ])
		name: (user ifNotNil: [ :each | each name ]).
	((unsaved includes: anId) not and: [ (self fileForDossier: anId) exists ])
		ifTrue: [ self writeDossier: anId ]
		ifFalse: [ unsaved add: anId ].
	^ self ok
		at: #notCarried put: (self notCarriedJsonIgnored: false);
		yourself
]

{ #category : 'versions' }
AXPLWebServer >> frameworkFor: anId fromStonString: aString [
	"Le dossier relu, avec la version du modèle que lui donne la matrice
	de compatibilité (domainsForDossier:stonString:)."
	^ AXPLFramework fromStonString: aString domains: (self domainsForDossier: anId stonString: aString)
]

{ #category : 'versions' }
AXPLWebServer >> domainsForDossier: anId stonString: aString [
	"EX-08-03 : un dossier verrouillé (soumis, en validation, validé,
	archivé) garde la version du modèle de son fichier (nil). EX-08-06 :
	un brouillon ou un dossier rejeté passe seul à la version actuelle si
	la matrice le permet pour lui (rien ne demande sa confirmation, et
	aucune de ses valeurs ne serait mise de côté) ; sinon il garde la
	sienne, et l'utilisateur choisit quand y passer (migrateDossier:)."
	| data saved current trial |
	([ self workflows isLocked: anId ] on: Error do: [ false ]) ifTrue: [ ^ nil ].
	data := [ STON fromString: aString ] on: Error do: [ ^ self domains ].
	saved := [ (data at: #domain ifAbsent: [ nil ]) ifNotNil: [ :domain | AXPLDomain fromDictionary: domain ] ]
		on: Error
		do: [ nil ].
	saved ifNil: [ ^ self domains ].
	current := self domains at: saved id ifAbsent: [ ^ self domains ].
	(self domain: saved isSameVersionAs: current) ifTrue: [ ^ self domains ].
	(AXPLCompatibility isAutomatic: (AXPLCompatibility
		changesFrom: saved
		to: current
		usage: (AXPLCompatibility usageIn: data))) ifFalse: [ ^ nil ].
	trial := [ AXPLFramework fromStonString: aString domains: self domains ] on: Error do: [ ^ nil ].
	^ trial notCarried size > ((data at: #notCarried ifAbsent: [ #() ]) ifNil: [ #() ]) size
		ifTrue: [ nil ]
		ifFalse: [ self domains ]
]

{ #category : 'versions' }
AXPLWebServer >> domain: aSavedDomain isSameVersionAs: aCurrentDomain [
	(aSavedDomain version notNil and: [ aCurrentDomain version notNil ]) ifTrue: [
		^ aSavedDomain version = aCurrentDomain version ].
	^ aSavedDomain contentHash = aCurrentDomain contentHash
]

{ #category : 'compatibility' }
AXPLWebServer >> dossierDataOf: anId [
	"Les données d'un dossier : celles en mémoire, sinon son fichier."
	dossiers at: anId ifPresent: [ :each | ^ each snapshot ].
	^ STON fromString: (self fileForDossier: anId) contents
]

{ #category : 'compatibility' }
AXPLWebServer >> modelOfData: aDossierData [
	^ (aDossierData at: #domain ifAbsent: [ nil ]) ifNotNil: [ :domain | AXPLDomain valueOf: #id in: domain ]
]

{ #category : 'compatibility' }
AXPLWebServer >> dossierDataOfModel: aModelName do: aBlock [
	"aBlock reçoit le nom et les données de chaque dossier de ce modèle
	(un fichier illisible est ignoré)."
	self dossierIds do: [ :id |
		([ self dossierDataOf: id ] on: Error do: [ nil ]) ifNotNil: [ :data |
			(self modelOfData: data) = aModelName ifTrue: [ aBlock value: id value: data ] ] ]
]

{ #category : 'compatibility' }
AXPLWebServer >> usageOfModel: aModelName [
	"Les valeurs saisies dans tous les dossiers de ce modèle, quel que soit
	leur statut, par identifiant de champ."
	| usages |
	usages := OrderedCollection new.
	self dossierDataOfModel: aModelName do: [ :id :data | usages add: (AXPLCompatibility usageIn: data) ].
	^ AXPLCompatibility merge: usages
]

{ #category : 'compatibility' }
AXPLWebServer >> compatibilityRefusalOf: anOldDomain to: aNewDomain note: aNoteOrNil [
	"EX-08-10 : la matrice classe chaque modification avant publication.
	Un RP refuse la publication (409), rien n'est modifié ; une
	modification « à risque » demande sa justification, la note de
	version (EX-07-08). nil : la publication peut se faire."
	| changes refusals |
	changes := AXPLCompatibility changesFrom: anOldDomain to: aNewDomain usage: (self usageOfModel: anOldDomain id).
	refusals := AXPLCompatibility refusals: changes.
	refusals ifNotEmpty: [
		^ self
			errorResponse: 'Publication refusée par la matrice de compatibilité : ' , (self textOfChanges: refusals) , '.'
			status: 409 ].
	((AXPLCompatibility needsJustification: changes) and: [ (aNoteOrNil ifNil: [ '' ]) asString trimBoth isEmpty ]) ifTrue: [
		^ self
			errorResponse: 'Une justification est obligatoire (note de version) pour : '
				, (self textOfChanges: (changes select: [ :each | each at: #justification ])) , '.'
			status: 422 ].
	^ nil
]

{ #category : 'compatibility' }
AXPLWebServer >> textOfChanges: aCollection [
	^ (aCollection collect: [ :each |
		(each at: #label)
			ifNil: [ each at: #detail ]
			ifNotNil: [ :label | '« ' , label , ' » (' , (each at: #detail) , ')' ] ]) asArray
		inject: ''
		into: [ :text :each | text isEmpty ifTrue: [ each ] ifFalse: [ text , ' ; ' , each ] ]
]

{ #category : 'compatibility' }
AXPLWebServer >> checkDomain: anId with: aDictionary [
	"EX-08-10, avant publication : la classe de chaque modification et son
	effet sur les dossiers (analyse d'impact). Rien n'est publié."
	| old prepared domain changes |
	(self domains includesKey: anId) ifFalse: [
		^ self errorResponse: 'Domaine introuvable : ' , anId status: 404 ].
	old := self domains at: anId.
	prepared := AXPLDomain keyed: aDictionary replacing: old restoring: false.
	domain := AXPLDomain fromDictionary: (prepared first copy removeKey: #id ifAbsent: [ nil ]; yourself).
	domain id: anId.
	changes := AXPLCompatibility changesFrom: old to: domain usage: (self usageOfModel: anId).
	^ self ok
		at: #version put: old version;
		at: #changes put: changes asArray;
		at: #result put: (AXPLCompatibility worst: changes);
		at: #refused put: (AXPLCompatibility refusals: changes) notEmpty;
		at: #justification put: (AXPLCompatibility needsJustification: changes);
		at: #impact put: (self impactOf: domain);
		yourself
]

{ #category : 'compatibility' }
AXPLWebServer >> impactOf: aNewDomain [
	"EX-08-06 : combien de brouillons passeraient seuls à la nouvelle
	version, combien attendraient la confirmation de leur auteur, combien
	de dossiers verrouillés garderaient la leur."
	| automatic confirm kept |
	automatic := 0.
	confirm := 0.
	kept := 0.
	self dossierDataOfModel: aNewDomain id do: [ :id :data |
		([ self workflows isLocked: id ] on: Error do: [ false ])
			ifTrue: [ kept := kept + 1 ]
			ifFalse: [
				| saved |
				saved := [ AXPLDomain fromDictionary: (data at: #domain) ] on: Error do: [ nil ].
				(saved notNil and: [ AXPLCompatibility isAutomatic: (AXPLCompatibility
					changesFrom: saved
					to: aNewDomain
					usage: (AXPLCompatibility usageIn: data)) ])
					ifTrue: [ automatic := automatic + 1 ]
					ifFalse: [ confirm := confirm + 1 ] ] ].
	^ Dictionary new
		at: #automatic put: automatic;
		at: #confirm put: confirm;
		at: #kept put: kept;
		yourself
]

{ #category : 'compatibility' }
AXPLWebServer >> upgradeJson [
	"EX-08-06, pour le dossier ouvert (framework) : une version plus
	récente du modèle qu'il n'a pas prise seul, et ce qui changerait pour
	lui (nil : il est à jour, ou verrouillé)."
	| current changes confirmations |
	(framework targetObject respondsTo: #axplDomain) ifFalse: [ ^ nil ].
	current := self domains at: framework modelName ifAbsent: [ ^ nil ].
	(self domain: framework targetObject axplDomain isSameVersionAs: current) ifTrue: [ ^ nil ].
	changes := AXPLCompatibility
		changesFrom: framework targetObject axplDomain
		to: current
		usage: (AXPLCompatibility usageIn: framework snapshot).
	confirmations := AXPLCompatibility confirmationsOf: changes.
	^ Dictionary new
		at: #from put: framework modelVersion;
		at: #to put: current version;
		at: #changes put: (changes collect: [ :each |
			each copy
				at: #confirm put: (confirmations includes: each);
				yourself ]) asArray;
		yourself
]

{ #category : 'compatibility' }
AXPLWebServer >> migrateDossier: anId [
	"EX-08-06 : à la demande de son auteur, le brouillon passe à la version
	actuelle de son modèle. Le passage est noté champ par champ (EX-08-08)
	et une valeur sans place est mise de côté (EX-08-09). Refusé sur un
	dossier verrouillé : il garde sa version."
	(self lockRefusalOf: anId) ifNotNil: [ :refusal | ^ refusal ].
	framework := AXPLFramework fromStonString: framework stonString domains: self domains.
	((unsaved includes: anId) not and: [ (self fileForDossier: anId) exists ])
		ifTrue: [ self writeDossier: anId ]
		ifFalse: [ unsaved add: anId ].
	^ self ok
		at: #modelVersion put: framework modelVersion;
		at: #notCarried put: (self notCarriedJsonIgnored: false);
		yourself
]

{ #category : 'dossiers' }
AXPLWebServer >> dossiersDirectory [
	"Où sont rangés les dossiers : le même dossier que la fenêtre Pharo
	(AXPLFormApp >> dossiersDirectory). Modifiable (tests : système de
	fichiers en mémoire)."
	^ dossiersDirectory ifNil: [ FileLocator imageDirectory asFileReference / 'axpl-dossiers' ]
]

{ #category : 'dossiers' }
AXPLWebServer >> dossiersDirectory: aFileReference [
	dossiersDirectory := aFileReference asFileReference.
	workflows := nil.
	journal := nil.
	settings := nil.
	"M01 : celui de l'organisation principale (les autres sont à côté)."
	organisation ifNil: [
		homeDirectory := dossiersDirectory.
		tenants := nil.
		organisations := nil ]
]

{ #category : 'dossiers' }
AXPLWebServer >> dossiersJson [
	"Les dossiers enregistrés et ceux créés mais pas encore enregistrés,
	par ordre alphabétique."
	| ids |
	ids := Set withAll: dossiers keys.
	self dossiersDirectory exists ifTrue: [
		(self dossiersDirectory files select: [ :each | each extension = 'ston' ])
			do: [ :each | ids add: each basenameWithoutExtension ] ].
	^ ((ids asSortedCollection collect: [ :each | self dossierInfo: each ])
		select: [ :info | self canSeeModel: (info at: #model ifAbsent: [ nil ]) ]) asArray
]

{ #category : 'dossiers' }
AXPLWebServer >> fileForDossier: aName [
	"Un nom simple, jamais un chemin : le dossier reste dans
	dossiersDirectory (même règle que la fenêtre Pharo)."
	| name |
	name := aName trimBoth.
	(name isEmpty or: [ (name includesAny: '/\:') or: [ name first = $. or: [ name size > 80 ] ] ])
		ifTrue: [ Error signal: 'Nom de dossier invalide : « ' , aName , ' » (pas de / \ : ni nom vide).' ].
	^ self dossiersDirectory / (name , '.ston')
]

{ #category : 'dossiers' }
AXPLWebServer >> onDefault: aBlock [
	"Les routes sans dossier : l'objet donné au démarrage."
	^ lock critical: [
		framework := self defaultFramework.
		[ aBlock value ] ensure: [ defaultFramework := framework ] ]
]

{ #category : 'dossiers' }
AXPLWebServer >> saveDossier: anId [
	"Enregistrer : vérifie tout le dossier (saveJson), puis, s'il est
	valide, écrit son fichier STON (valeurs, modifications Ψ, trace)."
	| json |
	(self lockRefusalOf: anId) ifNotNil: [ :refusal | ^ refusal ].
	json := self saveJsonFor: anId.
	(json at: #invalid) isEmpty ifFalse: [ ^ json at: #saved put: false; yourself ].
	self writeDossier: anId.
	unsaved remove: anId ifAbsent: [ ].
	^ json
		at: #saved put: true;
		at: #id put: anId;
		yourself
]

{ #category : 'dossiers' }
AXPLWebServer >> saveDossier: anId as: aName [
	"Enregistrer sous : un nouveau dossier, copie de celui-ci (relu depuis
	son fichier : les deux sont ensuite indépendants)."
	| json id file |
	json := self saveJson.
	(json at: #invalid) isEmpty ifFalse: [ ^ json at: #saved put: false; yourself ].
	id := aName trimBoth.
	"EX-08-07 : une copie est un nouveau dossier."
	(self refusalToCreateIn: framework modelName) ifNotNil: [ :message | Error signal: message ].
	file := self fileForDossier: id.
	(file exists or: [ dossiers includesKey: id ])
		ifTrue: [ Error signal: 'Le dossier « ' , id , ' » existe déjà.' ].
	"La copie repart en Brouillon, même si l'original est validé."
	self workflows forget: id.
	framework saveTo: file.
	dossiers at: id put: (AXPLFramework loadFrom: file domains: self domains).
	"La copie reçoit son propre numéro (deux factures n'ont jamais le même)."
	(self nextNumberFor: (dossiers at: id) consume: true) ifNotNil: [ :number |
		(self numberingFieldOf: (dossiers at: id)) write: number to: (dossiers at: id) targetObject.
		(dossiers at: id) saveTo: file ].
	^ json
		at: #saved put: true;
		at: #id put: id;
		yourself
]

{ #category : 'dossiers' }
AXPLWebServer >> targetClass [
	"Le modèle par défaut des nouveaux dossiers : la classe de l'objet
	donné au démarrage, sinon le premier modèle."
	^ self defaultFramework targetObject class
]

{ #category : 'accessing' }
AXPLWebServer >> defaultFramework [
	"L'objet des routes sans dossier : celui donné au démarrage, sinon un
	objet neuf du premier modèle."
	^ defaultFramework ifNil: [
		self models ifEmpty: [ Error signal: 'Aucune classe ne déclare descriptionForAXPL.' ].
		defaultFramework := AXPLFramework for: self models first new.
		framework ifNil: [ framework := defaultFramework ].
		defaultFramework ]
]

{ #category : 'models' }
AXPLWebServer >> models [
	"Les classes servies : toutes celles qui déclarent descriptionForAXPL,
	ou celles choisies avec models:."
	^ models ifNil: [ self class describedClasses asArray ]
]

{ #category : 'models' }
AXPLWebServer >> models: aCollectionOfClasses [
	"Restreint les modèles servis, par exemple { Etudiant }."
	models := aCollectionOfClasses asArray
]

{ #category : 'models' }
AXPLWebServer >> classNamed: aClassName [
	^ self models
		detect: [ :each | each name asString = aClassName asString ]
		ifNone: [ Error signal: 'Modèle inconnu : ' , aClassName asString , '.' ]
]

{ #category : 'models' }
AXPLWebServer >> newObjectFor: aModelName [
	"L'objet d'un nouveau dossier : un AXPLRecord pour un domaine décrit en
	données, sinon une instance de la classe décrite."
	self domains at: aModelName asString ifPresent: [ :domain | ^ AXPLRecord domain: domain ].
	^ (self classNamed: aModelName) new
]

{ #category : 'models' }
AXPLWebServer >> modelTitleOf: aClass [
	"Le titre du modèle : le label de son container, sinon le nom de la classe."
	| label |
	label := aClass descriptionForAXPL label.
	^ (label isNil or: [ label isEmpty ]) ifTrue: [ aClass name asString ] ifFalse: [ label ]
]

{ #category : 'models' }
AXPLWebServer >> modelsJson [
	"Les modèles servis ; le premier est celui proposé par défaut."
	| default classes created |
	default := self targetClass.
	classes := (self models asSortedCollection: [ :a :b |
			a == default or: [ b ~~ default and: [ a name <= b name ] ] ]) collect: [ :each |
		Dictionary new
			at: #model put: each name asString;
			at: #title put: (self modelTitleOf: each);
			at: #fields put: each descriptionForAXPL children size;
			at: #kind put: 'classe';
			at: #sector put: ((self sectorOf: each name asString) ifNotNil: [ :sector | sector id ]);
			at: #archived put: false;
			yourself ].
	"Puis les domaines décrits en données, par titre."
	created := (self domains values asSortedCollection: [ :a :b | a title <= b title ]) collect: [ :each |
		Dictionary new
			at: #model put: each id;
			at: #title put: each title;
			at: #fields put: each fieldCount;
			at: #kind put: 'domaine';
			at: #sector put: ((self sectorOf: each id) ifNotNil: [ :sector | sector id ]);
			at: #archived put: (self archiveOf: each id) notNil;
			at: #archive put: (self archiveOf: each id);
			yourself ].
	"M10 : seulement les documents des domaines ouverts à l'utilisateur."
	^ ((classes , created) select: [ :each | self canSeeModel: (each at: #model) ]) asArray
]

{ #category : 'domains' }
AXPLWebServer >> createDomain: aDictionary [
	"Un domaine décrit en données (voir AXPLDomain) : vérifié, enregistré
	dans domainsDirectory, servi aussitôt. Son identifiant vient de son
	titre, sans jamais reprendre celui d'un autre modèle."
	| domain |
	self checkApprovalOf: aDictionary.
	"EX-04-03 : chaque champ nouveau reçoit son identifiant, aléatoire."
	domain := AXPLDomain fromDictionary: (((AXPLDomain keyed: aDictionary replacing: nil) first copy)
		removeKey: #id ifAbsent: [ nil ];
		yourself).
	"Un domaine d'activité inconnu est refusé avant de créer quoi que ce soit."
	(aDictionary at: #sector ifAbsent: [ nil ]) ifNotNil: [ :sectorId | self sectorNamed: sectorId ].
	self checkReferencesOf: domain.
	domain id: (self newDomainIdFor: domain title).
	"EX-08-01 : sa première version."
	self publish: domain as: (self nextVersionNumberOf: domain id) note: (AXPLDomain valueOf: #note in: aDictionary).
	domain saveTo: (self fileForDomain: domain id).
	self domains at: domain id put: domain.
	"Créé depuis un domaine d'activité : il y est rangé."
	(aDictionary at: #sector ifAbsent: [ nil ]) ifNotNil: [ :sectorId |
		self move: domain id toSector: sectorId ].
	^ self ok
		at: #id put: domain id;
		yourself
]

{ #category : 'domains' }
AXPLWebServer >> definitionOf: aModelName [
	"La description en données d'un modèle : celle d'un domaine créé sur le
	web, ou celle d'une classe décrite, lue dans sa descriptionForAXPL (pour
	la dupliquer en domaine modifiable)."
	| definition class |
	(self canSeeModel: aModelName asString) ifFalse: [
		Error signal: 'Ce document appartient à un domaine qui ne vous est pas ouvert.' ].
	self domains at: aModelName asString ifPresent: [ :domain |
		^ domain asDictionary
			at: #kind put: 'domaine';
			yourself ].
	class := self classNamed: aModelName.
	definition := (AXPLDomain fromContainer: class descriptionForAXPL) asDictionary.
	^ definition
		at: #title put: (self modelTitleOf: class);
		at: #kind put: 'classe';
		yourself
]

{ #category : 'domains' }
AXPLWebServer >> deleteDomain: anId [
	"Refusé tant qu'un dossier de ce domaine existe : il ne serait plus
	modifiable depuis l'accueil."
	| used |
	(self domains includesKey: anId) ifFalse: [
		^ self errorResponse: 'Domaine introuvable : ' , anId status: 404 ].
	used := self dossiersJson select: [ :each | (each at: #model ifAbsent: [ nil ]) = anId ].
	used isEmpty ifFalse: [
		^ Dictionary new
			at: #error put: 'Ce domaine a encore ' , used size printString , ' dossier(s) : supprimez-les d''abord.';
			yourself ].
	(self domainsCiting: anId) ifNotEmpty: [ :citing |
		^ Dictionary new
			at: #error put: 'Le document « ' , citing first title , ' » cite ce document : retirez d''abord sa référence.';
			yourself ].
	(self fileForDomain: anId) ensureDelete.
	(self fileForLetterhead: anId) ensureDelete.
	(self fileForArchiveOf: anId) ensureDelete.
	(self versionsDirectoryOf: anId) ensureDeleteAll.
	"Son compteur de numéros aussi : recréé, le document repart à 1."
	(self countersDirectory / (anId , '.ston')) ensureDelete.
	(self sectorOf: anId) ifNotNil: [ :sector | self save: (sector remove: anId; yourself) ].
	self domains removeKey: anId.
	^ self ok
]

{ #category : 'domains' }
AXPLWebServer >> domains [
	"id -> AXPLDomain : les domaines décrits en données, lus une fois dans
	domainsDirectory. Un fichier illisible est ignoré plutôt que
	d'empêcher le serveur de répondre."
	^ domains ifNil: [
		domains := Dictionary new.
		self domainsDirectory exists ifTrue: [
			(self domainsDirectory files select: [ :each | each extension = 'ston' ]) do: [ :file |
				[ | domain |
				  domain := AXPLDomain loadFrom: file.
				  domain id ifNotNil: [
					domains at: domain id put: domain.
					[ self sealVersionsOf: domain ] on: Error do: [ :err | nil ] ] ]
					on: Error
					do: [ :err | nil ] ] ].
		domains ]
]

{ #category : 'domains' }
AXPLWebServer >> domainsDirectory [
	"Où sont rangés les domaines créés sur le web : à côté des dossiers
	(<image>/axpl-domaines par défaut)."
	^ domainsDirectory ifNil: [ self dossiersDirectory parent / 'axpl-domaines' ]
]

{ #category : 'domains' }
AXPLWebServer >> domainsDirectory: aFileReference [
	domainsDirectory := aFileReference asFileReference.
	domains := nil.
	sectors := nil
]

{ #category : 'domains' }
AXPLWebServer >> fileForDomain: anId [
	(AXPLDomain isValidId: anId) ifFalse: [
		Error signal: 'Identifiant de domaine invalide : ' , anId printString ].
	^ self domainsDirectory / (anId , '.ston')
]

{ #category : 'domains' }
AXPLWebServer >> newDomainIdFor: aTitle [
	"Tiré du titre ; suffixé (-2, -3…) s'il est déjà pris par un domaine
	ou par une classe décrite."
	| base id taken count |
	base := AXPLDomain idFor: aTitle.
	taken := (self models collect: [ :each | each name asString asLowercase ]) asSet.
	id := base.
	count := 1.
	[ (self domains includesKey: id) or: [ taken includes: id ] ] whileTrue: [
		count := count + 1.
		id := base , '-' , count printString ].
	^ id
]

{ #category : 'domains' }
AXPLWebServer >> updateDomain: anId with: aDictionary [
	^ self updateDomain: anId with: aDictionary restoring: false
]

{ #category : 'domains' }
AXPLWebServer >> updateDomain: anId with: aDictionary restoring: aBoolean [
	"Modifier un domaine : les dossiers déjà ouverts passent aussitôt au
	nouveau formulaire, chaque valeur retrouvant son champ par son
	identifiant technique, et leurs modifications Ψ rejouées (comme à la
	relecture d'un fichier). EX-04-03 : l'identifiant d'un champ ne change
	pas ; un champ renommé reste cité par les règles de ce document et par
	les références des autres. Restaurer une version (aBoolean) reprend
	les identifiants de cette version, même ceux de champs supprimés depuis."
	| prepared domain |
	self checkApprovalOf: aDictionary.
	(self domains includesKey: anId) ifFalse: [
		^ self errorResponse: 'Domaine introuvable : ' , anId status: 404 ].
	"EX-08-07 : un document archivé ne publie plus de version."
	(self archiveOf: anId) ifNotNil: [
		^ self errorResponse: 'Le document « ' , (self domains at: anId) title , ' » est archivé : désarchivez-le pour le modifier.' status: 409 ].
	prepared := AXPLDomain keyed: aDictionary replacing: (self domains at: anId) restoring: aBoolean.
	domain := AXPLDomain fromDictionary: (prepared first copy removeKey: #id ifAbsent: [ nil ]; yourself).
	domain id: anId.
	self checkReferencesOf: domain.
	"EX-08-10 : la matrice de compatibilité décide, avant toute écriture."
	(self compatibilityRefusalOf: (self domains at: anId) to: domain note: (AXPLDomain valueOf: #note in: aDictionary))
		ifNotNil: [ :refusal | ^ refusal ].
	"M13 : la description d'avant devient une version, qu'on peut comparer et restaurer.
	EX-08-01 : la nouvelle reçoit le numéro suivant."
	self saveVersionOf: (self domains at: anId).
	self publish: domain as: (self nextVersionNumberOf: anId) note: (AXPLDomain valueOf: #note in: aDictionary).
	domain saveTo: (self fileForDomain: anId).
	self domains at: anId put: domain.
	self reloadDossiersOf: anId.
	self followRenames: prepared second of: anId.
	^ self ok
		at: #id put: anId;
		yourself
]

{ #category : 'domains' }
AXPLWebServer >> reloadDossiersOf: anId [
	"Les dossiers ouverts de ce domaine passent à sa description actuelle,
	sauf ceux que leur statut verrouille (EX-08-03 : ils gardent la leur)."
	(dossiers keys select: [ :key | (dossiers at: key) modelName = anId ]) do: [ :key |
		[ dossiers
			at: key
			put: (self frameworkFor: key fromStonString: (dossiers at: key) stonString) ]
			on: Error
			do: [ :err | nil ] ]
]

{ #category : 'domains' }
AXPLWebServer >> followRenames: aDictionary of: anId [
	"EX-04-03 : les documents qui citent anId suivent ses champs renommés
	(aDictionary : ancien libellé -> nouveau) dans l'affichage et les
	recopies de leurs références. L'ancienne description de chacun devient
	une version, comme pour toute modification. Un document qui ne se
	relit pas est laissé tel quel : il ne bloque pas la modification."
	aDictionary isEmpty ifTrue: [ ^ self ].
	(self domainsCiting: anId) do: [ :citing |
		[ | definition changed |
			definition := citing asDictionary.
			changed := false.
			(definition at: #fields) do: [ :field |
				((field at: #type) = 'reference' and: [ (field at: #reference) = anId ]) ifTrue: [
					| display copies |
					display := ((field at: #display) collect: [ :each | aDictionary at: each ifAbsent: [ each ] ]) asArray.
					copies := ((field at: #copies) collect: [ :copy |
						copy copy
							at: #from put: (aDictionary at: (copy at: #from) ifAbsent: [ copy at: #from ]);
							yourself ]) asArray.
					(display = (field at: #display) asArray and: [ copies = (field at: #copies) asArray ]) ifFalse: [
						field at: #display put: display; at: #copies put: copies.
						changed := true ] ] ].
			changed ifTrue: [
				| domain |
				domain := AXPLDomain fromDictionary: definition.
				domain id: citing id.
				self saveVersionOf: citing.
				self
					publish: domain
					as: (self nextVersionNumberOf: citing id)
					note: 'Suit les champs renommés de « ' , (self domains at: anId) title , ' ».'.
				domain saveTo: (self fileForDomain: citing id).
				self domains at: citing id put: domain.
				self reloadDossiersOf: citing id ] ]
			on: Error
			do: [ :err | nil ] ]
]

{ #category : 'letterheads' }
AXPLWebServer >> fileForLetterhead: aModelName [
	"Seulement pour un modèle servi (classe décrite ou domaine) : le nom
	n'est jamais un chemin."
	(self modelExists: aModelName) ifFalse: [
		Error signal: 'Modèle inconnu : ' , aModelName asString , '.' ].
	^ self letterheadsDirectory / (aModelName asString , '.ston')
]

{ #category : 'letterheads' }
AXPLWebServer >> letterheadJsonOf: aModelName [
	"L'en-tête du domaine, vide s'il n'en a pas encore."
	| file |
	file := self fileForLetterhead: aModelName.
	^ (file exists
		ifTrue: [ AXPLLetterhead loadFrom: file ]
		ifFalse: [ AXPLLetterhead fromDictionary: Dictionary new ]) asDictionary
]

{ #category : 'letterheads' }
AXPLWebServer >> letterheadsDirectory [
	"Un fichier par domaine, à côté des domaines créés sur le web."
	^ self domainsDirectory / 'en-tetes'
]

{ #category : 'models' }
AXPLWebServer >> modelExists: aModelName [
	^ (self domains includesKey: aModelName asString)
		or: [ self models anySatisfy: [ :each | each name asString = aModelName asString ] ]
]

{ #category : 'letterheads' }
AXPLWebServer >> saveLetterhead: aDictionary of: aModelName [
	"Vérifié (AXPLLetterhead validate) puis enregistré ; un en-tête vide
	efface le fichier."
	| file letterhead |
	file := self fileForLetterhead: aModelName.
	letterhead := AXPLLetterhead fromDictionary: aDictionary.
	letterhead isEmpty
		ifTrue: [ file ensureDelete ]
		ifFalse: [ letterhead saveTo: file ].
	^ self ok
]

{ #category : 'sectors' }
AXPLWebServer >> addDocument: aDictionary toSector: anId [
	"Ajoute à un domaine d'activité un modèle prêt de la bibliothèque
	(#template, titre facultatif) — un nouveau document, que l'on pourra
	modifier — ou un document existant (#model)."
	| sector model |
	sector := self sectorNamed: anId.
	(aDictionary at: #model ifAbsent: [ nil ]) ifNotNil: [ :name |
		self move: name toSector: sector id.
		^ self ok at: #id put: name; yourself ].
	model := (self templateNamed: (aDictionary at: #template)) copy.
	((aDictionary at: #title ifAbsent: [ nil ]) ifNil: [ '' ]) trimBoth ifNotEmpty: [ :title |
		model at: #title put: title ].
	model at: #sector put: sector id.
	^ self createDomainFromTemplate: model
]

{ #category : 'library' }
AXPLWebServer >> createDomainFromTemplate: aTemplate [
	"M05 : un nouveau document d'après un modèle : sa structure, ses champs,
	règles, calculs et explications ; son apparence (en-tête) s'il en a une."
	| model result |
	model := aTemplate copy.
	#( #template #kind #letterhead #organisation #source #created #shared #category #description ) do: [ :key |
		model removeKey: key ifAbsent: [ nil ] ].
	result := self createDomain: model.
	(aTemplate at: #letterhead ifAbsent: [ nil ]) ifNotNil: [ :letterhead |
		self saveLetterhead: letterhead of: (result at: #id) ].
	^ result
]

{ #category : 'library' }
AXPLWebServer >> customTemplatesDirectory [
	"M05 : les modèles personnalisés de l'organisation, à côté de ses documents."
	^ self domainsDirectory / 'modeles'
]

{ #category : 'library' }
AXPLWebServer >> deleteTemplate: anId [
	"Un modèle personnalisé se supprime dans son organisation ; un modèle
	partagé, par son organisation ou un administrateur de la plateforme. Les
	documents déjà créés d'après lui restent."
	| file template user |
	(AXPLTemplates all anySatisfy: [ :each | (each at: #template) = anId ]) ifTrue: [
		Error signal: 'Un modèle prédéfini ne se supprime pas.' ].
	file := self templateFile: anId in: self customTemplatesDirectory.
	file exists ifTrue: [ file ensureDelete. ^ self ok ].
	file := self templateFile: anId in: self sharedTemplatesDirectory.
	file exists ifFalse: [ Error signal: 'Modèle inconnu : ' , anId , '.' ].
	template := STON fromString: file contents.
	user := AXPLCurrentUser value.
	((template at: #organisation ifAbsent: [ nil ]) = self currentOrganisationId
		or: [ user isNil or: [ user isPlatformAdministrator ] ]) ifFalse: [
			Error signal: 'Ce modèle est partagé par une autre organisation : elle seule peut le retirer.' ].
	file ensureDelete.
	^ self ok
]

{ #category : 'library' }
AXPLWebServer >> saveAsTemplate: aDictionary [
	"M05 : enregistrer un document comme modèle de la bibliothèque : sa
	structure, ses champs, règles, calculs, explications, niveaux d'accès
	(permissions par défaut) et son apparence (en-tête). Jamais ses dossiers
	ni des données personnelles : les valeurs par défaut écrites à la main
	sont retirées, et une référence devient un texte (le document cité n'est
	pas dans le modèle). Partagé : toutes les organisations le voient."
	| definition template title id letterhead shared directory |
	definition := self definitionOf: ((aDictionary at: #model ifAbsent: [ nil ]) ifNil: [
		Error signal: 'Choisissez le document à enregistrer comme modèle.' ]) asString.
	title := ((aDictionary at: #title ifAbsent: [ nil ]) ifNil: [ definition at: #title ]) asString trimBoth.
	title isEmpty ifTrue: [ Error signal: 'Donnez un nom au modèle.' ].
	title size > 80 ifTrue: [ Error signal: 'Le nom du modèle est trop long (80 caractères au plus).' ].
	shared := (aDictionary at: #shared ifAbsent: [ false ]) = true.
	template := Dictionary new
		at: #title put: title;
		at: #description put: (((aDictionary at: #description ifAbsent: [ nil ]) ifNil: [ '' ]) asString trimBoth truncateTo: 300);
		at: #category put: ((((aDictionary at: #category ifAbsent: [ nil ]) ifNil: [ '' ]) asString trimBoth ifEmpty: [ 'Personnalisé' ]) truncateTo: 40);
		at: #fields put: ((definition at: #fields) collect: [ :each | self templateField: each ]) asArray;
		at: #checks put: ((definition at: #checks ifAbsent: [ #() ]) collect: [ :each | each copy ]) asArray;
		at: #source put: (definition at: #id ifAbsent: [ aDictionary at: #model ]);
		at: #organisation put: self currentOrganisationId;
		at: #created put: DateAndTime now printString;
		at: #shared put: shared;
		yourself.
	letterhead := self letterheadJsonOf: (aDictionary at: #model) asString.
	(AXPLLetterhead fromDictionary: letterhead) isEmpty ifFalse: [ template at: #letterhead put: letterhead ].
	"Le modèle doit donner un document valide."
	AXPLDomain fromDictionary: (template copy removeKey: #letterhead ifAbsent: [ nil ]; yourself).
	id := self newTemplateIdFor: title.
	template at: #template put: id.
	directory := shared ifTrue: [ self sharedTemplatesDirectory ] ifFalse: [ self customTemplatesDirectory ].
	directory ensureCreateDirectory.
	(self templateFile: id in: directory) writeStreamDo: [ :stream | stream nextPutAll: (STON toStringPretty: template) ].
	^ self ok
		at: #id put: id;
		at: #kind put: (shared ifTrue: [ 'partagé' ] ifFalse: [ 'personnalisé' ]);
		yourself
]

{ #category : 'library' }
AXPLWebServer >> newTemplateIdFor: aTitle [
	"Un identifiant tiré du nom, jamais celui d'un autre modèle."
	| base id count taken |
	taken := (self templates collect: [ :each | each at: #template ]) asSet.
	base := AXPLDomain idFor: aTitle.
	id := base.
	count := 1.
	[ taken includes: id ] whileTrue: [
		count := count + 1.
		id := base , '-' , count printString ].
	^ id
]

{ #category : 'library' }
AXPLWebServer >> sharedTemplatesDirectory [
	"M05 : les modèles partagés entre toutes les organisations de la plateforme."
	^ self homeDossiersDirectory parent / 'axpl-modeles-partages'
]

{ #category : 'library' }
AXPLWebServer >> storedTemplatesIn: aDirectory kind: aKind [
	"Les modèles enregistrés dans un répertoire (un fichier illisible est ignoré)."
	aDirectory exists ifFalse: [ ^ #() ].
	^ ((aDirectory files select: [ :each | each extension = 'ston' ])
		collect: [ :file |
			([ STON fromString: file contents ] on: Error do: [ nil ]) ifNotNil: [ :template |
				template isDictionary
					ifTrue: [ template at: #kind put: aKind; yourself ]
					ifFalse: [ nil ] ] ]) reject: [ :each | each isNil ]
]

{ #category : 'library' }
AXPLWebServer >> templateField: aField [
	"Un champ copié dans un modèle : sans valeur saisie à la main (qui peut
	être une donnée personnelle) ; une référence devient un texte."
	| field |
	field := aField copy.
	((field at: #type) = 'reference') ifTrue: [
		field
			at: #type put: 'string';
			at: #reference put: nil;
			at: #display put: #();
			at: #copies put: #();
			removeKey: #link ifAbsent: [ nil ];
			removeKey: #multiple ifAbsent: [ nil ] ].
	(#( 'string' 'longtext' 'email' 'phone' 'identifier' 'number' 'integer' 'money' ) includes: (field at: #type)) ifTrue: [
		field at: #default put: nil ].
	^ field
]

{ #category : 'library' }
AXPLWebServer >> templateFile: anId in: aDirectory [
	"Un nom simple, jamais un chemin."
	(anId isEmpty or: [ (anId includesAny: '/\:') or: [ anId first = $. or: [ anId size > 90 ] ] ]) ifTrue: [
		Error signal: 'Modèle inconnu : ' , anId , '.' ].
	^ aDirectory / (anId , '.ston')
]

{ #category : 'library' }
AXPLWebServer >> templateNamed: anId [
	"Un modèle prédéfini, personnalisé (de l'organisation) ou partagé."
	^ self templates
		detect: [ :each | (each at: #template) = anId asString ]
		ifNone: [ Error signal: 'Modèle inconnu : ' , anId asString , '.' ]
]

{ #category : 'library' }
AXPLWebServer >> templates [
	"M05 : la bibliothèque : vierge et prédéfinis, puis ceux de
	l'organisation, puis ceux partagés par toutes."
	^ (AXPLTemplates all collect: [ :each | each copy at: #kind put: (AXPLTemplates kindOf: each); yourself ]) asOrderedCollection
		addAll: (self storedTemplatesIn: self customTemplatesDirectory kind: 'personnalisé');
		addAll: (self storedTemplatesIn: self sharedTemplatesDirectory kind: 'partagé');
		yourself
]

{ #category : 'library' }
AXPLWebServer >> templatesJson [
	"Ce que l'application web montre de chaque modèle."
	| user |
	user := AXPLCurrentUser value.
	^ (self templates collect: [ :each |
		| organisationId |
		organisationId := each at: #organisation ifAbsent: [ nil ].
		Dictionary new
			at: #template put: (each at: #template);
			at: #title put: (each at: #title);
			at: #category put: (each at: #category ifAbsent: [ 'Personnalisé' ]);
			at: #description put: (each at: #description ifAbsent: [ '' ]);
			at: #fields put: (each at: #fields) size;
			at: #kind put: (each at: #kind);
			at: #appearance put: (each includesKey: #letterhead);
			at: #organisationName put: (organisationId ifNotNil: [ self organisationNameOf: organisationId ]);
			at: #canDelete put: ((each at: #kind) = 'personnalisé'
				or: [ (each at: #kind) = 'partagé' and: [ organisationId = self currentOrganisationId
					or: [ user isNil or: [ user isPlatformAdministrator ] ] ] ]);
			yourself ]) asArray
]

{ #category : 'sectors' }
AXPLWebServer >> createSector: aTitle [
	| sector base id count |
	sector := AXPLSector fromDictionary: (Dictionary new at: #title put: aTitle; yourself).
	base := AXPLDomain idFor: sector title.
	id := base.
	count := 1.
	[ self sectors includesKey: id ] whileTrue: [
		count := count + 1.
		id := base , '-' , count printString ].
	sector id: id.
	self save: sector.
	^ self ok
		at: #id put: id;
		yourself
]

{ #category : 'sectors' }
AXPLWebServer >> deleteSector: anId [
	"Ses documents restent, sans domaine ; son en-tête est supprimé."
	| sector |
	sector := self sectorNamed: anId.
	(self sectorsDirectory / (anId , '.ston')) ensureDelete.
	(self letterheadsDirectory / ('secteur--' , anId , '.ston')) ensureDelete.
	self sectors removeKey: sector id.
	^ self ok
]

{ #category : 'sectors' }
AXPLWebServer >> move: aModelName toSector: aSectorIdOrNil [
	"Range un document dans un domaine (il quitte l'ancien), ou dans
	aucun (nil)."
	(self modelExists: aModelName) ifFalse: [
		Error signal: 'Document inconnu : ' , aModelName asString , '.' ].
	aSectorIdOrNil ifNotNil: [ :id |
		(self sectorNamed: id) isArchived ifTrue: [
			Error signal: 'Le domaine « ' , (self sectorNamed: id) title , ' » est archivé : on n''y range plus de documents.' ] ].
	(self sectorOf: aModelName) ifNotNil: [ :old | self save: (old remove: aModelName; yourself) ].
	aSectorIdOrNil ifNotNil: [ :id |
		self save: ((self sectorNamed: id) add: aModelName; yourself) ].
	^ self ok
]

{ #category : 'letterheads' }
AXPLWebServer >> printedLetterheadOf: aModelName [
	"L'en-tête imprimé sur la feuille A4 : celui du document s'il en a un,
	sinon celui de son domaine d'activité."
	| own sector shared |
	own := self letterheadJsonOf: aModelName.
	sector := self sectorOf: aModelName.
	shared := sector ifNotNil: [ self sectorLetterheadJsonOf: sector id ].
	"M12 : le pied de page du document, sinon celui du domaine."
	((own at: #footer) isEmpty and: [ shared notNil ]) ifTrue: [ own at: #footer put: (shared at: #footer) ].
	((AXPLLetterhead fromDictionary: own) hasBranding or: [ shared isNil ])
		ifTrue: [ ^ own at: #source put: 'document'; yourself ].
	"L'identité du domaine ; la mise en page et le pied de page restent ceux du document."
	shared
		at: #source put: 'secteur';
		at: #sectorTitle put: sector title;
		at: #footer put: (own at: #footer).
	AXPLLetterhead layoutKeys do: [ :key | shared at: key put: (own at: key) ].
	^ shared
]

{ #category : 'sectors' }
AXPLWebServer >> renameSector: anId to: aTitle [
	self save: ((self sectorNamed: anId) title: aTitle; yourself).
	^ self ok
]

{ #category : 'sectors' }
AXPLWebServer >> save: anAXPLSector [
	anAXPLSector saveTo: self sectorsDirectory / (anAXPLSector id , '.ston').
	self sectors at: anAXPLSector id put: anAXPLSector
]

{ #category : 'letterheads' }
AXPLWebServer >> saveSectorLetterhead: aDictionary of: anId [
	| file letterhead |
	file := self letterheadsDirectory / ('secteur--' , (self sectorNamed: anId) id , '.ston').
	letterhead := AXPLLetterhead fromDictionary: aDictionary.
	letterhead isEmpty
		ifTrue: [ file ensureDelete ]
		ifFalse: [ letterhead saveTo: file ].
	^ self ok
]

{ #category : 'letterheads' }
AXPLWebServer >> sectorLetterheadJsonOf: anId [
	| file |
	file := self letterheadsDirectory / ('secteur--' , (self sectorNamed: anId) id , '.ston').
	^ (file exists
		ifTrue: [ AXPLLetterhead loadFrom: file ]
		ifFalse: [ AXPLLetterhead fromDictionary: Dictionary new ]) asDictionary
]

{ #category : 'sectors' }
AXPLWebServer >> sectorNamed: anId [
	^ self sectors at: anId asString ifAbsent: [
		Error signal: 'Domaine inconnu : ' , anId asString , '.' ]
]

{ #category : 'sectors' }
AXPLWebServer >> sectorOf: aModelName [
	"Le domaine d'activité qui contient ce document, ou nil."
	^ self sectors values detect: [ :each | each includes: aModelName ] ifNone: [ nil ]
]

{ #category : 'sectors' }
AXPLWebServer >> sectors [
	"id -> AXPLSector, lus une fois dans sectorsDirectory."
	^ sectors ifNil: [
		sectors := Dictionary new.
		self sectorsDirectory exists ifTrue: [
			(self sectorsDirectory files select: [ :each | each extension = 'ston' ]) do: [ :file |
				[ | sector |
				  sector := AXPLSector loadFrom: file.
				  sector id ifNotNil: [ sectors at: sector id put: sector ] ]
					on: Error
					do: [ :err | nil ] ] ].
		sectors ]
]

{ #category : 'sectors' }
AXPLWebServer >> sectorsDirectory [
	^ self domainsDirectory / 'secteurs'
]

{ #category : 'sectors' }
AXPLWebServer >> sectorsJson [
	"Les domaines d'activité, par titre, avec leurs documents (ceux qui
	existent encore)."
	| models |
	models := Dictionary new.
	self modelsJson do: [ :each | models at: (each at: #model) put: each ].
	^ (((self sectors values select: [ :each | self canSeeSector: each id ])
		asSortedCollection: [ :a :b | a title <= b title ]) collect: [ :sector |
		sector asJson
			at: #documents put: ((sector documents
				select: [ :name | models includesKey: name ])
				collect: [ :name | models at: name ]) asArray;
			yourself ]) asArray
]

{ #category : 'numbering' }
AXPLWebServer >> applyDefaultsTo: anAXPLFramework [
	"Les valeurs par défaut des champs (date du jour…), dans un dossier neuf."
	anAXPLFramework metaContainer children do: [ :each |
		(self initialValueOf: each on: Date today) ifNotNil: [ :value |
			each write: value to: anAXPLFramework targetObject ] ]
]

{ #category : 'numbering' }
AXPLWebServer >> countersDirectory [
	^ self domainsDirectory / 'compteurs'
]

{ #category : 'numbering' }
AXPLWebServer >> initialValueOf: aDescription on: aDate [
	"La valeur par défaut déclarée (AXPLDomain), ou nil : 'today' pour un
	champ Date donne la date du jour."
	| default |
	default := aDescription propertyAt: #axplDefault ifAbsent: [ ^ nil ].
	(aDescription isKindOf: SRDateDescription) ifTrue: [
		^ default = 'today' ifTrue: [ aDate ] ifFalse: [ AXPLDomain dateFrom: default ] ].
	^ default
]

{ #category : 'numbering' }
AXPLWebServer >> nextNumberFor: anAXPLFramework consume: aBoolean [
	"Le prochain numéro du document (nil s'il n'a pas de numérotation).
	Le compteur, propre à chaque document, est rangé sous la clé du numéro
	(dates remplacées) : il repart à 1 chaque année avec {AAAA}."
	| field numbering key file counters next |
	field := self numberingFieldOf: anAXPLFramework.
	field ifNil: [ ^ nil ].
	numbering := AXPLNumbering format: (field propertyAt: #axplNumbering).
	key := numbering keyFor: Date today.
	file := self countersDirectory / (anAXPLFramework modelName , '.ston').
	counters := file exists
		ifTrue: [ [ STON fromString: file contents ] on: Error do: [ Dictionary new ] ]
		ifFalse: [ Dictionary new ].
	next := (counters at: key ifAbsent: [ 0 ]) + 1.
	aBoolean ifTrue: [
		counters at: key put: next.
		file parent ensureCreateDirectory.
		file ensureDelete.
		file writeStreamDo: [ :stream | stream nextPutAll: (STON toStringPretty: counters) ] ].
	^ numbering number: next on: Date today
]

{ #category : 'numbering' }
AXPLWebServer >> numberingFieldOf: anAXPLFramework [
	"Le champ numéroté automatiquement, ou nil."
	^ anAXPLFramework metaContainer children
		detect: [ :each | (each propertyAt: #axplNumbering ifAbsent: [ nil ]) notNil ]
		ifNone: [ nil ]
]

{ #category : 'references' }
AXPLWebServer >> backlinksOf: anId [
	"Les fiches qui citent ce dossier (« Lié à »), par nom : chaque dossier
	dont une référence vers ce document vaut anId."
	| model links |
	model := (self dossierNamed: anId) ifNotNil: [ :dossier | dossier modelName ].
	model ifNil: [ ^ #() ].
	links := OrderedCollection new.
	(self dossierIds reject: [ :each | each = anId ]) asSortedCollection do: [ :id |
		([ self dossierNamed: id ] on: Error do: [ nil ]) ifNotNil: [ :dossier |
			(dossier metaContainer children anySatisfy: [ :each |
				(each isKindOf: AXPLReferenceDescription)
					and: [ each target = model and: [ self reference: (each read: dossier targetObject) cites: anId ] ] ])
				ifTrue: [
					"M07 : seulement les documents que la personne peut voir."
					(self canSeeModel: dossier modelName) ifTrue: [
					links add: (Dictionary new
						at: #id put: id;
						at: #model put: dossier modelName;
						at: #modelTitle put: (self titleOf: dossier);
						yourself) ] ] ] ].
	^ links asArray
]

{ #category : 'references' }
AXPLWebServer >> checkReferencesOf: anAXPLDomain [
	"Chaque référence cite un document servi, et nomme ou recopie des
	champs qu'il a vraiment."
	(anAXPLDomain fields select: [ :each | (each at: #type) = 'reference' ]) do: [ :field |
		| target labels |
		target := field at: #reference.
		(self modelExists: target) ifFalse: [
			Error signal: 'La référence « ' , (field at: #label) , ' » cite un document inconnu : ' , target , '.' ].
		labels := (self fieldsOfModel: target) collect: [ :each | each label ].
		((field at: #display) , ((field at: #copies) collect: [ :copy | copy at: #from ])) do: [ :name |
			(labels includes: name) ifFalse: [
				Error signal: 'La référence « ' , (field at: #label) , ' » cite le champ « ' , name ,
					' », que le document cité n''a pas.' ] ] ]
]

{ #category : 'references' }
AXPLWebServer >> completeReference: aFieldJson [
	"Les fiches du document cité (#choices : id et nom affiché), et le nom
	de celle choisie (#displayValue)."
	| choices current |
	choices := ((self canSeeModel: (aFieldJson at: #target))
		ifTrue: [ self dossiersOfModel: (aFieldJson at: #target) ]
		ifFalse: [ #() ]) collect: [ :id |
		Dictionary new
			at: #id put: id;
			at: #label put: (self labelOfDossier: id display: (aFieldJson at: #display));
			yourself ].
	choices := (choices asSortedCollection: [ :a :b | (a at: #label) asLowercase <= (b at: #label) asLowercase ]) asArray.
	current := aFieldJson at: #value.
	aFieldJson
		at: #choices put: choices;
		at: #canChoose put: (self canSeeModel: (aFieldJson at: #target));
		at: #targetTitle put: (self modelTitleNamed: (aFieldJson at: #target));
		at: #displayValue put: (current ifNotNil: [
			(current isString ifTrue: [ { current } ] ifFalse: [ current ])
				inject: ''
				into: [ :all :id |
					| name |
					name := (choices detect: [ :each | (each at: #id) = id ] ifNone: [ nil ])
						ifNil: [ (self canSeeModel: (aFieldJson at: #target))
							ifTrue: [ id , ' (fiche supprimée)' ]
							ifFalse: [ self labelOfDossier: id display: (aFieldJson at: #display) ] ]
						ifNotNil: [ :choice | choice at: #label ].
					all isEmpty ifTrue: [ name ] ifFalse: [ all , ', ' , name ] ] ])
]

{ #category : 'references' }
AXPLWebServer >> copyValue: aValue into: aDescription [
	"La valeur recopiée, convertie au type du champ qui la reçoit ; nil si
	elle ne lui convient pas (le champ garde alors sa valeur)."
	| value |
	aValue ifNil: [ ^ nil ].
	"Un fichier, une image ou une signature ne se recopie jamais."
	(aDescription isKindOf: AXPLAttachmentDescription) ifTrue: [ ^ nil ].
	value := aValue.
	(aDescription isKindOf: SRBooleanDescription) ifTrue: [
		(value isKindOf: Boolean) ifFalse: [ ^ nil ] ].
	(aDescription isKindOf: SRDateDescription) ifTrue: [
		value isString ifTrue: [ value := AXPLDomain dateFrom: value ].
		(value isKindOf: Date) ifFalse: [ ^ nil ] ].
	(aDescription isKindOf: SRNumberDescription) ifTrue: [
		value isString ifTrue: [
			"Un nombre écrit en texte (« 12,50 ») : lu exactement, comme dans une formule."
			value := ((value trimBoth notEmpty and: [ value trimBoth allSatisfy: [ :char | char isDigit or: [ ',.-' includes: char ] ] ])
				ifTrue: [ [ (AXPLFormula parse: value trimBoth) valueWith: [ :name | nil ] columns: [ :table :column | #() ] ] on: Error do: [ nil ] ]
				ifFalse: [ nil ]) ].
		value isNumber ifFalse: [ ^ nil ] ].
	(aDescription isKindOf: SRSingleOptionDescription) ifTrue: [
		value := self displayText: value.
		((aDescription options collect: [ :each | each asString ]) includes: value) ifFalse: [ ^ nil ] ].
	(aDescription isKindOf: SRStringDescription) ifTrue: [ value := self displayText: value ].
	(aDescription isKindOf: AXPLIdentifierDescription) ifTrue: [
		value := (aDescription normalize: value) ifNil: [ value ] ].
	^ ([ aDescription validationMessageFor: value ] on: Error do: [ :err | err messageText ifNil: [ 'refusé' ] ])
		ifNil: [ value ]
		ifNotNil: [ nil ]
]

{ #category : 'references' }
AXPLWebServer >> displayText: aValue [
	"Une valeur comme on la lit sur une fiche."
	aValue ifNil: [ ^ '' ].
	(aValue isKindOf: Date) ifTrue: [ ^ aValue yyyymmdd ].
	aValue isString ifTrue: [ ^ aValue ].
	(aValue isKindOf: Boolean) ifTrue: [ ^ aValue ifTrue: [ 'Oui' ] ifFalse: [ 'Non' ] ].
	aValue isNumber ifTrue: [ ^ (AXPLFormula jsonNumber: aValue) printString ].
	"Plusieurs fiches citées : leurs noms, séparés par des virgules."
	((aValue isCollection and: [ aValue isDictionary not ]) and: [ aValue allSatisfy: [ :each | each isString ] ])
		ifTrue: [ ^ ', ' join: aValue ].
	^ aValue printString
]

{ #category : 'references' }
AXPLWebServer >> domainsCiting: aModelName [
	"Les autres documents créés sur le web dont une référence cite
	aModelName (un document qui se cite lui-même peut être supprimé)."
	^ (self domains values select: [ :each |
		each id ~= aModelName and: [ each fields anySatisfy: [ :field |
			(field at: #type) = 'reference' and: [ (field at: #reference) = aModelName ] ] ] ])
		asSortedCollection: [ :a :b | a title <= b title ]
]

{ #category : 'references' }
AXPLWebServer >> dossierIds [
	"Les noms de tous les dossiers, enregistrés ou non."
	| ids |
	ids := Set withAll: dossiers keys.
	self dossiersDirectory exists ifTrue: [
		(self dossiersDirectory files select: [ :each | each extension = 'ston' ])
			do: [ :each | ids add: each basenameWithoutExtension ] ].
	^ ids
]

{ #category : 'references' }
AXPLWebServer >> dossiersOfModel: aModelName [
	"Les noms des dossiers d'un document."
	^ (self dossierIds select: [ :id |
		([ self dossierNamed: id ] on: Error do: [ nil ])
			ifNil: [ false ]
			ifNotNil: [ :dossier | dossier modelName = aModelName ] ]) asArray
]

{ #category : 'references' }
AXPLWebServer >> fieldsOfModel: aModelName [
	"Les descriptions des champs d'un document servi."
	^ (AXPLFramework for: (self newObjectFor: aModelName)) metaContainer children
]

{ #category : 'references' }
AXPLWebServer >> labelOfDossier: anId display: aCollectionOfLabels [
	"Le nom d'une fiche : les valeurs de ses champs « display » (Nom
	Prénom…), sinon son nom de dossier."
	| dossier parts |
	dossier := [ self dossierNamed: anId ] on: Error do: [ nil ].
	dossier ifNil: [ ^ anId ].
	parts := aCollectionOfLabels collect: [ :label |
		(dossier metaContainer children detect: [ :each | each label = label ] ifNone: [ nil ])
			ifNil: [ '' ]
			ifNotNil: [ :description | (self displayText: (description read: dossier targetObject)) trimBoth ] ].
	parts := parts reject: [ :each | each isEmpty ].
	^ parts isEmpty
		ifTrue: [ anId ]
		ifFalse: [ parts inject: '' into: [ :all :each | all isEmpty ifTrue: [ each ] ifFalse: [ all , ' ' , each ] ] ]
]

{ #category : 'references' }
AXPLWebServer >> modelTitleNamed: aModelName [
	"Le titre d'un document servi, sinon son nom."
	self domains at: aModelName asString ifPresent: [ :domain | ^ domain title ].
	^ [ self modelTitleOf: (self classNamed: aModelName) ] on: Error do: [ aModelName asString ]
]

{ #category : 'references' }
AXPLWebServer >> writeReference: anIdOrNil to: aDescription [
	"Choisir la fiche citée : elle doit exister, être du document cité et
	ne pas être ce dossier ; ses valeurs sont recopiées (copies) dans les
	champs de ce dossier qui peuvent les recevoir. Rendre #copied : le
	libellé et la nouvelle valeur (JSON) de chaque champ recopié."
	| cited copied target |
	target := framework targetObject.
	anIdOrNil ifNil: [
		aDescription write: nil to: target.
		^ self ok
			at: #updates put: self computedUpdates;
			at: #copied put: Dictionary new;
			yourself ].
	"M07 : plusieurs fiches ; chacune est vérifiée, rien n'est recopié."
	(anIdOrNil isString ifTrue: [ { anIdOrNil } ] ifFalse: [ anIdOrNil ]) do: [ :id |
		cited := [ self dossierNamed: id ] on: Error do: [ nil ].
		(cited isNil or: [ cited modelName ~= aDescription target or: [ (self canSeeModel: cited modelName) not ] ]) ifTrue: [
			^ Dictionary new
				at: #error put: 'Choisissez une fiche de « ' , (self modelTitleNamed: aDescription target) , ' ».';
				yourself ].
		cited == framework ifTrue: [
			^ Dictionary new at: #error put: 'Une fiche ne peut pas se citer elle-même.'; yourself ] ].
	aDescription write: anIdOrNil to: target.
	copied := aDescription isMultiple
		ifTrue: [ Dictionary new ]
		ifFalse: [ self copyInto: target from: cited for: aDescription ].
	^ self ok
		at: #updates put: self computedUpdates;
		at: #copied put: copied;
		yourself
]

{ #category : 'references' }
AXPLWebServer >> copyInto: aTarget from: aCitedFramework for: aDescription [
	"Recopier les valeurs de la fiche citée dans les champs prévus (copies) :
	rend le libellé et la nouvelle valeur (JSON) de chaque champ recopié."
	| copied |
	copied := Dictionary new.
	aDescription copies do: [ :copy |
		| from to value |
		from := aCitedFramework metaContainer children detect: [ :each | each label = (copy at: #from) ] ifNone: [ nil ].
		to := framework metaContainer children detect: [ :each | each label = (copy at: #to) ] ifNone: [ nil ].
		(from notNil and: [ to notNil and: [ (to isKindOf: AXPLComputedDescription) not ] ]) ifTrue: [
			value := self copyValue: (from read: aCitedFramework targetObject) into: to.
			value ifNotNil: [
				to write: value to: aTarget.
				copied
					at: to label
					put: ((to acceptAXPLVisitor: (AXPLJsonVisitor on: aTarget level: AXPLFormBuilder levels first)) at: #value) ] ] ].
	^ copied
]

{ #category : 'references' }
AXPLWebServer >> dynamicSourceOf: aLabel [
	"M07 : la référence dynamique, déjà remplie, dont ce champ reçoit une
	valeur (il suit alors la fiche citée), sinon nil."
	^ framework metaContainer children
		detect: [ :each |
			(each isKindOf: AXPLReferenceDescription)
				and: [ each isDynamic
				and: [ each isMultiple not
				and: [ (each read: framework targetObject) notNil
				and: [ each copies anySatisfy: [ :copy | (copy at: #to) = aLabel ] ] ] ] ] ]
		ifNone: [ nil ]
]

{ #category : 'references' }
AXPLWebServer >> reference: aValue cites: anId [
	"Une référence (un nom de fiche, ou plusieurs) cite-t-elle anId ?"
	aValue ifNil: [ ^ false ].
	aValue isString ifTrue: [ ^ aValue = anId ].
	^ aValue isCollection and: [ aValue includes: anId ]
]

{ #category : 'references' }
AXPLWebServer >> refreshLinksOf: anId [
	"M07 : un lien dynamique relit les valeurs de la fiche citée à chaque
	ouverture (la copie historique, elle, garde celles du jour du choix).
	Un dossier validé ou archivé garde ses valeurs. Enregistré et sans
	modification en cours, il est réécrit avec les nouvelles valeurs (la
	recherche et les exports les voient) ; sinon elles partent avec le
	prochain enregistrement. Rend les libellés des champs changés."
	| target changed |
	(self lockRefusalOf: anId) ifNotNil: [ ^ #() ].
	target := framework targetObject.
	changed := OrderedCollection new.
	(framework metaContainer children select: [ :each |
		(each isKindOf: AXPLReferenceDescription) and: [ each isDynamic and: [ each isMultiple not ] ] ]) do: [ :reference |
		(reference read: target) ifNotNil: [ :id |
			([ self dossierNamed: id ] on: Error do: [ nil ]) ifNotNil: [ :cited |
				(cited ~~ framework and: [ cited modelName = reference target ]) ifTrue: [
					| before |
					before := Dictionary new.
					reference copies do: [ :copy |
						(framework metaContainer children detect: [ :each | each label = (copy at: #to) ] ifNone: [ nil ])
							ifNotNil: [ :to | before at: to label put: (to read: target) ] ].
					(self copyInto: target from: cited for: reference) keysDo: [ :label |
						| to |
						to := framework metaContainer children detect: [ :each | each label = label ].
						(to read: target) = (before at: label ifAbsent: [ nil ]) ifFalse: [ changed add: label ] ] ] ] ] ].
	(changed notEmpty and: [ (unsaved includes: anId) not and: [ (self fileForDossier: anId) exists ] ]) ifTrue: [
		self writeDossier: anId ].
	^ changed asArray
]

{ #category : 'files' }
AXPLWebServer >> fileResponse: aLabel [
	"Étape D : le contenu d'une pièce jointe, d'une image ou d'une
	signature du dossier, avec le type reconnu à l'envoi d'après son
	contenu (AXPLAttachment). Une image s'affiche, un PDF se télécharge ;
	les en-têtes de sécurité (nosniff, CSP) s'ajoutent comme partout."
	| description attachment response |
	description := framework metaContainer children
		detect: [ :each | each label = aLabel and: [ each isKindOf: AXPLAttachmentDescription ] ]
		ifNone: [ ^ self errorResponse: 'Fichier introuvable.' status: 404 ].
	attachment := description read: framework targetObject.
	(attachment isKindOf: AXPLAttachment) ifFalse: [
		^ self errorResponse: 'Fichier introuvable.' status: 404 ].
	response := ZnResponse ok: (ZnEntity with: attachment bytes type: attachment mimeType).
	response headers at: 'Content-Disposition' put: attachment contentDisposition.
	^ response
]

{ #category : 'access' }
AXPLWebServer >> accounts [
	"M10 : les comptes, à côté des dossiers (<image>/axpl-utilisateurs)."
	^ accounts ifNil: [ accounts := AXPLAccounts on: self homeDossiersDirectory parent / 'axpl-utilisateurs' ]
]

{ #category : 'access' }
AXPLWebServer >> accounts: anAXPLAccounts [
	accounts := anAXPLAccounts
]

{ #category : 'access' }
AXPLWebServer >> authentication [
	"Vrai par défaut : chaque requête de l'API vient d'une personne
	connectée, et son rôle est vérifié. Faux seulement pour une démonstration
	locale (tout le monde a tous les droits)."
	^ authentication ifNil: [ true ]
]

{ #category : 'access' }
AXPLWebServer >> authentication: aBoolean [
	authentication := aBoolean
]

{ #category : 'access' }
AXPLWebServer >> authorizationOf: aRequest user: anAXPLUserOrNil [
	"nil si la requête est permise, sinon code HTTP -> message en français."
	| permission |
	permission := self requiredPermissionFor: aRequest.
	permission = #public ifTrue: [ ^ nil ].
	anAXPLUserOrNil ifNil: [ ^ 401 -> 'Connectez-vous pour continuer.' ].
	(self isSuspendedOrganisation: anAXPLUserOrNil organisation) ifTrue: [
		^ 403 -> (self suspensionMessageFor: anAXPLUserOrNil organisation) ].
	permission = #signedIn ifTrue: [ ^ nil ].
	anAXPLUserOrNil mustChange ifTrue: [
		^ 403 -> 'Changez votre mot de passe avant de continuer.' ].
	"M01 : les organisations se gèrent depuis l'organisation principale."
	permission = #platform ifTrue: [
		^ anAXPLUserOrNil isPlatformAdministrator
			ifTrue: [ nil ]
			ifFalse: [ 403 -> 'Réservé aux administrateurs de la plateforme (organisation principale).' ] ].
	(anAXPLUserOrNil can: permission) ifTrue: [ ^ nil ].
	^ 403 -> ('Votre rôle (' , (AXPLRole titleOf: anAXPLUserOrNil role)
		, ') ne permet pas de ' , (AXPLRole titleOfPermission: permission) , '.')
]

{ #category : 'access' }
AXPLWebServer >> canSeeModel: aModelNameOrNil [
	"Le document est-il dans un domaine d'activité ouvert à l'utilisateur de
	la requête ? Toujours vrai sans utilisateur (tests, fenêtre Pharo) ou
	pour un compte sans restriction."
	| user |
	user := AXPLCurrentUser value.
	(user isNil or: [ user isRestricted not ]) ifTrue: [ ^ true ].
	aModelNameOrNil ifNil: [ ^ false ].
	^ user canSeeSector: ((self sectorOf: aModelNameOrNil) ifNotNil: [ :sector | sector id ])
]

{ #category : 'access' }
AXPLWebServer >> canSeeSector: aSectorId [
	| user |
	user := AXPLCurrentUser value.
	^ user isNil or: [ user canSeeSector: aSectorId ]
]

{ #category : 'access' }
AXPLWebServer >> changeLanguageFrom: aRequest [
	"Par la personne connectée : {language} (fr ou en), gardé avec son
	compte ; son interface s'affiche dans cette langue sur tout appareil."
	| body user |
	body := self jsonBodyOf: aRequest.
	user := self userOf: aRequest.
	user ifNil: [ ^ self ok ].
	accountsLock critical: [
		user language: (body at: #language ifAbsent: [ nil ]).
		self accounts save ].
	^ self sessionJsonFor: user
]

{ #category : 'access' }
AXPLWebServer >> changePasswordFrom: aRequest [
	"Par l'utilisateur connecté : {current, password}."
	| body user |
	body := self jsonBodyOf: aRequest.
	user := self userOf: aRequest.
	accountsLock critical: [
		self accounts
			changePasswordOf: user login
			current: (body at: #current ifAbsent: [ nil ])
			new: (body at: #password ifAbsent: [ nil ])
			keeping: (self sessionTokenOf: aRequest) ].
	^ self sessionJsonFor: user
]

{ #category : 'access' }
AXPLWebServer >> cookieFor: aTokenOrNil request: aRequest [
	"HttpOnly : le script de la page ne le lit pas. SameSite=Strict : un
	autre site ne l'envoie pas avec ses requêtes. Secure derrière HTTPS."
	| secure |
	secure := (aRequest headers at: 'X-Forwarded-Proto' ifAbsent: [ '' ]) = 'https'
		or: [ aRequest url scheme = #https ].
	^ String streamContents: [ :stream |
		stream nextPutAll: self class sessionCookie; nextPut: $=; nextPutAll: (aTokenOrNil ifNil: [ '' ]).
		stream nextPutAll: '; Path=/; HttpOnly; SameSite=Strict'.
		aTokenOrNil ifNil: [ stream nextPutAll: '; Max-Age=0' ].
		secure ifTrue: [ stream nextPutAll: '; Secure' ] ]
]

{ #category : 'access' }
AXPLWebServer >> createUserFrom: aDictionary [
	"{login, name, role, sectors, password?} : rend le compte et, s'il a
	été tiré au hasard, le mot de passe temporaire (montré une seule fois)."
	| created |
	self checkSectors: (aDictionary at: #sectors ifAbsent: [ #() ]).
	created := accountsLock critical: [
		self accounts
			createLogin: (aDictionary at: #login ifAbsent: [ nil ])
			name: (aDictionary at: #name ifAbsent: [ '' ])
			role: (aDictionary at: #role ifAbsent: [ AXPLRole default ])
			sectors: (aDictionary at: #sectors ifAbsent: [ #() ])
			password: ((aDictionary at: #password ifAbsent: [ nil ]) ifNotNil: [ :password |
				password isEmpty ifTrue: [ nil ] ifFalse: [ password ] ])
			organisation: self currentOrganisationId ].
	^ self ok
		at: #user put: created key asJson;
		at: #temporaryPassword put: created value;
		yourself
]

{ #category : 'access' }
AXPLWebServer >> checkSectors: aCollection [
	(aCollection isNil or: [ aCollection isCollection and: [ aCollection isString not ] ])
		ifFalse: [ Error signal: 'Domaines d''activité : une liste attendue.' ].
	(aCollection ifNil: [ #() ]) do: [ :each | self sectorNamed: each ]
]

{ #category : 'access' }
AXPLWebServer >> jsonResponse: aDictionary cookie: aCookieString [
	| response |
	response := ZnResponse ok: (ZnEntity
		with: (NeoJSONWriter toString: aDictionary)
		type: ZnMimeType applicationJson).
	response headers at: 'Set-Cookie' put: aCookieString.
	^ response
]

{ #category : 'access' }
AXPLWebServer >> loginFrom: aRequest [
	"{login, password} : ouvre une session, posée en cookie."
	| body token user |
	body := self jsonBodyOf: aRequest.
	token := [ accountsLock critical: [
			self accounts
				login: (body at: #login ifAbsent: [ nil ])
				password: (body at: #password ifAbsent: [ nil ])
				agent: (aRequest headers at: 'User-Agent' ifAbsent: [ '' ]) ] ]
		on: Error
		do: [ :err | ^ self errorResponse: err messageText status: 401 ].
	user := accountsLock critical: [ self accounts userForToken: token ].
	(self isSuspendedOrganisation: user organisation) ifTrue: [
		accountsLock critical: [ self accounts logout: token ].
		^ self errorResponse: (self suspensionMessageFor: user organisation) status: 403 ].
	^ self
		jsonResponse: (self sessionJsonFor: user)
		cookie: (self cookieFor: token request: aRequest)
]

{ #category : 'access' }
AXPLWebServer >> logoutFrom: aRequest [
	accountsLock critical: [ self accounts logout: (self sessionTokenOf: aRequest) ].
	^ self
		jsonResponse: (self sessionJsonFor: nil)
		cookie: (self cookieFor: nil request: aRequest)
]

{ #category : 'access' }
AXPLWebServer >> requiredPermissionFor: aRequest [
	"Ce que demande la route : #public, #signedIn (toute personne
	connectée) ou une permission d'AXPLRole. Ce qui n'est pas prévu ici
	demande l'administration : une route oubliée est fermée, pas ouverte."
	| method segments area |
	method := aRequest method asString asUppercase.
	segments := (aRequest url pathSegments ifNil: [ #() ])
		select: [ :each | each isString and: [ each notEmpty and: [ each ~= '/' ] ] ].
	"La page, son script et son style ne contiennent aucune donnée."
	(segments isEmpty or: [ segments first ~= 'api' ]) ifTrue: [
		"Les routes sans /api (l'objet donné au démarrage) sont protégées
		comme celles d'un dossier."
		method = 'GET' ifTrue: [
			^ (segments notEmpty and: [ #('form' 'psi') includes: segments first ])
				ifTrue: [ 'lecture' ]
				ifFalse: [ #public ] ].
		segments isEmpty ifTrue: [ ^ 'administration' ].
		segments first = 'psi' ifTrue: [ ^ 'publication' ].
		(#('field' 'save' 'reset') includes: segments first) ifTrue: [ ^ 'modification' ].
		^ 'administration' ].
	segments size < 2 ifTrue: [ ^ 'administration' ].
	area := segments second.
	(#('session' 'setup') includes: area) ifTrue: [ ^ #public ].
	"La page publique, ses images et ses formulaires : à tout visiteur ;
	la modifier et lire les demandes : à l'administrateur de la plateforme."
	area = 'public' ifTrue: [ ^ #public ].
	(#('public-site' 'requests') includes: area) ifTrue: [ ^ #platform ].
	area = 'me' ifTrue: [ ^ #signedIn ].
	area = 'live' ifTrue: [ ^ #signedIn ].
	(#('users' 'sessions' 'journal') includes: area) ifTrue: [ ^ 'administration' ].
	area = 'organisations' ifTrue: [ ^ #platform ].
	"M11 : exporter demande son propre droit (et l'export est noté)."
	area = 'export.csv' ifTrue: [ ^ 'exportation' ].
	"M14 : sauvegarde, restauration et état du serveur ; les paramètres se
	lisent par tous (nom de l'organisation) et se changent par l'administrateur."
	(#('backup' 'status') includes: area) ifTrue: [ ^ 'administration' ].
	(area = 'settings' and: [ method ~= 'GET' ]) ifTrue: [ ^ 'administration' ].
	"Le portail publié se lit par tous ; le reste est à l'administrateur."
	area = 'portal' ifTrue: [
		^ (segments size = 2 and: [ method = 'GET' ]) ifTrue: [ 'lecture' ] ifFalse: [ 'administration' ] ].
	method = 'GET' ifTrue: [ ^ 'lecture' ].
	area = 'dossiers' ifTrue: [
		"M09 : chaque transition vérifie elle-même la permission qu'elle
		demande (valider : validation ; soumettre : modification…)."
		(segments size = 4 and: [ #('workflow' 'comments' 'assign') includes: (segments at: 4) ])
			ifTrue: [ ^ 'lecture' ].
		segments size = 2 ifTrue: [ ^ method = 'POST' ifTrue: [ 'creation' ] ifFalse: [ 'administration' ] ].
		method = 'DELETE' ifTrue: [ ^ 'suppression' ].
		segments size >= 4 ifTrue: [
			(segments at: 4) = 'save-as' ifTrue: [ ^ 'creation' ].
			(segments at: 4) = 'psi' ifTrue: [ ^ 'publication' ] ].
		^ 'modification' ].
	(#('domains' 'sectors' 'models' 'templates' 'assistant') includes: area) ifTrue: [ ^ 'publication' ].
	^ 'administration'
]

{ #category : 'access' }
AXPLWebServer >> resetPasswordOf: aLogin [
	self checkSameOrganisation: aLogin.
	^ self ok
		at: #temporaryPassword put: (accountsLock critical: [ self accounts resetPasswordOf: aLogin ]);
		yourself
]

{ #category : 'access' }
AXPLWebServer >> sessionJsonFor: anAXPLUserOrNil [
	"Pour la page : qui est connecté (et ce qu'il peut faire), ou s'il faut
	d'abord installer AXΨL (aucun compte)."
	^ Dictionary new
		at: #user put: (anAXPLUserOrNil ifNotNil: [ :user |
			user asJson
				at: #platformAdmin put: user isPlatformAdministrator;
				at: #organisationName put: (self organisationNameOf: user organisation);
				yourself ]);
		at: #setup put: (self authentication and: [ accountsLock critical: [ self accounts isEmpty ] ]);
		at: #authentication put: self authentication;
		yourself
]

{ #category : 'access' }
AXPLWebServer >> sessionTokenOf: aRequest [
	"Le jeton du cookie de session, ou nil."
	| header |
	header := aRequest headers at: 'Cookie' ifAbsent: [ ^ nil ].
	(header substrings: ';') do: [ :pair |
		| trimmed |
		trimmed := pair trimBoth.
		(trimmed beginsWith: self class sessionCookie , '=') ifTrue: [
			^ trimmed allButFirst: self class sessionCookie size + 1 ] ].
	^ nil
]

{ #category : 'access' }
AXPLWebServer >> sessionsJsonFor: aRequest [
	"Les sessions ouvertes, avec le nom de leur compte ; current : celle de
	l'administrateur qui regarde."
	| currentHash |
	currentHash := (self sessionTokenOf: aRequest) ifNotNil: [ :token | self accounts hashOfToken: token ].
	^ accountsLock critical: [
		((self accounts sessions select: [ :session |
			(self accounts userNamed: session login)
				ifNil: [ false ]
				ifNotNil: [ :user | user organisation = self currentOrganisationId ] ]) collect: [ :session |
			session asJson
				at: #name put: ((self accounts userNamed: session login) ifNil: [ session login ] ifNotNil: [ :user | user name ]);
				at: #current put: session tokenHash = currentHash;
				yourself ]) asArray ]
]

{ #category : 'access' }
AXPLWebServer >> setupFrom: aRequest [
	"Première installation : {login, name, password} crée l'administrateur
	et le connecte. Refusé dès qu'un compte existe."
	| body token user |
	self authentication ifFalse: [ Error signal: 'Ce serveur fonctionne sans comptes.' ].
	body := self jsonBodyOf: aRequest.
	token := accountsLock critical: [
		self accounts
			setupLogin: (body at: #login ifAbsent: [ nil ])
			name: (body at: #name ifAbsent: [ '' ])
			password: (body at: #password ifAbsent: [ nil ]).
		self accounts
			login: (body at: #login)
			password: (body at: #password)
			agent: (aRequest headers at: 'User-Agent' ifAbsent: [ '' ]) ].
	user := accountsLock critical: [ self accounts userForToken: token ].
	^ self
		jsonResponse: (self sessionJsonFor: user)
		cookie: (self cookieFor: token request: aRequest)
]

{ #category : 'access' }
AXPLWebServer >> updateUser: aLogin from: aDictionary [
	"{name?, role?, active?, sectors?} par un administrateur."
	(aDictionary includesKey: #sectors) ifTrue: [ self checkSectors: (aDictionary at: #sectors) ].
	self checkSameOrganisation: aLogin.
	^ self ok
		at: #user put: (accountsLock critical: [
			(self accounts update: aLogin with: aDictionary by: AXPLCurrentUser value) asJson ]);
		yourself
]

{ #category : 'access' }
AXPLWebServer >> userOf: aRequest [
	"L'utilisateur connecté qui envoie la requête, ou nil."
	self authentication ifFalse: [ ^ nil ].
	^ accountsLock critical: [ self accounts userForToken: (self sessionTokenOf: aRequest) ]
]

{ #category : 'access' }
AXPLWebServer >> usersJson [
	^ Dictionary new
		at: #users put: (accountsLock critical: [
			((self accounts usersIn: self currentOrganisationId) collect: [ :each | each asJson ]) asArray ]);
		at: #roles put: AXPLRole all;
		at: #strongRandom put: AXPLPassword isStrongRandom;
		yourself
]

{ #category : 'access' }
AXPLWebServer class >> sessionCookie [
	^ 'axpl_session'
]

{ #category : 'workflow' }
AXPLWebServer >> applyWorkflow: aDictionary to: anId [
	"Une transition du circuit (dans dossier:do: : framework est ce
	dossier). Soumettre demande un dossier enregistré et valide.
	EX-08-03 : verrouillé, le dossier garde la version du modèle avec
	laquelle il a été soumis (son fichier est réécrit s'il en avait une
	plus ancienne) ; déverrouillé (retiré, rejeté, rouvert), il suit la
	règle d'un brouillon (EX-08-06)."
	| wasLocked |
	wasLocked := self workflows isLocked: anId.
	self workflows
		apply: (aDictionary at: #action ifAbsent: [ Error signal: 'Quelle action ?' ])
		to: anId
		by: AXPLCurrentUser value
		comment: (aDictionary at: #comment ifAbsent: [ nil ])
		complete: [ self completionProblemOf: anId ].
	(wasLocked not and: [ self workflows isLocked: anId ]) ifTrue: [
		(self fileForDossier: anId) exists ifTrue: [ self writeDossier: anId ] ].
	(wasLocked and: [ (self workflows isLocked: anId) not ]) ifTrue: [
		framework := self frameworkFor: anId fromStonString: framework stonString ].
	^ (self workflowJsonOf: anId)
		at: #dossier put: (self dossierInfo: anId);
		yourself
]

{ #category : 'workflow' }
AXPLWebServer >> comment: aDictionary on: anId [
	self workflows
		comment: (aDictionary at: #text ifAbsent: [ nil ])
		on: anId
		by: AXPLCurrentUser value.
	^ self workflowJsonOf: anId
]

{ #category : 'workflow' }
AXPLWebServer >> completionProblemOf: anId [
	"nil si le dossier peut être soumis : enregistré, sans modification
	en cours, et chaque champ respecte ses règles."
	| invalid |
	(self fileForDossier: anId) exists ifFalse: [
		^ 'Enregistrez le dossier avant de le soumettre.' ].
	(unsaved includes: anId) ifTrue: [
		^ 'Enregistrez vos modifications avant de soumettre le dossier.' ].
	invalid := (self saveJsonFor: anId) at: #invalid.
	invalid isEmpty ifTrue: [ ^ nil ].
	^ invalid size = 1
		ifTrue: [ 'Le dossier n''est pas complet : « ' , (invalid first at: #label) , ' » est à corriger.' ]
		ifFalse: [ 'Le dossier n''est pas complet : ' , invalid size printString , ' champs sont à corriger.' ]
]

{ #category : 'workflow' }
AXPLWebServer >> lockRefusalOf: anId [
	"409 si le dossier est verrouillé par son statut, sinon nil."
	^ (self workflows lockMessageFor: anId) ifNotNil: [ :message |
		self errorResponse: message status: 409 ]
]

{ #category : 'workflow' }
AXPLWebServer >> workflowJsonOf: anId [
	"Dans dossier:do: (framework est ce dossier). EX-08-03 : avec la
	version du modèle de ce dossier et la version actuelle du modèle."
	| json |
	json := self workflows jsonFor: anId by: AXPLCurrentUser value.
	"EX-09-06 : qui peut recevoir ce dossier, pour qui peut le confier."
	json at: #canAssign put: (self canAssign: anId).
	(json at: #canAssign) ifTrue: [
		json at: #assignees put: ((self assigneesOf: anId) collect: [ :each |
			Dictionary new at: #login put: each login; at: #name put: each name; yourself ]) asArray ].
	framework ifNotNil: [ :dossier |
		json
			at: #modelVersion put: dossier modelVersion;
			at: #modelLatest put: ((self domains at: dossier modelName ifAbsent: [ nil ]) ifNotNil: [ :domain | domain version ]) ].
	^ json
]

{ #category : 'workflow' }
AXPLWebServer >> workflows [
	"Le statut de chaque dossier, à côté des dossiers (sous-dossier
	statuts : la liste des dossiers ne lit que les fichiers .ston)."
	^ workflows ifNil: [ workflows := AXPLWorkflowStore on: self dossiersDirectory / 'statuts' ]
]

{ #category : 'workflow' }
AXPLWebServer >> workflows: anAXPLWorkflowStore [
	workflows := anAXPLWorkflowStore
]

{ #category : 'journal' }
AXPLWebServer >> audit: aRequest user: anAXPLUserOrNil do: aBlock [
	"M13 : exécute la requête et, si elle change quelque chose (tout sauf
	GET), note dans le journal qui, quoi, sur quoi, avant/après et le
	résultat. Le journal ne fait jamais échouer la requête."
	| note result |
	aRequest method asString asUppercase = 'GET' ifTrue: [ ^ aBlock value ].
	note := Dictionary new.
	result := AXPLAuditNote value: note during: aBlock.
	[ self journal record: (self auditEventFor: aRequest user: anAXPLUserOrNil note: note result: result) ]
		on: Error do: [ :err | nil ].
	[ self publishLive: aRequest user: anAXPLUserOrNil result: result ] on: Error do: [ :err | nil ].
	^ result
]

{ #category : 'journal' }
AXPLWebServer >> auditBodyOf: aRequest [
	"Le corps JSON, sans rien de secret."
	| body |
	body := [ self jsonBodyOf: aRequest ] on: Error do: [ :err | nil ].
	body isDictionary ifFalse: [ ^ Dictionary new ].
	#( #password #current #temporaryPassword #token ) do: [ :key | body removeKey: key ifAbsent: [ ] ].
	^ body
]

{ #category : 'journal' }
AXPLWebServer >> auditDetailOf: aBody [
	"Un résumé lisible des paramètres utiles (jamais une valeur saisie,
	un logo ou un mot de passe : la valeur a ses propres colonnes)."
	| parts |
	parts := OrderedCollection new.
	#( #label #oldLabel #newLabel #title #name #role #active #sectors #action #level #type #sector #model #template #organisation #country #currency #category #state ) do: [ :key |
		(aBody at: key ifAbsent: [ nil ]) ifNotNil: [ :value |
			parts add: key asString , ' : ' , ((self auditValue: value) ifNil: [ '' ]) ] ].
	(aBody at: #comment ifAbsent: [ aBody at: #text ifAbsent: [ nil ] ]) ifNotNil: [ :text |
		text isString ifTrue: [ text trimBoth ifNotEmpty: [ :t | parts add: '« ' , (t truncateTo: 300) , ' »' ] ] ].
	^ parts isEmpty ifTrue: [ nil ] ifFalse: [ (', ' join: parts) truncateTo: 500 ]
]

{ #category : 'journal' }
AXPLWebServer >> auditEventFor: aRequest user: anAXPLUserOrNil note: aNote result: aResult [
	| target body event outcome code |
	body := self auditBodyOf: aRequest.
	target := self auditTargetOf: aRequest body: body.
	code := target first.
	outcome := self auditOutcomeOf: aResult.
	event := Dictionary new
		at: #action put: code;
		at: #actionTitle put: (self auditTitleOf: code body: body);
		at: #objectType put: target second;
		at: #object put: target third;
		at: #result put: outcome key;
		at: #message put: outcome value;
		at: #detail put: (self auditDetailOf: body);
		at: #by put: (anAXPLUserOrNil ifNotNil: [ :user | user login ]);
		at: #name put: (anAXPLUserOrNil ifNotNil: [ :user | user name ]);
		yourself.
	"Créé : l'identifiant vient de la réponse."
	(event at: #object) ifNil: [
		(aResult isDictionary and: [ aResult includesKey: #id ]) ifTrue: [ event at: #object put: (aResult at: #id) asString ] ].
	"Connexion : la personne, si elle a réussi."
	(code = 'connexion' and: [ outcome key = 'ok' ]) ifTrue: [
		event at: #by put: target third.
		(accountsLock critical: [ self accounts userNamed: target third ]) ifNotNil: [ :user | event at: #name put: user name ] ].
	"Une saisie : la valeur d'avant et la nouvelle."
	code = 'dossier.champ' | (code = 'objet.champ') ifTrue: [
		(aNote at: #secret ifAbsent: [ false ])
			ifTrue: [ event at: #before put: '••••'; at: #after put: '••••' ]
			ifFalse: [
				event at: #before put: (self auditValue: (aNote at: #before ifAbsent: [ nil ])).
				event at: #after put: (self auditValue: (body at: #value ifAbsent: [ nil ])) ] ].
	^ event
]

{ #category : 'journal' }
AXPLWebServer >> auditNote: aKey put: aValue [
	AXPLAuditNote value ifNotNil: [ :note | note at: aKey put: aValue ]
]

{ #category : 'journal' }
AXPLWebServer >> auditOutcomeOf: aResult [
	"'ok' ou 'refuse', et la raison."
	(aResult isKindOf: ZnResponse) ifTrue: [
		aResult code >= 400 ifTrue: [
			^ 'refuse' -> ([ (NeoJSONReader fromString: aResult contents) at: 'error' ]
				on: Error do: [ :err | 'Refusé (' , aResult code printString , ')' ]) ].
		^ 'ok' -> nil ].
	aResult isDictionary ifTrue: [
		(aResult includesKey: #error) ifTrue: [ ^ 'refuse' -> (aResult at: #error) asString ].
		(aResult at: #saved ifAbsent: [ true ]) = false ifTrue: [
			^ 'refuse' -> 'Des champs sont à corriger : rien n''a été enregistré.' ] ].
	^ 'ok' -> nil
]

{ #category : 'journal' }
AXPLWebServer >> auditTargetOf: aRequest body: aBody [
	"{code de l'action. type d'objet. objet} d'après la route."
	| method segments area id sub |
	method := aRequest method asString asUppercase.
	segments := ((aRequest url pathSegments ifNil: [ #() ])
		select: [ :each | each isString and: [ each notEmpty and: [ each ~= '/' ] ] ]) asArray.
	(segments notEmpty and: [ segments first = 'api' ]) ifFalse: [
		segments isEmpty ifTrue: [ ^ { 'autre'. nil. nil } ].
		^ { 'objet.' , ((self auditDossierCodeOf: segments first body: aBody) allButFirst: 'dossier.' size).
			'objet'. nil } ].
	area := segments at: 2 ifAbsent: [ '' ].
	id := segments at: 3 ifAbsent: [ nil ].
	sub := segments at: 4 ifAbsent: [ nil ].
	area = 'session' ifTrue: [
		^ method = 'DELETE'
			ifTrue: [ { 'deconnexion'. 'session'. nil } ]
			ifFalse: [ { 'connexion'. 'compte'. (aBody at: #login ifAbsent: [ '' ]) asString trimBoth asLowercase } ] ].
	area = 'setup' ifTrue: [ ^ { 'installation'. 'compte'. (aBody at: #login ifAbsent: [ nil ]) } ].
	area = 'me' ifTrue: [
		^ id = 'language'
			ifTrue: [ { 'compte.langue'. 'compte'. nil } ]
			ifFalse: [ { 'compte.mot-de-passe'. 'compte'. nil } ] ].
	area = 'users' ifTrue: [
		id ifNil: [ ^ { 'compte.creer'. 'compte'. (aBody at: #login ifAbsent: [ nil ]) } ].
		^ { sub = 'password' ifTrue: [ 'compte.reinitialiser' ] ifFalse: [ 'compte.modifier' ]. 'compte'. id } ].
	area = 'sessions' ifTrue: [ ^ { 'session.fermer'. 'session'. id } ].
	area = 'settings' ifTrue: [ ^ { 'parametres.modifier'. 'parametres'. nil } ].
	area = 'organisations' ifTrue: [
		id ifNil: [ ^ { 'organisation.creer'. 'organisation'. (aBody at: #name ifAbsent: [ nil ]) } ].
		sub = 'admins' ifTrue: [ ^ { 'organisation.administrateur'. 'organisation'. id } ].
		^ { 'organisation.modifier'. 'organisation'. id } ].
	area = 'backup' ifTrue: [ ^ { 'sauvegarde.restaurer'. 'sauvegarde'. nil } ].
	area = 'portal' ifTrue: [
		^ { id = 'publish'
				ifTrue: [ 'portail.publier' ]
				ifFalse: [ id = 'preview' ifTrue: [ 'portail.apercu' ] ifFalse: [ 'portail.brouillon' ] ].
			'portail'. nil } ].
	area = 'public' ifTrue: [ ^ { 'demande.envoyer'. 'demande'. (aBody at: #kind ifAbsent: [ nil ]) } ].
	area = 'public-site' ifTrue: [
		^ { (Dictionary new at: 'publish' put: 'site.publier'; at: 'preview' put: 'site.apercu'; at: 'images' put: 'site.image'; yourself)
				at: id ifAbsent: [ 'site.brouillon' ].
			'site'. nil } ].
	area = 'requests' ifTrue: [
		^ { (Dictionary new at: 'accept' put: 'demande.accepter'; at: 'refuse' put: 'demande.refuser'; yourself)
				at: sub ifAbsent: [ 'demande.traiter' ].
			'demande'. id } ].
	area = 'assistant' ifTrue: [
		^ { id = 'review' ifTrue: [ 'assistant.verifier' ] ifFalse: [ 'assistant.proposer' ]. 'document'. nil } ].
	area = 'templates' ifTrue: [
		^ id
			ifNil: [ { 'modele.creer'. 'modele'. (aBody at: #title ifAbsent: [ nil ]) } ]
			ifNotNil: [ { 'modele.supprimer'. 'modele'. id } ] ].
	area = 'dossiers' ifTrue: [
		id ifNil: [ ^ { 'dossier.creer'. 'dossier'. (aBody at: #name ifAbsent: [ nil ]) } ].
		method = 'DELETE' ifTrue: [ ^ { 'dossier.supprimer'. 'dossier'. id } ].
		^ { self auditDossierCodeOf: sub body: aBody. 'dossier'. id } ].
	area = 'domains' ifTrue: [
		id ifNil: [ ^ { 'document.creer'. 'document'. nil } ].
		sub = 'versions' ifTrue: [ ^ { 'document.restaurer'. 'document'. id } ].
		sub = 'check' ifTrue: [ ^ { 'document.analyser'. 'document'. id } ].
		sub = 'archive' ifTrue: [
			^ { (aBody at: #archived ifAbsent: [ true ]) = false
					ifTrue: [ 'document.desarchiver' ]
					ifFalse: [ 'document.archiver' ].
				'document'. id } ].
		^ { method = 'DELETE' ifTrue: [ 'document.supprimer' ] ifFalse: [ 'document.modifier' ]. 'document'. id } ].
	area = 'models' ifTrue: [
		^ { sub = 'sector' ifTrue: [ 'document.ranger' ] ifFalse: [ 'document.en-tete' ]. 'document'. id } ].
	area = 'sectors' ifTrue: [
		id ifNil: [ ^ { 'domaine.creer'. 'domaine'. nil } ].
		method = 'DELETE' ifTrue: [ ^ { 'domaine.supprimer'. 'domaine'. id } ].
		sub = 'documents' ifTrue: [ ^ { 'domaine.ajouter'. 'domaine'. id } ].
		sub = 'letterhead' ifTrue: [ ^ { 'domaine.en-tete'. 'domaine'. id } ].
		sub = 'duplicate' ifTrue: [ ^ { 'domaine.dupliquer'. 'domaine'. id } ].
		^ { 'domaine.modifier'. 'domaine'. id } ].
	^ { 'autre'. nil. nil }
]

{ #category : 'journal' }
AXPLWebServer >> auditDossierCodeOf: aSubRoute body: aBody [
	aSubRoute = 'field' ifTrue: [ ^ 'dossier.champ' ].
	aSubRoute = 'save' ifTrue: [ ^ 'dossier.enregistrer' ].
	aSubRoute = 'save-as' ifTrue: [ ^ 'dossier.copier' ].
	aSubRoute = 'reset' ifTrue: [ ^ 'dossier.reinitialiser' ].
	aSubRoute = 'psi' ifTrue: [ ^ 'dossier.psi' ].
	aSubRoute = 'comments' ifTrue: [ ^ 'circuit.commentaire' ].
	aSubRoute = 'assign' ifTrue: [ ^ 'circuit.affecter' ].
	aSubRoute = 'workflow' ifTrue: [ ^ 'circuit.' , (aBody at: #action ifAbsent: [ '?' ]) asString ].
	^ 'dossier.autre'
]

{ #category : 'journal' }
AXPLWebServer >> auditTitleOf: aCode body: aBody [
	(aCode beginsWith: 'circuit.') ifTrue: [
		aCode = 'circuit.commentaire' ifTrue: [ ^ 'Commentaire' ].
		aCode = 'circuit.affecter' ifTrue: [ ^ 'Affectation ou réaffectation' ].
		^ [ (self workflows workflow transitionNamed: (aCode allButFirst: 'circuit.' size)) at: #title ]
			on: Error do: [ :err | 'Circuit' ] ].
	^ self class auditTitles at: aCode ifAbsent: [ aCode ]
]

{ #category : 'journal' }
AXPLWebServer >> auditValue: aValue [
	"Une valeur courte et lisible pour le journal."
	aValue ifNil: [ ^ nil ].
	aValue isString ifTrue: [ ^ aValue truncateTo: 200 ].
	(aValue isKindOf: Boolean) ifTrue: [ ^ aValue ifTrue: [ 'oui' ] ifFalse: [ 'non' ] ].
	aValue isNumber ifTrue: [ ^ aValue printString ].
	aValue isDictionary ifTrue: [ ^ (aValue at: #name ifAbsent: [ aValue at: 'name' ifAbsent: [ 'fichier' ] ]) asString truncateTo: 200 ].
	(aValue isCollection and: [ aValue isString not ]) ifTrue: [
		^ (aValue allSatisfy: [ :each | each isString ])
			ifTrue: [ (', ' join: aValue) truncateTo: 200 ]
			ifFalse: [ aValue size printString , ' ligne(s)' ] ].
	(aValue isKindOf: Date) ifTrue: [ ^ aValue yyyymmdd ].
	(aValue respondsTo: #name) ifTrue: [ ^ ([ aValue name asString ] on: Error do: [ :err | aValue printString ]) truncateTo: 200 ].
	^ aValue printString truncateTo: 200
]

{ #category : 'journal' }
AXPLWebServer class >> auditTitles [
	^ Dictionary newFrom: {
		'connexion' -> 'Connexion'.
		'deconnexion' -> 'Déconnexion'.
		'installation' -> 'Installation d''AXΨL'.
		'compte.mot-de-passe' -> 'Changement de son mot de passe'.
		'compte.creer' -> 'Création d''un compte'.
		'organisation.creer' -> 'Création d''une organisation'.
		'modele.creer' -> 'Enregistrement d''un modèle dans la bibliothèque'.
		'assistant.proposer' -> 'Proposition de l''assistant (non enregistrée)'.
		'portail.brouillon' -> 'Brouillon du portail d''accueil enregistré'.
		'portail.apercu' -> 'Aperçu du portail d''accueil'.
		'portail.publier' -> 'Publication du portail d''accueil'.
		'compte.langue' -> 'Langue de l''interface'.
		'site.brouillon' -> 'Brouillon de la page publique'.
		'site.apercu' -> 'Aperçu de la page publique'.
		'site.publier' -> 'Publication de la page publique'.
		'site.image' -> 'Image de la page publique'.
		'demande.envoyer' -> 'Message ou demande de compte reçu'.
		'demande.accepter' -> 'Demande de compte acceptée'.
		'demande.refuser' -> 'Demande de compte refusée'.
		'demande.traiter' -> 'Message traité'.
		'assistant.verifier' -> 'Vérification de cohérence par l''assistant'.
		'modele.supprimer' -> 'Suppression d''un modèle de la bibliothèque'.
		'organisation.modifier' -> 'Modification d''une organisation'.
		'organisation.administrateur' -> 'Ajout d''un administrateur d''organisation'.
		'compte.modifier' -> 'Modification d''un compte'.
		'compte.reinitialiser' -> 'Réinitialisation d''un mot de passe'.
		'session.fermer' -> 'Fermeture d''une session'.
		'dossier.creer' -> 'Création d''un dossier'.
		'dossier.supprimer' -> 'Suppression d''un dossier'.
		'dossier.champ' -> 'Saisie d''un champ'.
		'dossier.enregistrer' -> 'Enregistrement'.
		'dossier.copier' -> 'Enregistrer sous'.
		'dossier.reinitialiser' -> 'Réinitialisation'.
		'dossier.psi' -> 'Modification Ψ de la structure'.
		'objet.champ' -> 'Saisie d''un champ'.
		'objet.enregistrer' -> 'Vérification'.
		'objet.reinitialiser' -> 'Réinitialisation'.
		'objet.psi' -> 'Modification Ψ de la structure'.
		'document.creer' -> 'Création d''un document'.
		'document.modifier' -> 'Modification d''un document'.
		'document.supprimer' -> 'Suppression d''un document'.
		'document.restaurer' -> 'Restauration d''une version'.
		'document.analyser' -> 'Analyse d''impact d''une modification'.
		'document.archiver' -> 'Archivage d''un document'.
		'document.desarchiver' -> 'Désarchivage d''un document'.
		'document.ranger' -> 'Document rangé dans un domaine'.
		'document.en-tete' -> 'En-tête d''un document'.
		'domaine.creer' -> 'Création d''un domaine'.
		'domaine.modifier' -> 'Modification d''un domaine'.
		'domaine.dupliquer' -> 'Duplication d''un domaine'.
		'domaine.supprimer' -> 'Suppression d''un domaine'.
		'domaine.ajouter' -> 'Ajout d''un document au domaine'.
		'domaine.en-tete' -> 'En-tête d''un domaine'.
		'export' -> 'Export'.
		'parametres.modifier' -> 'Modification des paramètres'.
		'sauvegarde' -> 'Sauvegarde téléchargée'.
		'sauvegarde.restaurer' -> 'Restauration d''une sauvegarde' }
]

{ #category : 'journal' }
AXPLWebServer >> journal [
	"Le journal, à côté des dossiers (<image>/axpl-journal par défaut)."
	^ journal ifNil: [ journal := AXPLJournal on: self dossiersDirectory parent / 'axpl-journal' ]
]

{ #category : 'journal' }
AXPLWebServer >> journal: anAXPLJournal [
	journal := anAXPLJournal
]

{ #category : 'journal' }
AXPLWebServer >> journalFilterOf: aRequest [
	| filter |
	filter := Dictionary new.
	#( #q #by #action #objectType #object #result #from #to #limit ) do: [ :key |
		([ aRequest at: key ifAbsent: [ nil ] ] on: Error do: [ :err | nil ]) ifNotNil: [ :value |
			filter at: key put: value asString ] ].
	^ filter
]

{ #category : 'versions' }
AXPLWebServer >> diffFrom: anOldDefinition to: aNewDefinition [
	"Ce qui change d'une description à l'autre, champ par champ (par
	libellé) : ajoutés, retirés, modifiés (et quelles propriétés)."
	| old new changed |
	old := Dictionary new.
	((anOldDefinition at: #fields ifAbsent: [ #() ]) ifNil: [ #() ]) do: [ :each | old at: (each at: #label) put: each ].
	new := Dictionary new.
	((aNewDefinition at: #fields ifAbsent: [ #() ]) ifNil: [ #() ]) do: [ :each | new at: (each at: #label) put: each ].
	changed := OrderedCollection new.
	((aNewDefinition at: #fields ifAbsent: [ #() ]) ifNil: [ #() ]) do: [ :field |
		old at: (field at: #label) ifPresent: [ :before |
			| keys |
			keys := ((before keys asSet addAll: field keys; yourself) reject: [ :key |
				(before at: key ifAbsent: [ nil ]) = (field at: key ifAbsent: [ nil ]) ]) asSortedCollection asArray.
			keys ifNotEmpty: [
				changed add: (Dictionary new
					at: #label put: (field at: #label);
					at: #properties put: (keys collect: [ :each | each asString ]);
					yourself) ] ] ].
	^ Dictionary new
		at: #title put: ((anOldDefinition at: #title ifAbsent: [ nil ]) = (aNewDefinition at: #title ifAbsent: [ nil ])
			ifTrue: [ nil ]
			ifFalse: [ Dictionary new at: #before put: (anOldDefinition at: #title ifAbsent: [ nil ]); at: #after put: (aNewDefinition at: #title ifAbsent: [ nil ]); yourself ]);
		at: #added put: ((((aNewDefinition at: #fields ifAbsent: [ #() ]) ifNil: [ #() ])
			reject: [ :each | old includesKey: (each at: #label) ]) asArray
			collect: [ :each | each at: #label ]);
		at: #removed put: ((((anOldDefinition at: #fields ifAbsent: [ #() ]) ifNil: [ #() ])
			reject: [ :each | new includesKey: (each at: #label) ]) asArray
			collect: [ :each | each at: #label ]);
		at: #changed put: changed asArray;
		yourself
]

{ #category : 'versions' }
AXPLWebServer >> restoreVersion: aNumber of: anId [
	"Remet en place la description d'une version. La description actuelle
	devient à son tour une version : rien ne se perd. Les dossiers gardent
	leurs valeurs, chacune retrouvant son champ par son identifiant."
	| version result |
	version := self version: aNumber of: anId.
	(version isKindOf: ZnResponse) ifTrue: [ ^ version ].
	"EX-08-02 : une version altérée n'est plus utilisée."
	(version at: #intact) ifFalse: [
		^ self
			errorResponse: 'La version ' , aNumber asString , ' a été modifiée depuis sa publication (son empreinte SHA-256 ne correspond plus) : elle ne peut pas être restaurée.'
			status: 409 ].
	"EX-07-09 : restaurer publie une nouvelle version, identique à l'ancienne."
	result := self
		updateDomain: anId
		with: ((version at: #definition) copy
			at: #note put: 'Restauration de la version ' , aNumber asString , '.';
			yourself)
		restoring: true.
	^ result isDictionary
		ifTrue: [ result at: #restored put: (version at: #number); yourself ]
		ifFalse: [ result ]
]

{ #category : 'versions' }
AXPLWebServer >> saveVersionOf: anAXPLDomain [
	"La description actuelle, sous son numéro de version (EX-08-01), avec
	qui l'a remplacée et quand. Elle garde sa publication et son empreinte
	(EX-08-02) : le fichier n'est plus jamais réécrit."
	| directory number by |
	directory := self versionsDirectoryOf: anAXPLDomain id.
	directory ensureCreateDirectory.
	anAXPLDomain version ifNil: [
		self publish: anAXPLDomain as: (self nextVersionNumberOf: anAXPLDomain id) at: nil by: nil note: nil ].
	number := anAXPLDomain version.
	(directory / (number printString , '.ston')) exists ifTrue: [
		number := self nextVersionNumberOf: anAXPLDomain id ].
	by := AXPLCurrentUser value.
	(directory / (number printString , '.ston')) writeStreamDo: [ :stream |
		stream nextPutAll: (STON toStringPretty: (Dictionary new
			at: #number put: number;
			at: #replacedAt put: DateAndTime now printString;
			at: #replacedBy put: (by ifNotNil: [ :user | user login ]);
			at: #replacedByName put: (by ifNotNil: [ :user | user name ]);
			at: #definition put: anAXPLDomain asDictionary;
			yourself)) ]
]

{ #category : 'versions' }
AXPLWebServer >> version: aNumber of: anId [
	| file data |
	(self domains includesKey: anId) ifFalse: [
		^ self errorResponse: 'Document introuvable : ' , anId status: 404 ].
	(aNumber asString allSatisfy: [ :each | each isDigit ]) ifFalse: [
		^ self errorResponse: 'Version introuvable : ' , aNumber asString status: 404 ].
	file := (self versionsDirectoryOf: anId) / (aNumber asString , '.ston').
	file exists ifFalse: [ ^ self errorResponse: 'Version introuvable : ' , aNumber asString status: 404 ].
	data := STON fromString: file contents.
	^ data
		at: #diff put: (self diffFrom: (data at: #definition) to: (self domains at: anId) asDictionary);
		at: #intact put: (self isIntactVersion: data);
		yourself
]

{ #category : 'versions' }
AXPLWebServer >> isIntactVersion: aVersionDictionary [
	"EX-08-02 : vrai si la version gardée est bien celle qui a été
	publiée : son contenu correspond à son empreinte SHA-256, et son
	numéro à celui de son fichier."
	^ [ | domain |
		domain := AXPLDomain fromDictionary: (aVersionDictionary at: #definition).
		domain publication notNil
			and: [ domain version = (aVersionDictionary at: #number)
			and: [ domain isIntact ] ] ] on: Error do: [ false ]
]

{ #category : 'versions' }
AXPLWebServer >> nextVersionNumberOf: anId [
	"EX-08-01 : un entier croissant propre au document, sans trou ni
	doublon : le suivant de la version actuelle et des versions gardées."
	| last |
	last := ((self versionFilesOf: anId) collect: [ :each | each basenameWithoutExtension asInteger ])
		inject: 0 into: [ :max :each | max max: each ].
	(self domains at: anId ifAbsent: [ nil ]) ifNotNil: [ :current |
		current version ifNotNil: [ :number | last := last max: number ] ].
	^ last + 1
]

{ #category : 'versions' }
AXPLWebServer >> publish: anAXPLDomain as: aNumber note: aNoteOrNil [
	"Scelle la description comme version aNumber, publiée maintenant par
	la personne connectée (EX-08-01, EX-08-02)."
	| by |
	by := AXPLCurrentUser value.
	self
		publish: anAXPLDomain
		as: aNumber
		at: DateAndTime now printString
		by: by
		note: aNoteOrNil
]

{ #category : 'versions' }
AXPLWebServer >> publish: anAXPLDomain as: aNumber at: aTimestampOrNil by: anAXPLUserOrNil note: aNoteOrNil [
	anAXPLDomain
		publish: aNumber
		at: aTimestampOrNil
		by: (anAXPLUserOrNil ifNotNil: [ :user | user login ])
		name: (anAXPLUserOrNil ifNotNil: [ :user | user name ])
		note: aNoteOrNil
]

{ #category : 'versions' }
AXPLWebServer >> sealVersionsOf: anAXPLDomain [
	"Un document d'avant EX-08 : ses versions gardées reçoivent, une
	seule fois, leur numéro et leur empreinte (date de publication
	inconnue), puis sa description actuelle le numéro suivant."
	(self versionFilesOf: anAXPLDomain id) do: [ :file |
		[ | data definition |
		  data := STON fromString: file contents.
		  definition := data at: #definition.
		  (definition at: #publication ifAbsent: [ nil ]) ifNil: [
			| old |
			old := AXPLDomain fromDictionary: definition.
			old publish: (data at: #number) at: nil by: nil name: nil note: nil.
			data at: #definition put: old asDictionary.
			file ensureDelete.
			file writeStreamDo: [ :stream | stream nextPutAll: (STON toStringPretty: data) ] ] ]
			on: Error
			do: [ :err | nil ] ].
	anAXPLDomain version ifNil: [
		anAXPLDomain
			publish: (((self versionFilesOf: anAXPLDomain id) collect: [ :each | each basenameWithoutExtension asInteger ])
				inject: 0 into: [ :max :each | max max: each ]) + 1
			at: nil
			by: nil
			name: nil
			note: nil.
		anAXPLDomain saveTo: (self fileForDomain: anAXPLDomain id) ]
]

{ #category : 'versions' }
AXPLWebServer >> versionFilesOf: anId [
	| directory |
	directory := self versionsDirectoryOf: anId.
	directory exists ifFalse: [ ^ #() ].
	^ directory files select: [ :each |
		each extension = 'ston' and: [ each basenameWithoutExtension allSatisfy: [ :c | c isDigit ] ] ]
]

{ #category : 'versions' }
AXPLWebServer >> versionsDirectoryOf: anId [
	"Les versions d'un document : <axpl-domaines>/versions/<id>/<n>.ston
	(la liste des documents ne lit que les fichiers du dossier)."
	^ (self fileForDomain: anId) parent / 'versions' / anId
]

{ #category : 'versions' }
AXPLWebServer >> versionsJsonOf: anId [
	"Les versions, de la plus récente à la plus ancienne, chacune avec ce
	qui a changé depuis jusqu'à la description actuelle."
	| current |
	(self domains includesKey: anId) ifFalse: [
		^ self errorResponse: 'Document introuvable : ' , anId status: 404 ].
	(self canSeeModel: anId) ifFalse: [
		^ self errorResponse: 'Ce document appartient à un domaine qui ne vous est pas ouvert.' status: 403 ].
	current := (self domains at: anId) asDictionary.
	^ Dictionary new
		at: #id put: anId;
		at: #title put: (current at: #title);
		at: #fields put: (current at: #fields) size;
		"EX-08-01, 08-02 : la version actuelle, sa publication, son intégrité."
		at: #version put: (self domains at: anId) version;
		at: #publication put: (current at: #publication);
		at: #intact put: (self domains at: anId) isIntact;
		at: #versions put: (((self versionFilesOf: anId) collect: [ :file |
			| data definition |
			data := STON fromString: file contents.
			definition := data at: #definition.
			Dictionary new
				at: #number put: (data at: #number);
				at: #publication put: (definition at: #publication ifAbsent: [ nil ]);
				at: #intact put: (self isIntactVersion: data);
				at: #replacedAt put: (data at: #replacedAt ifAbsent: [ nil ]);
				at: #replacedBy put: (data at: #replacedBy ifAbsent: [ nil ]);
				at: #replacedByName put: (data at: #replacedByName ifAbsent: [ nil ]);
				at: #title put: (definition at: #title ifAbsent: [ '' ]);
				at: #fields put: ((definition at: #fields ifAbsent: [ #() ]) ifNil: [ #() ]) size;
				at: #diff put: (self diffFrom: definition to: current);
				yourself ])
			asSortedCollection: [ :a :b | (a at: #number) >= (b at: #number) ]) asArray;
		yourself
]

{ #category : 'search' }
AXPLWebServer >> csvCell: aValue [
	"Une cellule CSV (séparateur ;) : entre guillemets si besoin, et jamais
	une formule (une valeur qui commence par = + - @ est précédée d'une
	apostrophe, contre l'injection de formules dans un tableur)."
	| text |
	text := aValue ifNil: [ '' ] ifNotNil: [ :value | value isString ifTrue: [ value ] ifFalse: [ value printString ] ].
	(text notEmpty and: [ '=+-@' includes: text first ]) ifTrue: [ text := '''' , text ].
	^ (text includesAny: ';"' , String cr , String lf)
		ifTrue: [ '"' , (text copyReplaceAll: '"' with: '""') , '"' ]
		ifFalse: [ text ]
]

{ #category : 'search' }
AXPLWebServer >> csvValue: aValue [
	aValue ifNil: [ ^ '' ].
	aValue isString ifTrue: [ ^ aValue ].
	(aValue isKindOf: Boolean) ifTrue: [ ^ aValue ifTrue: [ 'oui' ] ifFalse: [ 'non' ] ].
	aValue isNumber ifTrue: [ ^ aValue printString ].
	(aValue isKindOf: Date) ifTrue: [ ^ aValue yyyymmdd ].
	^ (self auditValue: aValue) ifNil: [ '' ]
]

{ #category : 'search' }
AXPLWebServer >> dashboardJson [
	"Le tableau de bord de la personne connectée : ce qu'elle peut voir,
	compté par statut et par document ; à valider (si elle valide) ;
	ses dossiers rejetés ; les derniers modifiés ; l'activité récente
	(administrateur)."
	| user rows counts byModel mine canValidate |
	user := AXPLCurrentUser value.
	rows := self searchRows: Dictionary new.
	counts := self workflows workflow states collect: [ :state |
		Dictionary new
			at: #status put: (state at: #id);
			at: #title put: (state at: #title);
			at: #count put: (rows count: [ :each | (each at: #status ifAbsent: [ nil ]) = (state at: #id) ]);
			yourself ].
	byModel := Dictionary new.
	rows do: [ :each |
		| entry |
		entry := byModel at: (each at: #model ifAbsent: [ '?' ]) ifAbsentPut: [
			Dictionary new
				at: #model put: (each at: #model ifAbsent: [ '?' ]);
				at: #title put: (each at: #modelTitle ifAbsent: [ each at: #model ifAbsent: [ '?' ] ]);
				at: #count put: 0;
				yourself ].
		entry at: #count put: (entry at: #count) + 1 ].
	mine := [ :each |
		user isNil or: [ (each at: #createdBy ifAbsent: [ nil ]) = user login
			or: [ (self workflows flowOf: (each at: #id)) submittedBy = user login ] ] ].
	canValidate := user isNil or: [ user can: 'validation' ].
	^ Dictionary new
		at: #total put: rows size;
		at: #unsaved put: (rows count: [ :each | each at: #unsaved ifAbsent: [ false ] ]);
		at: #byStatus put: counts asArray;
		at: #byModel put: (byModel values asSortedCollection: [ :a :b | (a at: #count) >= (b at: #count) ]) asArray;
		at: #canValidate put: canValidate;
		at: #toValidate put: (canValidate
			ifTrue: [ self first: 10 of: (rows select: [ :each | #( 'soumis' 'en-validation' ) includes: (each at: #status ifAbsent: [ nil ]) ]) ]
			ifFalse: [ #() ]);
		"EX-10-01 : rejetés, ou à corriger à la demande du responsable."
		at: #rejected put: (self first: 10 of: (rows select: [ :each | (#( 'rejete' 'en-correction' ) includes: (each at: #status ifAbsent: [ nil ])) and: [ mine value: each ] ]));
		at: #recent put: (self first: 8 of: rows);
		at: #activity put: ((user isNil or: [ user can: 'administration' ])
			ifTrue: [ self journal query: (Dictionary new at: #limit put: '8'; yourself) ]
			ifFalse: [ #() ]);
		yourself
]

{ #category : 'search' }
AXPLWebServer >> exportCsv: aFilter [
	"Les dossiers trouvés, en CSV (UTF-8 avec BOM, séparateur ; : s'ouvre
	tel quel dans un tableur en français). Avec un seul document choisi
	(model), une colonne par champ. L'export est noté au journal."
	| rows labels header stream user model response |
	rows := self searchRows: aFilter.
	model := aFilter at: #model ifAbsent: [ nil ].
	labels := model
		ifNil: [ #() ]
		ifNotNil: [ ((self fieldsOfModel: model) reject: [ :each | each isKindOf: SRPasswordDescription ])
			collect: [ :each | each label ] ].
	header := #( 'Dossier' 'Document' 'Statut' 'Créé par' 'Modifié le' 'Modifié par' ) , labels asArray.
	stream := WriteStream on: String new.
	stream nextPut: (Character value: 16rFEFF).
	stream nextPutAll: (';' join: (header collect: [ :each | self csvCell: each ])); nextPutAll: String crlf.
	rows do: [ :row |
		| values dossier |
		values := OrderedCollection new.
		values
			add: (row at: #id);
			add: (row at: #modelTitle ifAbsent: [ '' ]);
			add: (row at: #statusTitle ifAbsent: [ '' ]);
			add: (row at: #createdByName ifAbsent: [ row at: #createdBy ifAbsent: [ '' ] ]);
			add: (self frenchStamp: (row at: #updated ifAbsent: [ nil ]));
			add: (row at: #changedByName ifAbsent: [ row at: #changedBy ifAbsent: [ '' ] ]).
		labels ifNotEmpty: [
			dossier := [ self dossierNamed: (row at: #id) ] on: Error do: [ :err | nil ].
			labels do: [ :label |
				values add: (dossier
					ifNil: [ '' ]
					ifNotNil: [ :d |
						(d metaContainer children detect: [ :each | each label = label ] ifNone: [ nil ])
							ifNil: [ '' ]
							ifNotNil: [ :desc | self csvValue: (desc read: d targetObject) ] ]) ] ].
		stream nextPutAll: (';' join: (values collect: [ :each | self csvCell: each ])); nextPutAll: String crlf ].
	user := AXPLCurrentUser value.
	[ self journal record: (Dictionary new
		at: #action put: 'export';
		at: #actionTitle put: 'Export CSV';
		at: #objectType put: 'dossiers';
		at: #object put: model;
		at: #detail put: rows size printString , ' dossier(s)' , ((self auditDetailOf: aFilter) ifNil: [ '' ] ifNotNil: [ :d | ' ; ' , d ]);
		at: #by put: (user ifNotNil: [ :u | u login ]);
		at: #name put: (user ifNotNil: [ :u | u name ]);
		at: #result put: 'ok';
		yourself) ] on: Error do: [ :err | nil ].
	response := ZnResponse ok: (ZnEntity with: stream contents type: (ZnMimeType fromString: 'text/csv;charset=utf-8')).
	response headers at: 'Content-Disposition' put: 'attachment; filename="axpl-dossiers.csv"'.
	^ response
]

{ #category : 'search' }
AXPLWebServer >> tableJsonOf: aModelName [
	"Les dossiers d'un document, vus en tableau ou en colonnes par statut :
	les lignes de la recherche, avec la valeur en texte de ses six premiers
	champs (jamais un mot de passe), et les statuts du circuit."
	| descriptions columns rows |
	descriptions := [ ((self fieldsOfModel: aModelName) reject: [ :each | each isKindOf: SRPasswordDescription ]) asArray ]
		on: Error do: [ :err | #() ].
	columns := descriptions first: (6 min: descriptions size).
	rows := self first: 500 of: (self searchRows: (Dictionary new at: #model put: aModelName asString; yourself)).
	rows do: [ :row |
		| dossier values |
		values := Dictionary new.
		dossier := [ self dossierNamed: (row at: #id) ] on: Error do: [ :err | nil ].
		dossier ifNotNil: [ :d |
			columns do: [ :column |
				(d metaContainer children detect: [ :each | each label = column label ] ifNone: [ nil ]) ifNotNil: [ :desc |
					values at: column label put: ([ self csvValue: (desc read: d targetObject) ] on: Error do: [ :err | '' ]) ] ] ].
		row at: #values put: values ].
	^ Dictionary new
		at: #model put: aModelName asString;
		at: #columns put: (columns collect: [ :each | each label ]) asArray;
		"Le type de chaque colonne (comme sur le web) : la page formate les
		nombres et les montants, jamais un identifiant (NIF, numéro)."
		at: #kinds put: (columns collect: [ :each | AXPLDomain typeOf: each ]) asArray;
		at: #states put: (self workflows workflow states collect: [ :state |
			Dictionary new
				at: #status put: (state at: #id);
				at: #title put: (state at: #title);
				yourself ]) asArray;
		at: #total put: rows size;
		at: #dossiers put: rows asArray;
		yourself
]

{ #category : 'search' }
AXPLWebServer >> frenchStamp: anIsoStringOrNil [
	"'2026-12-06T09:05:00+01:00' -> '06/12/2026 09:05'."
	| text |
	anIsoStringOrNil ifNil: [ ^ '' ].
	text := anIsoStringOrNil asString.
	text size < 16 ifTrue: [ ^ text ].
	^ (text copyFrom: 9 to: 10) , '/' , (text copyFrom: 6 to: 7) , '/' , (text copyFrom: 1 to: 4) , ' ' , (text copyFrom: 12 to: 16)
]

{ #category : 'search' }
AXPLWebServer >> row: aRow matches: aLowercaseText [
	"Le nom du dossier, son document, ou la valeur d'un de ses champs
	(jamais un mot de passe)."
	| dossier |
	(((aRow at: #id) asLowercase includesSubstring: aLowercaseText)
		or: [ ((aRow at: #modelTitle ifAbsent: [ '' ]) ifNil: [ '' ]) asLowercase includesSubstring: aLowercaseText ])
		ifTrue: [ ^ true ].
	dossier := [ self dossierNamed: (aRow at: #id) ] on: Error do: [ :err | nil ].
	dossier ifNil: [ ^ false ].
	^ dossier metaContainer children anySatisfy: [ :desc |
		(desc isKindOf: SRPasswordDescription) not and: [
			(self csvValue: ([ desc read: dossier targetObject ] on: Error do: [ :err | nil ])) asString asLowercase
				includesSubstring: aLowercaseText ] ]
]

{ #category : 'search' }
AXPLWebServer >> searchFilterOf: aRequest [
	| filter |
	filter := Dictionary new.
	#( #q #model #status #sector #by #from #to #sort ) do: [ :key |
		([ aRequest at: key ifAbsent: [ nil ] ] on: Error do: [ :err | nil ]) ifNotNil: [ :value |
			value asString trimBoth ifNotEmpty: [ :text | filter at: key put: text ] ] ].
	^ filter
]

{ #category : 'search' }
AXPLWebServer >> searchJson: aFilter [
	| rows |
	rows := self searchRows: aFilter.
	^ Dictionary new
		at: #total put: rows size;
		at: #dossiers put: (self first: 500 of: rows);
		yourself
]

{ #category : 'search' }
AXPLWebServer >> searchRows: aFilter [
	"Les dossiers visibles, avec leur statut, qui les a créés et qui les a
	modifiés en dernier (d'après le journal), filtrés et triés.
	Filtres : q (nom, document ou valeur d'un champ), model, status,
	sector, by (créé ou modifié par), from et to (date de dernière
	modification, AAAA-MM-JJ) ; sort : updated (défaut), id, status, model."
	| created changed rows q sort |
	created := Dictionary new.
	changed := Dictionary new.
	self journal snapshot do: [ :event |
		((event at: #objectType ifAbsent: [ nil ]) = 'dossier' and: [ (event at: #result ifAbsent: [ nil ]) = 'ok' ]) ifTrue: [
			(event at: #object ifAbsent: [ nil ]) ifNotNil: [ :id |
				(event at: #action ifAbsent: [ nil ]) = 'dossier.creer' ifTrue: [ created at: id put: event ].
				changed at: id put: event ] ] ].
	rows := self dossiersJson collect: [ :info |
		| row file |
		row := info copy.
		(created at: (info at: #id) ifAbsent: [ nil ]) ifNotNil: [ :event |
			row
				at: #createdBy put: (event at: #by ifAbsent: [ nil ]);
				at: #createdByName put: (event at: #name ifAbsent: [ nil ]) ].
		(changed at: (info at: #id) ifAbsent: [ nil ]) ifNotNil: [ :event |
			row
				at: #changedBy put: (event at: #by ifAbsent: [ nil ]);
				at: #changedByName put: (event at: #name ifAbsent: [ nil ]);
				at: #updated put: (event at: #at) ].
		(row includesKey: #updated) ifFalse: [
			file := [ self fileForDossier: (info at: #id) ] on: Error do: [ :err | nil ].
			(file notNil and: [ file exists ]) ifTrue: [ row at: #updated put: file modificationTime printString ] ].
		row ].
	q := (aFilter at: #q ifAbsent: [ nil ]) ifNotNil: [ :text | text asLowercase ].
	rows := rows select: [ :row |
		| keep day |
		keep := true.
		day := ((row at: #updated ifAbsent: [ nil ]) ifNil: [ '' ]) asString.
		day := day first: (10 min: day size).
		#( #model #status #sector ) do: [ :key |
			(aFilter at: key ifAbsent: [ nil ]) ifNotNil: [ :wanted |
				(row at: key ifAbsent: [ nil ]) = wanted ifFalse: [ keep := false ] ] ].
		(aFilter at: #by ifAbsent: [ nil ]) ifNotNil: [ :by |
			((row at: #createdBy ifAbsent: [ nil ]) = by or: [ (row at: #changedBy ifAbsent: [ nil ]) = by ])
				ifFalse: [ keep := false ] ].
		(aFilter at: #from ifAbsent: [ nil ]) ifNotNil: [ :from | day < from ifTrue: [ keep := false ] ].
		(aFilter at: #to ifAbsent: [ nil ]) ifNotNil: [ :to | (day isEmpty or: [ day > to ]) ifTrue: [ keep := false ] ].
		(keep and: [ q notNil ]) ifTrue: [ keep := self row: row matches: q ].
		keep ].
	sort := aFilter at: #sort ifAbsent: [ 'updated' ].
	^ (rows asSortedCollection: [ :a :b | self sortRow: a before: b by: sort ]) asArray
]

{ #category : 'search' }
AXPLWebServer >> sortRow: aRow before: anotherRow by: aSortKey [
	| key |
	aSortKey = 'id' ifTrue: [ ^ (aRow at: #id) <= (anotherRow at: #id) ].
	(#( 'status' 'model' ) includes: aSortKey) ifTrue: [
		key := aSortKey asSymbol.
		^ ((aRow at: key ifAbsent: [ nil ]) ifNil: [ '' ]) asString <= ((anotherRow at: key ifAbsent: [ nil ]) ifNil: [ '' ]) asString ].
	"Par défaut : le plus récemment modifié d'abord."
	^ ((aRow at: #updated ifAbsent: [ nil ]) ifNil: [ '' ]) asString >= ((anotherRow at: #updated ifAbsent: [ nil ]) ifNil: [ '' ]) asString
]

{ #category : 'search' }
AXPLWebServer >> first: aCount of: aCollection [
	"Au plus aCount éléments, en tableau."
	^ (aCollection asArray first: (aCount min: aCollection size))
]

{ #category : 'settings' }
AXPLWebServer >> settings [
	"M14 : les paramètres de l'organisation, à côté des dossiers
	(<image>/axpl-parametres.ston). Les lire applique la devise par défaut."
	^ settings ifNil: [
		settings := AXPLSettings on: self dossiersDirectory parent / 'axpl-parametres.ston'.
		[ settings apply ] on: Error do: [ :err | nil ].
		settings ]
]

{ #category : 'settings' }
AXPLWebServer >> updateSettings: aDictionary [
	| json |
	aDictionary isDictionary ifFalse: [ Error signal: 'Paramètres attendus.' ].
	json := self settings update: aDictionary.
	"M01 : le nom d'une organisation suit celui de ses paramètres."
	((json at: #organisation) notEmpty and: [ organisation notNil ]) ifTrue: [
		(self organisations at: organisation ifAbsent: [ nil ]) ifNotNil: [ :org |
			org update: (Dictionary new at: #name put: (json at: #organisation); yourself).
			self saveOrganisations ] ].
	^ json
]

{ #category : 'backup' }
AXPLWebServer >> backupRoots [
	"Ce que contient une sauvegarde : les dossiers (avec leurs statuts) et
	les documents décrits sur le web (avec leurs versions, en-têtes,
	domaines et compteurs). Ni les comptes (mots de passe) ni le journal
	(il ne s'écrit que par ajout) : une restauration n'y touche pas."
	^ {
		'dossiers' -> self dossiersDirectory.
		'documents' -> self domainsDirectory }
]

{ #category : 'backup' }
AXPLWebServer >> backupFilesOf: aDirectory [
	"Les fichiers d'un répertoire, avec leur chemin relatif (séparé par /)."
	| prefix |
	aDirectory exists ifFalse: [ ^ #() ].
	prefix := aDirectory fullName size + 1.
	^ ((aDirectory allFiles reject: [ :each | each basename endsWith: '.tmp' ])
		collect: [ :each | ((each fullName allButFirst: prefix) copyReplaceAll: '\' with: '/') -> each ]) asArray
]

{ #category : 'backup' }
AXPLWebServer >> backupJson [
	"Une sauvegarde complète en un seul fichier JSON : chaque fichier, son
	chemin et son contenu en base64."
	| files |
	files := Dictionary new.
	self backupRoots do: [ :root |
		(self backupFilesOf: root value) do: [ :each |
			files
				at: root key , '/' , each key
				put: (each value binaryReadStreamDo: [ :stream | stream upToEnd ]) base64Encoded ] ].
	self settings file exists ifTrue: [
		files at: 'parametres.ston' put: (self settings file binaryReadStreamDo: [ :stream | stream upToEnd ]) base64Encoded ].
	^ Dictionary new
		at: #format put: 'axpl-sauvegarde';
		at: #version put: 1;
		at: #createdAt put: DateAndTime now printString;
		at: #organisation put: ((self settings at: #organisation) ifNil: [ '' ]);
		at: #files put: files;
		yourself
]

{ #category : 'backup' }
AXPLWebServer >> backupResponse [
	"Le fichier à télécharger ; noté au journal."
	| json response user |
	json := self backupJson.
	user := AXPLCurrentUser value.
	[ self journal record: (Dictionary new
		at: #action put: 'sauvegarde';
		at: #actionTitle put: (self class auditTitles at: 'sauvegarde');
		at: #objectType put: 'sauvegarde';
		at: #detail put: (json at: #files) size printString , ' fichier(s)';
		at: #by put: (user ifNotNil: [ :u | u login ]);
		at: #name put: (user ifNotNil: [ :u | u name ]);
		at: #result put: 'ok';
		yourself) ] on: Error do: [ :err | nil ].
	response := ZnResponse ok: (ZnEntity with: (NeoJSONWriter toString: json) type: ZnMimeType applicationJson).
	response headers
		at: 'Content-Disposition'
		put: 'attachment; filename="axpl-sauvegarde-' , Date today yyyymmdd , '.json"'.
	^ response
]

{ #category : 'backup' }
AXPLWebServer >> backupTargetOf: aPath [
	"Le fichier où remettre une entrée de la sauvegarde ; jamais en dehors
	des répertoires sauvegardés."
	| parts root |
	aPath = 'parametres.ston' ifTrue: [ ^ self settings file ].
	parts := (aPath substrings: '/') asArray.
	((aPath beginsWith: '/') or: [ parts size < 2 or: [
		parts anySatisfy: [ :each | each = '..' or: [ each = '.' or: [ each includesAny: '\:' ] ] ] ] ])
		ifTrue: [ Error signal: 'Chemin refusé dans la sauvegarde : « ' , aPath , ' ».' ].
	root := self backupRoots
		detect: [ :each | each key = parts first ]
		ifNone: [ Error signal: 'Chemin refusé dans la sauvegarde : « ' , aPath , ' ».' ].
	^ parts allButFirst inject: root value into: [ :directory :each | directory / each ]
]

{ #category : 'backup' }
AXPLWebServer >> restoreBackup: aDictionary [
	"Remplace les dossiers, les documents et les paramètres par ceux de la
	sauvegarde. Tout est vérifié avant de toucher à quoi que ce soit, et
	l'état actuel est d'abord gardé dans <image>/axpl-sauvegardes."
	| files plan kept |
	(aDictionary isDictionary and: [ (aDictionary at: #format ifAbsent: [ nil ]) = 'axpl-sauvegarde' ])
		ifFalse: [ Error signal: 'Ce fichier n''est pas une sauvegarde AXΨL.' ].
	files := aDictionary at: #files ifAbsent: [ nil ].
	(files isDictionary and: [ files notEmpty ])
		ifFalse: [ Error signal: 'Cette sauvegarde est vide ou abîmée.' ].
	plan := files associations collect: [ :each |
		each value isString ifFalse: [ Error signal: 'Cette sauvegarde est abîmée.' ].
		(self backupTargetOf: each key asString) -> ([ each value base64Decoded ]
			on: Error do: [ :err | Error signal: 'Cette sauvegarde est abîmée.' ]) ].
	kept := self keepCurrentBackup.
	self backupRoots do: [ :root | root value ensureDeleteAll ].
	self settings file ensureDelete.
	plan do: [ :each |
		each key parent ensureCreateDirectory.
		each key ensureDelete.
		each key binaryWriteStreamDo: [ :stream | stream nextPutAll: each value ] ].
	"Tout se relit des fichiers."
	dossiers := Dictionary new.
	unsaved := Set new.
	domains := nil.
	sectors := nil.
	workflows := nil.
	settings := nil.
	self settings.
	^ Dictionary new
		at: #restored put: plan size;
		at: #kept put: kept;
		at: #settings put: self settings asJson;
		yourself
]

{ #category : 'backup' }
AXPLWebServer >> keepCurrentBackup [
	"L'état actuel, gardé avant une restauration ; rend le nom du fichier."
	| directory name |
	directory := self dossiersDirectory parent / 'axpl-sauvegardes'.
	directory ensureCreateDirectory.
	name := 'avant-restauration-' , (DateAndTime now printString first: 19) , '.json'.
	name := name copyReplaceAll: ':' with: '-'.
	(directory / name) ensureDelete.
	(directory / name) writeStreamDo: [ :stream | stream nextPutAll: (NeoJSONWriter toString: self backupJson) ].
	^ name
]

{ #category : 'backup' }
AXPLWebServer >> sizeOf: aDirectory [
	aDirectory exists ifFalse: [ ^ 0 ].
	^ aDirectory allFiles inject: 0 into: [ :sum :each | sum + each size ]
]

{ #category : 'backup' }
AXPLWebServer >> statusJson [
	"M14 : l'état du serveur, pour l'administrateur."
	| last |
	last := (self journal query: (Dictionary new at: #action put: 'sauvegarde'; at: #limit put: '50'; yourself))
		detect: [ :each | (each at: #action) = 'sauvegarde' ] ifNone: [ nil ].
	^ Dictionary new
		at: #pharo put: SystemVersion current version;
		at: #startedAt put: (startedAt ifNotNil: [ :t | t printString ]);
		at: #now put: DateAndTime now printString;
		at: #port put: port;
		at: #dossiers put: (self dossiersDirectory exists
			ifTrue: [ (self dossiersDirectory files select: [ :each | each extension = 'ston' ]) size ]
			ifFalse: [ 0 ]);
		at: #unsaved put: unsaved size;
		at: #documents put: self domains size;
		at: #accounts put: (accountsLock critical: [ (self accounts usersIn: self currentOrganisationId) size ]);
		at: #journal put: self journal size;
		at: #lastBackup put: (last ifNotNil: [ :e | e at: #at ]);
		at: #storage put: {
			Dictionary new at: #title put: 'Dossiers'; at: #path put: self dossiersDirectory fullName; at: #bytes put: (self sizeOf: self dossiersDirectory); yourself.
			Dictionary new at: #title put: 'Documents'; at: #path put: self domainsDirectory fullName; at: #bytes put: (self sizeOf: self domainsDirectory); yourself.
			Dictionary new at: #title put: 'Journal'; at: #path put: self journal directory fullName; at: #bytes put: (self sizeOf: self journal directory); yourself };
		yourself
]

{ #category : 'sectors' }
AXPLWebServer >> updateSector: anId with: aDictionary [
	"M02 : titre, description, catégorie, état (actif, inactif, archive)."
	aDictionary isDictionary ifFalse: [ Error signal: 'Domaine attendu.' ].
	self save: ((self sectorNamed: anId) update: aDictionary; yourself).
	^ self ok
]

{ #category : 'sectors' }
AXPLWebServer >> sectorCategoriesJson [
	^ Dictionary new
		at: #categories put: (AXPLSector categories collect: [ :each |
			Dictionary new at: #id put: each first; at: #title put: each second; yourself ]) asArray;
		at: #states put: (AXPLSector states collect: [ :each |
			Dictionary new at: #id put: each first; at: #title put: each second; yourself ]) asArray;
		yourself
]

{ #category : 'sectors' }
AXPLWebServer >> duplicateSector: anId title: aTitleOrNil [
	"M02 : un nouveau domaine, actif, avec une copie modifiable de chacun
	de ses documents (les liens entre eux suivent les copies) et de son
	en-tête. Les dossiers ne sont pas copiés."
	| source title created copy mapping |
	source := self sectorNamed: anId.
	title := (aTitleOrNil ifNil: [ '' ]) asString trimBoth.
	title isEmpty ifTrue: [ title := source title , ' (copie)' ].
	created := self createSector: title.
	copy := self sectorNamed: (created at: #id).
	copy update: (Dictionary new
		at: #description put: source description;
		at: #category put: source category;
		at: #state put: 'actif';
		yourself).
	self save: copy.
	mapping := Dictionary new.
	source documents do: [ :name |
		(self modelExists: name) ifTrue: [
			| definition |
			definition := (self definitionOf: name) copy.
			#( #kind #sector #id #model ) do: [ :key | definition removeKey: key ifAbsent: [ nil ] ].
			mapping at: name put: ((self createDomain: definition) at: #id).
			(self fileForLetterhead: name) exists ifTrue: [
				(self fileForLetterhead: name) copyTo: (self fileForLetterhead: (mapping at: name)) ] ] ].
	"Les liens entre documents du domaine suivent les copies."
	mapping valuesDo: [ :newId |
		| definition changed |
		definition := (self domains at: newId) asDictionary.
		changed := false.
		((definition at: #fields ifAbsent: [ #() ]) ifNil: [ #() ]) do: [ :field |
			(field isDictionary and: [ mapping includesKey: (field at: #reference ifAbsent: [ nil ]) ]) ifTrue: [
				field at: #reference put: (mapping at: (field at: #reference)).
				changed := true ] ].
		changed ifTrue: [
			| domain |
			domain := AXPLDomain fromDictionary: definition.
			domain id: newId.
			"Toujours sa première version : scellée sur son contenu final."
			self publish: domain as: (self domains at: newId) version note: nil.
			domain saveTo: (self fileForDomain: newId).
			self domains at: newId put: domain ] ].
	mapping valuesDo: [ :newId | self move: newId toSector: copy id ].
	(self letterheadsDirectory / ('secteur--' , source id , '.ston')) exists ifTrue: [
		(self letterheadsDirectory / ('secteur--' , source id , '.ston'))
			copyTo: self letterheadsDirectory / ('secteur--' , copy id , '.ston') ].
	^ self ok
		at: #id put: copy id;
		at: #documents put: mapping size;
		yourself
]

{ #category : 'sectors' }
AXPLWebServer >> refusalToCreateIn: aModelName [
	"M02 : un dossier ne se crée pas dans un domaine désactivé ou archivé.
	EX-08-07 : ni dans un document archivé."
	(self archiveOf: aModelName) ifNotNil: [
		^ 'Le document « ' , (self domains at: aModelName) title , ' » est archivé : on n''y crée plus de dossiers.' ].
	(self sectorOf: aModelName) ifNotNil: [ :sector |
		sector isActive ifFalse: [
			^ 'Le domaine « ' , sector title , ' » est ' , (sector isArchived ifTrue: [ 'archivé' ] ifFalse: [ 'désactivé' ])
				, ' : on n''y crée plus de dossiers.' ] ].
	^ nil
]

{ #category : 'rules' }
AXPLWebServer >> saveJsonFor: anIdOrNil [
	"Comme saveJson, et l'unicité se vérifie par rapport aux autres
	dossiers (anIdOrNil : le dossier lui-même, qui n'est pas un doublon)."
	| invalid hidden |
	hidden := self hiddenLabelsOf: framework.
	invalid := OrderedCollection new.
	framework metaContainer children do: [ :each |
		(hidden includes: each label) ifFalse: [
			(each validationMessageFor: (each read: framework targetObject)) ifNotNil: [ :message |
				invalid add: (self problem: each label message: message asString) ] ] ].
	(self ruleProblemsOf: framework id: anIdOrNil) do: [ :problem |
		(invalid anySatisfy: [ :each | (each at: #label) = (problem at: #label) ])
			ifFalse: [ invalid add: problem ] ].
	^ self ok
		at: #invalid put: invalid asArray;
		yourself
]

{ #category : 'rules' }
AXPLWebServer >> problem: aLabel message: aString [
	^ Dictionary new
		at: #label put: aLabel;
		at: #message put: aString;
		yourself
]

{ #category : 'rules' }
AXPLWebServer >> valueOf: aLabel in: anAXPLFramework [
	^ (anAXPLFramework metaContainer children detect: [ :each | each label = aLabel ] ifNone: [ nil ])
		ifNotNil: [ :description | [ description read: anAXPLFramework targetObject ] on: Error do: [ :err | nil ] ]
]

{ #category : 'rules' }
AXPLWebServer >> isBlank: aValue [
	^ aValue isNil or: [ (aValue isKindOf: Collection) and: [ aValue isEmpty ] ]
]

{ #category : 'rules' }
AXPLWebServer >> condition: aCondition holdsIn: anAXPLFramework [
	| value op same |
	value := self valueOf: (aCondition at: #field) in: anAXPLFramework.
	op := aCondition at: #op.
	op = 'rempli' ifTrue: [ ^ (self isBlank: value) not ].
	op = 'vide' ifTrue: [ ^ self isBlank: value ].
	same := (self csvValue: value) asString trimBoth asLowercase = (aCondition at: #value) asString trimBoth asLowercase.
	^ op = 'egal' ifTrue: [ same ] ifFalse: [ same not ]
]

{ #category : 'rules' }
AXPLWebServer >> conditionText: aCondition [
	| op field |
	op := aCondition at: #op.
	field := '« ' , (aCondition at: #field) , ' »'.
	op = 'rempli' ifTrue: [ ^ 'quand ' , field , ' est rempli' ].
	op = 'vide' ifTrue: [ ^ 'quand ' , field , ' est vide' ].
	op = 'egal' ifTrue: [ ^ 'quand ' , field , ' vaut « ' , (aCondition at: #value) , ' »' ].
	^ 'quand ' , field , ' ne vaut pas « ' , (aCondition at: #value) , ' »'
]

{ #category : 'rules' }
AXPLWebServer >> hiddenLabelsOf: anAXPLFramework [
	"Les champs masqués par leur condition (effet « visible » non
	rempli) : ni affichés, ni vérifiés."
	| domain |
	anAXPLFramework ifNil: [ ^ #() ].
	(anAXPLFramework targetObject respondsTo: #axplDomain) ifFalse: [ ^ #() ].
	domain := anAXPLFramework targetObject axplDomain.
	^ ((domain fields select: [ :field |
		"M04 : inactif ou dans une section masquée : ni affiché ni vérifié."
		((field at: #active ifAbsent: [ true ]) = false or: [ domain hiddenSections includes: (field at: #section) ]) or: [
		(field at: #condition ifAbsent: [ nil ]) notNil and: [
			((field at: #condition) at: #effect) = 'visible' and: [
				(self condition: (field at: #condition) holdsIn: anAXPLFramework) not ] ] ] ])
		collect: [ :field | field at: #label ]) asArray
]

{ #category : 'building' }
AXPLWebServer >> isInactiveLabel: aLabel [
	"M04 : le champ est-il désactivé, ou dans une section masquée ?"
	^ (framework metaContainer children detect: [ :each | each label = aLabel ] ifNone: [ nil ])
		ifNil: [ false ]
		ifNotNil: [ :description | description propertyAt: #axplInactive ifAbsent: [ false ] ]
]

{ #category : 'rules' }
AXPLWebServer >> compare: aValue with: anotherValue op: anOperator [
	"true ou false ; nil si l'une manque ou si elles ne se comparent pas."
	((aValue isNumber and: [ anotherValue isNumber ])
		or: [ (aValue isKindOf: Date) and: [ anotherValue isKindOf: Date ] ]) ifFalse: [ ^ nil ].
	anOperator = '<' ifTrue: [ ^ aValue < anotherValue ].
	anOperator = '<=' ifTrue: [ ^ aValue <= anotherValue ].
	anOperator = '=' ifTrue: [ ^ aValue = anotherValue ].
	anOperator = '!=' ifTrue: [ ^ aValue ~= anotherValue ].
	anOperator = '>=' ifTrue: [ ^ aValue >= anotherValue ].
	anOperator = '>' ifTrue: [ ^ aValue > anotherValue ].
	^ nil
]

{ #category : 'rules' }
AXPLWebServer >> dossierWith: aValue label: aLabel model: aModelName except: anIdOrNil [
	"Le nom d'un autre dossier du même document où ce champ a déjà cette
	valeur (sans tenir compte des majuscules), ou nil."
	| wanted ids |
	wanted := (self csvValue: aValue) asString trimBoth asLowercase.
	ids := Set withAll: dossiers keys.
	self dossiersDirectory exists ifTrue: [
		(self dossiersDirectory files select: [ :each | each extension = 'ston' ])
			do: [ :each | ids add: each basenameWithoutExtension ] ].
	ids asSortedCollection do: [ :id |
		id = anIdOrNil ifFalse: [
			| other value |
			other := [ self dossierNamed: id ] on: Error do: [ :err | nil ].
			(other notNil and: [ other ~~ framework and: [ other modelName = aModelName ] ]) ifTrue: [
				value := self valueOf: aLabel in: other.
				((self isBlank: value) not and: [ (self csvValue: value) asString trimBoth asLowercase = wanted ])
					ifTrue: [ ^ id ] ] ] ].
	^ nil
]

{ #category : 'rules' }
AXPLWebServer >> ruleProblemsOf: anAXPLFramework id: anIdOrNil [
	"M08 : obligatoire sous condition, valeur unique, cohérence entre
	champs. Seulement pour un document décrit en données."
	| domain problems hidden |
	(anAXPLFramework targetObject respondsTo: #axplDomain) ifFalse: [ ^ #() ].
	domain := anAXPLFramework targetObject axplDomain.
	problems := OrderedCollection new.
	hidden := self hiddenLabelsOf: anAXPLFramework.
	domain fields do: [ :field |
		| label value condition |
		label := field at: #label.
		(hidden includes: label) ifFalse: [
			value := self valueOf: label in: anAXPLFramework.
			condition := field at: #condition ifAbsent: [ nil ].
			(condition notNil and: [ (condition at: #effect) = 'required'
				and: [ (self isBlank: value) and: [ self condition: condition holdsIn: anAXPLFramework ] ] ])
				ifTrue: [ problems add: (self problem: label message: 'Obligatoire ' , (self conditionText: condition) , '.') ].
			((field at: #unique ifAbsent: [ false ]) and: [ (self isBlank: value) not ]) ifTrue: [
				(self dossierWith: value label: label model: anAXPLFramework modelName except: anIdOrNil) ifNotNil: [ :other |
					problems add: (self problem: label message: 'Cette valeur est déjà utilisée par le dossier « ' , other , ' ».') ] ] ] ].
	domain checks do: [ :check |
		((hidden includes: (check at: #left)) or: [ hidden includes: (check at: #right) ]) ifFalse: [
			(self
				compare: (self valueOf: (check at: #left) in: anAXPLFramework)
				with: (self valueOf: (check at: #right) in: anAXPLFramework)
				op: (check at: #op)) = false ifTrue: [
					problems add: (self
						problem: (check at: #left)
						message: ((check at: #message) ifNil: [
							'« ' , (check at: #left) , ' » doit être ' , (AXPLDomain operatorTitleOf: (check at: #op))
								, ' « ' , (check at: #right) , ' ».' ])) ] ] ].
	^ problems asArray
]

{ #category : 'organisations' }
AXPLWebServer >> homeDossiersDirectory [
	"Les dossiers de l'organisation principale : à côté d'eux, les comptes,
	le registre des organisations et le répertoire de chacune."
	^ homeDirectory ifNil: [ self dossiersDirectory ]
]

{ #category : 'organisations' }
AXPLWebServer >> currentOrganisationId [
	^ organisation ifNil: [ AXPLOrganisation platformId ]
]

{ #category : 'organisations' }
AXPLWebServer >> organisationsFile [
	^ self homeDossiersDirectory parent / 'axpl-organisations.ston'
]

{ #category : 'organisations' }
AXPLWebServer >> dossiersDirectoryOf: anOrganisationId [
	"Chaque organisation a son répertoire : ses dossiers, et à côté ses
	documents, paramètres, journal (isolés de ceux des autres)."
	anOrganisationId = AXPLOrganisation platformId ifTrue: [ ^ self homeDossiersDirectory ].
	^ self homeDossiersDirectory parent / 'axpl-organisations' / anOrganisationId / 'dossiers'
]

{ #category : 'organisations' }
AXPLWebServer >> organisations [
	"id -> AXPLOrganisation (sans la principale, implicite)."
	^ organisations ifNil: [
		organisations := Dictionary new.
		[ self organisationsFile exists ifTrue: [
			(STON fromString: self organisationsFile contents) do: [ :each |
				| org |
				org := AXPLOrganisation fromStorage: each.
				organisations at: org id put: org ] ] ]
			on: Error do: [ :err | nil ].
		organisations ]
]

{ #category : 'organisations' }
AXPLWebServer >> saveOrganisations [
	| file temporary |
	file := self organisationsFile.
	file parent ensureCreateDirectory.
	temporary := file parent / (file basename , '.tmp').
	temporary ensureDelete.
	temporary writeStreamDo: [ :stream |
		stream nextPutAll: (STON toStringPretty: ((self organisations values asSortedCollection: [ :a :b | a id <= b id ])
			collect: [ :each | each asStorage ]) asArray) ].
	file ensureDelete.
	temporary renameTo: file basename
]

{ #category : 'organisations' }
AXPLWebServer >> organisationNamed: anId [
	^ self organisations at: anId asString ifAbsent: [
		Error signal: 'Organisation inconnue : « ' , anId asString , ' ».' ]
]

{ #category : 'organisations' }
AXPLWebServer >> organisationNameOf: anId [
	anId = AXPLOrganisation platformId ifTrue: [
		^ self withOrganisation: anId do: [ (self settings at: #organisation) ifEmpty: [ 'Organisation principale' ] ] ].
	^ (self organisations at: anId ifAbsent: [ nil ]) ifNil: [ anId ] ifNotNil: [ :org | org name ]
]

{ #category : 'organisations' }
AXPLWebServer >> isSuspendedOrganisation: anId [
	^ (self organisations at: anId ifAbsent: [ nil ])
		ifNil: [ false ]
		ifNotNil: [ :org | org isActive not ]
]

{ #category : 'organisations' }
AXPLWebServer >> suspensionMessageFor: anId [
	^ 'L''organisation « ' , (self organisationNameOf: anId) , ' » est suspendue : adressez-vous à l''administrateur de la plateforme.'
]

{ #category : 'organisations' }
AXPLWebServer >> withOrganisation: anIdOrNil do: aBlock [
	"Exécute aBlock avec les données (dossiers, documents, domaines,
	paramètres, journal, circuit) de cette organisation, puis remet celles
	d'avant. Sous le verrou du serveur : deux requêtes ne se mélangent pas."
	| target |
	target := anIdOrNil ifNil: [ AXPLOrganisation platformId ].
	target = self currentOrganisationId ifTrue: [ ^ aBlock value ].
	(target = AXPLOrganisation platformId or: [ self organisations includesKey: target ]) ifFalse: [
		Error signal: 'Organisation inconnue : « ' , target , ' ».' ].
	^ lock critical: [
		| previous |
		previous := self currentOrganisationId.
		homeDirectory ifNil: [ homeDirectory := self dossiersDirectory ].
		self switchTo: target.
		[ aBlock value ] ensure: [ self switchTo: previous ] ]
]

{ #category : 'organisations' }
AXPLWebServer >> switchTo: anId [
	| state |
	tenants ifNil: [ tenants := Dictionary new ].
	tenants at: self currentOrganisationId put: {
		dossiers. unsaved. dossiersDirectory. domains. domainsDirectory. sectors. workflows. journal. settings }.
	state := tenants at: anId ifAbsent: [ nil ].
	state
		ifNil: [
			dossiers := Dictionary new.
			unsaved := Set new.
			dossiersDirectory := self dossiersDirectoryOf: anId.
			domains := nil.
			domainsDirectory := nil.
			sectors := nil.
			workflows := nil.
			journal := nil.
			settings := nil ]
		ifNotNil: [
			dossiers := state first.
			unsaved := state second.
			dossiersDirectory := state third.
			domains := state fourth.
			domainsDirectory := state fifth.
			sectors := state sixth.
			workflows := state seventh.
			journal := state eighth.
			settings := state ninth ].
	organisation := anId = AXPLOrganisation platformId ifTrue: [ nil ] ifFalse: [ anId ].
	"La devise par défaut et les taux de taxe sont ceux de cette organisation."
	[ self settings apply ] on: Error do: [ :err | nil ]
]

{ #category : 'organisations' }
AXPLWebServer >> organisationJsonOf: anId name: aName state: aState created: aTimestamp [
	| users |
	users := accountsLock critical: [ self accounts usersIn: anId ].
	^ Dictionary new
		at: #id put: anId;
		at: #name put: aName;
		at: #state put: aState;
		at: #stateTitle put: (AXPLOrganisation stateTitleOf: aState);
		at: #created put: aTimestamp;
		at: #platform put: anId = AXPLOrganisation platformId;
		at: #users put: users size;
		at: #admins put: ((users select: [ :each | each isAdministrator ]) collect: [ :each |
			Dictionary new at: #login put: each login; at: #name put: each name; yourself ]) asArray;
		at: #dossiers put: (self dossierCountIn: (self dossiersDirectoryOf: anId));
		yourself
]

{ #category : 'organisations' }
AXPLWebServer >> dossierCountIn: aDirectory [
	aDirectory exists ifFalse: [ ^ 0 ].
	^ (aDirectory files select: [ :each | each extension = 'ston' ]) size
]

{ #category : 'organisations' }
AXPLWebServer >> organisationsJson [
	"La principale d'abord, puis les autres par nom."
	| list |
	list := OrderedCollection new.
	list add: (self
		organisationJsonOf: AXPLOrganisation platformId
		name: (self organisationNameOf: AXPLOrganisation platformId)
		state: 'actif'
		created: nil).
	(self organisations values asSortedCollection: [ :a :b | a name asLowercase <= b name asLowercase ]) do: [ :org |
		list add: (self organisationJsonOf: org id name: org name state: org state created: org created) ].
	^ Dictionary new
		at: #organisations put: list asArray;
		at: #languages put: AXPLSettings languagesJson;
		at: #currencies put: AXPLCurrency all;
		yourself
]

{ #category : 'organisations' }
AXPLWebServer >> createOrganisation: aDictionary [
	"{name, admin: {login, name, password?}, currency?, language?, country?} :
	l'organisation, son répertoire, ses paramètres et son premier
	administrateur (qui change son mot de passe à la première connexion)."
	| org base id count admin created values |
	admin := aDictionary at: #admin ifAbsent: [ nil ].
	admin isDictionary ifFalse: [ Error signal: 'Indiquez le premier administrateur de l''organisation.' ].
	org := AXPLOrganisation id: 'x' name: (aDictionary at: #name ifAbsent: [ '' ]).
	base := AXPLDomain idFor: org name.
	base = AXPLOrganisation platformId ifTrue: [ base := base , '-2' ].
	id := base.
	count := 1.
	[ self organisations includesKey: id ] whileTrue: [
		count := count + 1.
		id := base , '-' , count printString ].
	"Les paramètres sont vérifiés avant de créer quoi que ce soit."
	values := Dictionary new at: #organisation put: org name; yourself.
	#( #currency #language #country #address #phone #email ) do: [ :key |
		(aDictionary at: key ifAbsent: [ nil ]) ifNotNil: [ :value | values at: key put: value ] ].
	(AXPLSettings on: FileSystem memory / 'essai.ston') checked: values.
	(accountsLock critical: [ self accounts userNamed: (admin at: #login ifAbsent: [ '' ]) ]) ifNotNil: [
		Error signal: 'L''identifiant « ' , (admin at: #login) asString , ' » est déjà pris.' ].
	(AXPLUser problemWithLogin: (accountsLock critical: [
		self accounts normalizedLogin: (admin at: #login ifAbsent: [ '' ]) ])) ifNotNil: [ :problem | Error signal: problem ].
	((admin at: #password ifAbsent: [ nil ]) ifNil: [ '' ]) ifNotEmpty: [ :text |
		(AXPLPassword problemWith: text login: (admin at: #login)) ifNotNil: [ :problem | Error signal: problem ] ].
	org := AXPLOrganisation id: id name: org name.
	self organisations at: id put: org.
	self saveOrganisations.
	(self dossiersDirectoryOf: id) ensureCreateDirectory.
	self withOrganisation: id do: [ self settings update: values ].
	created := self addAdministrator: admin to: id.
	^ created
		at: #id put: id;
		yourself
]

{ #category : 'organisations' }
AXPLWebServer >> updateOrganisation: anId with: aDictionary [
	"Nom, état (actif, suspendu). Suspendre ferme les sessions de ses comptes."
	| org |
	anId = AXPLOrganisation platformId ifTrue: [
		(aDictionary at: #state ifAbsent: [ 'actif' ]) = 'actif' ifFalse: [
			Error signal: 'L''organisation principale ne se suspend pas.' ].
		(aDictionary at: #name ifAbsent: [ nil ]) ifNotNil: [ :name |
			self withOrganisation: anId do: [ self settings update: (Dictionary new at: #organisation put: name; yourself) ] ].
		^ self ok ].
	org := self organisationNamed: anId.
	org update: aDictionary.
	self saveOrganisations.
	(aDictionary includesKey: #name) ifTrue: [
		self withOrganisation: anId do: [ self settings update: (Dictionary new at: #organisation put: org name; yourself) ] ].
	org isActive ifFalse: [
		accountsLock critical: [
			(self accounts usersIn: anId) do: [ :each | self accounts revokeSessionsOf: each login except: nil ] ] ].
	^ self ok
		at: #id put: anId;
		yourself
]

{ #category : 'organisations' }
AXPLWebServer >> addAdministrator: aDictionary to: anId [
	"Un administrateur de cette organisation : rend le mot de passe
	temporaire s'il a été tiré au hasard (montré une seule fois)."
	| created password |
	anId = AXPLOrganisation platformId ifFalse: [ self organisationNamed: anId ].
	password := (aDictionary at: #password ifAbsent: [ nil ]) ifNotNil: [ :text |
		text isEmpty ifTrue: [ nil ] ifFalse: [ text ] ].
	created := accountsLock critical: [
		self accounts
			createLogin: (aDictionary at: #login ifAbsent: [ nil ])
			name: (aDictionary at: #name ifAbsent: [ '' ])
			role: 'administrateur'
			sectors: #()
			password: password
			organisation: anId ].
	^ self ok
		at: #user put: created key asJson;
		at: #temporaryPassword put: (password ifNil: [ created value ] ifNotNil: [ nil ]);
		yourself
]

{ #category : 'organisations' }
AXPLWebServer >> checkSameOrganisation: aLogin [
	"Un administrateur ne gère que les comptes de son organisation."
	| user |
	user := accountsLock critical: [ self accounts userNamed: aLogin ].
	(user isNil or: [ user organisation ~= self currentOrganisationId ]) ifTrue: [
		Error signal: 'Compte inconnu : ' , aLogin asString , '.' ]
]

{ #category : 'organisations' }
AXPLWebServer >> revokeSession: anId [
	accountsLock critical: [
		| session |
		session := self accounts sessions detect: [ :each | each id = anId ] ifNone: [ nil ].
		(session notNil and: [ (self accounts userNamed: session login)
			ifNil: [ false ]
			ifNotNil: [ :user | user organisation = self currentOrganisationId ] ])
			ifFalse: [ Error signal: 'Cette session est déjà fermée.' ].
		self accounts revokeSession: anId ].
	^ self ok
]

{ #category : 'assistant' }
AXPLWebServer >> assistantProposal: aDictionary [
	"M15 : une proposition vérifiée, à montrer dans le studio ; rien n'est
	enregistré tant qu'une personne ne l'a pas approuvée."
	^ self ok
		addAll: (AXPLAssistant new propose: (aDictionary at: #description ifAbsent: [ nil ]));
		yourself
]

{ #category : 'assistant' }
AXPLWebServer >> assistantReview: aDictionary [
	"M15 : les incohérences de la description envoyée par le studio."
	^ self ok
		at: #warnings put: (AXPLAssistant new review: aDictionary);
		yourself
]

{ #category : 'assistant' }
AXPLWebServer >> checkApprovalOf: aDictionary [
	"M15 : une description venue de l'assistant n'est publiée qu'approuvée
	par la personne connectée."
	(aDictionary at: #assisted ifAbsent: [ false ]) = true ifFalse: [ ^ self ].
	(aDictionary at: #approved ifAbsent: [ false ]) = true ifFalse: [
		Error signal: 'Une proposition de l''assistant doit être relue et approuvée par une personne avant l''enregistrement.' ].
	self auditNote: #approvedBy put: (AXPLCurrentUser value ifNil: [ '' ] ifNotNil: [ :user | user login ])
]

{ #category : 'portal' }
AXPLWebServer >> portal [
	"Le portail de l'organisation en cours (un fichier à côté de ses
	domaines, hors de leur dossier)."
	^ AXPLPortal loadFrom: self portalFile
]

{ #category : 'portal' }
AXPLWebServer >> portalFile [
	^ self domainsDirectory / 'portail' / 'portail.ston'
]

{ #category : 'portal' }
AXPLWebServer >> portalJson [
	"Le portail publié, tel que le voit la personne connectée."
	| user |
	user := AXPLCurrentUser value.
	^ self
		portalJsonFrom: self portal published
		role: (user ifNotNil: [ user role ])
		permissions: (user ifNil: [ AXPLRole permissions ] ifNotNil: [ user permissions ])
]

{ #category : 'portal' }
AXPLWebServer >> portalJsonFrom: aConfig role: aRoleOrNil permissions: aCollection [
	"Les blocs actifs ouverts à ce rôle, dans l'ordre choisi, avec leur
	contenu : annonces et actualités en cours de publication, événements à
	venir, raccourcis permis, et les dossiers de la personne (tâches,
	indicateurs, récents)."
	| user today dashboard blocks |
	user := AXPLCurrentUser value.
	today := Date today yyyymmdd.
	dashboard := [ self dashboardJson ] on: Error do: [ :err | nil ].
	blocks := (aConfig at: #blocks) select: [ :block |
		(block at: #active) and: [
			(block at: #roles) isEmpty or: [ aRoleOrNil isNil or: [ (block at: #roles) includes: aRoleOrNil ] ] ] ].
	^ Dictionary new
		at: #userName put: (user ifNotNil: [ user name ]);
		at: #canEdit put: (aCollection includes: 'administration');
		at: #blocks put: (blocks collect: [ :block |
			self portalBlock: block config: aConfig dashboard: dashboard permissions: aCollection today: today ]) asArray;
		yourself
]

{ #category : 'portal' }
AXPLWebServer >> portalBlock: aBlock config: aConfig dashboard: aDashboardOrNil permissions: aCollection today: aDateString [
	| json type current pick |
	type := aBlock at: #type.
	json := Dictionary new
		at: #type put: type;
		at: #title put: (aBlock at: #title);
		yourself.
	current := [ :items |
		(items select: [ :each |
			((each at: #from) isNil or: [ (each at: #from) <= aDateString ])
				and: [ (each at: #until) isNil or: [ aDateString <= (each at: #until) ] ] ]) asArray ].
	pick := [ :rows :keys |
		(rows ifNil: [ #() ]) asArray collect: [ :row |
			| out |
			out := Dictionary new.
			keys do: [ :key | out at: key put: (row at: key ifAbsent: [ nil ]) ].
			out ] ].
	type = 'welcome' ifTrue: [
		json
			at: #heading put: ((aConfig at: #welcome) at: #title ifAbsent: [ nil ]);
			at: #text put: ((aConfig at: #welcome) at: #text ifAbsent: [ nil ]) ].
	type = 'announcements' ifTrue: [
		json at: #items put: ((current value: (aConfig at: #announcements)) asSortedCollection: [ :a :b |
			(a at: #level) = 'important' or: [ (b at: #level) ~= 'important' ] ]) asArray ].
	type = 'news' ifTrue: [
		json at: #items put: (self first: 10 of: ((current value: (aConfig at: #news))
			asSortedCollection: [ :a :b | (a at: #date) >= (b at: #date) ])) ].
	type = 'events' ifTrue: [
		json at: #items put: (self first: 10 of: (((aConfig at: #events) select: [ :each | (each at: #day) >= aDateString ])
			asSortedCollection: [ :a :b | (a at: #day) < (b at: #day) or: [ (a at: #day) = (b at: #day) and: [ ((a at: #time) ifNil: [ '' ]) <= ((b at: #time) ifNil: [ '' ]) ] ] ])) ].
	type = 'quick' ifTrue: [
		json at: #items put: ((AXPLPortal quickChoices select: [ :choice |
			((aConfig at: #quick) includes: (choice at: 1)) and: [ aCollection includes: (choice at: 5) ] ]) collect: [ :choice |
				Dictionary new
					at: #id put: (choice at: 1);
					at: #title put: (choice at: 2);
					at: #text put: (choice at: 3);
					at: #url put: ((choice at: 4) = #mine
						ifTrue: [ AXPLCurrentUser value
							ifNil: [ '/recherche' ]
							ifNotNil: [ :user | '/recherche?by=' , user login ] ]
						ifFalse: [ choice at: 4 ]);
					yourself ]) asArray ].
	type = 'tasks' ifTrue: [
		json
			at: #toValidate put: (pick value: (aDashboardOrNil ifNotNil: [ :d | d at: #toValidate ]) value: #( #id #modelTitle #statusTitle #status ));
			at: #rejected put: (pick value: (aDashboardOrNil ifNotNil: [ :d | d at: #rejected ]) value: #( #id #modelTitle #statusTitle #status )) ].
	type = 'statistics' ifTrue: [
		json
			at: #total put: (aDashboardOrNil ifNil: [ 0 ] ifNotNil: [ :d | d at: #total ]);
			at: #byStatus put: (aDashboardOrNil ifNil: [ #() ] ifNotNil: [ :d | d at: #byStatus ]) ].
	type = 'documents' ifTrue: [
		json
			at: #recent put: (pick value: (aDashboardOrNil ifNotNil: [ :d | self first: 5 of: (d at: #recent) ]) value: #( #id #modelTitle #updated ));
			at: #links put: (aConfig at: #links) ].
	^ json
]

{ #category : 'portal' }
AXPLWebServer >> portalDraftJson [
	"Pour la page d'administration de l'accueil."
	| portal |
	portal := self portal.
	^ Dictionary new
		at: #draft put: portal draft;
		at: #unpublished put: portal hasUnpublishedChanges;
		at: #publishedAt put: portal publishedAt;
		at: #publishedBy put: portal publishedBy;
		at: #blockTypes put: AXPLPortal blockTypesJson;
		at: #quickChoices put: AXPLPortal quickChoicesJson;
		at: #roles put: (AXPLRole ids collect: [ :id |
			Dictionary new at: #id put: id; at: #title put: (AXPLRole titleOf: id); yourself ]) asArray;
		yourself
]

{ #category : 'portal' }
AXPLWebServer >> portalAuthor [
	^ AXPLCurrentUser value ifNil: [ 'Administration' ] ifNotNil: [ :user | user name ]
]

{ #category : 'portal' }
AXPLWebServer >> savePortalDraft: aDictionary [
	"Le brouillon, vérifié et enregistré ; rien n'est encore visible."
	| portal |
	portal := self portal.
	portal draft: (AXPLPortal normalize: aDictionary by: self portalAuthor).
	portal saveTo: self portalFile.
	^ self portalDraftJson
		at: #ok put: true;
		yourself
]

{ #category : 'portal' }
AXPLWebServer >> portalPreview: aDictionary [
	"La configuration envoyée (vérifiée, non enregistrée), telle que la
	verrait un rôle donné ; sans rôle : tous les blocs actifs."
	| config role |
	config := AXPLPortal normalize: ((aDictionary at: #config ifAbsent: [ nil ]) ifNil: [ self portal draft ]) by: self portalAuthor.
	role := (aDictionary at: #role ifAbsent: [ nil ]) ifNotNil: [ :id | id asString ].
	(role notNil and: [ role notEmpty ]) ifFalse: [ role := nil ].
	(role notNil and: [ (AXPLRole isKnown: role) not ]) ifTrue: [ Error signal: 'Rôle inconnu : ' , role , '.' ].
	^ (self
		portalJsonFrom: config
		role: role
		permissions: (role ifNil: [ AXPLRole permissions ] ifNotNil: [ AXPLRole permissionsOf: role ]))
		at: #ok put: true;
		yourself
]

{ #category : 'portal' }
AXPLWebServer >> publishPortal [
	"Le brouillon devient l'accueil de tous."
	| portal |
	portal := self portal.
	portal publishBy: self portalAuthor.
	portal saveTo: self portalFile.
	^ self portalDraftJson
		at: #ok put: true;
		yourself
]

{ #category : 'public' }
AXPLWebServer >> publicDirectory [
	"La page publique et les demandes : à la plateforme, pas à une
	organisation (à côté du répertoire de l'organisation principale)."
	^ self homeDossiersDirectory parent / 'axpl-public'
]

{ #category : 'public' }
AXPLWebServer >> publicSiteFile [
	^ self publicDirectory / 'site.ston'
]

{ #category : 'public' }
AXPLWebServer >> publicImagesDirectory [
	^ self publicDirectory / 'images'
]

{ #category : 'public' }
AXPLWebServer >> publicRequestsFile [
	^ self publicDirectory / 'demandes.ston'
]

{ #category : 'public' }
AXPLWebServer >> publicSite [
	^ AXPLPublicSite loadFrom: self publicSiteFile
]

{ #category : 'public' }
AXPLWebServer >> publicRequests [
	^ AXPLRequestBox loadFrom: self publicRequestsFile
]

{ #category : 'public' }
AXPLWebServer >> publicJson [
	"La page publique publiée, pour tout visiteur. Dit aussi si la personne
	est connectée (« Mon espace ») et si elle peut modifier la page."
	^ (self publicJsonFrom: self publicSite published)
		at: #signedIn put: (self authentication not or: [ AXPLCurrentUser value notNil ]);
		at: #canEdit put: self canEditPublicSite;
		yourself
]

{ #category : 'public' }
AXPLWebServer >> publicJsonFrom: aConfig [
	^ AXPLPublicSite visibleJsonFrom: aConfig today: Date today yyyymmdd
]

{ #category : 'public' }
AXPLWebServer >> canEditPublicSite [
	| user |
	self authentication ifFalse: [ ^ true ].
	user := AXPLCurrentUser value.
	^ user notNil and: [ user isPlatformAdministrator and: [ user mustChange not ] ]
]

{ #category : 'public' }
AXPLWebServer >> publicSiteDraftJson [
	| site |
	site := self publicSite.
	^ Dictionary new
		at: #draft put: site draft;
		at: #unpublished put: site hasUnpublishedChanges;
		at: #publishedAt put: site publishedAt;
		at: #publishedBy put: site publishedBy;
		at: #blockTypes put: AXPLPublicSite blockTypesJson;
		yourself
]

{ #category : 'public' }
AXPLWebServer >> checkPublicImagesOf: aConfig [
	"Chaque image citée a bien été envoyée."
	| names |
	names := OrderedCollection new.
	((aConfig at: #hero) at: #image ifAbsent: [ nil ]) ifNotNil: [ :name | names add: name ].
	(aConfig at: #news) do: [ :each | (each at: #image ifAbsent: [ nil ]) ifNotNil: [ :name | names add: name ] ].
	names do: [ :name |
		(self publicImagesDirectory / name) exists ifFalse: [
			Error signal: 'Image introuvable : envoyez-la de nouveau.' ] ]
]

{ #category : 'public' }
AXPLWebServer >> savePublicSiteDraft: aDictionary [
	"Le brouillon, vérifié et enregistré ; la page publiée ne change pas."
	| site config |
	site := self publicSite.
	config := AXPLPublicSite normalize: aDictionary by: self portalAuthor.
	self checkPublicImagesOf: config.
	site draft: config.
	site saveTo: self publicSiteFile.
	^ self publicSiteDraftJson
		at: #ok put: true;
		yourself
]

{ #category : 'public' }
AXPLWebServer >> publicSitePreview: aDictionary [
	"La configuration envoyée (vérifiée, non enregistrée), telle que la
	verra un visiteur."
	| config |
	config := AXPLPublicSite
		normalize: ((aDictionary at: #config ifAbsent: [ nil ]) ifNil: [ self publicSite draft ])
		by: self portalAuthor.
	self checkPublicImagesOf: config.
	^ (self publicJsonFrom: config)
		at: #ok put: true;
		yourself
]

{ #category : 'public' }
AXPLWebServer >> publishPublicSite [
	| site |
	site := self publicSite.
	site publishBy: self portalAuthor.
	site saveTo: self publicSiteFile.
	^ self publicSiteDraftJson
		at: #ok put: true;
		yourself
]

{ #category : 'public' }
AXPLWebServer >> uploadPublicImage: aDictionary [
	"{data} : une image PNG, JPEG ou WebP en data URL, de 500 Ko au plus,
	reconnue d'après son contenu (pas seulement d'après son en-tête).
	Rend son nom, à citer dans la page."
	| data prefix bytes extension name |
	data := (aDictionary at: #data ifAbsent: [ nil ]) ifNil: [ '' ].
	data isString ifFalse: [ Error signal: 'Image attendue.' ].
	prefix := #( 'data:image/png;base64,' 'data:image/jpeg;base64,' 'data:image/webp;base64,' )
		detect: [ :each | data beginsWith: each ]
		ifNone: [ Error signal: 'Image PNG, JPEG ou WebP attendue.' ].
	data size > AXPLLetterhead maximumLogoSize ifTrue: [
		Error signal: 'Image trop lourde : 500 Ko au plus.' ].
	(AXPLLetterhead isImageDataUrl: data) ifFalse: [ Error signal: 'Image illisible.' ].
	bytes := [ (data allButFirst: prefix size) base64Decoded ] on: Error do: [ :err | Error signal: 'Image illisible.' ].
	extension := self imageExtensionOf: bytes.
	extension ifNil: [ Error signal: 'Le fichier n''est pas une image PNG, JPEG ou WebP.' ].
	name := ((UUID new asString reject: [ :c | c = $- ]) asLowercase first: 32) , '.' , extension.
	self publicImagesDirectory ensureCreateDirectory.
	(self publicImagesDirectory / name) binaryWriteStreamDo: [ :stream | stream nextPutAll: bytes ].
	^ self ok
		at: #image put: name;
		yourself
]

{ #category : 'public' }
AXPLWebServer >> imageExtensionOf: aByteArray [
	"Le format d'après les premiers octets : PNG, JPEG ou WebP ; sinon nil."
	(aByteArray size > 12) ifFalse: [ ^ nil ].
	(aByteArray first: 4) asArray = #( 137 80 78 71 ) ifTrue: [ ^ 'png' ].
	(aByteArray first: 3) asArray = #( 255 216 255 ) ifTrue: [ ^ 'jpg' ].
	((aByteArray first: 4) asArray = #( 82 73 70 70 )
		and: [ (aByteArray copyFrom: 9 to: 12) asArray = #( 87 69 66 80 ) ]) ifTrue: [ ^ 'webp' ].
	^ nil
]

{ #category : 'public' }
AXPLWebServer >> publicImageResponse: aName [
	"Une image de la page publique (jamais un autre fichier)."
	| file type |
	(AXPLPublicSite isImageName: aName) ifFalse: [ ^ self errorResponse: 'Image introuvable.' status: 404 ].
	file := self publicImagesDirectory / aName.
	file exists ifFalse: [ ^ self errorResponse: 'Image introuvable.' status: 404 ].
	type := Dictionary new
		at: 'png' put: 'image/png';
		at: 'jpg' put: 'image/jpeg';
		at: 'webp' put: 'image/webp';
		yourself.
	^ ZnResponse ok: ((ZnByteArrayEntity bytes: (file binaryReadStreamDo: [ :stream | stream upToEnd ]))
		contentType: (ZnMimeType fromString: (type at: file extension));
		yourself)
]

{ #category : 'public' }
AXPLWebServer >> submitPublicRequest: aDictionary [
	"« Nous contacter » ou « Demander un compte », par un visiteur.
	Un robot qui remplit le champ caché reçoit la même réponse, mais rien
	n'est gardé. Limites : 3 envois par adresse et par heure, 30 en tout
	par heure, 200 demandes en attente."
	| request box now hourAgo |
	((aDictionary at: #website ifAbsent: [ nil ]) ifNil: [ '' ]) asString trimBoth isEmpty ifFalse: [
		^ self ok ].
	request := AXPLRequestBox normalize: aDictionary.
	now := DateAndTime now.
	hourAgo := now - 1 hour.
	publicRequestTimes := (publicRequestTimes ifNil: [ OrderedCollection new ])
		select: [ :each | each >= hourAgo ].
	publicRequestTimes size >= 30 ifTrue: [
		Error signal: 'Trop de messages reçus en ce moment : réessayez dans une heure.' ].
	box := self publicRequests.
	(box countFrom: (request at: #email) since: hourAgo) >= 3 ifTrue: [
		Error signal: 'Vous avez déjà écrit plusieurs fois : nous vous répondrons, réessayez plus tard si besoin.' ].
	box pendingCount >= 200 ifTrue: [
		Error signal: 'Trop de demandes en attente : réessayez plus tard.' ].
	publicRequestTimes add: now.
	box add: request at: now.
	box saveTo: self publicRequestsFile.
	^ self ok
]

{ #category : 'public' }
AXPLWebServer >> requestsJson [
	"Pour l'administrateur de la plateforme : toutes les demandes, les
	plus récentes d'abord, et celles qui attendent."
	| box titles |
	box := self publicRequests.
	titles := AXPLRequestBox statusTitles.
	^ Dictionary new
		at: #pending put: box pendingCount;
		at: #requests put: (box requests collect: [ :each |
			each copy
				at: #statusTitle put: (titles at: (each at: #status) ifAbsent: [ each at: #status ]);
				yourself ]) asArray;
		at: #roles put: (AXPLRole ids collect: [ :id |
			Dictionary new at: #id put: id; at: #title put: (AXPLRole titleOf: id); yourself ]) asArray;
		yourself
]

{ #category : 'public' }
AXPLWebServer >> acceptRequest: anId with: aDictionary [
	"Une demande de compte acceptée : le compte est créé dans
	l'organisation principale, avec un mot de passe temporaire à transmettre
	(changé à la première connexion)."
	| box request role created |
	box := self publicRequests.
	request := box at: anId.
	(request at: #kind) = 'compte' ifFalse: [ Error signal: 'Seule une demande de compte peut être acceptée.' ].
	(request at: #status) = 'nouvelle' ifFalse: [ Error signal: 'Cette demande a déjà été traitée.' ].
	role := (aDictionary at: #role ifAbsent: [ nil ]) ifNil: [ AXPLRole default ].
	created := accountsLock critical: [
		self accounts
			createLogin: (aDictionary at: #login ifAbsent: [ nil ])
			name: (request at: #name)
			role: role
			sectors: #()
			password: nil
			organisation: AXPLOrganisation platformId ].
	box close: anId status: 'acceptee' by: self portalAuthor.
	request at: #login put: created key login.
	box saveTo: self publicRequestsFile.
	^ self ok
		at: #user put: created key asJson;
		at: #temporaryPassword put: created value;
		yourself
]

{ #category : 'public' }
AXPLWebServer >> closeRequest: anId status: aStatus [
	"Refusée (demande de compte) ou traitée (message)."
	| box |
	box := self publicRequests.
	box close: anId status: aStatus by: self portalAuthor.
	box saveTo: self publicRequestsFile.
	^ self ok
]

{ #category : 'page' }
AXPLWebServer class >> appEnglish [
	"Le dictionnaire français → anglais de l'interface (GET /i18n/en.json). Source : web/i18n/en.json (npm run sync)."
	^ '{
 "$ CA": "$ CA",
 "+ Ajouter un champ": "+ Add a field",
 "+ Ajouter un contrôle": "+ Add a check",
 "+ Ajouter un taux": "+ Add a rate",
 "+ Ajouter une colonne": "+ Add a column",
 "+ Ajouter une ligne": "+ Add a row",
 "+ Ajouter {}": "+ Add {}",
 "+ Recopier un champ": "+ Copy a field",
 "+ {} non enregistré{})": "+ {} unsaved{})",
 ". Changer un taux ici change le calcul de tous les documents, sans les modifier.": ". Changing a rate here changes the calculation of every document, without modifying them.",
 ". Fonctions : somme, moyenne, min, max, nombre, arrondi, pourcentage. Un taux réglé dans Paramètres s’écrit entre accolades :": ". Functions: somme (sum), moyenne (average), min, max, nombre (count), arrondi (round), pourcentage (percentage). A rate set in Settings is written between braces:",
 ". Il le changera à sa première connexion.": ". They will change it at their first sign-in.",
 ". Rechargez la page (Ctrl+Maj+R) ; si cela continue, rechargez AXΨL dans Pharo.": ". Reload the page (Ctrl+Shift+R); if it keeps happening, reload AXΨL in Pharo.",
 "0 un chiffre, A une lettre, * l’un ou l’autre ; espaces, tirets, points ou / entre eux. On peut ensuite taper l’identifiant avec ou sans espaces.": "0 a digit, A a letter, * either; spaces, dashes, dots or / between them. The identifier can then be typed with or without spaces.",
 "1. Introspection — l''infirmière (Simple) voit {} champs : {}.": "1. Introspection — the nurse (Simple) sees {} fields: {}.",
 "2 Mo": "2 MB",
 "2. Intercession ⑥ — le médecin-chef crée « Statut infectieux » (niveau Simple), avec son explication ②.": "2. Intercession ⑥ — the head doctor creates “Infection status” (Simple level), with its explanation ②.",
 "3. Intercession ⑨ — « Allergies » devient visible dès le niveau Simple.": "3. Intercession ⑨ — “Allergies” becomes visible from the Simple level.",
 "4. Intercession ④⑤ — « Allergies » est renommé « Risques allergiques », son explication Simple est adaptée.": "4. Intercession ④⑤ — “Allergies” is renamed “Allergy risks”, its Simple explanation is adapted.",
 "5. Effet ① — sans redémarrer, l''infirmière voit {} champs ({} avant) et saisit « Positif » et « Pénicilline ».": "5. Effect ① — without restarting, the nurse sees {} fields ({} before) and enters “Positive” and “Penicillin”.",
 "6. Trace [t] — {} intercessions horodatées :": "6. Trace [t] — {} timestamped intercessions:",
 "7. Sauvegarde 💾 — le dossier rechargé a {} champs au niveau Simple ; Statut infectieux = {}.": "7. Save 💾 — the reloaded dossier has {} fields at the Simple level; Infection status = {}.",
 "8. Annulation ↶ — fin de l''épidémie : {} intercessions annulées, l''infirmière revoit {} champs.": "8. Undo ↶ — end of the epidemic: {} intercessions undone, the nurse sees {} fields again.",
 "A question about the platform? Write to us. To get access, please use": "A question about the platform? Write to us. To get access, please use",
 "AXΨL Platform": "AXΨL Platform",
 "AXΨL Platform : créez, gérez et personnalisez vos documents et applications métier sans programmer.": "AXΨL Platform: create, manage and customise your documents and business applications without programming.",
 "AXΨL Platform permet à chaque organisation de décrire ses documents et ses applications métier, puis de les remplir, de les faire valider et de les imprimer, sans programmer.": "AXΨL Platform lets each organisation describe its documents and business applications, then fill them in, have them approved and print them, without programming.",
 "AXΨL est déjà installé : connectez-vous.": "AXΨL is already installed: sign in.",
 "About": "About",
 "Accepter et créer le compte": "Accept and create the account",
 "Acceptée": "Accepted",
 "Accroche": "Tagline",
 "Accueil": "Home",
 "Accueil publié : chacun le voit désormais.": "Home page published: everyone sees it now.",
 "Accès rapide": "Quick access",
 "Accès rapide inconnu : {}.": "Unknown quick access: {}.",
 "Actif": "Active",
 "Action inconnue : {}.": "Unknown action: {}.",
 "Active": "Active",
 "Activez et ordonnez les rubriques. Le pied de page (À propos, Contact, Aide, Confidentialité) est toujours affiché.": "Turn on and order the sections. The footer (About, Contact, Help, Privacy) is always shown.",
 "Activez, ordonnez et réservez chaque bloc à certains rôles.": "Turn on, order and restrict each block to certain roles.",
 "Activité récente": "Recent activity",
 "Actualité": "News",
 "Actualités": "News",
 "Actualités et annonces": "News and announcements",
 "Address": "Address",
 "Administrateur": "Administrator",
 "Administrateur ajouté": "Administrator added",
 "Administrateur de « {} »": "Administrator of “{}”",
 "Administrateurs : {}": "Administrators: {}",
 "Administratif & contact": "Administrative & contact",
 "Administration": "Administration",
 "Adresse": "Address",
 "Adresse (/… ou https://…)": "Address (/… or https://…)",
 "Adresse de courriel invalide (par exemple : nom@domaine.mg).": "Invalid email address (for example: name@domain.mg).",
 "Adresse du client": "Customer address",
 "Adresse e-mail": "Email address",
 "Adresse e-mail de contact invalide.": "Invalid contact email address.",
 "Adresse e-mail invalide : par exemple nom@exemple.mg.": "Invalid email address: for example name@example.mg.",
 "Adresse électronique invalide : « {} ».": "Invalid email address: “{}”.",
 "Affichage": "Display",
 "Afficher": "Show",
 "Afficher le formulaire pour le niveau {}": "Show the form for level {}",
 "Afficher le résultat": "Show the result",
 "Affiché en haut de chaque page, à côté du nom (PNG, JPEG, WebP ou SVG, 500 Ko au plus).": "Shown at the top of each page, next to the name (PNG, JPEG, WebP or SVG, 500 KB at most).",
 "Affichée dans « Pourquoi ce champ ? », à tous les niveaux.": "Shown in “Why this field?”, at every level.",
 "Agent de saisie": "Data entry clerk",
 "Aide": "Help",
 "Ajout d''un administrateur d''organisation": "Organisation administrator added",
 "Ajout d''un document au domaine": "Document added to the domain",
 "Ajouter": "Add",
 "Ajouter le modèle {}": "Add the template {}",
 "Ajouter un administrateur": "Add an administrator",
 "Ajouter un commentaire": "Add a comment",
 "Ajouter un document": "Add a document",
 "Ajouter un document — {} — AXΨL": "Add a document — {} — AXΨL",
 "Ajouter « {} »": "Add “{}”",
 "Ajoutez au moins une ligne.": "Add at least one row.",
 "Ajoutez d’abord un champ Nombre ou un tableau.": "First add a Number field or a table.",
 "Ajoutez d’abord à ce document les champs qui recevront les valeurs.": "First add to this document the fields that will receive the values.",
 "Ajoutez une image.": "Add an image.",
 "Alerte pour le personnel de garde et la gestion des flux.": "Alert for on-call staff and flow management.",
 "Allergies": "Allergies",
 "Android": "Android",
 "Anglais": "English",
 "Annexe": "Appendix",
 "Annexe — modifications du modèle (Ψ)": "Appendix — template changes (Ψ)",
 "Annonce": "Announcement",
 "Annonce officielle": "Official announcement",
 "Annonces importantes": "Important announcements",
 "Annoncé à partir du": "Announced from",
 "Announcement": "Announcement",
 "Annulation : {}": "Undo: {}",
 "Annuler": "Cancel",
 "Annuler la dernière": "Undo the last one",
 "Annuler la dernière modification": "Undo the last change",
 "Annuler la dernière modification Ψ": "Undo the last Ψ change",
 "Annuler la dernière modification Ψ ?{}« {} »": "Undo the last Ψ change?{}“{}”",
 "Année scolaire": "School year",
 "Antécédents": "Medical history",
 "Aperçu A4": "A4 preview",
 "Aperçu A4 — {} — AXΨL": "A4 preview — {} — AXΨL",
 "Aperçu avant publication": "Preview before publishing",
 "Aperçu de la page publique": "Public page preview",
 "Aperçu du formulaire": "Form preview",
 "Aperçu du haut de la feuille": "Preview of the top of the sheet",
 "Aperçu du portail d''accueil": "Home portal preview",
 "Appareil inconnu": "Unknown device",
 "Appel à l''action": "Call to action",
 "Appel à l''action (texte)": "Call to action (text)",
 "Appel à l''action (titre)": "Call to action (title)",
 "Appel à l’action": "Call to action",
 "Applications métier": "Business applications",
 "Apr": "Apr",
 "Ar": "Ar",
 "Archiver": "Archive",
 "Archivé": "Archived",
 "Ariary": "Ariary",
 "Article": "Item",
 "Articles": "Items",
 "Arts": "Arts",
 "Assistant": "Assistant",
 "Associations": "Associations",
 "Assurance": "Insurance",
 "Attestation": "Certificate",
 "Attestation ou certificat : bénéficiaire, objet, lieu et date.": "Certificate: beneficiary, purpose, place and date.",
 "Attribut d''unicité pour minimiser les risques d''homonymie.": "Uniqueness attribute to reduce the risk of identical names.",
 "Attribut de désambiguïsation pour la gestion des homonymes.": "Disambiguation attribute for handling identical names.",
 "Au": "To",
 "Au domaine « {} ». Chaque document s’adapte ensuite : titre, champs, niveaux, explications.": "To the domain “{}”. Each document then adapts: title, fields, levels, explanations.",
 "Au moins 12 caractères, différent de l’actuel.": "At least 12 characters, different from the current one.",
 "Au moins 12 caractères.": "At least 12 characters.",
 "Au moins {} caractère{}.": "At least {} character{}.",
 "Au plus 12 solutions.": "At most 12 solutions.",
 "Au plus 20 taux.": "At most 20 rates.",
 "Au plus 200 fiches.": "At most 200 records.",
 "Au plus 24 secteurs.": "At most 24 sectors.",
 "Au plus 30 liens utiles.": "At most 30 useful links.",
 "Au plus 4 cases de signature.": "At most 4 signature boxes.",
 "Au plus 50 sections masquées.": "At most 50 hidden sections.",
 "Au plus 50 éléments de type {}.": "At most 50 items of type {}.",
 "Au plus {} caractère{}.": "At most {} character{}.",
 "Au survol de « Statut infectieux », elle lit : {}": "Hovering over “Infection status”, she reads: {}",
 "Aucun champ actif à montrer.": "No active field to show.",
 "Aucun champ affiché dans ce contexte.": "No field shown in this context.",
 "Aucun champ affiché.": "No field shown.",
 "Aucun champ montré n''est obligatoire : un dossier vide pourrait être enregistré.": "No shown field is required: an empty dossier could be saved.",
 "Aucun champ précis reconnu : un nom et des remarques, à compléter dans le studio.": "No specific field recognised: a name and remarks, to complete in the studio.",
 "Aucun champ.": "No field.",
 "Aucun compte ne sera créé. Pensez à prévenir la personne.": "No account will be created. Remember to let the person know.",
 "Aucun compte n’existe encore. Créez le compte administrateur : il pourra ensuite créer les comptes des autres personnes.": "No account exists yet. Create the administrator account: it can then create the other people''s accounts.",
 "Aucun contrôle. Par exemple : « Date de fin » au moins égale à « Date de début », « Acompte » au plus égal à « Total ».": "No checks. For example: “End date” at least equal to “Start date”, “Deposit” at most equal to “Total”.",
 "Aucun document pour l’instant": "No document yet",
 "Aucun domaine": "No domain",
 "Aucun domaine « {} ».": "No domain “{}”.",
 "Aucun dossier enregistré dans :{}": "No dossier saved in:{}",
 "Aucun dossier ne correspond.": "No dossier matches.",
 "Aucun dossier ne correspond. Essayez moins de filtres.": "No dossier matches. Try fewer filters.",
 "Aucun dossier n’attend de validation.": "No dossier is waiting for approval.",
 "Aucun dossier pour l’instant.": "No dossier yet.",
 "Aucun dossier rejeté.": "No rejected dossier.",
 "Aucun dossier.": "No dossier.",
 "Aucun fichier (à joindre sur le web)": "No file (attach on the web)",
 "Aucun logo": "No logo",
 "Aucun modèle dans cette catégorie.": "No template in this category.",
 "Aucun raccourci.": "No shortcut.",
 "Aucun taux : un calcul qui cite {TVA} reste vide.": "No rates: a calculation citing {TVA} stays empty.",
 "Aucun événement ne correspond.": "No event matches.",
 "Aucun événement à venir.": "No upcoming events.",
 "Aucune": "None",
 "Aucune actualité pour le moment.": "No news for now.",
 "Aucune actualité pour l’instant.": "No news yet.",
 "Aucune classe ne déclare descriptionForAXPL.": "No class declares descriptionForAXPL.",
 "Aucune connue": "None known",
 "Aucune demande en attente.": "No pending request.",
 "Aucune fiche de {} pour l’instant :": "No {} record yet:",
 "Aucune incohérence relevée.": "No inconsistency found.",
 "Aucune intercession enregistrée.": "No intercession recorded.",
 "Aucune ligne": "No row",
 "Aucune ligne pour l’instant.": "No row yet.",
 "Aucune modification du modèle : le formulaire est celui déclaré par la classe.": "No template change: the form is the one declared by the class.",
 "Aucune modification du modèle.": "No template change.",
 "Aucune modification Ψ à annuler.": "No Ψ change to undo.",
 "Aucune section : donnez une section aux champs pour les regrouper.": "No section: give the fields a section to group them.",
 "Aucune session ouverte.": "No open session.",
 "Aucune version pour l’instant : la première sera gardée à la prochaine modification du document.": "No version yet: the first will be kept at the next change of the document.",
 "Aug": "Aug",
 "Auteur": "Author",
 "Autorisation": "Authorisation",
 "Autre": "Other",
 "Autre format…": "Other format…",
 "Autres champs": "Other fields",
 "Avancement": "Progress",
 "Avancement (%)": "Progress (%)",
 "Avec la trace Ψ en annexe": "With the Ψ trace in an appendix",
 "Avis du responsable": "Manager''s opinion",
 "Back to home": "Back to home",
 "Bandeau (accroche)": "Banner (tagline)",
 "Bandeau (image)": "Banner (image)",
 "Bandeau (texte)": "Banner (text)",
 "Bandeau (titre)": "Banner (title)",
 "Bandeau : donnez-lui un titre.": "Banner: give it a title.",
 "Bienvenue": "Welcome",
 "Bienvenue sur votre espace de travail": "Welcome to your workspace",
 "Bloc inconnu : « {} ».": "Unknown block: “{}”.",
 "Blocs de l’accueil": "Home page blocks",
 "Bon de commande": "Purchase order",
 "Booléen": "Boolean",
 "Borne invalide pour « {} » : un nombre.": "Invalid bound for “{}”: a number.",
 "Borne invalide pour « {} » : une date AAAA-MM-JJ.": "Invalid bound for “{}”: a YYYY-MM-DD date.",
 "Boursier": "Scholarship holder",
 "Brouillon": "Draft",
 "Brouillon de la page publique": "Public page draft",
 "Brouillon du portail d''accueil enregistré": "Home portal draft saved",
 "Brouillon enregistré : la page publique ne change pas encore.": "Draft saved: the public page does not change yet.",
 "Brouillon enregistré : l’accueil publié ne change pas.": "Draft saved: the published home page does not change.",
 "Bénéficiaire": "Beneficiary",
 "CIN (12 chiffres)": "National ID (12 digits)",
 "Cadre de signature : signez avec la souris ou le doigt": "Signature box: sign with the mouse or your finger",
 "Calcul": "Calculation",
 "Calendrier": "Calendar",
 "Canal de communication pour les convocations officielles.": "Communication channel for official notices.",
 "Canal de communication primaire pour la coordination post-hospitalière.": "Primary communication channel for post-hospital coordination.",
 "Carte d''identité nationale : 12 chiffres.": "National identity card: 12 digits.",
 "Carton": "Cardboard",
 "Cases de signature": "Signature boxes",
 "Catégorie": "Category",
 "Catégorie de domaine inconnue : « {} ».": "Unknown domain category: “{}”.",
 "Ce champ a été modifié ailleurs en même temps.": "This field was changed elsewhere at the same time.",
 "Ce champ est": "This field is",
 "Ce champ est calculé : il ne se saisit pas.": "This field is calculated: it is not entered.",
 "Ce champ est obligatoire.": "This field is required.",
 "Ce champ ne se modifie plus une fois rempli.": "This field can no longer be changed once filled in.",
 "Ce champ suit la fiche citée par « {} » : il se modifie sur elle.": "This field follows the record cited by “{}”: it is changed there.",
 "Ce document appartient à un domaine qui ne vous est pas ouvert.": "This document belongs to a domain that is not open to you.",
 "Ce domaine a encore {} dossier(s) : supprimez-les d''abord.": "This domain still has {} dossier(s): delete them first.",
 "Ce dossier appartient à un domaine qui ne vous est pas ouvert.": "This dossier belongs to a domain that is not open to you.",
 "Ce dossier est « {} » : il ne se modifie plus.{}": "This dossier is “{}”: it can no longer be changed.{}",
 "Ce dossier est « {} » : sa structure ne change plus.": "This dossier is “{}”: its structure no longer changes.",
 "Ce dossier est « {} » : « {} » ne s''y applique pas.": "This dossier is “{}”: “{}” does not apply to it.",
 "Ce dossier ne dit pas de quel domaine il est.": "This dossier does not say which domain it belongs to.",
 "Ce fichier n''est pas une sauvegarde AXPL.": "This file is not an AXPL backup.",
 "Ce fichier n''est pas une sauvegarde AXΨL.": "This file is not an AXΨL backup.",
 "Ce fichier ne se lit pas.": "This file cannot be read.",
 "Ce fichier n’est pas une image lisible.": "This file is not a readable image.",
 "Ce fichier n’est pas une image.": "This file is not an image.",
 "Ce fichier n’est pas une sauvegarde AXΨL.": "This file is not an AXΨL backup.",
 "Ce modèle est partagé par une autre organisation : elle seule peut le retirer.": "This template is shared by another organisation: only it can withdraw it.",
 "Ce que la plateforme permet de faire.": "What the platform lets you do.",
 "Ce que le document atteste, en une phrase.": "What the document certifies, in one sentence.",
 "Ce que permet chaque rôle": "What each role can do",
 "Ce qui a été fait, par qui, quand et avec quel résultat. Les mots de passe n’y figurent jamais.": "What was done, by whom, when and with what result. Passwords never appear in it.",
 "Ce serveur fonctionne sans comptes.": "This server runs without accounts.",
 "Ce système n’offre pas /dev/urandom : les jetons de session sont tirés d’une source moins sûre.": "This system does not offer /dev/urandom: session tokens are drawn from a less secure source.",
 "Cette demande a déjà été traitée.": "This request has already been handled.",
 "Cette demande a déjà été {}.": "This request has already been {}.",
 "Cette sauvegarde est abîmée.": "This backup is damaged.",
 "Cette sauvegarde est vide ou abîmée.": "This backup is empty or damaged.",
 "Cette session est déjà fermée.": "This session is already closed.",
 "Cette valeur est déjà utilisée par le dossier « {} ».": "This value is already used by the dossier “{}”.",
 "Cette valeur n''a pas le bon type pour ce champ.": "This value does not have the right type for this field.",
 "Ceux que j''ai créés ou modifiés": "The ones I created or changed",
 "Champ créé par Ψ pendant l''exécution": "Field created by Ψ at run time",
 "Champ de la fiche": "Record field",
 "Champ déclaré dans descriptionForAXPL": "Field declared in descriptionForAXPL",
 "Champ inconnu": "Unknown field",
 "Champ sélectionné": "Selected field",
 "Champ {}": "Field {}",
 "Champ « {} » retiré. Il disparaît des dossiers à l’enregistrement du domaine.": "Field “{}” removed. It disappears from the dossiers when the domain is saved.",
 "Champs": "Fields",
 "Champs imprimés": "Printed fields",
 "Champs masqués — {} :{}": "Hidden fields — {}:{}",
 "Champs obligatoires seulement": "Required fields only",
 "Champs qui nomment la fiche": "Fields that name the record",
 "Changement de son mot de passe": "Password change",
 "Changer": "Change",
 "Changer de domaine": "Change domain",
 "Changer de domaine…": "Change domain…",
 "Changer le mot de passe": "Change the password",
 "Changer le niveau": "Change the level",
 "Changer le niveau de \"{}\" en #{} ?": "Change the level of \"{}\" to #{}?",
 "Changer le niveau…": "Change the level…",
 "Changer le niveau… (Ψ)": "Change the level… (Ψ)",
 "Changer votre mot de passe": "Change your password",
 "Changez votre mot de passe avant de continuer.": "Change your password before continuing.",
 "Chargement des champs du document…": "Loading the document''s fields…",
 "Chemin refusé dans la sauvegarde : « {} ».": "Path refused in the backup: “{}”.",
 "Choisir un autre fichier le remplace.": "Choosing another file replaces it.",
 "Choisir un document et le remplir": "Choose a document and fill it in",
 "Choisir un document…": "Choose a document…",
 "Choisir une fiche…": "Choose a record…",
 "Choisir une image…": "Choose an image…",
 "Choisissez Simple, Base ou Expert dans la barre d''outils.": "Choose Simple, Basic or Expert in the toolbar.",
 "Choisissez au moins une fiche.": "Choose at least one record.",
 "Choisissez d’abord un fichier de sauvegarde.": "First choose a backup file.",
 "Choisissez le document à enregistrer comme modèle.": "Choose the document to save as a template.",
 "Choisissez parmi : {}.": "Choose from: {}.",
 "Choisissez un document pour avoir aussi ses champs": "Choose a document to get its fields too",
 "Choisissez un mot de passe différent de l''actuel.": "Choose a password different from the current one.",
 "Choisissez un niveau pour afficher le formulaire.": "Choose a level to show the form.",
 "Choisissez une fiche de « {} ».": "Choose a “{}” record.",
 "Choisissez une fiche.": "Choose a record.",
 "Choix": "Choice",
 "Choix (séparés par des virgules)": "Choices (separated by commas)",
 "Choix de la liste": "List choice",
 "Choix proposés": "Choices offered",
 "Chrome": "Chrome",
 "Chèque": "Cheque",
 "Circuit": "Workflow",
 "Circuit : soumissions, validations": "Workflow: submissions, approvals",
 "Clair": "Light",
 "Classe inconnue ou sans descriptionForAXPL : {}": "Unknown class or without descriptionForAXPL: {}",
 "Classe ou filière": "Class or programme",
 "Client": "Customer",
 "Cliquez sur un type pour ajouter le champ à la fin, ou glissez-le à l’endroit voulu parmi les champs.": "Click a type to add the field at the end, or drag it to the right place among the fields.",
 "Clé d''indexation pour la synchronisation des bases nationales.": "Indexing key for synchronising national databases.",
 "Clé primaire d''indexation pour l''unicité du dossier patient (RGPD).": "Primary indexing key for the uniqueness of the patient file (GDPR).",
 "Clé primaire liant le dossier pédagogique et financier.": "Primary key linking the academic and financial file.",
 "Clôture": "Closing",
 "Cochez au moins un choix.": "Tick at least one choice.",
 "Cochez au moins un domaine, ou choisissez « Tous les domaines ».": "Tick at least one domain, or choose “All domains”.",
 "Cochez la case qui autorise l''usage de vos données pour vous répondre.": "Tick the box that allows your data to be used to reply to you.",
 "Cochez la case qui autorise l’usage de vos données pour vous répondre.": "Tick the box that allows your data to be used to reply to you.",
 "Cochez les fiches de {} liées à ce dossier.": "Tick the {} records linked to this dossier.",
 "Code de nomenclature disciplinaire pour l''accréditation.": "Subject classification code for accreditation.",
 "Collaboration, validation et suivi des activités.": "Collaboration, approval and activity tracking.",
 "Colonne {}": "Column {}",
 "Colonnes du tableau": "Table columns",
 "Colonnes utilisables : {}. Par exemple": "Usable columns: {}. For example",
 "Commande": "Order",
 "Commande à un fournisseur : articles, quantités et montant total.": "Order to a supplier: items, quantities and total amount.",
 "Commandes du champ": "Field commands",
 "Commandes générées depuis les descriptions des champs affichés.": "Commands generated from the descriptions of the shown fields.",
 "Commands": "Commands",
 "Comme un nombre": "As a number",
 "Commentaire": "Comment",
 "Commentaire (facultatif)": "Comment (optional)",
 "Commentaire ajouté.": "Comment added.",
 "Commentaire trop long ({} caractères au plus).": "Comment too long ({} characters at most).",
 "Commentaires du corps enseignant.": "Teaching staff comments.",
 "Commenter": "Comment",
 "Commerce": "Trade",
 "Comparer deux champs (dates, nombres, montants, calculs) à l’enregistrement du dossier.": "Compare two fields (dates, numbers, amounts, calculations) when the dossier is saved.",
 "Composants": "Components",
 "Composer un document champ par champ.": "Build a document field by field.",
 "Compte actif": "Active account",
 "Compte actif : oui ou non.": "Active account: yes or no.",
 "Compte inconnu : {}.": "Unknown account: {}.",
 "Compte « {} » créé.": "Account “{}” created.",
 "Compte « {} » créé. Mot de passe temporaire, à lui transmettre (il ne sera plus affiché) :": "Account “{}” created. Temporary password, to pass on to them (it will not be shown again):",
 "Compte « {} » enregistré.": "Account “{}” saved.",
 "Comptes": "Accounts",
 "Comptes et rôles": "Accounts and roles",
 "Concepteur": "Designer",
 "Concevoir un formulaire": "Design a form",
 "Condition": "Condition",
 "Condition de « {} » : champ inconnu « {} ».": "Condition of “{}”: unknown field “{}”.",
 "Condition de « {} » : comparaison inconnue « {} ».": "Condition of “{}”: unknown comparison “{}”.",
 "Condition de « {} » : effet inconnu « {} ».": "Condition of “{}”: unknown effect “{}”.",
 "Condition de « {} » : indiquez la valeur à comparer.": "Condition of “{}”: enter the value to compare.",
 "Condition de « {} » : un calcul ne peut pas devenir obligatoire.": "Condition of “{}”: a calculation cannot become required.",
 "Condition de « {} » : un champ ne dépend pas de lui-même.": "Condition of “{}”: a field does not depend on itself.",
 "Condition de « {} » : « {} » ne peut pas servir de condition.": "Condition of “{}”: “{}” cannot be used as a condition.",
 "Conditions": "Conditions",
 "Confidentialité": "Privacy",
 "Confirmer le mot de passe": "Confirm the password",
 "Confirmer le nouveau mot de passe": "Confirm the new password",
 "Congé": "Leave",
 "Congé annuel": "Annual leave",
 "Connectez-vous pour continuer.": "Sign in to continue.",
 "Connectez-vous pour ouvrir vos domaines et vos dossiers.": "Sign in to open your domains and dossiers.",
 "Connexion": "Sign in",
 "Connexion à Pharo rétablie.": "Connection to Pharo restored.",
 "Connexions": "Sign-ins",
 "Constats": "Findings",
 "Consulte les dossiers, sans rien modifier.": "Views the dossiers, without changing anything.",
 "Contact": "Contact",
 "Contact d''Urgence": "Emergency Contact",
 "Contact d''urgence": "Emergency contact",
 "Contact us": "Contact us",
 "Contenu": "Content",
 "Contexte : ne montrer que les champs obligatoires": "Context: show only the required fields",
 "Contexte : {} · {} champ(s) affiché(s) · {} masqué(s)": "Context: {} · {} field(s) shown · {} hidden",
 "Contrôle ajouté : la date de fin suit la date de début.": "Check added: the end date follows the start date.",
 "Contrôle de cohérence : champ inconnu (« {} » ou « {} »).": "Consistency check: unknown field (“{}” or “{}”).",
 "Contrôle de cohérence : comparaison inconnue « {} ».": "Consistency check: unknown comparison “{}”.",
 "Contrôle de cohérence : message trop long (200 caractères au plus).": "Consistency check: message too long (200 characters at most).",
 "Contrôle de cohérence : on ne compare que des dates, des nombres, des montants ou des calculs (« {} », « {} »).": "Consistency check: only dates, numbers, amounts or calculations are compared (“{}”, “{}”).",
 "Contrôle de cohérence : une date se compare à une date (« {} », « {} »).": "Consistency check: a date is compared to a date (“{}”, “{}”).",
 "Contrôle de cohérence : « {} » est comparé à lui-même.": "Consistency check: “{}” is compared to itself.",
 "Contrôle {}": "Check {}",
 "Contrôles de cohérence": "Consistency checks",
 "Conçoit les documents (Studio, Ψ) et remplit les dossiers.": "Designs the documents (Studio, Ψ) and fills in the dossiers.",
 "Cookie": "Cookie",
 "Coordonnées": "Contact details",
 "Coordonnées (page Contact et pied de page)": "Contact details (Contact page and footer)",
 "Coordonnées de la personne ressource (proche ou famille).": "Contact details of the support person (relative or family).",
 "Copie historique : figées au jour du choix": "Historical copy: frozen on the day of the choice",
 "Corps JSON attendu (Content-Type: application/json).": "JSON body expected (Content-Type: application/json).",
 "Courriel": "Email",
 "Coût": "Cost",
 "Coût total": "Total cost",
 "Création : {}": "Created: {}",
 "Création d''un compte": "Account created",
 "Création d''un document": "Document created",
 "Création d''un domaine": "Domain created",
 "Création d''un dossier": "Dossier created",
 "Création d''une organisation": "Organisation created",
 "Crée et remplit les dossiers.": "Creates and fills in the dossiers.",
 "Créer": "Create",
 "Créer le champ": "Create the field",
 "Créer le compte": "Create the account",
 "Créer le compte administrateur": "Create the administrator account",
 "Créer un champ": "Create a field",
 "Créer un champ…": "Create a field…",
 "Créer un dossier": "Create a dossier",
 "Créez le premier dossier de ce document.": "Create the first dossier of this document.",
 "Créez, gérez et personnalisez vos documents et applications métier sans avoir besoin de programmer.": "Create, manage and customise your documents and business applications without needing to program.",
 "Créé ou modifié par (identifiant)": "Created or changed by (login)",
 "Créé par": "Created by",
 "Créé par Ψ": "Created by Ψ",
 "Créé sur le web": "Created on the web",
 "Dans le nom des dossiers, leur document et la valeur de leurs champs.": "In the dossiers'' names, their document and the value of their fields.",
 "Dans tous les dossiers": "In all dossiers",
 "Dark": "Dark",
 "Date": "Date",
 "Date Naissance": "Date of Birth",
 "Date au plus tard": "Latest date",
 "Date au plus tôt": "Earliest date",
 "Date d''Admission": "Admission Date",
 "Date d''embauche": "Hiring date",
 "Date de début": "Start date",
 "Date de fin": "End date",
 "Date de fin prévue": "Planned end date",
 "Date de la demande": "Request date",
 "Date de naissance": "Date of birth",
 "Date du jour": "Today''s date",
 "Date et heure": "Date and time",
 "Date invalide (attendu AAAA-MM-JJ) : {}": "Invalid date (expected YYYY-MM-DD): {}",
 "Dec": "Dec",
 "Default": "Default",
 "Demande": "Request",
 "Demande administrative": "Administrative request",
 "Demande d''un employé : type de congé, dates, nombre de jours, avis.": "An employee''s request: type of leave, dates, number of days, opinion.",
 "Demande de compte": "Account request",
 "Demande de compte acceptée": "Account request accepted",
 "Demande de compte refusée": "Account request refused",
 "Demande de congé": "Leave request",
 "Demande envoyée": "Request sent",
 "Demande introuvable.": "Request not found.",
 "Demande refusée.": "Request refused.",
 "Demander un compte": "Request an account",
 "Demandes": "Requests",
 "Demandes ({})": "Requests ({})",
 "Demandes — AXΨL": "Requests — AXΨL",
 "Demandeur": "Applicant",
 "Dernière : {}": "Last: {}",
 "Dernière modification": "Last change",
 "Dernière sauvegarde": "Last backup",
 "Des champs sont à corriger : rien n''a été enregistré.": "Some fields need correcting: nothing was saved.",
 "Des modifications ne sont pas encore publiées.": "Some changes are not published yet.",
 "Descendre la rubrique {}": "Move section {} down",
 "Descendre la section {}": "Move section {} down",
 "Descendre le bloc {}": "Move block {} down",
 "Descendre le champ {}": "Move field {} down",
 "Description": "Description",
 "Description actuelle : {}. Chaque modification du document garde la description précédente : comparez-la, ou remettez-la en place. Les dossiers déjà remplis gardent leurs valeurs.": "Current description: {}. Each change to the document keeps the previous description: compare it, or put it back. Dossiers already filled in keep their values.",
 "Deux champs s''appellent « {} ».": "Two fields are called “{}”.",
 "Deux champs s’appellent « {} ».": "Two fields are called “{}”.",
 "Devis": "Quote",
 "Devise": "Currency",
 "Devise inconnue : {}.": "Unknown currency: {}.",
 "Devise inconnue : « {} ».": "Unknown currency: “{}”.",
 "Devise inconnue pour la colonne « {} » : {}.": "Unknown currency for the column “{}”: {}.",
 "Devise inconnue pour « {} » : {}.": "Unknown currency for “{}”: {}.",
 "Devise par défaut": "Default currency",
 "Diagnostic": "Diagnosis",
 "Discover the platform": "Discover the platform",
 "Document": "Document",
 "Document : {}. Un formulaire vide, que vous enregistrerez ensuite.": "Document: {}. An empty form, which you will then save.",
 "Document ajouté au domaine « {} ».": "Document added to the domain “{}”.",
 "Document cité": "Cited document",
 "Document inconnu": "Unknown document",
 "Document inconnu : {}.": "Unknown document: {}.",
 "Document introuvable : {}": "Document not found: {}",
 "Document rangé dans un domaine": "Document placed in a domain",
 "Document rangé.": "Document placed.",
 "Document retiré de son domaine.": "Document removed from its domain.",
 "Document vierge": "Blank document",
 "Document « {} » créé. Créez maintenant son premier dossier.": "Document “{}” created. Now create its first dossier.",
 "Document « {} » enregistré.": "Document “{}” saved.",
 "Documents": "Documents",
 "Documents existants": "Existing documents",
 "Documents sans domaine": "Documents without a domain",
 "Dollar américain": "US dollar",
 "Dollar canadien": "Canadian dollar",
 "Domaine": "Domain",
 "Domaine archivé : ses dossiers se consultent, mais on n’y crée plus de dossiers ni n’y range de documents. Pour le rouvrir : « Modifier », état « Actif ».": "Archived domain: its dossiers can be viewed, but no new dossiers are created and no documents are placed in it. To reopen it: “Edit”, state “Active”.",
 "Domaine attendu.": "Domain expected.",
 "Domaine dupliqué : {}.": "Domain duplicated: {}.",
 "Domaine désactivé : ses dossiers se consultent et se modifient, mais on n’y crée plus de nouveaux dossiers.": "Disabled domain: its dossiers can be viewed and changed, but no new dossiers are created in it.",
 "Domaine inconnu": "Unknown domain",
 "Domaine inconnu : {}": "Unknown domain: {}",
 "Domaine inconnu : {}.": "Unknown domain: {}.",
 "Domaine introuvable": "Domain not found",
 "Domaine introuvable : {}": "Domain not found: {}",
 "Domaine modifié.": "Domain changed.",
 "Domaine « {} » créé. Ajoutez-y ses documents.": "Domain “{}” created. Add its documents to it.",
 "Domaines": "Domains",
 "Domaines accessibles": "Accessible domains",
 "Domaines d''activité : une liste attendue.": "Areas of activity: a list expected.",
 "Domaines et dossiers": "Domains and dossiers",
 "Domaines métier": "Business domains",
 "Domaines métier — AXΨL": "Business domains — AXΨL",
 "Donnez un nom au document.": "Give the document a name.",
 "Donnez un nom au modèle.": "Give the template a name.",
 "Donnez un nom à l''organisation.": "Give the organisation a name.",
 "Donnez-le à la personne : il ne sera plus affiché. Elle le changera à sa première connexion.": "Give it to the person: it will not be shown again. They will change it at their first sign-in.",
 "Donnée critique : Analyse des risques d''anaphylaxie (Sécurité Patient).": "Critical data: anaphylaxis risk analysis (Patient Safety).",
 "Donnée de localisation pour la traçabilité des soins de proximité.": "Location data for the traceability of local care.",
 "Donnée géographique pour la gestion des zones de bourses.": "Geographic data for managing scholarship areas.",
 "Donnée manquante dans la requête : {}.": "Missing data in the request: {}.",
 "Dossier": "Dossier",
 "Dossier Académique AXPL": "AXPL Academic File",
 "Dossier Médical Unifié AXPL": "AXPL Unified Medical File",
 "Dossier enregistré": "Dossier saved",
 "Dossier introuvable : {}": "Dossier not found: {}",
 "Dossier non enregistré": "Dossier not saved",
 "Dossier « {} »": "Dossier “{}”",
 "Dossier « {} » : {}.": "Dossier “{}”: {}.",
 "Dossier « {} » enregistré.": "Dossier “{}” saved.",
 "Dossier « {} » ouvert — choisissez un niveau.": "Dossier “{}” opened — choose a level.",
 "Dossier « {} » ouvert.": "Dossier “{}” opened.",
 "Dossier « {} » supprimé.": "Dossier “{}” deleted.",
 "Dossiers": "Dossiers",
 "Dossiers : saisies, enregistrements": "Dossiers: entries, saves",
 "Dossiers enregistrés": "Saved dossiers",
 "Dossiers par statut": "Dossiers by status",
 "Dossiers trouvés": "Dossiers found",
 "Dr. Lefebvre": "Dr. Lefebvre",
 "Dr. Martin": "Dr. Martin",
 "Dr. Traoré": "Dr. Traoré",
 "Droit": "Law",
 "Du": "From",
 "Duplication d''un domaine": "Domain duplicated",
 "Dupliquer": "Duplicate",
 "Dupliquer en document modifiable": "Duplicate as an editable document",
 "Dupliquer « {} »": "Duplicate “{}”",
 "Dès le niveau {}": "From level {}",
 "Décision": "Decision",
 "Décisions": "Decisions",
 "Déconnexion": "Sign out",
 "Découvrez les nouveautés AXΨL": "Discover what''s new in AXΨL",
 "Découvrir la plateforme": "Discover the platform",
 "Décrire ses champs, sans code": "Describe its fields, without code",
 "Décrivez d’abord le formulaire en quelques mots.": "First describe the form in a few words.",
 "Décrivez le formulaire en quelques mots": "Describe the form in a few words",
 "Décrivez le formulaire en quelques mots.": "Describe the form in a few words.",
 "Décrivez ses champs : les dossiers, les niveaux, l’aperçu A4 et Ψ suivent sans écrire de code.": "Describe its fields: the dossiers, levels, A4 preview and Ψ follow without writing code.",
 "Décès": "Death",
 "Défavorable": "Unfavourable",
 "Déjà traitées": "Already handled",
 "Démarré le": "Started on",
 "Dépenses": "Expenses",
 "Dépenses d''un employé à rembourser, avec le total calculé.": "An employee''s expenses to reimburse, with the calculated total.",
 "Déroulement": "Progress",
 "Désactivé": "Disabled",
 "Désactivé : plus de nouveaux dossiers. Archivé : de plus, plus de nouveaux documents.": "Disabled: no more new dossiers. Archived: in addition, no more new documents.",
 "Désignation": "Designation",
 "Désignation du tiers de confiance selon le cadre légal (Loi Kouchner).": "Designation of the trusted third party under the legal framework (Kouchner Law).",
 "Détails": "Details",
 "Edge": "Edge",
 "Edit the public page": "Edit the public page",
 "Effacer": "Clear",
 "Effacer la signature": "Clear the signature",
 "Elle redevient la description du document. La description actuelle est gardée comme nouvelle version : rien ne se perd.": "It becomes the document''s description again. The current description is kept as a new version: nothing is lost.",
 "Email": "Email",
 "Email address": "Email address",
 "Employé": "Employee",
 "En années révolues.": "In completed years.",
 "En attente": "Pending",
 "En cours": "In progress",
 "En dessous, il faut commander.": "Below that, it must be ordered.",
 "En pause": "Paused",
 "En savoir plus": "Learn more",
 "En validation": "Being approved",
 "En-tête d''un document": "Document header",
 "En-tête d''un domaine": "Domain header",
 "En-tête enregistré": "Header saved",
 "En-tête enregistré : il s’imprime sur l’aperçu A4 de chaque dossier de ce document.": "Header saved: it is printed on the A4 preview of every dossier of this document.",
 "En-tête enregistré : il s’imprime sur l’aperçu A4 des documents du domaine.": "Header saved: it is printed on the A4 preview of the domain''s documents.",
 "En-tête et logo": "Header and logo",
 "En-tête et logo — {}": "Header and logo — {}",
 "En-tête et logo — {} — AXΨL": "Header and logo — {} — AXΨL",
 "English": "English",
 "Enregistrement": "Save",
 "Enregistrement d''un modèle dans la bibliothèque": "Template saved in the library",
 "Enregistrement impossible : {}": "Cannot save: {}",
 "Enregistrer": "Save",
 "Enregistrer comme modèle": "Save as a template",
 "Enregistrer la signature": "Save the signature",
 "Enregistrer le brouillon": "Save the draft",
 "Enregistrer le document": "Save the document",
 "Enregistrer le dossier": "Save the dossier",
 "Enregistrer le dossier sous le nom :": "Save the dossier under the name:",
 "Enregistrer le modèle": "Save the template",
 "Enregistrer les taux": "Save the rates",
 "Enregistrer l’en-tête": "Save the header",
 "Enregistrer sous": "Save as",
 "Enregistrer sous…": "Save as…",
 "Enregistrer « {} » comme modèle": "Save “{}” as a template",
 "Enregistrez le dossier avant de le soumettre.": "Save the dossier before submitting it.",
 "Enregistrez vos modifications avant de soumettre le dossier.": "Save your changes before submitting the dossier.",
 "Enregistré": "Saved",
 "Enregistré : toutes les valeurs sont valides.{}": "Saved: all values are valid.{}",
 "Enregistrés depuis vos documents (« Enregistrer comme modèle »).": "Saved from your documents (“Save as a template”).",
 "Enter": "Enter",
 "Entreprise": "Company",
 "Entrée": "Entry",
 "Envoyer le message": "Send the message",
 "Envoyer ma demande": "Send my request",
 "Erreur : {}": "Error: {}",
 "Escape": "Escape",
 "Espace : {}": "Storage: {}",
 "Espèces": "Cash",
 "Etudiant{}": "Student{}",
 "Euro": "Euro",
 "Exceptionnel": "Exceptional",
 "Explication": "Explanation",
 "Explication (facultative)": "Explanation (optional)",
 "Explication : {} [tous niveaux]": "Explanation: {} [all levels]",
 "Explication : {} [{}]": "Explanation: {} [{}]",
 "Explication du champ": "Field explanation",
 "Explications « Pourquoi ce champ ? »": "“Why this field?” explanations",
 "Export": "Export",
 "Export CSV": "CSV export",
 "Exporter en CSV": "Export to CSV",
 "F CFA": "CFA F",
 "Facteur de risque démographique utilisé pour l''analyse prédictive.": "Demographic risk factor used for predictive analysis.",
 "Facture": "Invoice",
 "Facture client : articles, totaux HT, TVA et TTC calculés, mode de paiement.": "Customer invoice: items, calculated totals before tax, VAT and including tax, payment method.",
 "Factures, devis, dossiers et formulaires.": "Invoices, quotes, dossiers and forms.",
 "Facultatif": "Optional",
 "Fait à": "Done at",
 "Faits": "Facts",
 "Favorable": "Favourable",
 "Feb": "Feb",
 "Fermer la session": "Close the session",
 "Fermer la session de {}": "Close the session of {}",
 "Fermeture d''une session": "Session closed",
 "Feuille A4": "A4 sheet",
 "Fiche client": "Customer record",
 "Fiche d''inscription": "Registration form",
 "Fiche de stock": "Stock record",
 "Fiche de {} :": "{} record:",
 "Fiche employé": "Employee record",
 "Fiche patient": "Patient record",
 "Fiche étudiant": "Student record",
 "Fichier de domaine illisible : {}": "Unreadable domain file: {}",
 "Fichier de sauvegarde (.json)": "Backup file (.json)",
 "Fichier illisible : {}": "Unreadable file: {}",
 "Fichier introuvable.": "File not found.",
 "Fichier refusé : seuls les PDF et les images PNG, JPEG ou WebP sont acceptés.": "File refused: only PDFs and PNG, JPEG or WebP images are accepted.",
 "Fichier retiré.": "File removed.",
 "Filière": "Programme",
 "Fill in this form: the administrator reviews every request and sends you your credentials. No account is created automatically.": "Fill in this form: the administrator reviews every request and sends you your credentials. No account is created automatically.",
 "Filtrer": "Filter",
 "Filtrer le journal": "Filter the log",
 "Fin du contrat": "End of contract",
 "Finance": "Finance",
 "Firefox": "Firefox",
 "Format": "Format",
 "Format :": "Format:",
 "Format attendu : {} ({}).": "Expected format: {} ({}).",
 "Format invalide pour « {} » : 0 pour un chiffre, A pour une lettre, * pour l''un ou l''autre, et entre eux des espaces, tirets, points ou / (40 caractères au plus).": "Invalid format for “{}”: 0 for a digit, A for a letter, * for either, and between them spaces, dashes, dots or / (40 characters at most).",
 "Formation": "Training",
 "Formulaire": "Form",
 "Formulaire du dossier": "Dossier form",
 "Formulaire vierge": "Blank form",
 "Formule": "Formula",
 "Formule « {} » : {}.": "Formula “{}”: {}.",
 "Fournisseur": "Supplier",
 "Fournitures": "Supplies",
 "Frais": "Fees",
 "Frais d''inscription": "Registration fees",
 "Frais payés": "Fees paid",
 "Framework {A,X,Ψ,L}": "Framework {A,X,Ψ,L}",
 "Franc CFA (Afrique centrale)": "CFA franc (Central Africa)",
 "Franc CFA (Afrique de l''Ouest)": "CFA franc (West Africa)",
 "Franc comorien": "Comorian franc",
 "Franc suisse": "Swiss franc",
 "Français": "Français",
 "Full name": "Full name",
 "Féminin": "Female",
 "GET, POST, DELETE, OPTIONS": "GET, POST, DELETE, OPTIONS",
 "Genre": "Gender",
 "Gestion de projet": "Project management",
 "Gestion des équipes": "Team management",
 "Gestion documentaire": "Document management",
 "Glisser pour déplacer (ou ↑ ↓)": "Drag to move (or ↑ ↓)",
 "Groupe sanguin": "Blood group",
 "Général": "General",
 "Haute": "High",
 "Help": "Help",
 "Heure": "Time",
 "Historique": "History",
 "Historique ({})": "History ({})",
 "Historique : rien pour l’instant": "History: nothing yet",
 "Historique clinique utilisé pour l''interprétation des symptômes actuels.": "Clinical history used to interpret current symptoms.",
 "Historique Ψ": "Ψ history",
 "Home": "Home",
 "Horaires": "Opening hours",
 "Horodatage système pour le calcul de la durée moyenne de séjour (DMS).": "System timestamp for calculating the average length of stay (ALOS).",
 "Host": "Host",
 "Hébergement": "Accommodation",
 "I agree that this information is used to reply to me (see": "I agree that this information is used to reply to me (see",
 "Identifiant": "Login",
 "Identifiant (NIF, STAT, CIN…)": "Identifier (NIF, STAT, CIN…)",
 "Identifiant civil pour les registres universitaires.": "Civil identifier for university registers.",
 "Identifiant de domaine invalide : {}": "Invalid domain identifier: {}",
 "Identifiant de la personne": "The person''s login",
 "Identifiant de session pour les examens et services numériques.": "Session identifier for exams and digital services.",
 "Identifiant de sécurité pour l''authentification SSO.": "Security identifier for SSO authentication.",
 "Identifiant du compte": "Account login",
 "Identifiant du premier administrateur": "First administrator''s login",
 "Identifiant ou mot de passe incorrect.": "Incorrect login or password.",
 "Identifiant pivot pour la corrélation du dossier civil.": "Pivot identifier for correlating the civil file.",
 "Identifiant technique": "Technical identifier",
 "Identique à la description actuelle.": "Identical to the current description.",
 "Identité": "Identity",
 "Identité, contact d''urgence et informations médicales, selon le niveau de l''utilisateur.": "Identity, emergency contact and medical information, according to the user''s level.",
 "Il faut au moins un niveau.": "At least one level is needed.",
 "Il faut garder au moins un administrateur actif.": "At least one active administrator must be kept.",
 "Image": "Image",
 "Image PNG, JPEG ou WebP attendue.": "PNG, JPEG or WebP image expected.",
 "Image attendue.": "Image expected.",
 "Image de la page publique": "Public page image",
 "Image illisible.": "Unreadable image.",
 "Image introuvable : envoyez-la de nouveau.": "Image not found: send it again.",
 "Image introuvable.": "Image not found.",
 "Image refusée : seuls les formats PNG, JPEG et WebP sont acceptés.": "Image refused: only PNG, JPEG and WebP formats are accepted.",
 "Image trop lourde : 500 Ko au plus.": "Image too large: 500 KB at most.",
 "Important": "Important",
 "Impossible d''enregistrer : ces champs affichent une saisie refusée (l''objet garde l''ancienne valeur) :{}": "Cannot save: these fields show a refused entry (the object keeps the old value):{}",
 "Impossible d''enregistrer, champs invalides :{}": "Cannot save, invalid fields:{}",
 "Impossible d’enregistrer, champs invalides : {}": "Cannot save, invalid fields: {}",
 "Imprimer / Enregistrer en PDF": "Print / Save as PDF",
 "Imprimé en bas de chaque page : mentions légales, RIB, adresse… (3 lignes au plus).": "Printed at the bottom of each page: legal notices, bank details, address… (3 lines at most).",
 "Imprimé en haut de l’aperçu A4 de chaque dossier, à la place du titre.": "Printed at the top of the A4 preview of each dossier, instead of the title.",
 "Imprimé le {}": "Printed on {}",
 "Indicateur de flux patient pour la gestion de la capacité litière.": "Patient flow indicator for bed capacity management.",
 "Indicateur de performance pour le suivi pédagogique.": "Performance indicator for academic follow-up.",
 "Indicateur de profil social pour les statistiques ministérielles.": "Social profile indicator for ministry statistics.",
 "Indicateur métabolique pilotant les algorithmes de pharmacocinétique.": "Metabolic indicator driving pharmacokinetic algorithms.",
 "Indicateur pour déclencher des alertes spécifiques (pédiatrie/gériatrie).": "Indicator to trigger specific alerts (paediatrics/geriatrics).",
 "Indicateurs": "Indicators",
 "Indique si vous avez besoin d''une attention immédiate.": "Indicates whether you need immediate attention.",
 "Indique si vous bénéficiez d''une aide financière.": "Indicates whether you receive financial aid.",
 "Indiquez le premier administrateur de l''organisation.": "Enter the organisation''s first administrator.",
 "Information": "Information",
 "Information biologique pour votre suivi.": "Biological information for your follow-up.",
 "Informations": "Information",
 "Informations médicales": "Medical information",
 "Informatique": "IT",
 "Input is conflicting with concurrent modification": "Input is conflicting with concurrent modification",
 "Input is required but no input given": "Input is required but no input given",
 "Input must be above or equal to": "Input must be above or equal to",
 "Input must be above or equeal to": "Input must be above or equeal to",
 "Input must be below or equal to": "Input must be below or equal to",
 "Input must be between": "Input must be between",
 "Inscription d''un élève ou d''un étudiant : identité, formation, responsable, frais.": "Registration of a pupil or student: identity, programme, guardian, fees.",
 "Installation d''AXΨL": "AXΨL installation",
 "Installation d’AXΨL": "AXΨL installation",
 "Instructions pharmacologiques actives soumises à prescription.": "Active pharmacological instructions subject to prescription.",
 "Interprétation clinique protégée par le secret professionnel.": "Clinical interpretation protected by professional secrecy.",
 "Invalid email address: for example name@example.com.": "Invalid email address: for example name@example.com.",
 "Invalid input given": "Invalid input given",
 "Iterations": "Iterations",
 "Jamais publié : chacun voit l’accueil par défaut.": "Never published: everyone sees the default home page.",
 "Jamais publiée : les visiteurs voient la page par défaut.": "Never published: visitors see the default page.",
 "Jan": "Jan",
 "Joignez un fichier.": "Attach a file.",
 "Jour et heure de votre arrivée à l''hôpital.": "Day and time of your arrival at the hospital.",
 "Journal": "Log",
 "Journal du dossier : saisies et actions": "Dossier log: entries and actions",
 "Journal — AXΨL": "Log — AXΨL",
 "Jul": "Jul",
 "Jun": "Jun",
 "J’accepte que ces informations servent à me répondre (voir": "I agree that this information is used to reply to me (see",
 "J’ai noté": "Noted",
 "J’ai relu cette proposition et je l’approuve": "I have read this proposal and I approve it",
 "Kg": "Kg",
 "L''en-tête a au plus 12 lignes d''informations.": "The header has at most 12 lines of information.",
 "L''essentiel en quelques lignes, pour qui ne lira que cela.": "The essentials in a few lines, for those who will read only that.",
 "L''identifiant a de 2 à 40 caractères.": "The login has 2 to 40 characters.",
 "L''identifiant commence par une lettre minuscule.": "The login starts with a lowercase letter.",
 "L''identifiant ne contient que des lettres minuscules sans accent, des chiffres, et . _": "The login contains only lowercase letters without accents, digits, and . _",
 "L''identifiant « {} » doit avoir un format (par exemple 0000000000).": "The identifier “{}” must have a format (for example 0000000000).",
 "L''identifiant « {} » est déjà pris.": "The login “{}” is already taken.",
 "L''invitation à se connecter ou à demander un compte.": "The invitation to sign in or request an account.",
 "L''organisation principale ne se suspend pas.": "The main organisation cannot be suspended.",
 "L''organisation « {} » est suspendue : adressez-vous à l''administrateur de la plateforme.": "The organisation “{}” is suspended: contact the platform administrator.",
 "La colonne calculée « {} » n''a pas de formule.": "The calculated column “{}” has no formula.",
 "La colonne n° {} du tableau « {} » n''a pas de nom.": "Column no. {} of the table “{}” has no name.",
 "La colonne {} du tableau « {} » n’a pas de nom.": "Column {} of the table “{}” has no name.",
 "La colonne « {} » cite [{}] : ce doit être une colonne placée avant elle.": "The column “{}” cites [{}]: it must be a column placed before it.",
 "La colonne « {} » cite [{}], qui n''est pas un nombre.": "The column “{}” cites [{}], which is not a number.",
 "La colonne « {} » doit proposer au moins un choix.": "The column “{}” must offer at least one choice.",
 "La colonne « {} » ne peut citer que des colonnes de la même ligne.": "The column “{}” can only cite columns of the same row.",
 "La colonne « {} » n’a pas de formule.": "The column “{}” has no formula.",
 "La conclusion médicale sur votre état.": "The medical conclusion about your condition.",
 "La configuration de la page publique est attendue.": "The public page configuration is expected.",
 "La configuration du portail est attendue.": "The portal configuration is expected.",
 "La date doit être le {} ou après.": "The date must be {} or later.",
 "La date doit être le {} ou avant.": "The date must be {} or earlier.",
 "La description de « {} » est trop longue (300 caractères au plus).": "The description of “{}” is too long (300 characters at most).",
 "La description du domaine est trop longue (500 caractères au plus).": "The domain description is too long (500 characters at most).",
 "La description dépasse 2000 caractères.": "The description exceeds 2000 characters.",
 "La fin ne peut pas précéder le début.": "The end cannot be before the start.",
 "La fin prévue suit le début du projet.": "The planned end follows the project start.",
 "La langue des documents de l’organisation. Chacun choisit la langue de son interface (FR/EN en haut de la page).": "The language of the organisation''s documents. Each person chooses the language of their interface (FR/EN at the top of the page).",
 "La liste « {} » doit proposer au moins un choix.": "The list “{}” must offer at least one choice.",
 "La moyenne doit être comprise entre 0 et 20.": "The average must be between 0 and 20.",
 "La personne ou l''entreprise facturée.": "The person or company invoiced.",
 "La personne à appeler si besoin.": "The person to call if needed.",
 "La personne à prévenir, avec son numéro.": "The person to notify, with their number.",
 "La proposition de l''assistant est invalide : {}": "The assistant''s proposal is invalid: {}",
 "La proposition de l''assistant n''est pas une description.": "The assistant''s proposal is not a description.",
 "La proposition de l’assistant remplace les champs du studio (rien n’est encore enregistré).": "The assistant''s proposal replaces the studio''s fields (nothing is saved yet).",
 "La recopie {} de « {} » est incomplète.": "Copy {} of “{}” is incomplete.",
 "La référence « {} » : lien « {} » inconnu (copie ou dynamique).": "The reference “{}”: unknown link “{}” (copy or dynamic).",
 "La référence « {} » affiche au plus 6 champs.": "The reference “{}” shows at most 6 fields.",
 "La référence « {} » cite le champ « {} », que le document cité n''a pas.": "The reference “{}” cites the field “{}”, which the cited document does not have.",
 "La référence « {} » cite plusieurs fiches : elle ne recopie rien (de laquelle ?).": "The reference “{}” cites several records: it copies nothing (from which one?).",
 "La référence « {} » cite un document inconnu : {}.": "The reference “{}” cites an unknown document: {}.",
 "La référence « {} » doit nommer le document cité.": "The reference “{}” must name the cited document.",
 "La référence « {} » ne peut pas recopier dans le numéro « {} ».": "The reference “{}” cannot copy into the number “{}”.",
 "La référence « {} » ne peut pas recopier dans « {} » (tableau, calcul, référence, fichier, image ou signature).": "The reference “{}” cannot copy into “{}” (table, calculation, reference, file, image or signature).",
 "La référence « {} » recopie au plus 20 champs.": "The reference “{}” copies at most 20 fields.",
 "La référence « {} » recopie dans « {} », qui n''existe pas.": "The reference “{}” copies into “{}”, which does not exist.",
 "La référence « {} » recopie deux fois dans « {} ».": "The reference “{}” copies twice into “{}”.",
 "La signature de la personne qui atteste, tracée à l''écran.": "The signature of the person certifying, drawn on the screen.",
 "La signature est obligatoire.": "The signature is required.",
 "La valeur doit être au moins {}.": "The value must be at least {}.",
 "La valeur doit être au plus {}.": "The value must be at most {}.",
 "La valeur doit être comprise entre {1} et {2}.": "The value must be between {1} and {2}.",
 "La valeur doit être inférieure ou égale à {1}.": "The value must be less than or equal to {1}.",
 "La valeur doit être supérieure ou égale à {1}.": "The value must be greater than or equal to {1}.",
 "La valeur par défaut de « {} » doit être l''un des choix de la liste.": "The default value of “{}” must be one of the list''s choices.",
 "La valeur par défaut de « {} » doit être la date du jour ou une date AAAA-MM-JJ.": "The default value of “{}” must be today''s date or a YYYY-MM-DD date.",
 "La valeur par défaut de « {} » doit être oui ou non.": "The default value of “{}” must be yes or no.",
 "La valeur par défaut de « {} » doit être un nombre entier.": "The default value of “{}” must be a whole number.",
 "La valeur par défaut de « {} » doit être un nombre.": "The default value of “{}” must be a number.",
 "La valeur par défaut de « {} » doit être un texte.": "The default value of “{}” must be a text.",
 "Laissez vide : AXΨL en tire un au hasard. La personne le change à sa première connexion.": "Leave empty: AXΨL draws one at random. The person changes it at their first sign-in.",
 "Language": "Language",
 "Langue": "Language",
 "Langue de l''interface": "Interface language",
 "Langue inconnue : {} (fr ou en).": "Unknown language: {} (fr or en).",
 "Langue inconnue : « {} ».": "Unknown language: “{}”.",
 "Langues": "Languages",
 "Largeur": "Width",
 "Le": "On",
 "Le bandeau du haut : accroche, texte, image et boutons.": "The top banner: tagline, text, image and buttons.",
 "Le bloc « {} » apparaît deux fois.": "The block “{}” appears twice.",
 "Le calcul « {} » cite [{}] : ce champ n''existe pas.": "The calculation “{}” cites [{}]: this field does not exist.",
 "Le calcul « {} » cite [{}] : ce tableau n''existe pas.": "The calculation “{}” cites [{}]: this table does not exist.",
 "Le calcul « {} » cite [{}], qui n''est pas un nombre.": "The calculation “{}” cites [{}], which is not a number.",
 "Le calcul « {} » cite [{}].[{}] : cette colonne n''existe pas.": "The calculation “{}” cites [{}].[{}]: this column does not exist.",
 "Le calcul « {} » cite [{}].[…], qui n''est pas un tableau.": "The calculation “{}” cites [{}].[…], which is not a table.",
 "Le calcul « {} » cite la colonne [{}], qui n''est pas un nombre.": "The calculation “{}” cites the column [{}], which is not a number.",
 "Le calcul « {} » n''a pas de formule.": "The calculation “{}” has no formula.",
 "Le calcul « {} » n’a pas de formule.": "The calculation “{}” has no formula.",
 "Le champ": "The field",
 "Le champ n° {} n''a pas de libellé.": "Field no. {} has no label.",
 "Le champ {} n’a pas de libellé.": "Field {} has no label.",
 "Le champ « {} » ne peut pas avoir de valeur par défaut.": "The field “{}” cannot have a default value.",
 "Le commentaire est vide.": "The comment is empty.",
 "Le compte « {} » changera son mot de passe à sa première connexion.": "The account “{}” will change its password at its first sign-in.",
 "Le contenu du fichier est illisible.": "The file''s content is unreadable.",
 "Le contenu du fichier manque.": "The file''s content is missing.",
 "Le contrôle {} compare un champ à lui-même.": "Check {} compares a field with itself.",
 "Le contrôle {} doit nommer deux champs.": "Check {} must name two fields.",
 "Le corps de la requête n''est pas du JSON valide.": "The request body is not valid JSON.",
 "Le document": "The document",
 "Le document cité par « {} » a un nom trop long.": "The document cited by “{}” has too long a name.",
 "Le document n’est pas encore enregistré": "The document is not saved yet",
 "Le document sera ajouté au domaine « {} ». Vous pourrez ensuite le modifier.": "The document will be added to the domain “{}”. You can then change it.",
 "Le document « {} » cite ce document : retirez d''abord sa référence.": "The document “{}” cites this document: first remove its reference.",
 "Le domaine doit avoir au moins un champ.": "The domain must have at least one field.",
 "Le domaine doit avoir un nom.": "The domain must have a name.",
 "Le domaine « {} » est archivé : on n''y range plus de documents.": "The domain “{}” is archived: no more documents are placed in it.",
 "Le domaine « {} » est {} : on n''y crée plus de dossiers.": "The domain “{}” is {}: no more dossiers are created in it.",
 "Le dossier choisira l’une de ses fiches, par exemple le client d’une facture.": "The dossier will choose one of its records, for example the customer of an invoice.",
 "Le dossier est archivé : il ne changera plus.": "The dossier is archived: it will no longer change.",
 "Le dossier est validé et verrouillé : pour le changer, il faudra le rouvrir.": "The dossier is approved and locked: to change it, it will have to be reopened.",
 "Le dossier et son fichier sont supprimés définitivement.": "The dossier and its file are deleted permanently.",
 "Le dossier n''est pas complet : {} champs sont à corriger.": "The dossier is not complete: {} fields need correcting.",
 "Le dossier n''est pas complet : « {} » est à corriger.": "The dossier is not complete: “{}” needs correcting.",
 "Le dossier part en validation et ne se modifie plus, sauf si vous retirez la soumission.": "The dossier goes for approval and can no longer be changed, unless you withdraw the submission.",
 "Le dossier redevient modifiable, avec votre commentaire, pour être corrigé puis soumis à nouveau.": "The dossier becomes editable again, with your comment, to be corrected and then submitted again.",
 "Le dossier redevient un brouillon modifiable.": "The dossier becomes an editable draft again.",
 "Le dossier redevient un brouillon modifiable. Dites pourquoi : cela reste dans son historique.": "The dossier becomes an editable draft again. Say why: it stays in its history.",
 "Le dossier « {} » existe déjà.": "The dossier “{}” already exists.",
 "Le dossier « {} » existe déjà. Le remplacer ?": "The dossier “{}” already exists. Replace it?",
 "Le fichier dépasse la taille permise ({}).": "The file exceeds the allowed size ({}).",
 "Le fichier est vide.": "The file is empty.",
 "Le fichier n''est pas une image PNG, JPEG ou WebP.": "The file is not a PNG, JPEG or WebP image.",
 "Le format de l’identifiant « {} » n’est pas valide : 0 pour un chiffre, A pour une lettre, * pour l’un ou l’autre.": "The format of the identifier “{}” is not valid: 0 for a digit, A for a letter, * for either.",
 "Le format de numérotation est trop long (40 caractères au plus).": "The numbering format is too long (40 characters at most).",
 "Le format de numérotation est vide.": "The numbering format is empty.",
 "Le format « {} » doit contenir le compteur : {0000} ou {N}.": "The format “{}” must contain the counter: {0000} or {N}.",
 "Le formulaire est attendu.": "The form is expected.",
 "Le libellé « {} » est trop long (80 caractères au plus).": "The label “{}” is too long (80 characters at most).",
 "Le logo SVG est trop lourd (200 Ko au plus).": "The SVG logo is too large (200 KB at most).",
 "Le logo doit être une image PNG, JPEG, WebP ou SVG (500 Ko au plus).": "The logo must be a PNG, JPEG, WebP or SVG image (500 KB at most).",
 "Le logo doit être une image PNG, JPEG, WebP ou SVG.": "The logo must be a PNG, JPEG, WebP or SVG image.",
 "Le logo est trop lourd (500 Ko au plus).": "The logo is too large (500 KB at most).",
 "Le logo est trop lourd, même réduit (500 Ko au plus).": "The logo is too large, even reduced (500 KB at most).",
 "Le message de l''administration.": "The administration''s message.",
 "Le modèle garde la structure, les champs, les règles, les calculs, les explications, les niveaux d’accès et l’en-tête. Jamais les dossiers ni les valeurs saisies.": "The template keeps the structure, fields, rules, calculations, explanations, access levels and header. Never the dossiers or the entered values.",
 "Le montant, dans la devise du document.": "The amount, in the document''s currency.",
 "Le mot de passe a au plus 200 caractères.": "The password has at most 200 characters.",
 "Le mot de passe actuel est incorrect.": "The current password is incorrect.",
 "Le mot de passe doit avoir au moins 12 caractères.": "The password must have at least 12 characters.",
 "Le mot de passe ne doit pas répéter un seul caractère.": "The password must not repeat a single character.",
 "Le mot de passe ne doit pas être l''identifiant.": "The password must not be the login.",
 "Le nom a au plus 80 caractères.": "The name has at most 80 characters.",
 "Le nom de l''en-tête est trop long (120 caractères au plus).": "The header name is too long (120 characters at most).",
 "Le nom de l''organisation est trop long (120 caractères au plus).": "The organisation name is too long (120 characters at most).",
 "Le nom de la personne ou de l''organisation concernée.": "The name of the person or organisation concerned.",
 "Le nom de votre docteur.": "Your doctor''s name.",
 "Le nom du domaine est trop long (80 caractères au plus).": "The domain name is too long (80 characters at most).",
 "Le nom du modèle est trop long (80 caractères au plus).": "The template name is too long (80 characters at most).",
 "Le nom d’un métier, d’un service ou d’une activité.": "The name of a trade, a department or an activity.",
 "Le numéro d''identification fiscale, pour les factures.": "The tax identification number, for invoices.",
 "Le parent ou le tuteur à contacter.": "The parent or guardian to contact.",
 "Le pied de page a au plus 3 lignes.": "The footer has at most 3 lines.",
 "Le pied de page est trop long (300 caractères au plus).": "The footer is too long (300 characters at most).",
 "Le portail de votre organisation.": "Your organisation''s portal.",
 "Le prénom, tel qu''il figure sur la pièce d''identité.": "The first name, as it appears on the identity document.",
 "Le serveur ne répond pas : réessayez dans un instant.": "The server is not responding: try again in a moment.",
 "Le tableau « {} » a au plus 12 colonnes.": "The table “{}” has at most 12 columns.",
 "Le tableau « {} » a deux colonnes « {} ».": "The table “{}” has two “{}” columns.",
 "Le tableau « {} » doit avoir au moins une colonne.": "The table “{}” must have at least one column.",
 "Le taux « {} » doit être un pourcentage entre 0 et 100.": "The rate “{}” must be a percentage between 0 and 100.",
 "Le taux « {} » est en double.": "The rate “{}” is duplicated.",
 "Le titre d''une case de signature est trop long (60 caractères au plus).": "The title of a signature box is too long (60 characters at most).",
 "Le titre imprimé est trop long (80 caractères au plus).": "The printed title is too long (80 characters at most).",
 "Leave empty": "Leave empty",
 "Lecteur": "Reader",
 "Lecture seule : votre rôle ({}) ne permet pas de modifier ce dossier.": "Read only: your role ({}) does not allow changing this dossier.",
 "Les actualités et les annonces officielles en cours de publication.": "News and official announcements currently published.",
 "Les alertes en cours (maintenance, rappel…).": "Current alerts (maintenance, reminder…).",
 "Les blocs de dossiers (tâches, indicateurs, récents) montrent ici vos propres dossiers.": "The dossier blocks (tasks, indicators, recent) show your own dossiers here.",
 "Les calculs forment une boucle : {}.": "The calculations form a loop: {}.",
 "Les calculs les citent entre accolades :": "Calculations cite them between braces:",
 "Les deux mots de passe ne sont pas identiques.": "The two passwords are not identical.",
 "Les documents de l''organisation": "The organisation''s documents",
 "Les documents déjà créés d’après ce modèle restent.": "Documents already created from this template remain.",
 "Les dossiers de ce document suivent la nouvelle description ; leurs valeurs sont gardées par libellé.": "This document''s dossiers follow the new description; their values are kept by label.",
 "Les dossiers modifiés récemment et les liens utiles.": "Recently changed dossiers and useful links.",
 "Les dossiers par statut.": "Dossiers by status.",
 "Les dossiers à valider ou à corriger.": "Dossiers to approve or correct.",
 "Les messages et les demandes de compte envoyés depuis la page publique. {}.": "Messages and account requests sent from the public page. {}.",
 "Les médicaments que vous devez prendre.": "The medicines you must take.",
 "Les nouvelles de l''organisation.": "The organisation''s news.",
 "Les raccourcis choisis, selon les droits de chacun.": "The chosen shortcuts, according to each person''s rights.",
 "Les secteurs servis par la plateforme.": "The sectors served by the platform.",
 "Les événements à venir.": "Upcoming events.",
 "Lettres minuscules sans accent, chiffres, . _": "Lowercase letters without accents, digits, . _",
 "Lettres minuscules sans accent, chiffres, . _ - ; par exemple : doris.": "Lowercase letters without accents, digits, . _ - ; for example: doris.",
 "Level: {} → {}": "Level: {} → {}",
 "Libellé": "Label",
 "Lien : vidéo, article (https://…)": "Link: video, article (https://…)",
 "Lien dynamique : suivent la fiche, en lecture seule ici": "Dynamic link: they follow the record, read-only here",
 "Lien {}": "Link {}",
 "Lien {} : donnez-lui un titre.": "Link {}: give it a title.",
 "Lien « {} » : adresse trop longue.": "Link “{}”: address too long.",
 "Lien « {} » : une adresse commençant par / ou https:// est attendue.": "Link “{}”: an address starting with / or https:// is expected.",
 "Liens utiles": "Useful links",
 "Liens utiles (bloc « Documents »)": "Useful links (“Documents” block)",
 "Lieu": "Place",
 "Light": "Light",
 "Ligne {} : une ligne est attendue.": "Row {}: a row is expected.",
 "Ligne {}, « {} » :": "Row {}, “{}”:",
 "Ligne {}, « {} » : choisissez dans la liste.": "Row {}, “{}”: choose from the list.",
 "Ligne {}, « {} » : trop de chiffres après la virgule pour cette devise.": "Row {}, “{}”: too many decimal places for this currency.",
 "Ligne {}, « {} » : un nombre est attendu.": "Row {}, “{}”: a number is expected.",
 "Ligne {}, « {} » : une date est attendue.": "Row {}, “{}”: a date is expected.",
 "Linux": "Linux",
 "Liste": "List",
 "Liste de choix": "Choice list",
 "Liste de choix (un seul)": "Choice list (single)",
 "Liste de taux attendue.": "List of rates expected.",
 "Liste multiple": "Multiple list",
 "Liste à choix multiples": "Multiple choice list",
 "Litre": "Litre",
 "Livraison souhaitée": "Requested delivery",
 "Livre sterling": "Pound sterling",
 "Lié à : {}": "Linked to: {}",
 "Logo": "Logo",
 "Logo actuel": "Current logo",
 "Logo choisi": "Chosen logo",
 "Logo de l’organisation": "Organisation logo",
 "Longueur invalide pour « {} » : un nombre entier entre 0 et 10000.": "Invalid length for “{}”: a whole number between 0 and 10000.",
 "Longueur maximale": "Maximum length",
 "Longueur minimale": "Minimum length",
 "L’accueil n’a encore aucun bloc.": "The home page has no block yet.",
 "L’en-tête de ce document seulement. Laissé vide, c’est celui du domaine « {} » qui s’imprime.": "This document''s header only. Left empty, the header of the domain “{}” is printed.",
 "L’en-tête de tout le domaine : imprimé en haut de l’aperçu A4 de chacun de ses documents, sauf ceux qui ont le leur.": "The header of the whole domain: printed at the top of the A4 preview of each of its documents, except those that have their own.",
 "L’en-tête n’est pas enregistré": "The header is not saved",
 "L’identifiant est à remplir.": "The login must be filled in.",
 "L’organisation, la sauvegarde des données et l’état du serveur.": "The organisation, data backup and server status.",
 "Madagascar": "Madagascar",
 "Maladie": "Illness",
 "Malagasy": "Malagasy",
 "Mar": "Mar",
 "Marquer comme traité": "Mark as handled",
 "Masculin": "Male",
 "Masquée": "Hidden",
 "Maternité": "Maternity",
 "Matricule": "Staff number",
 "Matériel": "Equipment",
 "May": "May",
 "Menu": "Menu",
 "Merci. L’administrateur étudie votre demande et vous transmettra vos identifiants à l’adresse indiquée.": "Thank you. The administrator is reviewing your request and will send your credentials to the address given.",
 "Merci. Nous vous répondrons à l’adresse indiquée.": "Thank you. We will reply to the address given.",
 "Mes dossiers": "My dossiers",
 "Mes tâches": "My tasks",
 "Message": "Message",
 "Message de bienvenue": "Welcome message",
 "Message envoyé": "Message sent",
 "Message marqué comme traité.": "Message marked as handled.",
 "Message ou demande de compte reçu": "Message or account request received",
 "Message sent": "Message sent",
 "Message si ce n’est pas le cas": "Message if it is not the case",
 "Message traité": "Message handled",
 "Mise en page de l’impression": "Print layout",
 "Mobile money": "Mobile money",
 "Mode de paiement": "Payment method",
 "Modification": "Change",
 "Modification d''un compte": "Account changed",
 "Modification d''un document": "Document changed",
 "Modification d''un domaine": "Domain changed",
 "Modification d''une organisation": "Organisation changed",
 "Modification des paramètres": "Settings changed",
 "Modification Ψ de la structure": "Ψ change of the structure",
 "Modification Ψ inconnue : {}": "Unknown Ψ change: {}",
 "Modifications non enregistrées": "Unsaved changes",
 "Modifier": "Edit",
 "Modifier ce champ (Ψ)": "Edit this field (Ψ)",
 "Modifier l''explication": "Edit the explanation",
 "Modifier l''explication… (Ψ)": "Edit the explanation… (Ψ)",
 "Modifier la page publique": "Edit the public page",
 "Modifier la page publique — AXΨL": "Edit the public page — AXΨL",
 "Modifier le compte de {}": "Edit {}''s account",
 "Modifier le document": "Edit the document",
 "Modifier le domaine": "Edit the domain",
 "Modifier le label": "Edit the label",
 "Modifier l’accueil": "Edit the home page",
 "Modifier l’accueil — AXΨL": "Edit the home page — AXΨL",
 "Modifier l’explication": "Edit the explanation",
 "Modifier l’explication…": "Edit the explanation…",
 "Modifier un champ existant": "Edit an existing field",
 "Modifier « {} »": "Edit “{}”",
 "Modifié": "Changed",
 "Modifié du": "Changed from",
 "Modifié le": "Changed on",
 "Modifié par": "Changed by",
 "Modifiés récemment": "Recently changed",
 "Modèle inconnu : {}.": "Unknown template: {}.",
 "Modèle « {} » ajouté à la bibliothèque{}": "Template “{}” added to the library{}",
 "Modèle « {} » retiré.": "Template “{}” removed.",
 "Modèle à compléter et à faire valider avant publication. Données collectées : les informations que vous saisissez dans les formulaires « Contact » et « Demander un compte » (nom, adresse e-mail, téléphone, organisation, message). Usage : vous répondre et, si votre demande est acceptée, créer votre compte. Elles ne sont ni vendues ni transmises à des tiers. Conservation : [durée à préciser]. Vos droits : vous pouvez demander l''accès, la rectification ou la suppression de vos données en nous écrivant depuis la page Contact.": "Template to complete and have approved before publication. Data collected: the information you enter in the “Contact” and “Request an account” forms (name, email address, phone, organisation, message). Use: to reply to you and, if your request is accepted, to create your account. It is neither sold nor passed on to third parties. Retention: [period to be specified]. Your rights: you can request access to, correction or deletion of your data by writing to us from the Contact page.",
 "Modèles de votre organisation": "Your organisation''s templates",
 "Modèles partagés": "Shared templates",
 "Modèles prêts": "Ready-made templates",
 "Mois": "Month",
 "Mon espace": "My workspace",
 "Mon espace — AXΨL": "My workspace — AXΨL",
 "Montant": "Amount",
 "Montant (avec devise)": "Amount (with currency)",
 "Montant Bourse": "Scholarship Amount",
 "Montant total": "Total amount",
 "Monter la rubrique {}": "Move section {} up",
 "Monter la section {}": "Move section {} up",
 "Monter le bloc {}": "Move block {} up",
 "Monter le champ {}": "Move field {} up",
 "Mot de passe": "Password",
 "Mot de passe (facultatif)": "Password (optional)",
 "Mot de passe actuel": "Current password",
 "Mot de passe changé.": "Password changed.",
 "Mot de passe de « {} » réinitialisé.": "Password of “{}” reset.",
 "Mot de passe initial (facultatif)": "Initial password (optional)",
 "Mot de passe temporaire :": "Temporary password:",
 "Mot de passe temporaire de « {} », à lui transmettre (il ne sera plus affiché) : {}. Il le changera à sa première connexion.": "Temporary password of “{}”, to pass on to them (it will not be shown again): {}. They will change it at their first sign-in.",
 "Mot de passe à changer": "Password to change",
 "Motif": "Reason",
 "Mouvements": "Movements",
 "Moyenne": "Average",
 "Moyenne générale": "Overall average",
 "My workspace": "My workspace",
 "Mètre": "Metre",
 "Médecin Référent": "Referring Doctor",
 "Médecine": "Medicine",
 "NIF (10 chiffres)": "NIF (10 digits)",
 "NIF du client": "Customer''s NIF",
 "Nature": "Type",
 "Navigateur": "Browser",
 "Navigation": "Navigation",
 "Navigation publique": "Public navigation",
 "Ne pas imprimer les champs vides": "Do not print empty fields",
 "Ne pas remplir": "Do not fill in",
 "Ne se modifie plus une fois rempli": "Cannot be changed once filled in",
 "News": "News",
 "News and announcements": "News and announcements",
 "Niveau": "Level",
 "Niveau Simple": "Simple level",
 "Niveau imprimé": "Printed level",
 "Niveau inconnu pour « {} » : {}.": "Unknown level for “{}”: {}.",
 "Niveau invalide : {} (attendu l''un de {})": "Invalid level: {} (expected one of {})",
 "Niveau {}": "Level {}",
 "Niveaux en double : {}": "Duplicate levels: {}",
 "No integer was entered": "No integer was entered",
 "No negative number was entered": "No negative number was entered",
 "No news at the moment.": "No news at the moment.",
 "No positive number was entered": "No positive number was entered",
 "Nom": "Name",
 "Nom de dossier invalide : « {} » (pas de / \\ : ni nom vide).": "Invalid dossier name: “{}” (no / \\ : nor empty name).",
 "Nom de l''employé": "Employee name",
 "Nom de l''organisation": "Organisation name",
 "Nom de la plateforme": "Platform name",
 "Nom de la section {}": "Name of section {}",
 "Nom de l’organisation": "Organisation name",
 "Nom de taux invalide : « {} » (30 caractères au plus, sans accolades ni crochets).": "Invalid rate name: “{}” (30 characters at most, without braces or brackets).",
 "Nom du bénéficiaire": "Beneficiary''s name",
 "Nom du champ": "Field name",
 "Nom du client": "Customer name",
 "Nom du document": "Document name",
 "Nom du domaine": "Domain name",
 "Nom du dossier": "Dossier name",
 "Nom du modèle": "Template name",
 "Nom du nouveau domaine": "New domain name",
 "Nom du nouveau dossier": "New dossier name",
 "Nom et prénom": "Full name",
 "Nom ou raison sociale": "Name or company name",
 "Nombre": "Number",
 "Nombre de jours": "Number of days",
 "Nombre décimal": "Decimal number",
 "Nombre entier": "Whole number",
 "Non": "No",
 "Non enregistré": "Not saved",
 "Non enregistrés": "Not saved",
 "Non imprimés à ce niveau : {}.": "Not printed at this level: {}.",
 "Non renseigné": "Not filled in",
 "Non testé": "Not tested",
 "Normale": "Normal",
 "Nos secteurs d''activité": "Our sectors of activity",
 "Nos secteurs d’activité": "Our sectors of activity",
 "Nos solutions": "Our solutions",
 "Note de frais": "Expense report",
 "Nous contacter": "Contact us",
 "Nous vous répondrons à cette adresse.": "We will reply to this address.",
 "Nouveau compte": "New account",
 "Nouveau document": "New document",
 "Nouveau domaine": "New domain",
 "Nouveau dossier": "New dossier",
 "Nouveau dossier · non enregistré": "New dossier · not saved",
 "Nouveau formulaire": "New form",
 "Nouveau label pour \"{}\" :": "New label for \"{}\":",
 "Nouveau mot de passe": "New password",
 "Nouveau nom": "New name",
 "Nouvelle": "New",
 "Nouvelle organisation": "New organisation",
 "Nov": "Nov",
 "Numéro attribué automatiquement : il ne se modifie plus.": "Number assigned automatically: it can no longer be changed.",
 "Numéro d''identification fiscale : 10 chiffres.": "Tax identification number: 10 digits.",
 "Numéro de téléphone invalide : de 6 à 15 chiffres, avec + au début si besoin (par exemple +261 34 12 345 67).": "Invalid phone number: 6 to 15 digits, with + at the start if needed (for example +261 34 12 345 67).",
 "Numéro pour vous joindre ou joindre vos proches.": "Number to reach you or your relatives.",
 "Numérotation automatique": "Automatic numbering",
 "N° Chambre": "Room No.",
 "N° de commande": "Order No.",
 "N° de demande": "Request No.",
 "N° de devis": "Quote No.",
 "N° de facture": "Invoice No.",
 "N° de reçu": "Receipt No.",
 "Né(e) le": "Born on",
 "Négatif": "Negative",
 "Object{}": "Object{}",
 "Objet": "Subject",
 "Objet de la réunion": "Purpose of the meeting",
 "Obligatoire": "Required",
 "Obligatoire (au moins une ligne)": "Required (at least one row)",
 "Obligatoire dans ce cas": "Required in this case",
 "Obligatoire {}.": "Required {}.",
 "Obligatoires seulement": "Required only",
 "Oct": "Oct",
 "Opening hours": "Opening hours",
 "Options : valeur par défaut{}, verrouillage": "Options: default value{}, locking",
 "Options de l’aperçu": "Preview options",
 "Ordre du jour": "Agenda",
 "Organisation": "Organisation",
 "Organisation créée": "Organisation created",
 "Organisation inconnue : « {} ».": "Unknown organisation: “{}”.",
 "Organisation principale": "Main organisation",
 "Organisation renommée.": "Organisation renamed.",
 "Organisation réactivée.": "Organisation reactivated.",
 "Organisation suspendue.": "Organisation suspended.",
 "Organisation, taxes, sauvegarde": "Organisation, taxes, backup",
 "Organisations": "Organisations",
 "Organisations — AXΨL": "Organisations — AXΨL",
 "Organisez vos activités et vos processus.": "Organise your activities and processes.",
 "Origin": "Origin",
 "Origine non autorisée : {}": "Origin not allowed: {}",
 "Origine non autorisée.": "Origin not allowed.",
 "Ou tapez votre nom pour signer": "Or type your name to sign",
 "Oui": "Yes",
 "Oui / Non": "Yes / No",
 "Our sectors": "Our sectors",
 "Our solutions": "Our solutions",
 "Ouverture impossible : {}": "Cannot open: {}",
 "Ouvrir un dossier": "Open a dossier",
 "Ouvrir un dossier enregistré (valeurs et modifications Ψ).": "Open a saved dossier (values and Ψ changes).",
 "PDF ou image PNG, JPEG, WebP": "PDF or PNG, JPEG, WebP image",
 "PNG, JPEG ou WebP": "PNG, JPEG or WebP",
 "PNG, JPEG ou WebP, 500 Ko au plus)": "PNG, JPEG or WebP, 500 KB at most)",
 "PNG, JPEG, WebP ou SVG. Une grande image est réduite automatiquement.": "PNG, JPEG, WebP or SVG. A large image is reduced automatically.",
 "Page publique": "Public page",
 "Page publique publiée : tous les visiteurs la voient.": "Public page published: all visitors see it.",
 "Page vide": "Empty page",
 "Page « Aide »": "“Help” page",
 "Page « Confidentialité »": "“Privacy” page",
 "Page « {} »": "“{}” page",
 "Page « À propos »": "“About” page",
 "Paiement": "Payment",
 "Par document": "By document",
 "Par exemple": "For example",
 "Par exemple : Commerce, Santé, Éducation. Vide : Personnalisé.": "For example: Trade, Health, Education. Empty: Custom.",
 "Par exemple : Facture, Inscription, Contrat de location.": "For example: Invoice, Registration, Rental agreement.",
 "Par exemple : Inscription au club : nom, prénom, date de naissance, téléphone, langues parlées, signature. L’assistant propose ; rien n’est enregistré sans votre approbation.": "For example: Club registration: last name, first name, date of birth, phone, languages spoken, signature. The assistant proposes; nothing is saved without your approval.",
 "Par exemple : dupont-2026. Pas de / \\ : dans le nom.": "For example: dupont-2026. No / \\ : in the name.",
 "Par exemple « FACTURE » ou « BON DE COMMANDE ». Vide : le nom du document.": "For example “INVOICE” or “PURCHASE ORDER”. Empty: the document''s name.",
 "Paramètre requis pour l''ajustement des dosages physiologiques.": "Parameter required for adjusting physiological doses.",
 "Paramètres": "Settings",
 "Paramètres attendus.": "Settings expected.",
 "Paramètres enregistrés.": "Settings saved.",
 "Paramètres — AXΨL": "Settings — AXΨL",
 "Parcours": "Path",
 "Parcours académique définissant vos unités d''enseignement.": "Academic path defining your course units.",
 "Partagés par les organisations de la plateforme.": "Shared by the platform''s organisations.",
 "Participants": "Participants",
 "Particulier": "Individual",
 "Pas d''explication pour ce niveau.": "No explanation for this level.",
 "Pas de / \\ : dans le nom.": "No / \\ : in the name.",
 "Pas d’explication pour ce niveau.": "No explanation for this level.",
 "Pas encore d’en-tête : la feuille montre seulement le titre": "No header yet: the sheet shows only the title",
 "Pas encore enregistré": "Not saved yet",
 "Pas encore envoyé : sera envoyé dès que Pharo répond.": "Not sent yet: will be sent as soon as Pharo responds.",
 "Paternité": "Paternity",
 "Path=/; HttpOnly; SameSite=Strict": "Path=/; HttpOnly; SameSite=Strict",
 "Pays": "Country",
 "Payée": "Paid",
 "Personnalisé": "Custom",
 "Pharo ne répond pas": "Pharo is not responding",
 "Pharo ne répond pas : le choix n’a pas été envoyé. Réessayez dans un instant.": "Pharo is not responding: the choice was not sent. Try again in a moment.",
 "Pharo ne répond pas : le fichier n’a pas été envoyé. Réessayez dans un instant.": "Pharo is not responding: the file was not sent. Try again in a moment.",
 "Pharo ne répond pas : réessayez dans un instant.": "Pharo is not responding: try again in a moment.",
 "Pharo ne répond pas.": "Pharo is not responding.",
 "Phone": "Phone",
 "Photo": "Photo",
 "Pied de page": "Footer",
 "Pièce": "Document",
 "Pièce jointe": "Attachment",
 "Pièce jointe (PDF ou image)": "Attachment (PDF or image)",
 "Pièce jointe : {}": "Attachment: {}",
 "Pièces": "Documents",
 "Plafond de crédit": "Credit limit",
 "Plan de soins pour la dispensation infirmière.": "Care plan for nursing administration.",
 "Plateforme": "Platform",
 "Plateforme Low-Code / No-Code": "Low-Code / No-Code Platform",
 "Plusieurs fiches (une commande cite ses produits)": "Several records (an order cites its products)",
 "Points à vérifier": "Points to check",
 "Positif": "Positive",
 "Position des informations inconnue : {} (droite ou gauche).": "Unknown information position: {} (right or left).",
 "Position du logo inconnue : {} (droite ou gauche).": "Unknown logo position: {} (right or left).",
 "Poste": "Position",
 "Pour calculer l''âge et distinguer deux homonymes.": "To calculate the age and tell apart two people with the same name.",
 "Pour envoyer une confirmation ou un document.": "To send a confirmation or a document.",
 "Pour joindre la personne rapidement.": "To reach the person quickly.",
 "Pour le changer : « {} ».": "To change it: “{}”.",
 "Pour le niveau": "For the level",
 "Pour les nouveaux montants. Un document garde la devise choisie pour chacun de ses champs.": "For new amounts. A document keeps the currency chosen for each of its fields.",
 "Pour obtenir un PDF, choisissez « Enregistrer au format PDF » comme imprimante.": "To get a PDF, choose “Save as PDF” as the printer.",
 "Pour une case à cocher : oui ou non.": "For a checkbox: yes or no.",
 "Pour « {} », la longueur minimale dépasse la longueur maximale.": "For “{}”, the minimum length exceeds the maximum length.",
 "Pour « {} », le minimum dépasse le maximum.": "For “{}”, the minimum exceeds the maximum.",
 "Pourquoi ?": "Why?",
 "Pourquoi ce champ ?": "Why this field?",
 "Pourquoi ces champs": "Why these fields",
 "Pourquoi cette demande, en quelques lignes.": "Why this request, in a few lines.",
 "Pourquoi souhaitez-vous un compte ?": "Why do you want an account?",
 "Praticien hospitalier responsable de votre suivi.": "Hospital practitioner responsible for your follow-up.",
 "Prendre en charge": "Take charge",
 "Prestataire": "Service provider",
 "Prestations": "Services",
 "Priorité": "Priority",
 "Privacy": "Privacy",
 "Prix unitaire": "Unit price",
 "Procès-verbal de réunion": "Meeting minutes",
 "Projet": "Project",
 "Projets": "Projects",
 "Proposer un formulaire": "Propose a form",
 "Proposition de l''assistant (non enregistrée)": "Assistant''s proposal (not saved)",
 "Proposition de l’assistant": "Assistant''s proposal",
 "Proposition de prix : lignes de prestations, totaux HT, TVA et TTC, durée de validité.": "Price proposal: service lines, totals before tax, VAT and including tax, validity period.",
 "Proposé : le prochain numéro, attribué au dossier. Pas de / \\ : dans le nom.": "Suggested: the next number, assigned to the dossier. No / \\ : in the name.",
 "Propre à ce document : le modèle d’impression est distinct du formulaire de saisie.": "Specific to this document: the print template is separate from the entry form.",
 "Précédent": "Previous",
 "Prénom": "First name",
 "Prénom utilisé pour la personnalisation des diplômes.": "First name used to personalise diplomas.",
 "Présentation": "Presentation",
 "Présentation (bandeau du haut)": "Presentation (top banner)",
 "Président de séance": "Chair",
 "Prêt à découvrir AXΨL ?": "Ready to discover AXΨL?",
 "Public events": "Public events",
 "Public navigation": "Public navigation",
 "Publication de la page publique": "Public page published",
 "Publication du portail d''accueil": "Home portal published",
 "Publier": "Publish",
 "Published by": "Published by",
 "Publié le {}.": "Published on {}.",
 "Publié par": "Published by",
 "Publiée du": "Published from",
 "Publiée le {}.": "Published on {}.",
 "Pénicilline": "Penicillin",
 "Période couverte": "Period covered",
 "Quantité": "Quantity",
 "Quelle action ?": "Which action?",
 "Question {} sur {}": "Question {} of {}",
 "Raccourcis proposés": "Suggested shortcuts",
 "Ranger": "Place",
 "Ranger ici": "Place here",
 "Ranger ici : {}": "Place here: {}",
 "Ranger « {} » dans un domaine d’activité.": "Place “{}” in an area of activity.",
 "Rapport": "Report",
 "Rates": "Rates",
 "Read more": "Read more",
 "Recherche": "Search",
 "Recherche — AXΨL": "Search — AXΨL",
 "Rechercher": "Search",
 "Rechercher des dossiers": "Search dossiers",
 "Rechercher une fiche de « {} »": "Search a “{}” record",
 "Rechercher une fiche…": "Search a record…",
 "Recommandations": "Recommendations",
 "Recommencer": "Start again",
 "Recopier à la sélection": "Copy on selection",
 "Recopié dans": "Copied into",
 "Refuser": "Refuse",
 "Refuser cette demande de compte ?": "Refuse this account request?",
 "Refusé": "Refused",
 "Refusé ({})": "Refused ({})",
 "Refusée": "Refused",
 "Refusés": "Refused",
 "Rejeter": "Reject",
 "Rejeté": "Rejected",
 "Rejoignez votre organisation et retrouvez vos espaces de travail.": "Join your organisation and find your workspaces.",
 "Relation": "Relationship",
 "Relisez la proposition de l’assistant et cochez « Je l’approuve » avant d’enregistrer.": "Review the assistant''s proposal and tick “I approve it” before saving.",
 "Relit, modifie et valide les dossiers.": "Reviews, changes and approves the dossiers.",
 "Remarques": "Remarks",
 "Remplace les dossiers, les documents et les paramètres actuels par ceux de la sauvegarde. L’état actuel est d’abord gardé sur le serveur.": "Replaces the current dossiers, documents and settings with those of the backup. The current state is first kept on the server.",
 "Remplacer": "Replace",
 "Remplacer les champs actuels ?": "Replace the current fields?",
 "Remplacée le {}": "Replaced on {}",
 "Rempli : il ne se modifie plus.": "Filled in: it can no longer be changed.",
 "Remplissez ce formulaire : l’administrateur étudie chaque demande et vous transmet vos identifiants. Aucun compte n’est créé automatiquement.": "Fill in this form: the administrator reviews every request and sends you your credentials. No account is created automatically.",
 "Rename: {} → {}": "Rename: {} → {}",
 "Renommer": "Rename",
 "Renommer \"{}\" en \"{}\" ?": "Rename \"{}\" to \"{}\"?",
 "Renommer le champ": "Rename the field",
 "Renommer une section renomme celle de tous ses champs ; une section masquée n’est ni affichée ni vérifiée.": "Renaming a section renames it for all its fields; a hidden section is neither shown nor checked.",
 "Renommer « {} »": "Rename “{}”",
 "Renommer… (Ψ)": "Rename… (Ψ)",
 "Repartir d''un dossier vide, sans les modifications Ψ": "Start again from an empty dossier, without the Ψ changes",
 "Repartir d’un objet vide, sans les saisies ni les modifications Ψ. Le fichier enregistré ne change pas tant que vous n’enregistrez pas.": "Start again from an empty object, without the entries or the Ψ changes. The saved file does not change until you save.",
 "Repas": "Meals",
 "Reprendre de la fiche": "Take from the record",
 "Request an account": "Request an account",
 "Request sent": "Request sent",
 "Responsable": "Manager",
 "Responsable légal du protocole thérapeutique et de la validation clinique.": "Legal manager of the therapeutic protocol and clinical approval.",
 "Ressources humaines": "Human resources",
 "Restauration d''une sauvegarde": "Backup restored",
 "Restauration d''une version": "Version restored",
 "Restaurer": "Restore",
 "Restaurer cette sauvegarde ?": "Restore this backup?",
 "Restaurer la version {}": "Restore version {}",
 "Restaurer la version {} ?": "Restore version {}?",
 "Retirer": "Remove",
 "Retirer la colonne {}": "Remove column {}",
 "Retirer la ligne {}": "Remove row {}",
 "Retirer la recopie {}": "Remove copy {}",
 "Retirer la soumission": "Withdraw the submission",
 "Retirer le contrôle {}": "Remove check {}",
 "Retirer le logo": "Remove the logo",
 "Retirer le modèle {} de la bibliothèque": "Remove template {} from the library",
 "Retirer le taux {}": "Remove rate {}",
 "Retirer l’image": "Remove the image",
 "Retirer « {} » de la bibliothèque ?": "Remove “{}” from the library?",
 "Retour au document": "Back to the document",
 "Retour au domaine": "Back to the domain",
 "Retour au dossier": "Back to the dossier",
 "Retour aux domaines": "Back to the domains",
 "Retour à l’accueil": "Back to home",
 "Retour à mon espace": "Back to my workspace",
 "Retrouvez ici les annonces, les actualités, les événements et les documents de votre organisation.": "Find here your organisation''s announcements, news, events and documents.",
 "Retrouvez ici les dernières fonctionnalités et améliorations de la plateforme.": "Find here the platform''s latest features and improvements.",
 "Reçu": "Received",
 "Reçu de": "Received from",
 "Reçu de paiement": "Payment receipt",
 "Reçu remis contre un paiement : qui a payé, combien, pour quoi, comment.": "Receipt given for a payment: who paid, how much, for what, how.",
 "Rien pour l’instant.": "Nothing for now.",
 "Rien à faire pour l’instant.": "Nothing to do for now.",
 "Risques allergiques": "Allergy risks",
 "Roupie mauricienne": "Mauritian rupee",
 "Rouvrir": "Reopen",
 "Rs": "Rs",
 "Rubriques de la page": "Page sections",
 "Running": "Running",
 "Règles{}": "Rules{}",
 "Réactiver": "Reactivate",
 "Réessayer": "Try again",
 "Réflexivité Ψ": "Ψ reflexivity",
 "Référence": "Reference",
 "Référence à une autre fiche": "Reference to another record",
 "Réinitialisation": "Reset",
 "Réinitialisation d''un mot de passe": "Password reset",
 "Réinitialiser": "Reset",
 "Réinitialiser ?": "Reset?",
 "Réinitialiser le mot de passe": "Reset the password",
 "Réinitialiser le mot de passe de {}": "Reset the password of {}",
 "Réinitialiser le mot de passe de « {} » ?": "Reset the password of “{}”?",
 "Réinitialisé.": "Reset.",
 "Rémunération": "Pay",
 "Réponse inattendue de Pharo ({}) pour {} {}": "Unexpected response from Pharo ({}) for {} {}",
 "Réservé au niveau {}.": "Reserved for level {}.",
 "Réservé aux administrateurs de la plateforme (organisation principale).": "Reserved for platform administrators (main organisation).",
 "Réservé à l’administrateur.": "Reserved for the administrator.",
 "Résultat": "Result",
 "Résultats": "Results",
 "Résumé": "Summary",
 "Réunion": "Meeting",
 "Réunions, formations, échéances.": "Meetings, training, deadlines.",
 "Rôle": "Role",
 "Rôle inconnu : {}.": "Unknown role: {}.",
 "STAT (17 chiffres)": "STAT (17 digits)",
 "Sa description est supprimée. Ce n’est possible que s’il n’a plus de dossier.": "Its description is deleted. This is only possible if it has no more dossiers.",
 "Safari": "Safari",
 "Saisie d''un champ": "Field entry",
 "Salaire de base": "Base salary",
 "Santé": "Health",
 "Sauvegarde": "Backup",
 "Sauvegarde du {}, {}. Les dossiers, documents et paramètres actuels seront remplacés ; l’état actuel est gardé sur le serveur.": "Backup of {}, {}. The current dossiers, documents and settings will be replaced; the current state is kept on the server.",
 "Sauvegarde restaurée : {}. L’état d’avant est gardé ({}).": "Backup restored: {}. The previous state is kept ({}).",
 "Sauvegarde téléchargée": "Backup downloaded",
 "Se connecter": "Sign in",
 "Se déconnecter": "Sign out",
 "Secteur": "Sector",
 "Section": "Section",
 "Sections": "Sections",
 "Secure": "Secure",
 "Selon le niveau": "According to the level",
 "Selon le niveau ({})": "According to the level ({})",
 "Send my request": "Send my request",
 "Send the message": "Send the message",
 "Sep": "Sep",
 "Service": "Department",
 "Ses comptes peuvent de nouveau se connecter.": "Its accounts can sign in again.",
 "Ses comptes sont déconnectés et ne peuvent plus se connecter. Ses données restent intactes.": "Its accounts are signed out and can no longer sign in. Its data remains intact.",
 "Ses documents et leurs dossiers sont gardés : ils reviennent dans « Documents sans domaine ».": "Its documents and their dossiers are kept: they go back to “Documents without a domain”.",
 "Session fermée.": "Session closed.",
 "Sessions": "Sessions",
 "Sessions ouvertes": "Open sessions",
 "Seuil d''alerte": "Alert threshold",
 "Seul un champ Texte se numérote automatiquement (« {} »).": "Only a Text field can be numbered automatically (“{}”).",
 "Seule la personne qui a soumis ce dossier peut retirer la soumission.": "Only the person who submitted this dossier can withdraw the submission.",
 "Seule une demande de compte peut être acceptée.": "Only an account request can be accepted.",
 "Seulement certains domaines": "Only certain domains",
 "Seulement les champs obligatoires": "Only the required fields",
 "Sexe": "Sex",
 "Sign in": "Sign in",
 "Signalez toute allergie connue : médicaments, latex, aliments.": "Report any known allergy: medicines, latex, food.",
 "Signature": "Signature",
 "Signature de la personne concernée": "Signature of the person concerned",
 "Signature du président": "Chair''s signature",
 "Signature du responsable": "Manager''s signature",
 "Signature effacée.": "Signature cleared.",
 "Signature enregistrée.": "Signature saved.",
 "Signatures": "Signatures",
 "Signez d’abord dans le cadre, ou tapez votre nom.": "First sign in the box, or type your name.",
 "Simplifiez la gestion de vos activités.": "Simplify the management of your activities.",
 "Situation administrative du séjour.": "Administrative status of the stay.",
 "Solution {}": "Solution {}",
 "Solutions": "Solutions",
 "Sombre": "Dark",
 "Sommaire": "Contents",
 "Sommaire du formulaire": "Form contents",
 "Somme allouée pour l''année universitaire.": "Amount allocated for the academic year.",
 "Son nom": "Its name",
 "Sorte de fichier inconnue : {}.": "Unknown file kind: {}.",
 "Sortie": "Exit",
 "Sortie autorisée": "Discharge authorised",
 "Soumettre": "Submit",
 "Soumis": "Submitted",
 "Stage": "Internship",
 "Statut": "Status",
 "Statut de Sortie": "Discharge Status",
 "Statut infectieux": "Infection status",
 "Statut utilisé pour l''exonération des frais d''inscription.": "Status used for exemption from registration fees.",
 "Stock": "Stock",
 "Stock actuel": "Current stock",
 "Stock initial": "Initial stock",
 "Stocks": "Stocks",
 "Substances qui vous rendent malade.": "Substances that make you ill.",
 "Suit la fiche choisie dans « {} » : il se modifie sur elle.": "Follows the record chosen in “{}”: it is changed there.",
 "Suivant": "Next",
 "Suivant : {}": "Next: {}",
 "Suivi de projet": "Project tracking",
 "Suivi et statistiques": "Tracking and statistics",
 "Suivi hospitalier": "Hospital follow-up",
 "Suppression : {}": "Deletion: {}",
 "Suppression d''un document": "Document deleted",
 "Suppression d''un domaine": "Domain deleted",
 "Suppression d''un dossier": "Dossier deleted",
 "Suppression d''un modèle de la bibliothèque": "Template removed from the library",
 "Supprimer": "Delete",
 "Supprimer (Ψ)": "Delete (Ψ)",
 "Supprimer le champ": "Delete the field",
 "Supprimer le champ \"{}\" ?": "Delete the field \"{}\"?",
 "Supprimer le champ {}": "Delete the field {}",
 "Supprimer le document": "Delete the document",
 "Supprimer le document « {} » ?": "Delete the document “{}”?",
 "Supprimer le domaine": "Delete the domain",
 "Supprimer le domaine « {} » ?": "Delete the domain “{}”?",
 "Supprimer le dossier {}": "Delete dossier {}",
 "Supprimer un champ": "Delete a field",
 "Supprimer « {} » ?": "Delete “{}”?",
 "Suspendre": "Suspend",
 "Suspendue": "Suspended",
 "System": "System",
 "Système": "System",
 "Sécurité alimentaire et médicamenteuse de premier niveau.": "First-level food and medication safety.",
 "Séparés par des virgules, par exemple : Faible, Moyen, Élevé": "Separated by commas, for example: Low, Medium, High",
 "Tableau": "Table",
 "Tableau (lignes répétées)": "Table (repeated rows)",
 "Tableau de bord": "Dashboard",
 "Tableau de bord — AXΨL": "Dashboard — AXΨL",
 "Taux (%)": "Rate (%)",
 "Taux de taxe": "Tax rates",
 "Taux enregistrés.": "Rates saved.",
 "Taux invalide.": "Invalid rate.",
 "Terminé": "Finished",
 "Test PCR de moins de 48 h ; Positif impose l''isolement (protocole épidémie).": "PCR test less than 48 h old; Positive requires isolation (epidemic protocol).",
 "Texte": "Text",
 "Texte (une ligne vide sépare les paragraphes)": "Text (an empty line separates paragraphs)",
 "Texte juridique : à faire valider avant publication.": "Legal text: have it approved before publication.",
 "Texte long": "Long text",
 "Texte long (plusieurs lignes)": "Long text (several lines)",
 "Thank you. The administrator will review your request and send your credentials to the address you gave.": "Thank you. The administrator will review your request and send your credentials to the address you gave.",
 "Thank you. We will reply to the address you gave.": "Thank you. We will reply to the address you gave.",
 "The server is not responding: try again in a moment.": "The server is not responding: try again in a moment.",
 "Theme": "Theme",
 "Thème": "Theme",
 "Tick the box that allows us to use your data to reply to you.": "Tick the box that allows us to use your data to reply to you.",
 "Titre": "Title",
 "Titre affiché": "Displayed title",
 "Titre de la page « {} »": "Title of the “{}” page",
 "Titre du bloc « {} »": "Title of the “{}” block",
 "Titre du document": "Document title",
 "Titre du message de bienvenue": "Welcome message title",
 "Titre imprimé": "Printed title",
 "Total": "Total",
 "Total HT": "Total before tax",
 "Total HT × le taux « TVA » réglé dans Paramètres.": "Total before tax × the “TVA” (VAT) rate set in Settings.",
 "Total TTC": "Total including tax",
 "Total à rembourser": "Total to reimburse",
 "Totaux": "Totals",
 "Toujours (pas de condition)": "Always (no condition)",
 "Tous": "All",
 "Tous les blocs actifs": "All active blocks",
 "Tous les documents sont déjà rangés dans un domaine.": "All documents are already placed in a domain.",
 "Tous les domaines": "All domains",
 "Tous les niveaux": "All levels",
 "Tout ce qui est écrit ici est visible par n’importe qui, sans compte : n’y mettez rien d’interne.": "Everything written here is visible to anyone, without an account: put nothing internal here.",
 "Tout effacer : nouvel objet, formulaire d''origine, écran neutre.": "Clear everything: new object, original form, neutral screen.",
 "Tout le journal": "The whole log",
 "Tout, y compris les comptes, les rôles et les sessions.": "Everything, including accounts, roles and sessions.",
 "Toute la ligne": "The whole row",
 "Toutes": "All",
 "Toutes les actions": "All actions",
 "Toutes les organisations (modèle partagé)": "All organisations (shared template)",
 "Toutes les valeurs sont valides": "All values are valid",
 "Trace Ψ": "Ψ trace",
 "Traitement": "Treatment",
 "Traitée": "Handled",
 "Transfert": "Transfer",
 "Transport": "Transport",
 "Trier par": "Sort by",
 "Trop d''essais pour ce compte : réessayez dans quelques minutes.": "Too many attempts for this account: try again in a few minutes.",
 "Trop de champs non imprimés (200 au plus).": "Too many unprinted fields (200 at most).",
 "Trop de demandes en attente : réessayez plus tard.": "Too many pending requests: try again later.",
 "Trop de messages reçus en ce moment : réessayez dans une heure.": "Too many messages received right now: try again in an hour.",
 "Type": "Type",
 "Type de champ inconnu : {}": "Unknown field type: {}",
 "Type de client": "Customer type",
 "Type de congé": "Type of leave",
 "Type de contrat": "Contract type",
 "Type de demande inconnu.": "Unknown request type.",
 "Type de description non supporté par AXPL : {} (champ \"{}\"). Types supportés : String, Number, Boolean, Date, SingleOption, Password.": "Description type not supported by AXPL: {} (field \"{}\"). Supported types: String, Number, Boolean, Date, SingleOption, Password.",
 "Type d’action": "Type of action",
 "Type inconnu pour la colonne « {} » : {}.": "Unknown type for the column “{}”: {}.",
 "Type inconnu pour « {} » : {}.": "Unknown type for “{}”: {}.",
 "Tâche": "Task",
 "Tâches": "Tasks",
 "Télécharger une sauvegarde": "Download a backup",
 "Téléphone": "Phone",
 "Téléphone du responsable": "Guardian''s phone",
 "Un article et ses entrées et sorties ; le stock actuel se calcule.": "An item and its entries and exits; the current stock is calculated.",
 "Un champ \"{}\" existe déjà.": "A field \"{}\" already exists.",
 "Un choix par ligne.": "One choice per line.",
 "Un client, particulier ou entreprise : identité, NIF, coordonnées, plafond de crédit.": "A customer, individual or company: identity, NIF, contact details, credit limit.",
 "Un commentaire est obligatoire pour « {} ».": "A comment is required for “{}”.",
 "Un document a au plus 50 contrôles de cohérence.": "A document has at most 50 consistency checks.",
 "Un domaine a au plus 200 champs.": "A domain has at most 200 fields.",
 "Un domaine regroupe les documents d’un même métier : fiches, factures, demandes…": "A domain groups the documents of one trade: records, invoices, requests…",
 "Un employé : identité, poste, contrat ; le salaire réservé au niveau expert.": "An employee: identity, position, contract; the salary reserved for the expert level.",
 "Un fichier est attendu.": "A file is expected.",
 "Un modèle prédéfini ne se supprime pas.": "A predefined template cannot be deleted.",
 "Un modèle prêt, un document existant ou une page vide": "A ready-made template, an existing document or an empty page",
 "Un montant a au plus {} chiffres après la virgule.": "An amount has at most {} decimal places.",
 "Un montant en {} s''écrit sans décimales.": "An amount in {} is written without decimals.",
 "Un mot de passe temporaire remplace le sien ; ses sessions sont fermées. Il le changera à sa prochaine connexion.": "A temporary password replaces theirs; their sessions are closed. They will change it at their next sign-in.",
 "Un métier, un service, une activité": "A trade, a department, an activity",
 "Un nom par ligne.": "One name per line.",
 "Un nombre entier est attendu.": "A whole number is expected.",
 "Un nombre négatif est attendu.": "A negative number is expected.",
 "Un nombre positif (ou zéro) est attendu.": "A positive number (or zero) is expected.",
 "Un nouveau domaine avec une copie modifiable de chacun de ses documents et de son en-tête. Les dossiers ne sont pas copiés.": "A new domain with an editable copy of each of its documents and its header. The dossiers are not copied.",
 "Un projet : état, avancement, tâches et coûts ; la fin suit le début.": "A project: state, progress, tasks and costs; the end follows the start.",
 "Un rapport d''activité ou de mission : résumé, constats, recommandations, pièce jointe.": "An activity or mission report: summary, findings, recommendations, attachment.",
 "Un secteur par ligne": "One sector per line",
 "Un seul fichier avec tous les dossiers (et leurs statuts), les documents décrits sur le web (avec leurs versions, en-têtes et domaines) et ces paramètres. Les comptes et le journal n’y sont pas.": "A single file with all the dossiers (and their statuses), the documents described on the web (with their versions, headers and domains) and these settings. Accounts and the log are not in it.",
 "Un tableau a au plus 200 lignes.": "A table has at most 200 rows.",
 "Un tableau de lignes est attendu.": "An array of rows is expected.",
 "Un taux n''a pas de nom.": "A rate has no name.",
 "Un étudiant : matricule, filière, niveau et moyenne (de 0 à 20).": "A student: student number, programme, level and average (from 0 to 20).",
 "Une colonne calculée cite les colonnes Nombre placées avant elle.": "A calculated column cites the Number columns placed before it.",
 "Une colonne par champ du document choisi": "One column per field of the chosen document",
 "Une copie de ce dossier, sous un autre nom.": "A copy of this dossier, under another name.",
 "Une copie modifiable : changez ce qu’il faut pour l’autre métier. L’original ne change pas.": "An editable copy: change what is needed for the other trade. The original does not change.",
 "Une date et une heure sont attendues (JJ/MM/AAAA HH:MM).": "A date and a time are expected (DD/MM/YYYY HH:MM).",
 "Une demande adressée à un service : objet, motif, avis du responsable.": "A request addressed to a department: subject, reason, manager''s opinion.",
 "Une fiche de {} ; ses valeurs sont recopiées ici, telles qu’au jour du choix.": "A {} record; its values are copied here, as on the day of the choice.",
 "Une fiche de {} ; ses valeurs sont reprises ici et suivent ses changements.": "A {} record; its values are taken here and follow its changes.",
 "Une fiche est attendue.": "A record is expected.",
 "Une fiche ne peut pas se citer elle-même.": "A record cannot cite itself.",
 "Une ligne de l''en-tête est trop longue (150 caractères au plus).": "A header line is too long (150 characters at most).",
 "Une liste de choix est attendue.": "A list of choices is expected.",
 "Une liste de fiches est attendue.": "A list of records is expected.",
 "Une page": "A page",
 "Une page à composer : un premier champ, à renommer, puis les vôtres.": "A page to compose: a first field, to rename, then yours.",
 "Une par ligne (4 au plus), par exemple « Le client », « Le comptable ». Vide : les deux cases habituelles.": "One per line (4 at most), for example “The customer”, “The accountant”. Empty: the two usual boxes.",
 "Une par ligne, par exemple « NIF : 4000 123 456 », « STAT : 62011 11 2020 0 00123 », « Tél. : 034 00 000 00 », l’adresse, le courriel.": "One per line, for example “NIF: 4000 123 456”, “STAT: 62011 11 2020 0 00123”, “Tel.: 034 00 000 00”, the address, the email.",
 "Une proposition de l''assistant doit être relue et approuvée par une personne avant l''enregistrement.": "An assistant''s proposal must be read and approved by a person before saving.",
 "Une question": "A question",
 "Une question sur la plateforme ? Écrivez-nous. Pour obtenir un accès, utilisez plutôt": "A question about the platform? Write to us. To get access, please use",
 "Une réunion : participants, ordre du jour, décisions avec responsable et échéance.": "A meeting: participants, agenda, decisions with owner and deadline.",
 "Une seule fiche (une facture cite son client)": "A single record (an invoice cites its customer)",
 "Une signature est une image PNG dessinée à l''écran.": "A signature is a PNG image drawn on the screen.",
 "Unique : deux dossiers ne peuvent pas avoir la même valeur": "Unique: two dossiers cannot have the same value",
 "Unité": "Unit",
 "Urgence": "Emergency",
 "Urgent": "Urgent",
 "Urgente": "Urgent",
 "Utilisateurs": "Users",
 "Utilisateurs — AXΨL": "Users — AXΨL",
 "Valable jusqu''au": "Valid until",
 "Valeur invalide pour « {} ».": "Invalid value for “{}”.",
 "Valeur maximale": "Maximum value",
 "Valeur minimale": "Minimum value",
 "Valeur par défaut": "Default value",
 "Valeurs reprises de la fiche": "Values taken from the record",
 "Valider": "Approve",
 "Valideur": "Approver",
 "Validé": "Approved",
 "Variable budgétaire soumise à vérification d''assiduité.": "Budget variable subject to attendance verification.",
 "Variable de désambiguïsation dans les protocoles d''identification.": "Disambiguation variable in identification protocols.",
 "Variable prioritaire pilotant l''ordonnancement de la file d''attente.": "Priority variable driving the queue ordering.",
 "Variable quantitative pour le calcul du classement et des mentions.": "Quantitative variable for calculating ranking and honours.",
 "Vary": "Vary",
 "Version de Pharo": "Pharo version",
 "Version de sauvegarde non prise en charge : {}": "Unsupported backup version: {}",
 "Version introuvable : {}": "Version not found: {}",
 "Version {} restaurée.": "Version {} restored.",
 "Version {} · « {} », {}": "Version {} · “{}”, {}",
 "Versions": "Versions",
 "Versions de « {} »": "Versions of “{}”",
 "Versions de « {} » — AXΨL": "Versions of “{}” — AXΨL",
 "Versions du document": "Document versions",
 "Versions — AXΨL": "Versions — AXΨL",
 "Vide : un mot de passe temporaire est tiré au hasard.": "Empty: a temporary password is drawn at random.",
 "Vide : un mot de passe temporaire est tiré au hasard. Dans les deux cas, il le change à sa première connexion.": "Empty: a temporary password is drawn at random. In both cases, they change it at their first sign-in.",
 "Vierge ou prédéfinis, fournis avec AXΨL.": "Blank or predefined, supplied with AXΨL.",
 "Vierge, à remplir à la main": "Blank, to fill in by hand",
 "Ville": "City",
 "Virement": "Bank transfer",
 "Visible par": "Visible to",
 "Visible à partir du niveau": "Visible from level",
 "Visualisez vos indicateurs.": "View your indicators.",
 "Voir la page publique": "See the public page",
 "Voir les domaines": "See the domains",
 "Voir les dossiers": "See the dossiers",
 "Voir l’aperçu": "See the preview",
 "Vos anciennes maladies ou opérations.": "Your past illnesses or operations.",
 "Vos dossiers rejetés": "Your rejected dossiers",
 "Vos saisies sont gardées et seront envoyées dès que la connexion revient.": "Your entries are kept and will be sent as soon as the connection returns.",
 "Votre adresse de contact universitaire.": "Your university contact address.",
 "Votre couverture santé (Mutuelle/Sécu).": "Your health cover (Mutual/Social Security).",
 "Votre date de naissance officielle.": "Your official date of birth.",
 "Votre domaine d''études principal.": "Your main field of study.",
 "Votre lieu d''hébergement actuel.": "Your current place of accommodation.",
 "Votre lieu de résidence actuel.": "Your current place of residence.",
 "Votre message": "Your message",
 "Votre mot de passe a été donné par un administrateur : choisissez le vôtre avant de continuer.": "Your password was given by an administrator: choose your own before continuing.",
 "Votre niveau": "Your level",
 "Votre nom": "Your name",
 "Votre nom de famille officiel.": "Your official surname.",
 "Votre nouveau mot de passe remplace l’actuel ; vos autres sessions sont fermées.": "Your new password replaces the current one; your other sessions are closed.",
 "Votre numéro d''étudiant unique.": "Your unique student number.",
 "Votre organisation": "Your organisation",
 "Votre prénom usuel.": "Your usual first name.",
 "Votre résultat global actuel.": "Your current overall result.",
 "Votre rôle ({}) ne permet pas de commenter les dossiers.": "Your role ({}) does not allow you to comment on dossiers.",
 "Votre rôle ({}) ne permet pas de modifier la structure.": "Your role ({}) does not allow you to change the structure.",
 "Votre rôle ({}) ne permet pas de {}.": "Your role ({}) does not allow you to {}.",
 "Votre rôle ({}) ne permet pas de « {} ».": "Your role ({}) does not allow you to “{}”.",
 "Votre service, votre fonction, ce que vous souhaitez faire sur la plateforme.": "Your department, your role, what you want to do on the platform.",
 "Votre session a pris fin : reconnectez-vous pour continuer.": "Your session has ended: sign in again to continue.",
 "Votre âge actuel.": "Your current age.",
 "Votre état de présence à l''hôpital.": "Your attendance status at the hospital.",
 "Vous avez déjà un compte : cliquez sur « Se connecter ». Vous n''avez pas de compte : utilisez « Demander un compte ». L''administrateur étudie votre demande et vous transmet vos identifiants. Une question : écrivez-nous depuis la page Contact.": "You already have an account: click “Sign in”. You do not have an account: use “Request an account”. The administrator reviews your request and sends you your credentials. A question: write to us from the Contact page.",
 "Vous avez déjà écrit plusieurs fois : nous vous répondrons, réessayez plus tard si besoin.": "You have already written several times: we will reply to you, try again later if needed.",
 "Vous avez soumis ce dossier : une autre personne doit le valider ou le rejeter.": "You submitted this dossier: another person must approve or reject it.",
 "Vous devenez responsable de sa validation.": "You become responsible for approving it.",
 "Vous ne pouvez pas désactiver votre propre compte.": "You cannot disable your own account.",
 "Vous n’avez pas accès aux fiches de {}": "You do not have access to the {} records",
 "Vous pouvez citer : {}.": "You can cite: {}.",
 "Vous êtes déjà connecté :": "You are already signed in:",
 "Vu par": "Seen by",
 "Vérification": "Check",
 "Vérification de cohérence par l''assistant": "Consistency check by the assistant",
 "Vérification de l''âge légal pour les droits sociaux et assurances.": "Legal age check for social rights and insurance.",
 "Vérification des crédits ECTS requis.": "Check of the required ECTS credits.",
 "Vérification des droits pour la validation du circuit de facturation.": "Rights check for approving the invoicing workflow.",
 "Vérifier la cohérence": "Check consistency",
 "Vérifier les valeurs et enregistrer le dossier.": "Check the values and save the dossier.",
 "We will reply to this address.": "We will reply to this address.",
 "Why do you need an account?": "Why do you need an account?",
 "Windows": "Windows",
 "You are already signed in:": "You are already signed in:",
 "Your department, your role, what you want to do on the platform.": "Your department, your role, what you want to do on the platform.",
 "Your message": "Your message",
 "Zone de signature": "Signature area",
 "[Quantité] * [Prix unitaire]": "[Quantité] * [Prix unitaire]",
 "[Quantité] * [{}]": "[Quantité] * [{}]",
 "[Stock initial] + somme([Mouvements].[Entrée]) - somme([Mouvements].[Sortie])": "[Stock initial] + somme([Mouvements].[Entrée]) - somme([Mouvements].[Sortie])",
 "[Total HT] + [TVA]": "[Total HT] + [TVA]",
 "affiché seulement": "display only",
 "ajoutés depuis : {}": "added since: {}",
 "août": "August",
 "après / plus grand que": "after / greater than",
 "après ou plus grand que": "after or greater than",
 "après « [{}] . », il faut une colonne entre crochets": "after “[{}] .”, a column in square brackets is needed",
 "arrondi([Total HT] * {TVA}; 0)": "arrondi([Total HT] * {TVA}; 0)",
 "arrondi([Total HT] * {TVA}; 2)": "arrondi([Total HT] * {TVA}; 2)",
 "attachment; filename=\"axpl-dossiers.csv\"": "attachment; filename=\"axpl-dossiers.csv\"",
 "attachment; filename=\"axpl-sauvegarde-{}.json\"": "attachment; filename=\"axpl-sauvegarde-{}.json\"",
 "attribué à l’enregistrement": "assigned on save",
 "au moins égal à": "at least equal to",
 "au plus égal à": "at most equal to",
 "aucun coché : tout le monde)": "none ticked: everyone)",
 "aucun dossier pour l’instant": "no dossier yet",
 "autocomplete=\"off\" spellcheck=\"false\"": "autocomplete=\"off\" spellcheck=\"false\"",
 "autocomplete=\"off\" spellcheck=\"false\" inputmode=\"email\"": "autocomplete=\"off\" spellcheck=\"false\" inputmode=\"email\"",
 "avant / plus petit que": "before / less than",
 "avant ou plus petit que": "before or less than",
 "avec son en-tête": "with its header",
 "base-uri ''none''": "base-uri ''none''",
 "camera=(), microphone=(), geolocation=(), payment=()": "camera=(), microphone=(), geolocation=(), payment=()",
 "caractère « {} » inattendu": "unexpected character “{}”",
 "carte d identite": "identity card",
 "cette session": "this session",
 "chacun ne voit que ceux que ses droits permettent)": "each person only sees what their rights allow)",
 "champ facultatif": "optional field",
 "champ facultatif, masqué par le contexte « Champs obligatoires seulement »": "optional field, hidden by the “Required fields only” context",
 "champ obligatoire": "required field",
 "choisie : « {} ».": "chosen: “{}”.",
 "class=\"qlabel\" id=\"qTitle\"": "class=\"qlabel\" id=\"qTitle\"",
 "compte « {} »": "account “{}”",
 "concevoir et publier les documents": "design and publish documents",
 "connect-src ''self''": "connect-src ''self''",
 "consulter les dossiers": "view the dossiers",
 "créer des dossiers": "create dossiers",
 "créé par Ψ": "created by Ψ",
 "créée le {}": "created on {}",
 "data-i=\"{}\" data-c=\"{}\"": "data-i=\"{}\" data-c=\"{}\"",
 "data-row=\"{}\" data-col=\"{}\" aria-label=\"{}\"": "data-row=\"{}\" data-col=\"{}\" aria-label=\"{}\"",
 "data-skind=\"{}\" data-i=\"{}\" data-f=\"{}\"": "data-skind=\"{}\" data-i=\"{}\" data-f=\"{}\"",
 "date de debut": "start date",
 "date de fin": "end date",
 "date de naissance": "date of birth",
 "date et heure": "date and time",
 "de votre organisation.": "of your organisation.",
 "default-src ''none''": "default-src ''none''",
 "différent de": "different from",
 "disabled aria-describedby=\"flowWhy-{}\"": "disabled aria-describedby=\"flowWhy-{}\"",
 "document cité": "cited document",
 "document copié": "document copied",
 "documents copiés": "documents copied",
 "doit être": "must be",
 "domaine archivé": "archived domain",
 "domaines archivés": "archived domains",
 "dont {} obligatoire{}": "of which {} required",
 "dossier n’a": "dossier has",
 "dossier trouvé": "dossier found",
 "dossiers n’ont": "dossiers have",
 "dossiers trouvés": "dossiers found",
 "dès le niveau {}": "from level {}",
 "déc.": "Dec.",
 "déclaré": "declared",
 "e mail": "email",
 "en attente": "pending",
 "en créer une": "create one",
 "est rempli": "is filled in",
 "est vide": "is empty",
 "facultatif, affichée sous le libellé)": "optional, shown under the label)",
 "fonction inconnue « {} » (connues : {})": "unknown function “{}” (known: {})",
 "form-action ''self''": "form-action ''self''",
 "frame-ancestors ''none''": "frame-ancestors ''none''",
 "févr.": "Feb.",
 "gérer les utilisateurs": "manage users",
 "id=\"{}\" data-kind=\"{}\" data-i=\"{}\" data-f=\"{}\"": "id=\"{}\" data-kind=\"{}\" data-i=\"{}\" data-f=\"{}\"",
 "il manque « {} »": "“{}” is missing",
 "img-src ''self'' data:": "img-src ''self'' data:",
 "imprimer et exporter": "print and export",
 "input, select, textarea": "input, select, textarea",
 "instance creation": "instance creation",
 "italic {}px \"Segoe Script\", \"Brush Script MT\", \"Snell Roundhand\", cursive": "italic {}px \"Segoe Script\", \"Brush Script MT\", \"Snell Roundhand\", cursive",
 "jusqu au": "until",
 "la formule est incomplète": "the formula is incomplete",
 "la formule est trop longue (300 caractères au plus)": "the formula is too long (300 characters at most)",
 "la formule est vide": "the formula is empty",
 "la valeur": "the value",
 "le champ": "the field",
 "les 200 plus récents)": "the 200 most recent)",
 "les valeurs reprises suivent ses changements.": "the copied values follow its changes.",
 "les {} premiers affichés)": "the first {} shown)",
 "libellé": "label",
 "longueur, bornes, unicité, condition": "length, bounds, uniqueness, condition",
 "maxlength=\"{}\" autocomplete=\"off\"": "maxlength=\"{}\" autocomplete=\"off\"",
 "modifier les dossiers": "change dossiers",
 "modifié le {}": "changed on {}",
 "modifiés depuis : {}": "changed since: {}",
 "ne le": "ne le",
 "ne vaut pas": "is not",
 "nee le": "born on",
 "new tab)": "new tab)",
 "nom complet": "full name",
 "nombre de": "number of",
 "nouvel onglet)": "new tab)",
 "number\" inputmode=\"decimal\" step=\"{}": "number\" inputmode=\"decimal\" step=\"{}",
 "number\" step=\"1": "number\" step=\"1",
 "number\" step=\"any": "number\" step=\"any",
 "numérotation": "numbering",
 "obligatoire seulement": "required only",
 "open my workspace": "open my workspace",
 "ouvrir mon espace": "open my workspace",
 "ouvrir « {} »": "open “{}”",
 "partagé": "shared",
 "partagé avec toutes les organisations.": "shared with all organisations.",
 "partagé par {}": "shared by {}",
 "personnalisé": "custom",
 "piece jointe": "attachment",
 "pieces jointes": "attachments",
 "pris en charge par {}": "taken over by {}",
 "prédéfini": "predefined",
 "quand le champ": "when the field",
 "quand {} est rempli": "when {} is filled in",
 "quand {} est vide": "when {} is empty",
 "quand {} ne vaut pas « {} »": "when {} is not “{}”",
 "quand {} vaut « {} »": "when {} is “{}”",
 "readonly aria-describedby=\"{}-lock\"": "readonly aria-describedby=\"{}-lock\"",
 "refusé": "refused",
 "rel=\"noopener\" target=\"_blank\"": "rel=\"noopener\" target=\"_blank\"",
 "rendez vous": "appointment",
 "retirés depuis : {}": "removed since: {}",
 "scope > .error, :scope > .help, :scope > .pending": "scope > .error, :scope > .help, :scope > .pending",
 "script-src ''self''": "script-src ''self''",
 "session ouverte": "open session",
 "sessions ouvertes": "open sessions",
 "sheet measure": "sheet measure",
 "sheet measure fit-{}": "sheet measure fit-{}",
 "signature enregistrée": "signature saved",
 "sinon son nom de dossier)": "otherwise its dossier name)",
 "somme([Dépenses].[Montant])": "somme([Dépenses].[Montant])",
 "somme([Tâches].[Coût])": "somme([Tâches].[Coût])",
 "soumis par {}": "submitted by {}",
 "step=\"1\" inputmode=\"numeric\"": "step=\"1\" inputmode=\"numeric\"",
 "step=\"{}\" inputmode=\"decimal\"": "step=\"{}\" inputmode=\"decimal\"",
 "style-src ''self''": "style-src ''self''",
 "supprimer des dossiers": "delete dossiers",
 "tabindex=\"-1\" id=\"stepTitle\"": "tabindex=\"-1\" id=\"stepTitle\"",
 "tbody tr": "tbody tr",
 "tbody tr:last-child [data-col]": "tbody tr:last-child [data-col]",
 "titre : « {} » → « {} »": "title: “{}” → “{}”",
 "un crochet [ n''est pas fermé": "a bracket [ is not closed",
 "un lien": "a link",
 "un taux { } est vide": "a rate { } is empty",
 "un événement": "an event",
 "une accolade { n''est pas fermée": "a brace { is not closed",
 "une actualité": "a news item",
 "une annonce": "an announcement",
 "une référence [ ] est vide": "a reference [ ] is empty",
 "une solution": "a solution",
 "use strict": "use strict",
 "valeur par défaut": "default value",
 "valeur recopiée": "copied value",
 "valeurs recopiées": "copied values",
 "valider des dossiers": "approve dossiers",
 "visible à partir du niveau {}": "visible from level {}",
 "votre niveau": "your level",
 "width=device-width, initial-scale=1": "width=device-width, initial-scale=1",
 "{AAAA} année, {MM} mois, {0000} compteur. Premier numéro :": "{AAAA} year, {MM} month, {0000} counter. First number:",
 "{} (fiche supprimée)": "{} (record deleted)",
 "{} (publiée du)": "{} (published from)",
 "{} : adresse trop longue.": "{}: address too long.",
 "{} : au plus {} caractères.": "{}: {} characters at most.",
 "{} : donnez-lui un titre.": "{}: give it a title.",
 "{} : genre « {} » inconnu (actualité ou annonce).": "{}: unknown kind “{}” (news or announcement).",
 "{} : image inconnue.": "{}: unknown image.",
 "{} : indiquez sa date.": "{}: enter its date.",
 "{} : la fin de publication précède son début.": "{}: the end of publication is before its start.",
 "{} : metaContainer non initialisé.": "{}: metaContainer not initialized.",
 "{} : niveau « {} » inconnu (info ou important).": "{}: unknown level “{}” (info or important).",
 "{} : une adresse commençant par / ou https:// est attendue.": "{}: an address starting with / or https:// is expected.",
 "{} : une date AAAA-MM-JJ est attendue.": "{}: a YYYY-MM-DD date is expected.",
 "{} : une heure HH:MM est attendue.": "{}: an HH:MM time is expected.",
 "{} au total.": "{} in total.",
 "{} depuis « {} ».": "{} from “{}”.",
 "{} lettres ou chiffres": "{} letters or digits",
 "{} pas pu être lu(s) (classe absente de cette image).": "{} could not be read (class missing from this image).",
 "{} que vous pouvez consulter.": "{} you can view.",
 "{} saisie(s) en attente d’envoi": "{} entry(ies) waiting to be sent",
 "{} saisie(s) refusée(s) ({})": "{} entry(ies) refused ({})",
 "{} · connecté le {} · dernière activité {}": "{} · signed in on {} · last activity {}",
 "{} · {} champs affichés, {} masqués": "{} · {} fields shown, {} hidden",
 "{} · {} · choisissez un domaine, puis un document": "{} · {} · choose a domain, then a document",
 "{} — AXΨL": "{} — AXΨL",
 "{} — Niveau {}": "{} — Level {}",
 "{}, ligne {}": "{}, row {}",
 "{}, vérifiée par Pharo. Rien n’est enregistré : relisez les champs et l’aperçu, corrigez si besoin.": "{}, checked by Pharo. Nothing is saved: review the fields and the preview, correct if needed.",
 "{}, {} au plus.": "{}, {} at most.",
 "{}. Chacune a ses propres dossiers, documents, paramètres, comptes et journal.": "{}. Each one has its own dossiers, documents, settings, accounts and log.",
 "{}; filename=\"{}\"; filename*=UTF-8''''{}": "{}; filename=\"{}\"; filename*=UTF-8''''{}",
 "{}Dernière connexion : {}": "{}Last sign-in: {}",
 "{}Exportée vers : {}": "{}Exported to: {}",
 "{}Niveau {}": "{}Level {}",
 "{}choisissez dans la liste.": "{}choose from the list.",
 "{}un nombre est attendu.": "{}a number is expected.",
 "{}une date AAAA-MM-JJ est attendue.": "{}a YYYY-MM-DD date is expected.",
 "« Allergies » est un champ {} du niveau {} : l''infirmière ne le voit pas.": "“Allergies” is a {} field at level {}: the nurse does not see it.",
 "« Pourquoi ce champ ? » pour « {} ».": "“Why this field?” for “{}”.",
 "« {} » : indiquez la valeur de la condition.": "“{}”: enter the condition''s value.",
 "« {} » : la longueur minimale dépasse la maximale.": "“{}”: the minimum length exceeds the maximum.",
 "« {} » : la valeur par défaut sort des bornes.": "“{}”: the default value is out of bounds.",
 "« {} » : le minimum dépasse le maximum.": "“{}”: the minimum exceeds the maximum.",
 "« {} » : vous avez écrit « {} ».": "“{}”: you wrote “{}”.",
 "« {} » : {} caractères au plus.": "“{}”: {} characters at most.",
 "« {} » accepte un montant négatif : donnez-lui un minimum de 0 si ce n''est pas voulu.": "“{}” accepts a negative amount: give it a minimum of 0 if that is not intended.",
 "« {} » ajouté ({}).": "“{}” added ({}).",
 "« {} » calcule avec « {} », qui n''est jamais montré.": "“{}” calculates with “{}”, which is never shown.",
 "« {} » doit être {} « {} ».": "“{}” must be {} “{}”.",
 "« {} » dépasse la taille permise ({}).": "“{}” exceeds the allowed size ({}).",
 "« {} » dépend de « {} », qui n''est jamais montré.": "“{}” depends on “{}”, which is never shown.",
 "« {} » en trop": "unexpected extra “{}”",
 "« {} » est obligatoire mais jamais montré (inactif ou section masquée) : il ne sera jamais demandé.": "“{}” is required but never shown (inactive or hidden section): it will never be asked.",
 "« {} » et « {} » : ajoutez un contrôle (la fin après le début).": "“{}” and “{}”: add a check (the end after the start).",
 "« {} » et « {} » se ressemblent : un seul champ suffit-il ?": "“{}” and “{}” look alike: would a single field do?",
 "« {} » inattendu": "unexpected “{}”",
 "« {} » ne propose qu''un seul choix.": "“{}” offers only one choice.",
 "À calculer": "To calculate",
 "À corriger": "To correct",
 "À droite": "On the right",
 "À démarrer": "To start",
 "À gauche": "On the left",
 "À partir de quel niveau « {} » est-il visible ?": "From which level is “{}” visible?",
 "À propos": "About",
 "À quoi sert ce domaine, pour qui (500 caractères au plus).": "What this domain is for, and for whom (500 characters at most).",
 "À quoi sert ce modèle (300 caractères au plus).": "What this template is for (300 characters at most).",
 "À remplir": "To fill in",
 "À remplir :": "To fill in:",
 "À remplir : {}": "To fill in: {}",
 "À remplir : {}.": "To fill in: {}.",
 "À renseigner à chaque admission pendant l''épidémie.": "To be filled in at each admission during the epidemic.",
 "À signer": "To sign",
 "À traiter": "To handle",
 "À valider": "To approve",
 "À valider ou à corriger": "To approve or correct",
 "Âge": "Age",
 "Échéance": "Due date",
 "Écrivez d’abord votre commentaire.": "First write your comment.",
 "Éducation": "Education",
 "Éligible Diplôme": "Eligible for Diploma",
 "Élève": "Pupil",
 "Étape {} sur {} — {}": "Step {} of {} — {}",
 "Étapes": "Steps",
 "État": "State",
 "État clinique & urgence": "Clinical state & emergency",
 "État d''organisation inconnu : « {} » (actif ou suspendu).": "Unknown organisation state: “{}” (active or suspended).",
 "État de domaine inconnu : « {} ».": "Unknown domain state: “{}”.",
 "État du serveur": "Server status",
 "État logique final validant la fin du cycle universitaire.": "Final logical state confirming the end of the university cycle.",
 "Étudiant": "Student",
 "Évaluations qualitatives confidentielles du jury de délibération.": "Confidential qualitative assessments by the deliberation board.",
 "Événement": "Event",
 "Événements": "Events",
 "Événements au journal": "Events in the log",
 "Événements publics": "Public events",
 "Événements à venir": "Upcoming events",
 "àáâãäåçèéêëìíîïñòóôõöùúûüýÿœæ": "àáâãäåçèéêëìíîïñòóôõöùúûüýÿœæ",
 "égal à": "equal to",
 "événement": "event",
 "événements": "events",
 "Ψ : \"{}\" → \"{}\".{}Horodatage : {}": "Ψ: \"{}\" → \"{}\".{}Timestamp: {}",
 "Ψ : ajouter un champ au formulaire pendant l''exécution.": "Ψ: add a field to the form at run time.",
 "Ψ : annuler la dernière modification du modèle": "Ψ: undo the last template change",
 "Ψ : champ \"{}\" créé.{}Horodatage : {}": "Ψ: field \"{}\" created.{}Timestamp: {}",
 "Ψ : champ \"{}\" supprimé.{}Horodatage : {}": "Ψ: field \"{}\" deleted.{}Timestamp: {}",
 "Ψ : champ « {} » créé.": "Ψ: field “{}” created.",
 "Ψ : champ « {} » supprimé.": "Ψ: field “{}” deleted.",
 "Ψ : défaire la dernière intercession.": "Ψ: undo the last intercession.",
 "Ψ : explication de \"{}\" mise à jour ({}).{}Horodatage : {}": "Ψ: explanation of \"{}\" updated ({}).{}Timestamp: {}",
 "Ψ : explication mise à jour.": "Ψ: explanation updated.",
 "Ψ : historique horodaté des intercessions.": "Ψ: timestamped history of intercessions.",
 "Ψ : « {} » est visible à partir du niveau {}.": "Ψ: “{}” is visible from level {}.",
 "Ψ : « {} » s’appelle maintenant « {} ».": "Ψ: “{}” is now called “{}”.",
 "Ψ ajoute un champ au modèle, pendant l’exécution.": "Ψ adds a field to the template, at run time.",
 "Ψ annulé : {}": "Ψ undone: {}",
 "Ψ annulé : {}Horodatage : {}": "Ψ undone: {}Timestamp: {}",
 "Ψ appliqué : \"{}\" → niveau #{}Horodatage : {}": "Ψ applied: \"{}\" → level #{}Timestamp: {}",
 "Ψ modifie le modèle : le champ garde sa valeur et ses explications.": "Ψ changes the template: the field keeps its value and its explanations.",
 "Ψ refusé : {}": "Ψ refused: {}",
 "Ψ retire ce champ du modèle. Vous pourrez l’annuler avec « Annuler la dernière modification ».": "Ψ deletes this field from the template. You can undo it with “Undo the last change”.",
 "Ψ — Choisir le champ": "Ψ — Choose the field",
 "Ψ — Explication de \"{}\" pour quel niveau ?": "Ψ — Explanation of \"{}\" for which level?",
 "Ψ — Explication ② de \"{}\" (aide affichée au survol, facultative) :": "Ψ — Explanation ② of \"{}\" (help shown on hover, optional):",
 "Ψ — Explication ② de \"{}\" ({}) :": "Ψ — Explanation ② of \"{}\" ({}):",
 "Ψ — Label du nouveau champ :": "Ψ — Label of the new field:",
 "Ψ — Niveau du nouveau champ \"{}\"": "Ψ — Level of the new field \"{}\"",
 "Ψ — Nouveau niveau pour \"{}\"": "Ψ — New level for \"{}\"",
 "Ψ — Options séparées par des virgules :": "Ψ — Options separated by commas:",
 "Ψ — Que voulez-vous faire ?": "Ψ — What do you want to do?",
 "Ψ — Que voulez-vous modifier sur \"{}\" ?": "Ψ — What do you want to change on \"{}\"?",
 "Ψ — Type du nouveau champ": "Ψ — Type of the new field",
 "Ψ ④ : donner un autre label à ce champ.": "Ψ ④: give this field another label.",
 "Ψ ⑤② : changer l''explication de ce champ, pour un niveau ou pour tous.": "Ψ ⑤②: change this field''s explanation, for one level or for all.",
 "Ψ ⑥ : retirer ce champ du formulaire (annulable).": "Ψ ⑥: remove this field from the form (can be undone).",
 "Ψ ⑨ : changer le niveau à partir duquel ce champ est visible.": "Ψ ⑨: change the level from which this field is visible.",
 "② Ce que le méta-modèle dit de ce champ, et son explication.": "② What the meta-model says about this field, and its explanation.",
 "☐ Non": "☐ No",
 "☐ Oui": "☐ Yes",
 "☑ Non": "☑ No",
 "☑ Oui": "☑ Yes",
 "⚠ {} : saisie refusée — survolez le champ": "⚠ {}: entry refused — hover over the field",
 "⚠ {} saisie(s) refusée(s)": "⚠ {} entry(ies) refused",
 "⚠ {} saisie(s) refusée(s) ({}) — corrigez pour enregistrer": "⚠ {} entry(ies) refused ({}) — correct them to save",
 "✓ Toutes les valeurs sont valides": "✓ All values are valid",
 "{} sur {} champs remplis": "{} of {} fields filled",
 "{} sur {} champ rempli": "{} of {} field filled",
 "dossiers au total": "dossiers in total",
 "dossier au total": "dossier in total",
 "{} · modifié le {} par {}": "{} · changed on {} by {}",
 "{} · modifié le {}": "{} · changed on {}",
 "{} réponses obligatoires manquent.": "{} required answers are missing.",
 "1 réponse obligatoire manque.": "1 required answer is missing.",
 "Fichier joint": "File attached",
 "Récapitulatif": "Summary",
 "Relisez vos réponses, puis enregistrez le dossier.": "Read your answers again, then save the dossier.",
 "Revenir au récapitulatif": "Back to the summary",
 "Signé": "Signed",
 "Vérifier vos réponses": "Check your answers",
 "Vérifiez vos réponses": "Check your answers",
 "Actions": "Actions",
 "Aller à une page, un dossier ou une action": "Go to a page, a dossier or an action",
 "Aller à…": "Go to…",
 "Aucun résultat.": "No result.",
 "Ctrl K": "Ctrl K",
 "Échap": "Esc",
 "End": "End",
 "Page, dossier ou action": "Page, dossier or action",
 "Page, dossier ou action…": "Page, dossier or action…",
 "Pages": "Pages",
 "Passer au thème clair": "Switch to the light theme",
 "Passer au thème sombre": "Switch to the dark theme",
 "Passer en anglais": "Switch to English",
 "Passer en français": "Switch to French",
 "Rechercher « {} » dans les dossiers": "Search “{}” in the dossiers",
 "pour choisir": "to choose",
 "pour ouvrir": "to open",
 "pour fermer": "to close",
 "étape franchie": "step done",
 "étape actuelle": "current step",
 "étape à venir": "step to come",
 "Étapes du circuit": "Workflow steps",
 "Affichage des dossiers": "Dossier view",
 "Aucun dossier": "No dossiers",
 "Colonnes": "Columns",
 "Dossiers en tableau": "Dossiers as a table",
 "1 250 000 Ar": "1,250,000 Ar",
 "1 500 000 Ar": "1,500,000 Ar",
 "axpl · Facture": "axpl · Invoice",
 "Dossier validé": "Dossier approved",
 "Dossiers du mois": "Dossiers this month",
 "Montant HT": "Amount excl. tax",
 "Rakoto SARL": "Rakoto SARL",
 "Bonjour, {}": "Hello, {}",
 "Code modifié : {}": "Code changed: {}",
 "Mis à jour en direct : modification de {}.": "Updated live: change by {}.",
 "Mis à jour en direct depuis Pharo.": "Updated live from Pharo.",
 "Pharo, en direct : {}": "Pharo, live: {}",
 "À l’écran en {} ms, confirmé par Pharo en {} ms.": "On screen in {} ms, confirmed by Pharo in {} ms.",
 "Fait par Pharo en {} ms.": "Done by Pharo in {} ms.",
 "L’écran est revenu comme avant.": "The screen is back as it was.",
 "Moteur Ψ : {} ms.": "Ψ engine: {} ms.",
 "réservé au niveau {}": "reserved for level {}",
 "Ψ à l’écran en {} ms · Pharo confirme…": "Ψ on screen in {} ms · Pharo is confirming…",
 "Ψ annulé.": "Ψ undone.",
 "Ce dossier vient d’être supprimé par {}.": "This record has just been deleted by {}.",
 "Ce dossier vient d’être supprimé.": "This record has just been deleted.",
 "{#} champ": "{#} field",
 "{#} champs": "{#} fields",
 "0 champ": "0 fields",
 "{#} domaine": "{#} domain",
 "{#} domaines": "{#} domains",
 "0 domaine": "0 domains",
 "0 document": "0 documents",
 "0 dossier": "0 dossiers",
 "{#} domaine archivé": "{#} archived domain",
 "{#} domaines archivés": "{#} archived domains",
 "{#} ligne": "{#} row",
 "{#} lignes": "{#} rows",
 "0 ligne": "0 rows",
 "{#} fiche de {} : {}": "{#} record of {}: {}",
 "{#} fiches de {} : {}": "{#} records of {}: {}",
 "{#} valeur recopiée depuis « {} ».": "{#} value copied from “{}”.",
 "{#} valeurs recopiées depuis « {} ».": "{#} values copied from “{}”.",
 "{#} document copié": "{#} document copied",
 "{#} documents copiés": "{#} documents copied",
 "0 document copié": "0 documents copied",
 "{#} compte": "{#} account",
 "{#} comptes": "{#} accounts",
 "0 compte": "0 accounts",
 "{#} actif": "{#} active",
 "{#} actifs": "{#} active",
 "{#} session ouverte": "{#} open session",
 "{#} sessions ouvertes": "{#} open sessions",
 "0 session ouverte": "0 open sessions",
 "{#} événement": "{#} event",
 "{#} événements": "{#} events",
 "{}, dont {#} obligatoire": "{}, including {#} required",
 "{}, dont {#} obligatoires": "{}, including {#} required",
 "{#} dossier n’a": "{#} dossier",
 "{#} dossiers n’ont": "{#} dossiers",
 "{} · {#} champs affichés, {#} masqué": "{} · {#} fields shown, {#} hidden",
 "{} · {#} champ affiché, {#} masqué": "{} · {#} field shown, {#} hidden",
 "{} · {#} champ affiché, {#} masqués": "{} · {#} field shown, {#} hidden",
 "{} · {#} champs affichés, {#} masqués": "{} · {#} fields shown, {#} hidden",
 "champ affiché": "field shown",
 "champs affichés": "fields shown",
 "masqué": "hidden",
 "masqués": "hidden",
 "{#} événements (les 200 plus récents)": "{#} events (the 200 most recent)",
 "Pas encore de compte ?": "No account yet?",
 "Mot de passe oublié ? Un administrateur de votre organisation peut le réinitialiser.": "Forgot your password? An administrator of your organisation can reset it.",
 "Plus d’actions": "More actions",
 "Modifié à partir du": "Changed from",
 "Modifié jusqu’au": "Changed until",
 "{#} sur {#}": "{#} of {#}",
 "{#} dossier trouvé": "{#} dossier found",
 "{#} dossiers trouvés": "{#} dossiers found",
 "{} (les {#} premiers affichés)": "{} (first {#} shown)",
 "{#} fichier": "{#} file",
 "{#} fichiers": "{#} files",
 "{#} en attente": "{#} pending",
 "{#} fiche de {}": "{#} record of {}",
 "{#} fiches de {}": "{#} records of {}",
 "Proposition de l’assistant :": "Assistant''s proposal:",
 "Visiteur non connecté": "Visitor not signed in",
 "Champ": "Field",
 "Ancien nom": "Former name",
 "Action": "Action",
 "Modèle": "Template",
 "Monnaie": "Currency",
 "(vide)": "(empty)",
 "devient": "becomes",
 "Champ :": "Field:",
 "{#} ligne(s)": "{#} row(s)",
 "{#} fichier(s)": "{#} file(s)",
 "Place du logo": "Logo position",
 "Place des informations": "Information position",
 "Dernière connexion : {}": "Last sign-in: {}",
 "Options : valeur par défaut, verrouillage": "Options: default value, locking",
 "Options : valeur par défaut, numérotation, verrouillage": "Options: default value, numbering, locking",
 "Règles : longueur, bornes, unicité, condition": "Rules: length, bounds, uniqueness, condition",
 "Vous pouvez citer": "You can cite",
 "vous": "you",
 "{#} (+ {#} non enregistré)": "{#} (+ {#} unsaved)",
 "{#} (+ {#} non enregistrés)": "{#} (+ {#} unsaved)",
 "Annonce {#}": "Announcement {#}",
 "Actualité {#}": "News item {#}",
 "Événement {#}": "Event {#}",
 "Aucun document « {} ».": "No document “{}”.",
 "Domaine inconnu — AXΨL": "Unknown domain — AXΨL",
 "Document inconnu — AXΨL": "Unknown document — AXΨL",
 "Publié le {} par {}.": "Published on {} by {}.",
 "Publiée le {} par {}.": "Published on {} by {}.",
 "Remplacée le {} par {}": "Replaced on {} by {}",
 "modifié le {} par {}": "changed on {} by {}",
 "Acceptée par {} le {}": "Accepted by {} on {}",
 "Refusée par {} le {}": "Refused by {} on {}",
 "Traitée par {} le {}": "Handled by {} on {}",
 "Acceptée le {}": "Accepted on {}",
 "Refusée le {}": "Refused on {}",
 "Traitée le {}": "Handled on {}",
 "Actualité « {} »": "News item “{}”",
 "Annonce « {} »": "Announcement “{}”",
 "Événement « {} »": "Event “{}”",
 "{} (lien)": "{} (link)",
 "{} (image)": "{} (image)",
 "{} (titre)": "{} (title)",
 "{} (texte)": "{} (text)",
 "{} (date)": "{} (date)",
 "{} (lieu)": "{} (place)",
 "{} (au)": "{} (until)",
 "Identifiant technique inconnu : « {} ». Un champ nouveau reçoit le sien à l''enregistrement, et l''identifiant d''un champ ne change jamais.": "Unknown technical identifier: “{}”. A new field gets its own when saved, and a field''s identifier never changes.",
 "{}Remplacée le {}": "{}Replaced on {}",
 "Cette version a été modifiée depuis sa publication (son empreinte SHA-256 ne correspond plus) : elle ne peut plus être restaurée.": "This version has been changed since it was published (its SHA-256 fingerprint no longer matches): it can no longer be restored.",
 "Description actuelle : {}. Chaque enregistrement du document publie une version numérotée, protégée par son empreinte : comparez une ancienne version, ou remettez-la en place. Les dossiers en brouillon suivent la version actuelle ; les dossiers soumis, validés ou archivés gardent la leur.": "Current description: {}. Each save of the document publishes a numbered version, protected by its fingerprint: compare an earlier version, or put it back. Draft dossiers follow the current version; submitted, approved or archived dossiers keep their own.",
 "Enregistrer publie une nouvelle version du document. Les dossiers en brouillon y passent ; les dossiers soumis, validés ou archivés gardent la leur.": "Saving publishes a new version of the document. Draft dossiers move to it; submitted, approved or archived dossiers keep their own.",
 "La description actuelle ne correspond plus à son empreinte : elle a été modifiée en dehors d’AXΨL.": "The current description no longer matches its fingerprint: it was changed outside AXΨL.",
 "La version {} a été modifiée depuis sa publication (son empreinte SHA-256 ne correspond plus) : elle ne peut pas être restaurée.": "Version {} has been changed since it was published (its SHA-256 fingerprint no longer matches): it cannot be restored.",
 "Le document est en version {}. Enregistrer publie la version {}. Les dossiers en brouillon y passent ; les dossiers soumis, validés ou archivés gardent la leur.": "The document is at version {}. Saving publishes version {}. Draft dossiers move to it; submitted, approved or archived dossiers keep their own.",
 "Le dossier passe de la version {} à la version {} de son modèle.": "The dossier moves from version {} to version {} of its form.",
 "le modèle est en version {} ; ce dossier, {}, garde la sienne.": "the form is at version {}; this dossier, {}, keeps its own.",
 "le modèle est en version {} : ce dossier y passera à son prochain enregistrement.": "the form is at version {}: this dossier will move to it when next saved.",
 "Note de version": "Version note",
 "Nouvelle version": "New version",
 "Publiée à une date inconnue": "Published on an unknown date",
 "Publiée le {}": "Published on {}",
 "Publiée le {} par {}": "Published on {} by {}",
 "Publiée par {}": "Published by {}",
 "Restauration de la version {}.": "Restore of version {}.",
 "Suit les champs renommés de « {} ».": "Follows the renamed fields of “{}”.",
 "Version {} du modèle": "Version {} of the form",
 "Version actuelle :": "Current version:",
 "Valeurs non reprises": "Values not carried over",
 "Ces valeurs n’ont pas trouvé leur place dans la version actuelle du document. Elles restent gardées dans le dossier : recopiez-les dans un autre champ, ou ignorez-les.": "These values have no place in the current version of the form. They stay kept in the dossier: copy them into another field, or ignore them.",
 "Champ retiré du document.": "Field removed from the form.",
 "Copier": "Copy",
 "Copier la valeur de {}": "Copy the value of {}",
 "Gardée à l’enregistrement du dossier": "Kept when the dossier is saved",
 "Ignorer": "Ignore",
 "Ignorer la valeur de {}": "Ignore the value of {}",
 "La valeur est sélectionnée : copiez-la avec Ctrl+C.": "The value is selected: copy it with Ctrl+C.",
 "Le dossier passe de la version {} à la version {} de son modèle.{}": "The dossier moves from version {} to version {} of its form.{}",
 "modifié": "changed",
 "modifiés : {}": "changed: {}",
 "non repris": "not carried over",
 "non repris (voir « Valeurs non reprises ») : {}": "not carried over (see “Values not carried over”): {}",
 "Repris : {}": "Carried over: {}",
 "Valeur copiée : collez-la dans le champ de votre choix.": "Value copied: paste it into the field of your choice.",
 "Valeur ignorée : elle reste gardée dans le dossier.": "Value ignored: it stays kept in the dossier.",
 "Valeur non reprise introuvable : {}": "Value not carried over not found: {}",
 "Valeur non reprise introuvable : {}.": "Value not carried over not found: {}.",
 "Version {} → version {}": "Version {} → version {}",
 "Ajouter un champ facultatif": "Add an optional field",
 "Ajouter un champ obligatoire": "Add a required field",
 "Analyse d’impact": "Impact analysis",
 "Assouplir une règle": "Relax a rule",
 "Aucune conversion définie entre ces deux types": "No conversion defined between these two types",
 "Aucune suppression physique de données : désactivez-le": "No data is ever physically deleted: deactivate it",
 "Aucune transformation déclarée": "No declared transformation",
 "Aucune valeur à convertir": "No value to convert",
 "Aucune valeur touchée": "No value affected",
 "Brouillons qui passeront seuls à cette version : {} · qui attendront la confirmation de leur auteur : {} · dossiers soumis ou clos, qui gardent leur version : {}": "Drafts that will move to this version on their own: {} · that will wait for their author''s confirmation: {} · submitted or closed dossiers, which keep their version: {}",
 "Brouillons qui passeront seuls à cette version : {}": "Drafts that will move to this version on their own: {}",
 "qui attendront la confirmation de leur auteur : {}": "that will wait for their author''s confirmation: {}",
 "dossiers soumis ou clos, qui gardent leur version : {}": "submitted or closed dossiers, which keep their version: {}",
 "Calcul ou recopie : {}": "Calculation or copy: {}",
 "ces modifications demandent": "these changes require",
 "Cet enregistrement publiera la version {} du document.": "Saving will publish version {} of the form.",
 "cette modification demande": "this change requires",
 "Champ ajouté": "Field added",
 "Champ désactivé": "Field deactivated",
 "Champ désactivé : sa valeur reste gardée dans le dossier.": "Field deactivated: its value stays kept in the dossier.",
 "Champ réactivé": "Field reactivated",
 "Champ supprimé": "Field deleted",
 "Champ supprimé alors que des dossiers ont une valeur : désactivez-le plutôt": "Field deleted although dossiers have a value: deactivate it instead",
 "Changer la présentation (titre, explication, description, section, largeur, ordre)": "Change the presentation (title, explanation, description, section, width, order)",
 "Changer le document cité par une référence, ou le choix multiple": "Change the form a reference cites, or multiple choice",
 "Changer le niveau d''affichage": "Change the display level",
 "Changer le type d''un champ": "Change a field''s type",
 "Changer le type d''un champ (conversion définie)": "Change a field''s type (defined conversion)",
 "Changer le type d''un champ sans aucune donnée": "Change the type of a field without any data",
 "Changer les colonnes d''un tableau": "Change a table''s columns",
 "Changer un calcul ou une recopie (formule, valeur par défaut, numérotation, devise, verrouillage, affichage d''une référence)": "Change a calculation or a copy (formula, default value, numbering, currency, locking, display of a reference)",
 "Changer une condition de visibilité": "Change a visibility condition",
 "Condition d''affichage": "Display condition",
 "Condition d''obligation retirée": "Requirement condition removed",
 "Contrôle ajouté : {}": "Check added: {}",
 "Contrôle retiré : {}": "Check removed: {}",
 "Conversion explicite et testée": "Explicit, tested conversion",
 "Désactiver un champ": "Deactivate a field",
 "Devient obligatoire": "Becomes required",
 "Document cité ou choix multiple": "Cited form or multiple choice",
 "Donnez une justification pour publier.": "Give a justification to publish.",
 "Durcir une règle": "Tighten a rule",
 "Justification": "Justification",
 "Justification de l''expert": "Expert''s justification",
 "L''identifiant stable ne change pas": "The stable identifier does not change",
 "L''utilisateur choisit une autre option": "The user picks another option",
 "L''utilisateur le renseigne avant soumission": "The user fills it in before submitting",
 "La valeur est conservée dans l''historique de migration": "The value is kept in the migration history",
 "Le dossier est passé à la version {} du modèle.": "The dossier moved to version {} of the form.",
 "Le modèle est en version {} ; ce dossier est en version {}. Il n’y passe pas seul : {} votre confirmation.": "The form is at version {}; this dossier is at version {}. It does not move on its own: {} your confirmation.",
 "Les fiches déjà choisies sont revérifiées": "Records already chosen are checked again",
 "Les lignes déjà saisies sont revérifiées": "Rows already entered are checked again",
 "Les valeurs calculées sont recalculées": "Calculated values are recalculated",
 "Ligne de matrice inconnue : {}": "Unknown matrix row: {}",
 "longueur maximale": "maximum length",
 "longueur minimale": "minimum length",
 "Migration automatique": "Automatic migration",
 "Migration automatique, avec avertissement": "Automatic migration, with a warning",
 "Migration avec confirmation": "Migration with confirmation",
 "Modification absente de la matrice": "Change missing from the matrix",
 "N''est plus obligatoire": "No longer required",
 "Niveau : {} → {}": "Level: {} → {}",
 "Nouvelle version du modèle": "New version of the form",
 "Obligatoire pour une modification à risque : elle devient la note de la version.": "Required for a risky change: it becomes the version note.",
 "Obligatoire selon une condition": "Required under a condition",
 "Options ajoutées : {}": "Options added: {}",
 "Options retirées : {}": "Options removed: {}",
 "Options retirées, déjà choisies : {}": "Options removed, already chosen: {}",
 "Ordre des champs": "Order of the fields",
 "Passer à la version {}": "Move to version {}",
 "précision": "clarification",
 "Présentation : {}": "Presentation: {}",
 "Propriété « {} »": "Property “{}”",
 "Publication refusée par la matrice de compatibilité : {}.": "Publication refused by the compatibility matrix: {}.",
 "Refusé par la matrice de compatibilité : {}.": "Refused by the compatibility matrix: {}.",
 "Refusée (EX-08-10)": "Refused (EX-08-10)",
 "Règle assouplie : {}": "Rule relaxed: {}",
 "Règle durcie : {}": "Rule tightened: {}",
 "Remplacer un champ par plusieurs": "Replace a field with several",
 "Rendre un champ existant obligatoire": "Make an existing field required",
 "Renommé : « {} » → « {} »": "Renamed: “{}” → “{}”",
 "Renommer un champ (nom technique ou libellé)": "Rename a field (technical name or label)",
 "Respecte EX-05-09": "Complies with EX-05-09",
 "Retirer une option d''une liste déjà utilisée": "Remove an option already used from a list",
 "Retirer une option qu''aucun dossier n''utilise": "Remove an option no dossier uses",
 "Sections masquées": "Hidden sections",
 "Supprimer un champ d''une version publiée (des données existent)": "Delete a field from a published version (data exists)",
 "Supprimer un champ d''une version publiée (sans données)": "Delete a field from a published version (no data)",
 "Titre : « {} » → « {} »": "Title: “{}” → “{}”",
 "Traité comme une désactivation": "Treated as a deactivation",
 "Type : {} → {}": "Type: {} → {}",
 "Type : {} → {}, sans conversion définie, alors que des dossiers ont une valeur": "Type: {} → {}, without a defined conversion, although dossiers have a value",
 "Une justification est obligatoire (note de version) pour : {}.": "A justification is required (version note) for: {}.",
 "unicité": "uniqueness",
 "Valeurs déjà saisies revérifiées, erreurs listées": "Values already entered are checked again, errors listed",
 "Valeurs masquées conservées mais non transmises (EX-05-05)": "Hidden values kept but not sent (EX-05-05)",
 "Analyse d''impact d''une modification": "Impact analysis of a change",
 "Archivage d''un document": "Document archived",
 "Archiver le document": "Archive the document",
 "Archiver le document « {} » ?": "Archive the document “{}”?",
 "Ce document archivé n’a aucun dossier.": "This archived document has no dossiers.",
 "Désarchivage d''un document": "Document unarchived",
 "Désarchiver le document": "Unarchive the document",
 "Document « {} » archivé.": "Document “{}” archived.",
 "Document « {} » désarchivé : on y crée de nouveau des dossiers.": "Document “{}” unarchived: new dossiers can be created again.",
 "Document archivé : ses dossiers se lisent, suivent leur circuit et s’exportent, mais on n’y crée plus de dossiers et sa description ne change plus. Pour le rouvrir : « Plus d’actions », « Désarchiver le document ».": "Archived document: its dossiers can be read, follow their workflow and be exported, but no new dossiers are created and its description no longer changes. To reopen it: “More actions”, “Unarchive the document”.",
 "Le document « {} » est archivé : désarchivez-le pour le modifier.": "The document “{}” is archived: unarchive it to edit it.",
 "Le document « {} » est archivé : on n''y crée plus de dossiers.": "The document “{}” is archived: no new dossiers are created in it.",
 "On n’y crée plus de dossiers et sa description ne change plus. Ses dossiers restent lisibles, suivent leur circuit et s’exportent. Vous pourrez le désarchiver.": "No new dossiers are created in it and its description no longer changes. Its dossiers stay readable, follow their workflow and can be exported. You can unarchive it later.",
 "{} a soumis ce dossier : une autre personne doit le traiter.": "{} submitted this dossier: someone else must handle it.",
 "{} ne peut pas valider de dossier : son rôle ({}) ne le permet pas.": "{} cannot approve dossiers: their role ({}) does not allow it.",
 "{} ne voit pas les documents de ce domaine.": "{} cannot see the documents of this domain.",
 "À qui confier ce dossier ?": "Who should this dossier be assigned to?",
 "Affectation": "Assignment",
 "Affectation ou réaffectation": "Assignment or reassignment",
 "Aucun dossier rejeté ni à corriger.": "No rejected dossiers or dossiers to correct.",
 "Ce dossier est « {} » : il n''est pas en cours de traitement, il n''a pas de responsable à changer.": "This dossier is “{}”: it is not being processed, it has no owner to change.",
 "Ce dossier est confié à {} : seule cette personne, ou un administrateur, peut « {} ».": "This dossier is assigned to {}: only that person, or an administrator, can “{}”.",
 "Ce dossier est confié à {} : seule cette personne, ou un administrateur, peut le réaffecter.": "This dossier is assigned to {}: only that person, or an administrator, can reassign it.",
 "Ce dossier est déjà confié à {}.": "This dossier is already assigned to {}.",
 "Confier": "Assign",
 "Confier à…": "Assign to…",
 "Confier le dossier": "Assign the dossier",
 "Demander une correction": "Request a correction",
 "Dossier « {} » confié à {}.": "Dossier “{}” assigned to {}.",
 "En correction": "Being corrected",
 "Il est confié à {}. Le changement reste dans son historique.": "It is assigned to {}. The change stays in its history.",
 "La personne choisie en devient le responsable.": "The chosen person becomes its owner.",
 "Le compte de {} est désactivé.": "The account of {} is deactivated.",
 "Le dossier repart chez son responsable, en validation, et ne se modifie plus.": "The dossier goes back to its owner, for approval, and can no longer be edited.",
 "Le dossier revient à la personne qui l’a soumis, avec votre motif : elle le corrige puis vous le renvoie.": "The dossier goes back to the person who submitted it, with your reason: they correct it and send it back to you.",
 "Motif (facultatif)": "Reason (optional)",
 "Nouveau responsable": "New owner",
 "Personne d’autre ne peut recevoir ce dossier.": "Nobody else can receive this dossier.",
 "Réaffectation": "Reassignment",
 "Réaffecter": "Reassign",
 "Réaffecter le dossier": "Reassign the dossier",
 "Réaffecter…": "Reassign…",
 "Renvoyer": "Send back",
 "responsable : {}": "owner: {}",
 "Seule la personne qui a soumis ce dossier peut « {} ».": "Only the person who submitted this dossier can “{}”.",
 "Vos dossiers à reprendre": "Your dossiers to rework",
 "Votre rôle ({}) ne permet pas d''affecter un dossier.": "Your role ({}) does not allow assigning a dossier."
}
'
]

{ #category : 'live' }
AXPLWebServer >> isLiveChange: aRequest result: aResult [
	"Une requête qui a changé quelque chose pour les autres pages : pas
	la connexion, ni son propre compte, ni un aperçu, ni l'assistant
	(une proposition ne change rien), ni une requête refusée."
	| segments |
	segments := (aRequest url pathSegments ifNil: [ #() ])
		select: [ :each | each isString and: [ each notEmpty and: [ each ~= '/' ] ] ].
	(segments size >= 2 and: [ #('session' 'setup' 'me' 'assistant' 'live') includes: segments second ])
		ifTrue: [ ^ false ].
	(segments notEmpty and: [ segments last = 'preview' ]) ifTrue: [ ^ false ].
	(aResult isKindOf: ZnResponse) ifTrue: [ ^ aResult isSuccess ].
	aResult isDictionary ifTrue: [
		(aResult includesKey: #error) ifTrue: [ ^ false ].
		^ (aResult at: #ok ifAbsent: [ true ]) ~= false ].
	^ true
]

{ #category : 'live' }
AXPLWebServer >> liveEventsOf: aSnapshot for: anAXPLUserOrNil [
	"Les événements que cette personne peut voir : ceux de son
	organisation et ceux de Pharo lui-même (sans organisation). Sans
	l'organisation : elle ne sort pas."
	| organisationId |
	organisationId := anAXPLUserOrNil ifNotNil: [ :user | user organisation ].
	^ ((aSnapshot at: #events)
		select: [ :each |
			| owner |
			owner := each at: #organisation ifAbsent: [ nil ].
			owner isNil or: [ organisationId isNil or: [ owner = organisationId ] ] ])
		collect: [ :each |
			| copy |
			copy := each copy.
			copy removeKey: #organisation ifAbsent: [ ].
			copy ]
]

{ #category : 'live' }
AXPLWebServer >> liveResponseFor: aRequest [
	"Le canal en direct (AXPLLive). La page demande « quoi de neuf depuis
	la version N ? » : Pharo répond tout de suite s'il y a du nouveau,
	sinon garde la requête jusqu'au prochain changement (au plus
	liveTimeout). Hors de tout verrou : une attente ne bloque personne. La
	session n'est pas prolongée : une page ouverte sans rien faire expire
	quand même."
	| user since snapshot |
	(self rejectionOf: aRequest) ifNotNil: [ :rejection |
		^ self errorResponse: rejection value status: rejection key ].
	user := self authentication
		ifTrue: [ accountsLock critical: [ self accounts userForToken: (self sessionTokenOf: aRequest) touch: false ] ]
		ifFalse: [ nil ].
	(self authentication and: [ user isNil ]) ifTrue: [
		^ self errorResponse: 'Connectez-vous pour continuer.' status: 401 ].
	since := [ (aRequest uri queryAt: 'since' ifAbsent: [ '-1' ]) asInteger ifNil: [ -1 ] ]
		on: Error do: [ :err | -1 ].
	snapshot := AXPLLive default waitAfter: since timeout: self liveTimeout.
	snapshot at: #events put: (self liveEventsOf: snapshot for: user) asArray.
	^ (ZnResponse ok: (ZnEntity
		with: (NeoJSONWriter toString: snapshot)
		type: ZnMimeType applicationJson))
		yourself
]

{ #category : 'live' }
AXPLWebServer >> liveTimeout [
	"Le temps qu'une page attend au plus une nouvelle ; elle redemande aussitôt."
	^ 25 seconds
]

{ #category : 'live' }
AXPLWebServer >> publishLive: aRequest user: anAXPLUserOrNil result: aResult [
	"Une requête a changé quelque chose : les autres pages ouvertes le
	savent aussitôt (AXPLLive). L'onglet d'où elle vient (X-AXPL-Tab) ne
	se recharge pas : il a déjà la réponse."
	(self isLiveChange: aRequest result: aResult) ifFalse: [ ^ self ].
	AXPLLive default publish: (Dictionary new
		at: #kind put: 'web';
		at: #path put: '/' , aRequest url path asString;
		at: #method put: aRequest method asString asUppercase;
		at: #origin put: (aRequest headers at: 'X-AXPL-Tab' ifAbsent: [ nil ]);
		at: #by put: (anAXPLUserOrNil ifNotNil: [ :user | user login ]);
		at: #organisation put: (anAXPLUserOrNil ifNotNil: [ :user | user organisation ]);
		yourself)
]

{ #category : 'psi' }
AXPLWebServer >> psiTimed: aBlock [
	"Le temps de l'intercession dans Pharo (moteur Ψ, en microsecondes),
	renvoyé à la page qui l'affiche à côté du temps à l'écran : la
	modification du modèle elle-même prend une fraction de milliseconde."
	| result start |
	start := Time microsecondClockValue.
	result := aBlock value.
	(result isKindOf: Dictionary) ifTrue: [
		result at: #pharoMicroseconds put: Time microsecondClockValue - start ].
	^ result
]

{ #category : 'page' }
AXPLWebServer class >> landingPage [
	"La landing page d'AXΨL Platform (GET /decouvrir). Source : web/landing.html (npm run sync)."
	^ '<!DOCTYPE html>
<html lang="fr">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>AXΨL Platform — formulaires adaptatifs et explicables</title>
<meta name="description" content="AXΨL Platform : des formulaires métier qui s''adaptent au niveau de chaque utilisateur, expliquent chaque champ et se modifient en direct, sans développeur.">
<meta name="theme-color" content="#0e2a47">
<link rel="icon" href="data:image/svg+xml,%3Csvg xmlns=%22http://www.w3.org/2000/svg%22 viewBox=%220 0 32 32%22%3E%3Cdefs%3E%3ClinearGradient id=%22g%22 x1=%220%22 y1=%220%22 x2=%221%22 y2=%221%22%3E%3Cstop offset=%220%22 stop-color=%22%231f6fa8%22/%3E%3Cstop offset=%221%22 stop-color=%22%235bc0eb%22/%3E%3C/linearGradient%3E%3C/defs%3E%3Crect width=%2232%22 height=%2232%22 rx=%229%22 fill=%22url%28%23g%29%22/%3E%3Cpath d=%22M16 9.5v15M10.5 12.5v3.2a5.5 5.5 0 0 0 11 0v-3.2%22 fill=%22none%22 stroke=%22%23fff%22 stroke-width=%222.6%22 stroke-linecap=%22round%22/%3E%3Ccircle cx=%2225.5%22 cy=%226.5%22 r=%222.6%22 fill=%22%23f5b82e%22/%3E%3C/svg%3E">
<link rel="stylesheet" href="/landing.css">
<script src="/landing.js" defer></script>
</head>
<body>
<a class="skip" href="#contenu" data-i18n="skip">Aller au contenu</a>

<header class="lp-top" id="haut">
  <div class="lp-wrap lp-bar">
    <a class="lp-logo" href="/decouvrir" aria-label="AXΨL Platform, accueil">
      <svg class="lp-mark" viewBox="0 0 32 32" aria-hidden="true" focusable="false"><defs><linearGradient id="lpg" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#1f6fa8"/><stop offset=".6" stop-color="#3d9bd8"/><stop offset="1" stop-color="#5bc0eb"/></linearGradient></defs><rect width="32" height="32" rx="9" fill="url(#lpg)"/><circle cx="16" cy="17" r="10.5" fill="none" stroke="#fff" stroke-opacity=".35" stroke-width="1.6" stroke-dasharray="52 14" stroke-linecap="round"/><path d="M16 9.5v15M10.5 12.5v3.2a5.5 5.5 0 0 0 11 0v-3.2" fill="none" stroke="#fff" stroke-width="2.4" stroke-linecap="round"/><circle cx="25.5" cy="6.5" r="2.6" fill="#f5b82e"/></svg>
      <span class="lp-word">AX<span class="lp-psi">Ψ</span>L</span>
    </a>
    <button type="button" class="lp-menu" id="lpMenu" aria-expanded="false" aria-controls="lpNav">
      <svg viewBox="0 0 24 24" aria-hidden="true" focusable="false"><path d="M4 7h16M4 12h16M4 17h16"/></svg>
      <span data-i18n="menu">Menu</span>
    </button>
    <nav class="lp-nav" id="lpNav" aria-label="Sections de la page" data-i18n-aria="navLabel">
      <a href="#piliers" data-i18n="navPillars">Principe</a>
      <a href="#usages" data-i18n="navUses">Exemples</a>
      <a href="#offres" data-i18n="navPlans">Offres</a>
      <a href="#faq" data-i18n="navFaq">FAQ</a>
    </nav>
    <div class="lp-actions">
      <button type="button" class="lp-lang" id="lpLang"><span data-i18n="langShort">EN</span><span class="sr" data-i18n="langSwitch"> — lire en anglais</span></button>
      <a class="lp-link" href="/espace" data-i18n="signIn">Se connecter</a>
      <a class="lp-btn lp-btn-beacon lp-btn-sm" href="/demande-de-compte" data-i18n="demo">Demander une démo</a>
    </div>
  </div>
</header>

<main id="contenu">

<section class="lp-hero" aria-labelledby="heroTitle">
  <div class="lp-wrap lp-hero-in">
    <div class="lp-hero-text">
      <h1 id="heroTitle" data-i18n="heroTitle">Chaque utilisateur voit le formulaire de son niveau.</h1>
      <p class="lp-lead" data-i18n="heroLead">AXΨL affiche à chacun les champs de son niveau (Simple, Base ou Expert), explique pourquoi chaque champ est demandé, et permet à un expert de modifier le formulaire pendant que l''application tourne.</p>
      <div class="lp-cta">
        <a class="lp-btn lp-btn-beacon" href="/demande-de-compte" data-i18n="demo">Demander une démo</a>
        <a class="lp-btn lp-btn-ghost" href="#comment" data-i18n="how">Voir comment ça marche</a>
      </div>
      <p class="lp-note" data-i18n="heroNote">Logiciel libre (licence MIT), en français et en anglais, installé sur votre propre serveur.</p>
    </div>

    <figure class="lp-mock" aria-labelledby="mockCaption">
      <div class="lp-mock-win">
        <p class="lp-mock-bar" data-i18n="mockTitle">Dossier patient</p>
        <div class="lp-seg" role="group" aria-label="Niveau de l''exemple" data-i18n-aria="mockLevels">
          <button type="button" data-level="1" aria-pressed="true" data-i18n="lvSimple">Simple</button>
          <button type="button" data-level="2" aria-pressed="false" data-i18n="lvBase">Base</button>
          <button type="button" data-level="3" aria-pressed="false" data-i18n="lvExpert">Expert</button>
        </div>
        <ul class="lp-fields" id="lpFields" data-level="1">
          <li class="lv1"><span data-i18n="fName">Nom</span><i></i></li>
          <li class="lv1"><span data-i18n="fFirst">Prénom</span><i></i></li>
          <li class="lv1"><span data-i18n="fBirth">Date de naissance</span><i></i><em class="lp-tip" data-i18n="fBirthWhy">Pourquoi ? Pour calculer les doses selon l''âge.</em></li>
          <li class="lv2"><span data-i18n="fAddress">Adresse</span><i></i></li>
          <li class="lv2"><span data-i18n="fInsurance">N° d''assurance maladie</span><i></i></li>
          <li class="lv3"><span data-i18n="fAllergies">Allergies</span><i></i></li>
          <li class="lv3 lp-new"><span data-i18n="fBlood">Groupe sanguin</span><i></i><em class="lp-psi-tag">Ψ <span data-i18n="added">ajouté en direct</span></em></li>
        </ul>
        <p class="lp-count" aria-hidden="true"><span id="lpCount">3</span> <span data-i18n="fieldsShown">champs affichés</span></p>
      </div>
      <figcaption id="mockCaption" class="lp-cap" data-i18n="mockCaption">Le même dossier à trois niveaux. Choisissez un niveau.</figcaption>
    </figure>
  </div>
</section>

<section class="lp-sec" id="piliers" aria-labelledby="pillarsTitle">
  <div class="lp-wrap">
    <h2 id="pillarsTitle" class="lp-h2" data-i18n="pillarsTitle">Quatre problèmes des formulaires métier, quatre réponses</h2>
    <p class="lp-sub" data-i18n="pillarsSub">Chaque champ est décrit une seule fois. Les quatre réponses viennent de cette description.</p>
    <dl class="lp-pillars">
      <div><dt><b>A</b> <span data-i18n="aTitle">Adaptation</span></dt>
        <dd><span class="lp-pb" data-i18n="aPb">Un débutant voit tous les champs de l''expert.</span> <span data-i18n="aText">Avec AXΨL, chacun voit les champs de son niveau, ou seulement les obligatoires quand il est pressé.</span></dd></div>
      <div><dt><b>X</b> <span data-i18n="xTitle">Explication</span></dt>
        <dd><span class="lp-pb" data-i18n="xPb">Personne ne sait pourquoi un champ est demandé.</span> <span data-i18n="xText">Chaque champ donne sa raison, avec un texte adapté au niveau. Un champ masqué dit aussi pourquoi il l''est.</span></dd></div>
      <div><dt><b class="lp-psi">Ψ</b> <span data-i18n="psiTitle">Évolution en direct</span></dt>
        <dd><span class="lp-pb" data-i18n="psiPb">Ajouter un champ attend un développeur.</span> <span data-i18n="psiText">Un expert ajoute, renomme ou rend obligatoire un champ pendant que l''application tourne. Chaque modification est tracée et peut être annulée.</span></dd></div>
      <div><dt><b>L</b> <span data-i18n="lTitle">Low-code</span></dt>
        <dd><span class="lp-pb" data-i18n="lPb">Chaque nouveau document devient un projet informatique.</span> <span data-i18n="lText">Les documents et leurs circuits de validation se créent dans le navigateur.</span></dd></div>
    </dl>
  </div>
</section>

<section class="lp-sec lp-alt" id="comment" aria-labelledby="howTitle">
  <div class="lp-wrap">
    <h2 id="howTitle" class="lp-h2" data-i18n="howTitle">De la description au formulaire</h2>
    <ol class="lp-steps">
      <li><h3 data-i18n="s1t">Décrire les champs</h3><p data-i18n="s1">Nom, type, niveau, règle et explication, dans le studio par glisser-déposer ou à partir d''un modèle de la bibliothèque.</p></li>
      <li><h3 data-i18n="s2t">Ouvrir un dossier</h3><p data-i18n="s2">Le formulaire suit le niveau et le rôle de la personne connectée, sur ordinateur comme sur téléphone.</p></li>
      <li><h3 data-i18n="s3t">Modifier en direct</h3><p data-i18n="s3">Une modification Ψ apparaît aussitôt chez tous les utilisateurs et reste inscrite au journal.</p></li>
    </ol>
  </div>
</section>

<section class="lp-sec" id="usages" aria-labelledby="usesTitle">
  <div class="lp-wrap">
    <h2 id="usesTitle" class="lp-h2" data-i18n="usesTitle">Trois exemples livrés avec AXΨL</h2>
    <div class="lp-cols">
      <article><h3 data-i18n="u1t">Dossier patient</h3><p data-i18n="u1">L''accueil saisit l''essentiel, le médecin voit le dossier complet. Pendant une épidémie, un expert ajoute « Groupe sanguin » sans arrêter le service.</p></article>
      <article><h3 data-i18n="u2t">Dossier étudiant</h3><p data-i18n="u2">L''étudiant remplit une inscription courte ; la scolarité voit le suivi complet et valide le dossier.</p></article>
      <article><h3 data-i18n="u3t">Documents administratifs</h3><p data-i18n="u3">Demandes, factures et attestations suivent leur circuit, s''impriment en A4 et gardent leurs versions.</p></article>
    </div>
  </div>
</section>

<section class="lp-sec lp-alt" aria-labelledby="featTitle">
  <div class="lp-wrap">
    <h2 id="featTitle" class="lp-h2" data-i18n="featTitle">Autour des formulaires</h2>
    <dl class="lp-feats">
      <div><dt data-i18n="f1t">Dossiers et circuits</dt><dd data-i18n="f1">Soumission, validation et refus, en tableau ou en kanban.</dd></div>
      <div><dt data-i18n="f2t">Aperçu A4</dt><dd data-i18n="f2">Chaque document prêt à imprimer ou à enregistrer en PDF.</dd></div>
      <div><dt data-i18n="f3t">Rôles et journal</dt><dd data-i18n="f3">Chaque route est protégée par un droit ; chaque action est inscrite au journal d''audit.</dd></div>
      <div><dt data-i18n="f4t">Recherche et export</dt><dd data-i18n="f4">Filtres, tableau de bord et export CSV.</dd></div>
      <div><dt data-i18n="f5t">Deux langues</dt><dd data-i18n="f5">Français et anglais, au choix de chaque utilisateur.</dd></div>
      <div><dt data-i18n="f6t">Un serveur Pharo</dt><dd data-i18n="f6">Installé sur vos machines, avec sauvegarde et restauration.</dd></div>
    </dl>
  </div>
</section>

<section class="lp-sec" id="offres" aria-labelledby="plansTitle">
  <div class="lp-wrap">
    <h2 id="plansTitle" class="lp-h2" data-i18n="plansTitle">Offres</h2>
    <p class="lp-sub" data-i18n="plansSub">Le logiciel est libre. Les offres payantes ajoutent la mise en place et l''assistance ; leur prix se fixe sur devis.</p>
    <div class="lp-plans">
      <article class="lp-plan">
        <h3>Community</h3>
        <p class="lp-price" data-i18n="planFree">Gratuit, licence MIT</p>
        <ul>
          <li data-i18n="c1">Formulaires adaptatifs et explicables</li>
          <li data-i18n="c2">Modifications Ψ en direct</li>
          <li data-i18n="c3">Installation par vos soins</li>
        </ul>
        <a class="lp-btn lp-btn-ghost" href="#faq" data-i18n="planStart">Comment l''installer</a>
      </article>
      <article class="lp-plan">
        <h3>Professional</h3>
        <p class="lp-price" data-i18n="planQuote">Sur devis</p>
        <ul>
          <li data-i18n="pr1">Tout Community</li>
          <li data-i18n="pr2">Studio, bibliothèque de modèles, circuits</li>
          <li data-i18n="pr3">Mise en place et assistance</li>
        </ul>
        <a class="lp-btn lp-btn-beacon" href="/demande-de-compte" data-i18n="demo">Demander une démo</a>
      </article>
      <article class="lp-plan">
        <h3>Enterprise</h3>
        <p class="lp-price" data-i18n="planQuote">Sur devis</p>
        <ul>
          <li data-i18n="e1">Tout Professional</li>
          <li data-i18n="e2">Plusieurs organisations</li>
          <li data-i18n="e3">Déploiement dédié et intégrations</li>
        </ul>
        <a class="lp-btn lp-btn-ghost" href="/contact" data-i18n="planContact">Nous contacter</a>
      </article>
    </div>
  </div>
</section>

<section class="lp-sec lp-alt" id="faq" aria-labelledby="faqTitle">
  <div class="lp-wrap lp-narrow">
    <h2 id="faqTitle" class="lp-h2" data-i18n="faqTitle">Questions fréquentes</h2>
    <div class="lp-faq">
      <details><summary data-i18n="q1">Où sont hébergées nos données ?</summary><p data-i18n="a1">Sur votre propre serveur. AXΨL est un serveur Pharo que vous installez chez vous : vos dossiers ne quittent pas votre organisation.</p></details>
      <details><summary data-i18n="q2">Faut-il savoir programmer ?</summary><p data-i18n="a2">Non. Les formulaires, les documents et les circuits se créent dans le navigateur. Les développeurs Pharo peuvent aussi décrire leurs propres objets métier.</p></details>
      <details><summary data-i18n="q3">Que se passe-t-il si une modification Ψ est une erreur ?</summary><p data-i18n="a3">Elle s''annule en un clic. Le journal garde qui l''a faite, quand, et ce qui a changé.</p></details>
      <details><summary data-i18n="q4">Comment l''installer ?</summary><p data-i18n="a4">Dans une image Pharo 13, chargez le projet avec Metacello puis démarrez le serveur web. Le guide pas à pas est dans le dépôt du projet.</p></details>
      <details><summary data-i18n="q5">L''interface est-elle accessible ?</summary><p data-i18n="a5">Elle se pilote au clavier et avec un lecteur d''écran, et propose un thème sombre. Chaque version passe un contrôle automatique d''accessibilité (axe et Lighthouse).</p></details>
    </div>
  </div>
</section>

<section class="lp-final" aria-labelledby="finalTitle">
  <div class="lp-wrap lp-final-in">
    <h2 id="finalTitle" data-i18n="finalTitle">Voir AXΨL sur vos propres dossiers</h2>
    <p data-i18n="finalText">Décrivez-nous un formulaire que vous utilisez ; nous vous le montrons à trois niveaux.</p>
    <div class="lp-cta">
      <a class="lp-btn lp-btn-beacon" href="/demande-de-compte" data-i18n="demo">Demander une démo</a>
      <a class="lp-btn lp-btn-onDark" href="/espace" data-i18n="signIn">Se connecter</a>
    </div>
  </div>
</section>

</main>

<footer class="lp-foot">
  <div class="lp-wrap lp-foot-in">
    <p><span class="lp-word lp-word-sm">AX<span class="lp-psi">Ψ</span>L</span> <span data-i18n="footTag">Platform : formulaires adaptatifs, explicables et modifiables en direct.</span></p>
    <nav aria-label="Liens du pied de page" data-i18n-aria="footNav">
      <a href="/a-propos" data-i18n="footAbout">À propos</a>
      <a href="/confidentialite" data-i18n="footPrivacy">Confidentialité</a>
      <a href="/contact" data-i18n="footContact">Contact</a>
      <a href="#haut" data-i18n="footTop">Haut de page</a>
    </nav>
    <p class="lp-small" data-i18n="footCopy">Licence MIT · ENI Fianarantsoa · 2026</p>
  </div>
</footer>
</body>
</html>
'
]

{ #category : 'page' }
AXPLWebServer class >> landingScript [
	"Le script de la landing page (GET /landing.js). Source : web/landing.js (npm run sync)."
	^ '/* Landing page d''AXΨL Platform (GET /decouvrir) : langue (la même que
   l''application, clé axpl-lang), thème, menu sur téléphone, maquette
   animée des trois niveaux. */
(function () {
  "use strict";
  var root = document.documentElement;
  try {
    var t = localStorage.getItem("axpl-theme");
    if (t === "light" || t === "dark") { root.setAttribute("data-theme", t); }
  } catch { /* stockage indisponible */ }
  var reduce = window.matchMedia("(prefers-reduced-motion: reduce)").matches;

  var EN = {
    skip: "Skip to content", menu: "Menu", navLabel: "Page sections", navPillars: "Principle", navUses: "Examples", navPlans: "Plans", navFaq: "FAQ",
    langSwitch: " — read in French", langShort: "FR", signIn: "Sign in", demo: "Request a demo", how: "See how it works",
    heroTitle: "Every user sees the form for their level.",
    heroLead: "AXΨL shows each person the fields of their level (Simple, Base or Expert), explains why each field is asked, and lets an expert change the form while the application runs.",
    heroNote: "Free software (MIT licence), in French and English, installed on your own server.",
    mockTitle: "Patient record", mockLevels: "Example level", lvSimple: "Simple", lvBase: "Base", lvExpert: "Expert",
    fName: "Last name", fFirst: "First name", fBirth: "Date of birth", fBirthWhy: "Why? To compute doses by age.",
    fAddress: "Address", fInsurance: "Health insurance no.", fAllergies: "Allergies", fBlood: "Blood type", added: "added live",
    fieldsShown: "fields shown", mockCaption: "The same record at three levels. Pick a level.",
    pillarsTitle: "Four problems with business forms, four answers", pillarsSub: "Each field is described once. The four answers come from that description.",
    aTitle: "Adaptation", aPb: "A beginner sees every field the expert sees.", aText: "With AXΨL, everyone sees the fields of their level, or only the required ones when in a hurry.",
    xTitle: "Explanation", xPb: "Nobody knows why a field is asked.", xText: "Each field gives its reason, in words suited to the level. A hidden field also says why it is hidden.",
    psiTitle: "Live changes", psiPb: "Adding a field waits for a developer.", psiText: "An expert adds, renames or makes a field required while the application runs. Every change is logged and can be undone.",
    lTitle: "Low-code", lPb: "Every new document turns into an IT project.", lText: "Documents and their approval workflows are created in the browser.",
    howTitle: "From description to form",
    s1t: "Describe the fields", s1: "Name, type, level, rule and explanation, in the studio by drag and drop or from a template in the library.",
    s2t: "Open a record", s2: "The form follows the level and role of the signed-in person, on desktop as on phone.",
    s3t: "Change it live", s3: "A Ψ change shows up at once for every user and stays in the log.",
    usesTitle: "Three examples shipped with AXΨL",
    u1t: "Patient record", u1: "The front desk enters the essentials, the doctor sees the full record. During an epidemic, an expert adds “Blood type” without stopping the service.",
    u2t: "Student record", u2: "The student fills in a short enrolment; the registrar sees the full record and approves it.",
    u3t: "Administrative documents", u3: "Requests, invoices and certificates follow their workflow, print on A4 and keep their versions.",
    featTitle: "Around the forms",
    f1t: "Records and workflows", f1: "Submit, approve and reject, as a table or a kanban board.",
    f2t: "A4 preview", f2: "Every document ready to print or save as PDF.",
    f3t: "Roles and log", f3: "Every route is protected by a permission; every action is written to the audit log.",
    f4t: "Search and export", f4: "Filters, dashboard and CSV export.",
    f5t: "Two languages", f5: "French and English, as each user chooses.",
    f6t: "One Pharo server", f6: "Installed on your machines, with backup and restore.",
    plansTitle: "Plans", plansSub: "The software is free. Paid plans add setup and support; their price is quoted.",
    planFree: "Free, MIT licence", c1: "Adaptive, self-explaining forms", c2: "Live Ψ changes", c3: "You install it", planStart: "How to install it",
    planQuote: "On quotation", pr1: "Everything in Community", pr2: "Studio, template library, workflows", pr3: "Setup and support",
    e1: "Everything in Professional", e2: "Several organisations", e3: "Dedicated deployment and integrations", planContact: "Contact us",
    faqTitle: "Frequently asked questions",
    q1: "Where is our data hosted?", a1: "On your own server. AXΨL is a Pharo server you install in-house: your records never leave your organisation.",
    q2: "Do we need to know how to code?", a2: "No. Forms, documents and workflows are created in the browser. Pharo developers can also describe their own business objects.",
    q3: "What if a Ψ change is a mistake?", a3: "It is undone in one click. The log keeps who made it, when, and what changed.",
    q4: "How do we install it?", a4: "In a Pharo 13 image, load the project with Metacello, then start the web server. The step-by-step guide is in the project repository.",
    q5: "Is the interface accessible?", a5: "It works with the keyboard and a screen reader, and has a dark theme. Every version goes through an automatic accessibility check (axe and Lighthouse).",
    finalTitle: "See AXΨL on your own records", finalText: "Describe a form you use; we show it to you at three levels.",
    footTag: "Platform: adaptive, explainable forms you can change live.", footNav: "Footer links",
    footAbout: "About", footPrivacy: "Privacy", footContact: "Contact", footTop: "Back to top", footCopy: "MIT licence · ENI Fianarantsoa · 2026"
  };
  var TITLE = { fr: document.title, en: "AXΨL Platform — adaptive, explainable forms" };
  var FR = {};

  function ready(fn) {
    if (document.readyState === "loading") { document.addEventListener("DOMContentLoaded", fn); } else { fn(); }
  }

  ready(function () {
    var texts = document.querySelectorAll("[data-i18n]");
    var labels = document.querySelectorAll("[data-i18n-aria]");
    texts.forEach(function (el) { FR["t:" + el.getAttribute("data-i18n")] = el.textContent; });
    labels.forEach(function (el) { FR["a:" + el.getAttribute("data-i18n-aria")] = el.getAttribute("aria-label"); });
    var lang = "fr";
    try { lang = localStorage.getItem("axpl-lang") === "en" ? "en" : "fr"; } catch { lang = "fr"; }

    function applyLang(next) {
      lang = next;
      root.lang = lang;
      document.title = TITLE[lang];
      texts.forEach(function (el) {
        var k = el.getAttribute("data-i18n");
        el.textContent = lang === "en" && EN[k] ? EN[k] : FR["t:" + k];
      });
      labels.forEach(function (el) {
        var k = el.getAttribute("data-i18n-aria");
        el.setAttribute("aria-label", lang === "en" && EN[k] ? EN[k] : FR["a:" + k]);
      });
    }
    if (lang === "en") { applyLang("en"); }
    document.getElementById("lpLang").addEventListener("click", function () {
      var next = lang === "en" ? "fr" : "en";
      try { localStorage.setItem("axpl-lang", next); } catch { /* stockage indisponible */ }
      applyLang(next);
    });

    // Menu sur téléphone et tablette.
    var menu = document.getElementById("lpMenu"), nav = document.getElementById("lpNav");
    function setMenu(open) {
      nav.classList.toggle("open", open);
      menu.setAttribute("aria-expanded", String(open));
    }
    menu.addEventListener("click", function () { setMenu(menu.getAttribute("aria-expanded") !== "true"); });
    nav.addEventListener("click", function (e) { if (e.target.closest("a")) { setMenu(false); } });
    document.addEventListener("keydown", function (e) {
      if (e.key === "Escape" && menu.getAttribute("aria-expanded") === "true") { setMenu(false); menu.focus(); }
    });

    // Maquette : Simple → Base → Expert, en boucle tant qu''on n''a pas choisi.
    var list = document.getElementById("lpFields"), count = document.getElementById("lpCount");
    var buttons = document.querySelectorAll(".lp-seg button");
    var level = 1, timer = null;
    function show(n, animate) {
      var before = level;
      level = n;
      list.setAttribute("data-level", String(n));
      buttons.forEach(function (b) { b.setAttribute("aria-pressed", String(Number(b.getAttribute("data-level")) === n)); });
      var shown = 0;
      list.querySelectorAll("li").forEach(function (li) {
        var lv = li.classList.contains("lv3") ? 3 : li.classList.contains("lv2") ? 2 : 1;
        if (lv <= n) { shown++; }
        li.classList.remove("lp-in");
        if (animate && lv <= n && lv > before) { void li.offsetWidth; li.classList.add("lp-in"); }
      });
      count.textContent = String(shown);
    }
    buttons.forEach(function (b) {
      b.addEventListener("click", function () {
        clearInterval(timer);
        timer = null;
        show(Number(b.getAttribute("data-level")), !reduce);
      });
    });
    if (reduce) {
      show(3, false);
    } else {
      show(1, false);
      timer = setInterval(function () { show(level === 3 ? 1 : level + 1, true); }, 3200);
      document.addEventListener("visibilitychange", function () {
        if (document.hidden && timer) { clearInterval(timer); timer = null; }
      });
    }
  });
}());
'
]

{ #category : 'page' }
AXPLWebServer class >> landingStyle [
	"La feuille de style de la landing page (GET /landing.css). Source : web/landing.css (npm run sync)."
	^ '/* Landing page d''AXΨL Platform (GET /decouvrir). Les couleurs sont celles de
   l''application (app.css) : dégradé marine → ciel, Ψ violet, phare jaune. */
:root{--bg:#f6f9fc;--bg-alt:#eef4f9;--card:#fff;--line:#dfe7ef;--text:#10233a;--text2:#33465c;--muted:#56687c;--strong:#0e2a47;
--accent:#1f6fa8;--accent-strong:#175a8a;--accent-bg:#eaf4fb;--psi:#6d28d9;--psi-bg:#f3e8ff;--beacon:#f5b82e;--beacon-strong:#e5a514;--on-beacon:#0e2a47;
--ok:#047857;--navy:#0e2a47;--grad:linear-gradient(120deg,#1f6fa8,#3d9bd8 55%,#5bc0eb);
--shadow:0 1px 2px rgba(14,42,71,.06),0 8px 24px rgba(14,42,71,.07);--shadow-lg:0 2px 4px rgba(14,42,71,.06),0 24px 48px rgba(14,42,71,.14);
--r:16px;--ease:cubic-bezier(.2,.7,.2,1);color-scheme:light}
@media (prefers-color-scheme:dark){:root:not([data-theme=light]){--bg:#0a1828;--bg-alt:#0d1f33;--card:#0f2236;--line:#1e3650;--text:#e6eef6;--text2:#c5d3e1;--muted:#a3b5c7;--strong:#f1f6fb;
--navy:#11304f;--accent:#6cb8ea;--accent-strong:#8cc8f0;--accent-bg:#12304b;--psi:#c4b5fd;--psi-bg:#2a2140;--ok:#6ee7b7;
--shadow:0 1px 2px rgba(0,0,0,.3),0 8px 24px rgba(0,0,0,.25);--shadow-lg:0 2px 4px rgba(0,0,0,.3),0 24px 48px rgba(0,0,0,.45);color-scheme:dark}}
:root[data-theme=dark]{--bg:#0a1828;--bg-alt:#0d1f33;--card:#0f2236;--line:#1e3650;--text:#e6eef6;--text2:#c5d3e1;--muted:#a3b5c7;--strong:#f1f6fb;
--navy:#11304f;--accent:#6cb8ea;--accent-strong:#8cc8f0;--accent-bg:#12304b;--psi:#c4b5fd;--psi-bg:#2a2140;--ok:#6ee7b7;
--shadow:0 1px 2px rgba(0,0,0,.3),0 8px 24px rgba(0,0,0,.25);--shadow-lg:0 2px 4px rgba(0,0,0,.3),0 24px 48px rgba(0,0,0,.45);color-scheme:dark}

*,*::before,*::after{box-sizing:border-box}
html{scroll-behavior:smooth;scroll-padding-top:84px}
body{margin:0;background:var(--bg);color:var(--text);font:16px/1.6 Inter,system-ui,-apple-system,"Segoe UI",Roboto,sans-serif;-webkit-font-smoothing:antialiased;overflow-x:hidden}
h1,h2,h3{color:var(--strong);margin:0;letter-spacing:-.02em;text-wrap:balance}
p{margin:0}
a{color:var(--accent)}
svg{flex:none}
:focus-visible{outline:3px solid var(--accent);outline-offset:3px;border-radius:6px}
.sr{position:absolute;width:1px;height:1px;padding:0;margin:-1px;overflow:hidden;clip:rect(0 0 0 0);white-space:nowrap;border:0}
.skip{position:absolute;left:12px;top:-60px;z-index:20;background:var(--card);color:var(--strong);padding:10px 16px;border-radius:10px;box-shadow:var(--shadow-lg);font-weight:600}
.skip:focus{top:12px}
.lp-wrap{width:100%;max-width:1180px;margin:0 auto;padding:0 24px}
.lp-narrow{max-width:820px}

/* En-tête */
.lp-top{position:sticky;top:0;z-index:10;background:var(--card);background:color-mix(in srgb,var(--bg) 82%,transparent);-webkit-backdrop-filter:saturate(1.6) blur(14px);backdrop-filter:saturate(1.6) blur(14px);border-bottom:1px solid var(--line)}
.lp-bar{display:flex;align-items:center;gap:20px;min-height:68px}
.lp-logo{display:flex;align-items:center;gap:10px;text-decoration:none;min-height:44px}
.lp-mark{width:34px;height:34px}
.lp-word{font-size:20px;font-weight:800;letter-spacing:-.02em;color:var(--strong)}
.lp-word-sm{font-size:17px}
.lp-psi{color:var(--psi)}
.lp-nav{display:flex;gap:4px;margin-left:12px}
.lp-nav a{display:inline-flex;align-items:center;min-height:44px;padding:0 12px;border-radius:10px;color:var(--text2);text-decoration:none;font-size:15px;font-weight:500;transition:background .18s,color .18s}
.lp-nav a:hover{background:var(--accent-bg);color:var(--strong)}
.lp-actions{display:flex;align-items:center;gap:8px;margin-left:auto}
.lp-lang{min-width:44px;min-height:44px;border:1px solid var(--line);border-radius:10px;background:var(--card);color:var(--text2);font:600 13px/1 inherit;cursor:pointer;transition:border-color .18s}
.lp-lang:hover{border-color:var(--accent)}
.lp-link{display:inline-flex;align-items:center;min-height:44px;padding:0 10px;color:var(--text2);text-decoration:none;font-weight:600;font-size:15px}
.lp-link:hover{color:var(--strong)}
.lp-menu{display:none;align-items:center;gap:6px;min-height:44px;padding:0 12px;border:1px solid var(--line);border-radius:10px;background:var(--card);color:var(--text2);font:600 14px/1 inherit;cursor:pointer;order:3}
.lp-menu svg{width:20px;height:20px;fill:none;stroke:currentColor;stroke-width:2;stroke-linecap:round}

/* Boutons */
.lp-btn{display:inline-flex;align-items:center;justify-content:center;gap:8px;min-height:48px;padding:0 22px;border-radius:10px;font-weight:700;font-size:16px;text-decoration:none;border:1px solid transparent;cursor:pointer;transition:background .18s,border-color .18s}
.lp-btn-sm{min-height:44px;padding:0 16px;font-size:15px}
.lp-btn-beacon{background:var(--beacon);color:var(--on-beacon)}
.lp-btn-beacon:hover{background:var(--beacon-strong)}
.lp-btn-ghost{background:var(--card);color:var(--strong);border-color:var(--line)}
.lp-btn-ghost:hover{border-color:var(--accent);color:var(--accent-strong)}
.lp-btn-onDark{background:transparent;color:#fff;border-color:rgba(255,255,255,.55)}
.lp-btn-onDark:hover{background:rgba(255,255,255,.12);border-color:#fff}

/* Héros : le texte et la maquette, qui est l''image de la page */
.lp-hero{padding:72px 0 80px;border-bottom:1px solid var(--line)}
.lp-hero-in{display:grid;grid-template-columns:minmax(0,1fr) minmax(0,1fr);gap:56px;align-items:center}
.lp-hero h1{font-size:clamp(34px,4.6vw,52px);line-height:1.06;font-weight:800;letter-spacing:-.03em}
.lp-lead{margin-top:20px;font-size:clamp(17px,1.5vw,19px);color:var(--text2);max-width:34em}
.lp-cta{display:flex;flex-wrap:wrap;gap:12px;margin-top:32px}
.lp-note{margin-top:20px;color:var(--muted);font-size:14px}

/* Maquette */
.lp-mock{margin:0}
.lp-mock-win{background:var(--card);border:1px solid var(--line);border-radius:16px;box-shadow:var(--shadow-lg);padding:18px 20px 16px}
.lp-mock-bar{margin:0 0 14px;font-size:14px;font-weight:700;color:var(--strong)}
.lp-seg{display:flex;gap:4px;padding:4px;border-radius:10px;background:var(--bg-alt);margin-bottom:14px}
.lp-seg button{flex:1;min-height:44px;border:0;border-radius:8px;background:transparent;color:var(--muted);font:600 14px/1 inherit;cursor:pointer;transition:background .2s,color .2s}
.lp-seg button:hover{color:var(--strong)}
.lp-seg button[aria-pressed=true]{background:var(--card);color:var(--strong);box-shadow:0 1px 2px rgba(14,42,71,.12),0 0 0 1px rgba(14,42,71,.06)}
.lp-fields{list-style:none;margin:0;padding:0;display:grid;gap:8px}
.lp-fields li{position:relative;display:grid;grid-template-columns:150px minmax(0,1fr);align-items:center;gap:12px;min-height:40px;font-size:14px;color:var(--text2)}
.lp-fields li i{display:block;height:34px;border:1px solid var(--line);border-radius:8px;background:var(--bg)}
.lp-fields[data-level="1"] .lv2,.lp-fields[data-level="1"] .lv3,.lp-fields[data-level="2"] .lv3{display:none}
.lp-fields li.lp-in{animation:lpIn .35s var(--ease)}
@keyframes lpIn{from{opacity:0;transform:translateY(-4px)}to{opacity:1;transform:none}}
.lp-tip,.lp-psi-tag{position:absolute;right:8px;top:50%;transform:translateY(-50%);font-style:normal;font-size:12px;font-weight:600;padding:4px 10px;border-radius:6px;white-space:nowrap}
.lp-tip{background:var(--accent-bg);color:var(--accent-strong)}
.lp-psi-tag{background:var(--psi-bg);color:var(--psi)}
.lp-new i{border-color:color-mix(in srgb,var(--psi) 45%,var(--line))}
.lp-count{margin:12px 0 0;font-size:13px;color:var(--muted)}
.lp-cap{margin-top:12px;font-size:14px;color:var(--muted)}

/* Sections */
.lp-sec{padding:88px 0}
.lp-alt{background:var(--bg-alt)}
.lp-h2{font-size:clamp(28px,3.2vw,38px);line-height:1.12;font-weight:800}
.lp-sub{margin-top:12px;color:var(--text2);font-size:18px;max-width:40em}

.lp-pillars{margin:40px 0 0;border-top:1px solid var(--line)}
.lp-pillars > div{display:grid;grid-template-columns:260px minmax(0,1fr);gap:24px;padding:24px 0;border-bottom:1px solid var(--line)}
.lp-pillars dt{display:flex;align-items:baseline;gap:14px;font-size:19px;font-weight:700;color:var(--strong)}
.lp-pillars dt b{width:36px;font-size:30px;line-height:1;color:var(--accent)}
.lp-pillars dt b.lp-psi{color:var(--psi)}
.lp-pillars dd{margin:0;color:var(--text2);font-size:16px;max-width:46em}
.lp-pb{display:block;color:var(--strong);font-weight:600;margin-bottom:4px}

.lp-steps{list-style:none;margin:36px 0 0;padding:0;display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:32px}
.lp-steps li{padding-top:16px;border-top:3px solid var(--accent)}
.lp-steps h3,.lp-cols h3{font-size:19px;margin:0 0 8px}
.lp-steps p,.lp-cols p{color:var(--text2);font-size:16px}

.lp-cols{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:32px;margin-top:36px}

.lp-feats{margin:36px 0 0;display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:0 48px}
.lp-feats > div{padding:16px 0;border-bottom:1px solid var(--line)}
.lp-feats dt{font-weight:700;color:var(--strong)}
.lp-feats dd{margin:4px 0 0;color:var(--text2)}

.lp-plans{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:20px;margin-top:36px;align-items:stretch}
.lp-plan{display:flex;flex-direction:column;gap:14px;background:var(--card);border:1px solid var(--line);border-radius:14px;padding:26px}
.lp-plan h3{font-size:22px}
.lp-price{font-size:17px;font-weight:700;color:var(--accent-strong)}
.lp-plan ul{list-style:none;margin:0;padding:0;display:grid;gap:10px;flex:1}
.lp-plan li{position:relative;padding-left:24px;color:var(--text2);font-size:15px}
.lp-plan li::before{content:"";position:absolute;left:2px;top:.45em;width:11px;height:6px;border-left:2.2px solid var(--ok);border-bottom:2.2px solid var(--ok);transform:rotate(-45deg)}

.lp-faq{margin-top:28px;display:grid;gap:10px}
.lp-faq details{background:var(--card);border:1px solid var(--line);border-radius:12px}
.lp-faq summary{display:flex;align-items:center;justify-content:space-between;gap:16px;min-height:56px;padding:12px 20px;font-weight:600;color:var(--strong);cursor:pointer;list-style:none}
.lp-faq summary::-webkit-details-marker{display:none}
.lp-faq summary::after{content:"";width:9px;height:9px;flex:none;border-right:2px solid var(--muted);border-bottom:2px solid var(--muted);transform:rotate(45deg);transition:transform .2s}
.lp-faq details[open] summary::after{transform:rotate(-135deg)}
.lp-faq p{padding:0 20px 18px;color:var(--text2)}

.lp-final{background:var(--navy);color:#dce8f3;padding:80px 0}
.lp-final h2{color:#fff;font-size:clamp(28px,3.4vw,40px);font-weight:800}
.lp-final p{margin-top:12px;font-size:18px;max-width:36em}

.lp-foot{border-top:1px solid var(--line);padding:32px 0}
.lp-foot-in{display:flex;flex-wrap:wrap;align-items:center;justify-content:space-between;gap:12px 24px;color:var(--muted);font-size:14px}
.lp-foot nav{display:flex;flex-wrap:wrap;gap:4px}
.lp-foot nav a{display:inline-flex;align-items:center;min-height:44px;padding:0 10px;color:var(--text2);text-decoration:none}
.lp-foot nav a:hover{color:var(--strong);text-decoration:underline}
.lp-small{width:100%;font-size:13px}

@media (max-width:1020px){
  .lp-hero-in{grid-template-columns:minmax(0,1fr);gap:44px}
  .lp-menu{display:inline-flex}
  .lp-bar{flex-wrap:wrap}
  .lp-nav{display:none;order:4;width:100%;flex-direction:column;margin:0 0 12px}
  .lp-nav.open{display:flex}
  .lp-link{display:none}
}
@media (max-width:760px){
  .lp-hero{padding:44px 0 56px}
  .lp-sec{padding:60px 0}
  .lp-steps,.lp-cols,.lp-plans,.lp-feats{grid-template-columns:minmax(0,1fr)}
  .lp-pillars > div{grid-template-columns:minmax(0,1fr);gap:8px}
  .lp-actions .lp-btn-sm{display:none}
  .lp-fields li{grid-template-columns:minmax(0,1fr);gap:4px}
  .lp-tip,.lp-psi-tag{top:auto;bottom:6px;transform:none}
  .lp-cta .lp-btn{flex:1 1 220px}
}
@media (prefers-reduced-motion:reduce){
  html{scroll-behavior:auto}
  *,*::before,*::after{animation-duration:.01ms!important;transition-duration:.01ms!important}
}
'
]

{ #category : 'domains' }
AXPLWebServer >> archivesDirectory [
	"EX-08-07 : l'état archivé de chaque document, à part de sa description
	(archiver ne publie pas de version) ; dans la sauvegarde avec elle."
	^ self domainsDirectory / 'archives'
]

{ #category : 'domains' }
AXPLWebServer >> fileForArchiveOf: anId [
	^ self archivesDirectory / (self fileForDomain: anId) basename
]

{ #category : 'domains' }
AXPLWebServer >> archiveOf: aModelName [
	"Quand et par qui ce document a été archivé, ou nil s'il ne l'est pas
	(une classe décrite ne s'archive pas)."
	| file |
	(aModelName notNil and: [ self domains includesKey: aModelName ]) ifFalse: [ ^ nil ].
	file := self fileForArchiveOf: aModelName.
	file exists ifFalse: [ ^ nil ].
	^ [ STON fromString: file contents ] on: Error do: [ :err | Dictionary new ]
]

{ #category : 'domains' }
AXPLWebServer >> archiveDomain: anId with: aDictionary [
	"EX-08-07 : un document archivé n'accepte plus de nouveaux dossiers ;
	les siens restent lisibles, modifiables selon leur statut, et
	exportables. archived: false le rouvre."
	| archived file |
	(self domains includesKey: anId) ifFalse: [
		^ self errorResponse: 'Domaine introuvable : ' , anId status: 404 ].
	archived := (AXPLDomain valueOf: #archived in: aDictionary) ~= false.
	file := self fileForArchiveOf: anId.
	archived
		ifTrue: [
			file exists ifFalse: [
				| user |
				user := AXPLCurrentUser value.
				file parent ensureCreateDirectory.
				file writeStreamDo: [ :stream |
					stream nextPutAll: (STON toStringPretty: (Dictionary new
						at: #at put: DateAndTime now printString;
						at: #by put: (user ifNotNil: [ user login ]);
						at: #name put: (user ifNotNil: [ user name ]);
						yourself)) ] ] ]
		ifFalse: [ file ensureDelete ].
	^ self ok
		at: #id put: anId;
		at: #archived put: archived;
		at: #archive put: (self archiveOf: anId);
		yourself
]

{ #category : 'workflow' }
AXPLWebServer >> assigneesOf: anId [
	"EX-09-06 : à qui confier ce dossier : les comptes actifs de
	l'organisation qui valident et voient son document, sauf la personne
	qui l'a soumis et son responsable actuel."
	| flow sector |
	flow := self workflows flowOf: anId.
	sector := framework ifNotNil: [ :dossier | (self sectorOf: dossier modelName) ifNotNil: [ :each | each id ] ].
	^ ((accountsLock critical: [ self accounts usersIn: self currentOrganisationId ]) select: [ :each |
		each active
			and: [ (each can: 'validation')
			and: [ each login ~= flow submittedBy
			and: [ each login ~= flow responsible
			and: [ each canSeeSector: sector ] ] ] ] ]) asArray
]

{ #category : 'workflow' }
AXPLWebServer >> canAssign: anId [
	"Le dossier est en cours, et la personne connectée est son responsable,
	le prend s'il n'en a pas, ou administre."
	| user flow |
	(self workflows isInProgress: anId) ifFalse: [ ^ false ].
	user := AXPLCurrentUser value.
	user ifNil: [ ^ true ].
	(user can: 'validation') ifFalse: [ ^ false ].
	flow := self workflows flowOf: anId.
	^ user isAdministrator or: [ flow responsible isNil or: [ flow responsible = user login ] ]
]

{ #category : 'workflow' }
AXPLWebServer >> assignDossier: anId with: aDictionary [
	"EX-09-06 : confier le dossier en cours à un responsable unique, ou le
	réaffecter (dans dossier:do:)."
	| login user |
	login := aDictionary at: #to ifAbsent: [ nil ].
	(login isString and: [ login trimBoth notEmpty ]) ifFalse: [ Error signal: 'À qui confier ce dossier ?' ].
	user := (self assigneesOf: anId) detect: [ :each | each login = login trimBoth ] ifNone: [
		| known |
		known := accountsLock critical: [ self accounts userNamed: login trimBoth ].
		(known isNil or: [ known organisation ~= self currentOrganisationId ]) ifTrue: [
			Error signal: 'Compte inconnu : ' , login trimBoth , '.' ].
		known active ifFalse: [ Error signal: 'Le compte de ' , known name , ' est désactivé.' ].
		(known canSeeSector: (framework ifNotNil: [ :dossier | (self sectorOf: dossier modelName) ifNotNil: [ :each | each id ] ])) ifFalse: [
			Error signal: known name , ' ne voit pas les documents de ce domaine.' ].
		known ].
	self workflows assign: anId to: user by: AXPLCurrentUser value comment: (aDictionary at: #comment ifAbsent: [ nil ]).
	^ self workflowJsonOf: anId
]
