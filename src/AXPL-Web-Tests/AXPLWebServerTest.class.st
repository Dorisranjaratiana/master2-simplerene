"
Tests de AXPLWebServer : vérifie que le backend HTTP ne réimplémente
rien (réutilise AXPLFormBuilder et AXPLJsonVisitor tel quel), qu'une
requête malformée ne fait jamais fuiter de trace Smalltalk brute au
client, et — surtout — que chaque route POST sait vraiment lire un
corps JSON réel (AXPLFakeWebRequest simule l'unique enchaînement
`entity contents` utilisé par AXPLWebServer, sans démarrer de vrai
serveur Teapot). Couvre la régression propertyNamesAsSymbols : sans
elle, `body at: #label` échouait sur toute requête HTTP réelle car
NeoJSONReader parse les clés d'objet JSON en String par défaut.

Package séparé d'AXPL-Tests : seul ce package dépend d'AXPL-Web (donc
de Teapot/NeoJSON) — charger le groupe #core de la baseline (sans le
web) n'a donc pas besoin de ces tests ni de leurs dépendances.
"
Class {
	#name : 'AXPLWebServerTest',
	#superclass : 'TestCase',
	#instVars : [
		'client'
	],
	#category : 'AXPL-Web-Tests',
	#package : 'AXPL-Web-Tests'
}

{ #category : 'running' }
AXPLWebServerTest >> setUp [
    super setUp.
    client := ClientHopital new.
]

{ #category : 'tests' }
AXPLWebServerTest >> testWebServerFormJsonReutiliseFormBuilderEtJsonVisitor [
    "AXPLWebServer ne réimplémente rien : formJsonFor: doit filtrer par
    niveau exactement comme AXPLFormBuilder, et produire la même forme
    JSON qu'AXPLJsonVisitor tout seul. Ne démarre aucun vrai serveur
    Teapot — juste la logique réutilisée."
    | server json |
    server := AXPLWebServer new targetObject: client; yourself.
    json := server formJsonFor: #simple.
    self assert: (json at: #type) equals: 'group'.
    self assert: (json at: #fields) notEmpty.
    self assert: ((json at: #fields) allSatisfy: [ :f | (f at: #level) = 'simple' ]).
]

{ #category : 'tests' }
AXPLWebServerTest >> testWebServerSafelyCapturesErreurs [
    "Une requête HTTP malformée (niveau invalide, clé JSON manquante...)
    ne doit jamais faire remonter une trace Smalltalk brute au client —
    toujours une Dictionary {error: ...} propre."
    | server result |
    server := AXPLWebServer new targetObject: client; yourself.
    result := server safely: [ server formJsonFor: #inconnu ].
    self assert: (result at: #error) notNil.
    self assert: (result includesKey: #ok) not.
]

{ #category : 'tests' }
AXPLWebServerTest >> testJsonBodyOfParseLesClesEnSymbol [
    "Régression : NeoJSONReader parse les clés d'objet JSON en String par
    défaut (propertyNamesAsSymbols vaut false) — sans le réglage explicite
    dans jsonBodyOf:, `body at: #label` échouait sur CHAQUE route POST
    avec une vraie requête HTTP, masqué en erreur propre par safely: mais
    jamais fonctionnel."
    | server body request |
    server := AXPLWebServer new targetObject: client; yourself.
    request := AXPLFakeWebRequest withJson: '{"label":"Nom","value":"Ranjaratiana"}'.
    body := server jsonBodyOf: request.
    self assert: (body at: #label) equals: 'Nom'.
    self assert: (body at: #value) equals: 'Ranjaratiana'.
]

{ #category : 'tests' }
AXPLWebServerTest >> testWriteFieldRouteEcritUneValeur [
    "POST /field : écrit une valeur validée, exactement comme un vrai
    client HTTP le ferait (corps JSON réel, pas un appel direct à writeField:)."
    | server request result |
    server := AXPLWebServer new targetObject: client; yourself.
    request := AXPLFakeWebRequest withJson: '{"label":"Nom","value":"Ranjaratiana"}'.
    result := server safely: [ server writeField: request ].
    self assert: (result at: #ok) equals: true.
    self assert: client nom equals: 'Ranjaratiana'.
]

{ #category : 'tests' }
AXPLWebServerTest >> testWriteFieldRouteChampInconnuRenvoieErreur [
    | server request result |
    server := AXPLWebServer new targetObject: client; yourself.
    request := AXPLFakeWebRequest withJson: '{"label":"ChampInexistant","value":"x"}'.
    result := server safely: [ server writeField: request ].
    self assert: (result at: #error) notNil.
]

{ #category : 'tests' }
AXPLWebServerTest >> testWriteFieldRouteCoerceDateDepuisJson [
    "Un champ Date arrive du web en String ISO 8601 — writeField: doit la
    convertir en vraie Date Pharo avant d'écrire, pas la stocker telle
    quelle (ce qui casserait l'affichage desktop)."
    | server request result |
    server := AXPLWebServer new targetObject: client; yourself.
    request := AXPLFakeWebRequest withJson: '{"label":"Date d''Admission","value":"2024-03-15"}'.
    result := server safely: [ server writeField: request ].
    self assert: (result at: #ok) equals: true.
    self assert: (client dateAdmission isKindOf: Date).
    self assert: client dateAdmission equals: (Date year: 2024 month: 3 day: 15).
]

{ #category : 'tests' }
AXPLWebServerTest >> testWriteFieldRouteDateInvalideRenvoieErreur [
    | server request result |
    server := AXPLWebServer new targetObject: client; yourself.
    request := AXPLFakeWebRequest withJson: '{"label":"Date d''Admission","value":"pas-une-date"}'.
    result := server safely: [ server writeField: request ].
    self assert: (result at: #error) notNil.
]

{ #category : 'tests' }
AXPLWebServerTest >> testPsiRenameRouteRenommeLeChamp [
    "POST /psi/rename — ④ depuis une vraie requête HTTP."
    | server request result json |
    server := AXPLWebServer new targetObject: client; yourself.
    request := AXPLFakeWebRequest withJson: '{"oldLabel":"Allergies","newLabel":"Risques Anaphylactiques"}'.
    result := server safely: [ server psiRename: request ].
    self assert: (result at: #ok) equals: true.
    json := server formJsonFor: #expert.
    self assert: ((json at: #fields) anySatisfy: [ :f | (f at: #label) = 'Risques Anaphylactiques' ]).
    self deny: ((json at: #fields) anySatisfy: [ :f | (f at: #label) = 'Allergies' ]).
]

{ #category : 'tests' }
AXPLWebServerTest >> testPsiSetLevelRouteChangeLeNiveau [
    "POST /psi/set-level — ④⑨ depuis une vraie requête HTTP."
    | server request result json champ |
    server := AXPLWebServer new targetObject: client; yourself.
    request := AXPLFakeWebRequest withJson: '{"label":"Allergies","level":"simple"}'.
    result := server safely: [ server psiSetLevel: request ].
    self assert: (result at: #ok) equals: true.
    json := server formJsonFor: #simple.
    champ := (json at: #fields) detect: [ :f | (f at: #label) = 'Allergies' ] ifNone: [ nil ].
    self assert: champ notNil.
]

{ #category : 'tests' }
AXPLWebServerTest >> testPsiCreateFieldRouteChampSimple [
    "POST /psi/create-field — ⑥ pour un type simple (string/number/boolean/date)."
    | server request result json |
    server := AXPLWebServer new targetObject: client; yourself.
    request := AXPLFakeWebRequest withJson: '{"label":"Note interne","type":"string","level":"expert"}'.
    result := server safely: [ server psiCreateField: request ].
    self assert: (result at: #ok) equals: true.
    json := server formJsonFor: #expert.
    self assert: ((json at: #fields) anySatisfy: [ :f | (f at: #label) = 'Note interne' ]).
]

{ #category : 'tests' }
AXPLWebServerTest >> testPsiCreateFieldRouteChampSelect [
    "POST /psi/create-field avec type: 'select' — passe par
    createSelectionField:options:level: plutôt que createField:type:level:."
    | server request result json champ |
    server := AXPLWebServer new targetObject: client; yourself.
    request := AXPLFakeWebRequest withJson:
        '{"label":"Groupe Sanguin","type":"select","level":"base","options":["A","B","AB","O"]}'.
    result := server safely: [ server psiCreateField: request ].
    self assert: (result at: #ok) equals: true.
    json := server formJsonFor: #base.
    champ := (json at: #fields) detect: [ :f | (f at: #label) = 'Groupe Sanguin' ] ifNone: [ nil ].
    self assert: champ notNil.
    self assert: (champ at: #options) equals: #('A' 'B' 'AB' 'O').
]

{ #category : 'tests' }
AXPLWebServerTest >> testPsiRemoveFieldRouteSupprimeLeChamp [
    "POST /psi/remove-field — ⑥ depuis une vraie requête HTTP."
    | server createRequest removeRequest json |
    server := AXPLWebServer new targetObject: client; yourself.
    createRequest := AXPLFakeWebRequest withJson: '{"label":"Note interne","type":"string","level":"expert"}'.
    server safely: [ server psiCreateField: createRequest ].
    removeRequest := AXPLFakeWebRequest withJson: '{"label":"Note interne"}'.
    server safely: [ server psiRemoveField: removeRequest ].
    json := server formJsonFor: #expert.
    self deny: ((json at: #fields) anySatisfy: [ :f | (f at: #label) = 'Note interne' ]).
]

{ #category : 'tests' }
AXPLWebServerTest >> testPsiSetLevelRouteNiveauInvalideRenvoieErreur [
    "Le niveau arrive en texte libre depuis le web : un niveau inconnu doit
    produire une erreur JSON propre, pas un champ caché silencieusement."
    | server request result allergies |
    server := AXPLWebServer new targetObject: client; yourself.
    request := AXPLFakeWebRequest withJson: '{"label":"Allergies","level":"inconnu"}'.
    result := server safely: [ server psiSetLevel: request ].
    self assert: (result at: #error) notNil.
    allergies := ((server formJsonFor: #expert) at: #fields)
        detect: [ :f | (f at: #label) = 'Allergies' ].
    self assert: (allergies at: #level) equals: 'expert'.
]

{ #category : 'tests' }
AXPLWebServerTest >> testFormJsonDonneLesChampsMasquesEtLeurNiveauRequis [
    "Le frontend web peut répondre à 'pourquoi ce champ est masqué ?'."
    | server json allergies |
    server := AXPLWebServer new targetObject: client; yourself.
    json := server formJsonFor: #simple.
    allergies := (json at: #hidden) detect: [ :h | (h at: #label) = 'Allergies' ].
    self assert: (allergies at: #requiredLevel) equals: 'expert'.
    self assert: ((server formJsonFor: #expert) at: #hidden) isEmpty.
]

{ #category : 'tests' }
AXPLWebServerTest >> testDebugModeDesactiveParDefaut [
    "Une erreur ne doit pas ouvrir le débogueur Pharo et bloquer la
    requête d'un client web, sauf activation explicite pour déboguer."
    | server |
    server := AXPLWebServer new targetObject: client; yourself.
    self deny: server debugMode.
    server debugMode: true.
    self assert: server debugMode.
]

{ #category : 'tests' }
AXPLWebServerTest >> testWriteFieldRenvoieLeMessageDeSimpleRene [
    | server request result age |
    server := AXPLWebServer new targetObject: client; yourself.
    request := AXPLFakeWebRequest withJson: '{"label":"Âge","value":-5}'.
    result := server safely: [ server writeField: request ].
    age := client class descriptionForAXPL children detect: [ :d | d label = 'Âge' ].
    self assert: (result at: #error) equals: (age validationMessageFor: -5) asString.
]

{ #category : 'tests' }
AXPLWebServerTest >> testPsiCreateFieldRouteAvecExplication [
    "POST /psi/create-field avec explanation — ⑥② : l'aide arrive dans le JSON du formulaire."
    | server request result champ |
    server := AXPLWebServer new targetObject: client; yourself.
    request := AXPLFakeWebRequest withJson:
        '{"label":"Note interne","type":"string","level":"base","explanation":"Remarque libre."}'.
    result := server safely: [ server psiCreateField: request ].
    self assert: (result at: #ok) equals: true.
    champ := ((server formJsonFor: #base) at: #fields) detect: [ :f | (f at: #label) = 'Note interne' ].
    self assert: (champ at: #help) equals: 'Remarque libre.'.
]

{ #category : 'tests' }
AXPLWebServerTest >> testPsiExplainRoutePourUnNiveau [
    "POST /psi/explain {label, text, level} — ⑤② pour un seul niveau."
    | server request result help |
    server := AXPLWebServer new targetObject: client; yourself.
    request := AXPLFakeWebRequest withJson: '{"label":"Nom","text":"Nom de naissance.","level":"expert"}'.
    result := server safely: [ server psiExplain: request ].
    self assert: (result at: #ok) equals: true.
    help := [ :lvl | (((server formJsonFor: lvl) at: #fields) detect: [ :f | (f at: #label) = 'Nom' ]) at: #help ].
    self assert: (help value: #expert) equals: 'Nom de naissance.'.
    self deny: (help value: #simple) equals: 'Nom de naissance.'.
]

{ #category : 'tests' }
AXPLWebServerTest >> testPsiExplainRouteSansNiveauVautPourTous [
    | server request result |
    server := AXPLWebServer new targetObject: client; yourself.
    request := AXPLFakeWebRequest withJson: '{"label":"Nom","text":"Nom de famille."}'.
    result := server safely: [ server psiExplain: request ].
    self assert: (result at: #ok) equals: true.
    AXPLFormBuilder levels do: [ :lvl |
        self
            assert: ((((server formJsonFor: lvl) at: #fields) detect: [ :f | (f at: #label) = 'Nom' ]) at: #help)
            equals: 'Nom de famille.' ].
]

{ #category : 'tests' }
AXPLWebServerTest >> testPsiUndoRouteAnnuleLaDerniereModification [
    "POST /psi/undo — ↶ depuis le web."
    | server result json |
    server := AXPLWebServer new targetObject: client; yourself.
    server safely: [ server psiRename: (AXPLFakeWebRequest withJson: '{"oldLabel":"Allergies","newLabel":"Risques"}') ].
    result := server safely: [ server psiUndo ].
    self assert: (result at: #ok) equals: true.
    self assert: ((result at: #undone) includesSubstring: 'Allergies').
    json := server formJsonFor: #expert.
    self assert: ((json at: #fields) anySatisfy: [ :f | (f at: #label) = 'Allergies' ]).
]

{ #category : 'tests' }
AXPLWebServerTest >> testPsiUndoRouteRienAAnnulerRenvoieErreur [
    | server result |
    server := AXPLWebServer new targetObject: client; yourself.
    result := server safely: [ server psiUndo ].
    self assert: (result at: #error) equals: 'Aucune modification Ψ à annuler.'.
]

{ #category : 'tests - application web' }
AXPLWebServerTest >> testLaPageWebEstServieParPharo [
	"GET / : l'application web, une page HTML qui appelle les routes du serveur."
	| server response page |
	server := AXPLWebServer new targetObject: client; yourself.
	response := server appResponse.
	self assert: response isSuccess.
	self assert: (response contentType printString includesSubstring: 'html').
	page := response entity string.
	self assert: (page includesSubstring: '<title>AXΨL Platform</title>').
	#( 'form?level=' 'psi/rename' 'psi/undo' 'field' 'save' 'reset' 'Pourquoi ce champ ?' ) do: [ :each |
		self assert: (AXPLWebServer appScript includesSubstring: each) description: each ].
]

{ #category : 'tests - application web' }
AXPLWebServerTest >> testLeJsonDonneSectionsEtExplicationsAuxTroisNiveaux [
	| server json nom |
	server := AXPLWebServer new targetObject: client; yourself.
	json := server formJsonFor: #base.
	nom := (json at: #fields) detect: [ :f | (f at: #label) = 'Nom' ].
	self assert: (nom at: #required).
	self assert: (nom at: #section) equals: 'Identité'.
	self assert: (nom at: #requiredLevel) equals: 'simple'.
	self assert: ((nom at: #explanations) at: 'expert') equals: (((AXPLFramework for: client) psiEngine readDescription: 'Nom') commentFor: #expert).
	self assert: (json at: #levels) equals: #( 'simple' 'base' 'expert' ).
	self
		assert: (json at: #sections)
		equals: #( 'Identité' 'État clinique & urgence' 'Suivi hospitalier' 'Administratif & contact' ).
	self deny: (json at: #psi).
	self assert: ((json at: #hidden) anySatisfy: [ :h |
		(h at: #label) = 'Allergies' and: [ (h at: #reason) = 'visible à partir du niveau Expert' ] ]).
	self assert: ((server formJsonFor: #expert) at: #psi).
]

{ #category : 'tests - application web' }
AXPLWebServerTest >> testLeJsonSuitLeContexteObligatoiresSeulement [
	| server json |
	server := AXPLWebServer new targetObject: client; yourself.
	json := server formJsonFor: #expert requiredOnly: true.
	self assert: ((json at: #fields) collect: [ :f | f at: #label ]) asArray equals: #( 'Nom' 'Prénom' 'Âge' ).
	self assert: (json at: #context) equals: 'Niveau Expert + Champs obligatoires seulement'.
	self assert: ((json at: #hidden) anySatisfy: [ :h | (h at: #reason) beginsWith: 'champ facultatif' ]).
]

{ #category : 'tests - application web' }
AXPLWebServerTest >> testLaDateEstEnvoyeeAuFormatIso [
	"<input type=date> attend AAAA-MM-JJ (Date >> asString donnait « 15 March 2024 »)."
	| server json date |
	client dateAdmission: (Date year: 2024 month: 3 day: 15).
	server := AXPLWebServer new targetObject: client; yourself.
	json := server formJsonFor: #base.
	date := (json at: #fields) detect: [ :f | (f at: #type) = 'date' ].
	self assert: (date at: #value) equals: '2024-03-15'.
]

{ #category : 'tests - application web' }
AXPLWebServerTest >> testEnregistrerVerifieToutLeDossier [
	| server result |
	server := AXPLWebServer new targetObject: client; yourself.
	client age: -5.
	result := server saveJson.
	self assert: ((result at: #invalid) anySatisfy: [ :each | (each at: #label) = 'Âge' ]).
	client nom: 'Rakoto'; prenom: 'Hery'; age: 42.
	self assert: (server saveJson at: #invalid) isEmpty.
]

{ #category : 'tests - application web' }
AXPLWebServerTest >> testReinitialiserRepartDeZero [
	| server nom |
	server := AXPLWebServer new targetObject: client; yourself.
	server safely: [ server writeField: (AXPLFakeWebRequest withJson: '{"label":"Nom","value":"Rakoto"}') ].
	server safely: [ server psiCreateField: (AXPLFakeWebRequest withJson: '{"label":"Note","type":"string","level":"simple"}') ].
	self assert: ((server formJsonFor: #simple) at: #canUndo).
	server reset.
	self deny: ((server formJsonFor: #simple) at: #canUndo).
	nom := ((server formJsonFor: #simple) at: #fields) detect: [ :f | (f at: #label) = 'Nom' ].
	self assert: (nom at: #value) equals: ''.
]

{ #category : 'tests - application web' }
AXPLWebServerTest >> testLaPageNeSupposeAucunDomaineMetier [
	"Le framework reste neutre : rien du domaine médical dans la page ;
	le titre vient du méta-modèle de l'objet servi."
	| page |
	page := AXPLWebServer appPage , AXPLWebServer appScript , AXPLWebServer appStyle.
	#( 'patient' 'Patient' 'hôpital' 'ClientHopital' 'Etudiant' ) do: [ :each |
		self deny: (page includesSubstring: each) description: each ].
	#( #client #etudiant ) do: [ :which |
		| server |
		server := AXPLWebServer new
			targetObject: (which = #client ifTrue: [ client ] ifFalse: [ Etudiant new ]);
			yourself.
		self assert: ((server formJsonFor: #simple) at: #title) equals: server formTitle.
		self assert: server formTitle notEmpty ].
	self
		assert: (AXPLWebServer new targetObject: client; yourself) formTitle
		equals: (AXPLFramework for: client) metaContainer label.
]

{ #category : 'tests - application web' }
AXPLWebServerTest >> testLesCommandesPsiOuvrentUneBoiteDeDialogue [
	"Ψ dans la page : une vraie boîte de dialogue (type et niveau en
	listes déroulantes), plus les fenêtres prompt/confirm du navigateur."
	| page |
	page := AXPLWebServer appPage , AXPLWebServer appScript.
	self assert: (page includesSubstring: '<dialog').
	#( 'Liste de choix' 'Oui / Non' 'Créer le champ' 'Visible à partir du niveau' ) do: [ :each |
		self assert: (page includesSubstring: each) description: each ].
	self deny: (page includesSubstring: 'prompt(').
	self deny: (page includesSubstring: 'confirm(').
]

{ #category : 'private' }
AXPLWebServerTest >> post: aPath json: aString origin: anOriginOrNil [
	| request |
	request := ZnRequest post: 'http://127.0.0.1:8080' , aPath.
	request headers at: 'Host' put: '127.0.0.1:8080'.
	anOriginOrNil ifNotNil: [ :origin | request headers at: 'Origin' put: origin ].
	aString ifNotNil: [ request entity: (ZnEntity with: aString type: ZnMimeType applicationJson) ].
	^ request
]

{ #category : 'tests - sécurité' }
AXPLWebServerTest >> testEnTetesDeSecuriteSurChaqueReponse [
	| server response policy |
	server := AXPLWebServer new targetObject: client; yourself.
	response := server secure: server appResponse for: (ZnRequest get: 'http://127.0.0.1:8080/').
	policy := response headers at: 'Content-Security-Policy'.
	self assert: (policy includesSubstring: 'default-src ''none''').
	self assert: (policy includesSubstring: 'script-src ''self''').
	self deny: (policy includesSubstring: 'unsafe-inline').
	self assert: (response headers at: 'X-Content-Type-Options') equals: 'nosniff'.
	self assert: (response headers at: 'X-Frame-Options') equals: 'DENY'.
	self deny: (response headers includesKey: 'Access-Control-Allow-Origin').
]

{ #category : 'tests - sécurité' }
AXPLWebServerTest >> testLesFichiersDeCetteVersionSeGardentEnCache [
	"La page demande le script et le style de sa version (?v=) : ceux-là se
	gardent en cache ; une autre version, et la page, se revérifient."
	| server version page response |
	server := AXPLWebServer new targetObject: client; yourself.
	version := AXPLWebServer assetVersion.
	self deny: version isEmpty.
	self assert: AXPLWebServer assetVersion equals: version.
	page := server appResponse entity string.
	self assert: (page includesSubstring: '<script src="/app.js?v=' , version , '" defer></script>').
	self assert: (page includesSubstring: '<link rel="stylesheet" href="/app.css?v=' , version , '">').
	#( '/app.js' '/app.css' '/i18n/en.json' ) with: { server scriptResponse. server styleResponse. server englishResponse } do: [ :path :each |
		response := server secure: each for: (ZnRequest get: 'http://127.0.0.1:8080' , path , '?v=' , version).
		self assert: (response headers at: 'Cache-Control') equals: 'public,max-age=31536000,immutable' ].
	response := server secure: server scriptResponse for: (ZnRequest get: 'http://127.0.0.1:8080/app.js?v=ancienne').
	self assert: (response headers at: 'Cache-Control') equals: 'no-cache'.
	response := server secure: server englishResponse for: (ZnRequest get: 'http://127.0.0.1:8080/i18n/en.json').
	self assert: (response headers at: 'Cache-Control') equals: 'no-store'.
	response := server secure: server appResponse for: (ZnRequest get: 'http://127.0.0.1:8080/').
	self assert: (response headers at: 'Cache-Control') equals: 'no-cache'
]

{ #category : 'tests - sécurité' }
AXPLWebServerTest >> testLaPageNaNiScriptNiStyleEcritsDedans [
	"La politique de contenu interdit le code écrit dans la page : le
	script et le style sont servis à part (GET /app.js, /app.css)."
	| server page |
	server := AXPLWebServer new targetObject: client; yourself.
	page := AXPLWebServer appPage.
	self assert: (page includesSubstring: '<script src="/app.js" defer></script>').
	self assert: (page includesSubstring: '<link rel="stylesheet" href="/app.css">').
	self deny: (page includesSubstring: '<style').
	self deny: (page includesSubstring: 'style=').
	self assert: (server scriptResponse contentType printString includesSubstring: 'javascript').
	self assert: (server styleResponse contentType printString includesSubstring: 'css').
	self deny: (AXPLWebServer appScript includesSubstring: 'style=\"').
]

{ #category : 'tests - sécurité' }
AXPLWebServerTest >> testCorsFermeParDefaut [
	| server request |
	server := AXPLWebServer new targetObject: client; yourself.
	request := self post: '/reset' json: '{}' origin: 'https://site-malveillant.example'.
	self assert: (server rejectionOf: request) key equals: 403.
	self assert: ((server guarded: request do: [ server reset ]) isKindOf: ZnResponse).
	self assert: (server guarded: request do: [ server reset ]) code equals: 403.
	self assert: (server preflight: request) code equals: 403.
	"Même origine que le serveur : accepté."
	self assert: (server rejectionOf: (self post: '/reset' json: '{}' origin: 'http://127.0.0.1:8080')) isNil.
	"Sans Origin (outil en ligne de commande, page du serveur en GET) : accepté."
	self assert: (server rejectionOf: (self post: '/reset' json: '{}' origin: nil)) isNil.
]

{ #category : 'tests - sécurité' }
AXPLWebServerTest >> testUnFrontendSepareSAutoriseExplicitement [
	| server request response |
	server := AXPLWebServer new targetObject: client; yourself.
	server allowedOrigins: #( 'http://localhost:5173' ).
	request := self post: '/reset' json: '{}' origin: 'http://localhost:5173'.
	self assert: (server rejectionOf: request) isNil.
	self assert: (server preflight: request) code equals: 204.
	response := server secure: (ZnResponse ok: (ZnEntity text: 'ok')) for: request.
	self assert: (response headers at: 'Access-Control-Allow-Origin') equals: 'http://localhost:5173'.
	self assert: (response headers at: 'Vary') equals: 'Origin'.
	self assert: (server rejectionOf: (self post: '/reset' json: '{}' origin: 'http://localhost:9999')) key equals: 403.
]

{ #category : 'tests - sécurité' }
AXPLWebServerTest >> testUnPostSansJsonEstRefuse [
	"Un formulaire HTML d'un autre site envoie du texte ou du
	application/x-www-form-urlencoded, jamais du JSON sans accord CORS."
	| server request |
	server := AXPLWebServer new targetObject: client; yourself.
	request := ZnRequest post: 'http://127.0.0.1:8080/field'.
	request headers at: 'Host' put: '127.0.0.1:8080'.
	request entity: (ZnEntity with: 'label=Nom&value=X' type: ZnMimeType applicationFormUrlEncoded).
	self assert: (server rejectionOf: request) key equals: 415.
	request := self post: '/field' json: nil origin: nil.
	self assert: (server rejectionOf: request) key equals: 415.
	self assert: (server rejectionOf: (ZnRequest get: 'http://127.0.0.1:8080/form')) isNil.
]

{ #category : 'tests - sécurité' }
AXPLWebServerTest >> testLApiNEstJamaisMiseEnCache [
	| server response |
	server := AXPLWebServer new targetObject: client; yourself.
	response := server
		secure: (ZnResponse ok: (ZnEntity with: '{}' type: ZnMimeType applicationJson))
		for: (ZnRequest get: 'http://127.0.0.1:8080/form').
	self assert: (response headers at: 'Cache-Control') equals: 'no-store'.
	response := server secure: server appResponse for: (ZnRequest get: 'http://127.0.0.1:8080/').
	"La page est revérifiée à chaque chargement (pas d'ancien app.js en cache)."
	self assert: (response headers at: 'Cache-Control') equals: 'no-cache'.
	response := server secure: server scriptResponse for: (ZnRequest get: 'http://127.0.0.1:8080/app.js').
	self assert: (response headers at: 'Cache-Control') equals: 'no-cache'.
]

{ #category : 'private' }
AXPLWebServerTest >> serverWithDossiers [
	^ AXPLWebServer new
		targetObject: client;
		dossiersDirectory: FileSystem memory / 'dossiers';
		yourself
]

{ #category : 'tests - dossiers' }
AXPLWebServerTest >> testCreerPuisEnregistrerUnDossier [
	| server list result |
	server := self serverWithDossiers.
	self assert: server dossiersJson isEmpty.
	self assert: ((server createDossier: ' dupont ') at: #id) equals: 'dupont'.
	list := server dossiersJson.
	self assert: (list collect: [ :each | each at: #id ]) asArray equals: #( 'dupont' ).
	self deny: (list first at: #saved).
	self assert: (list first at: #unsaved).
	server dossier: 'dupont' change: [
		server writeField: (AXPLFakeWebRequest withJson: '{"label":"Nom","value":"Dupont"}') ].
	result := server dossier: 'dupont' do: [ server saveDossier: 'dupont' ].
	self assert: (result at: #saved).
	self assert: (server dossiersDirectory / 'dupont.ston') exists.
	self assert: ((server dossierInfo: 'dupont') at: #id) equals: 'dupont'.
	self assert: ((server dossierInfo: 'dupont') at: #saved).
	self deny: ((server dossierInfo: 'dupont') at: #unsaved).
	self assert: ((server dossierInfo: 'dupont') at: #model) equals: 'ClientHopital'.
	"Le dossier ne touche pas à l'objet servi sans dossier."
	self assert: client nom equals: ''.
]

{ #category : 'tests - dossiers' }
AXPLWebServerTest >> testUnDossierEnregistreSeRelitDepuisSonFichier [
	| server reloaded json nom |
	server := self serverWithDossiers.
	server createDossier: 'dupont'.
	server dossier: 'dupont' change: [
		server writeField: (AXPLFakeWebRequest withJson: '{"label":"Nom","value":"Dupont"}').
		server psiCreateField: (AXPLFakeWebRequest withJson: '{"label":"Note","type":"string","level":"simple"}') ].
	server dossier: 'dupont' do: [ server saveDossier: 'dupont' ].
	"Un autre serveur sur le même répertoire (redémarrage de Pharo)."
	reloaded := AXPLWebServer new
		targetObject: ClientHopital new;
		dossiersDirectory: server dossiersDirectory;
		yourself.
	json := reloaded dossier: 'dupont' do: [ reloaded formJsonFor: #simple ].
	nom := (json at: #fields) detect: [ :f | (f at: #label) = 'Nom' ].
	self assert: (nom at: #value) equals: 'Dupont'.
	self assert: ((json at: #fields) anySatisfy: [ :f | (f at: #label) = 'Note' ]).
	self assert: (json at: #canUndo).
]

{ #category : 'tests - dossiers' }
AXPLWebServerTest >> testEnregistrerSousCreeUneCopieIndependante [
	| server result |
	server := self serverWithDossiers.
	server createDossier: 'dupont'.
	server dossier: 'dupont' change: [
		server writeField: (AXPLFakeWebRequest withJson: '{"label":"Nom","value":"Dupont"}') ].
	result := server dossier: 'dupont' do: [ server saveDossier: 'dupont' as: 'dupont-2' ].
	self assert: (result at: #saved).
	self assert: (result at: #id) equals: 'dupont-2'.
	server dossier: 'dupont-2' change: [
		server writeField: (AXPLFakeWebRequest withJson: '{"label":"Nom","value":"Autre"}') ].
	self
		assert: ((((server dossier: 'dupont' do: [ server formJsonFor: #simple ]) at: #fields)
			detect: [ :f | (f at: #label) = 'Nom' ]) at: #value)
		equals: 'Dupont'.
	self assert: ((server dossierInfo: 'dupont-2') at: #unsaved).
	self
		should: [ server dossier: 'dupont' do: [ server saveDossier: 'dupont' as: 'dupont-2' ] ]
		raise: Error.
]

{ #category : 'tests - dossiers' }
AXPLWebServerTest >> testUnDossierInvalideNEstPasEcrit [
	| server result |
	server := self serverWithDossiers.
	server createDossier: 'dupont'.
	(server dossierNamed: 'dupont') targetObject age: -5.
	result := server dossier: 'dupont' do: [ server saveDossier: 'dupont' ].
	self deny: (result at: #saved).
	self assert: ((result at: #invalid) anySatisfy: [ :each | (each at: #label) = 'Âge' ]).
	self deny: (server dossiersDirectory / 'dupont.ston') exists.
]

{ #category : 'tests - dossiers' }
AXPLWebServerTest >> testDossierInconnuOuNomInvalide [
	| server |
	server := self serverWithDossiers.
	self assert: (server dossier: 'inconnu' do: [ self fail ]) code equals: 404.
	self assert: (server deleteDossier: 'inconnu') code equals: 404.
	#( '' '  ' 'a/b' '..\x' 'c:d' '.cache' ) do: [ :each |
		self should: [ server createDossier: each ] raise: Error ].
	server createDossier: 'dupont'.
	self should: [ server createDossier: 'dupont' ] raise: Error.
]

{ #category : 'tests - dossiers' }
AXPLWebServerTest >> testSupprimerUnDossier [
	| server |
	server := self serverWithDossiers.
	server createDossier: 'dupont'.
	server dossier: 'dupont' do: [ server saveDossier: 'dupont' ].
	self assert: ((server deleteDossier: 'dupont') at: #ok).
	self deny: (server dossiersDirectory / 'dupont.ston') exists.
	self assert: server dossiersJson isEmpty.
]

{ #category : 'tests - dossiers' }
AXPLWebServerTest >> testLesDossiersDeLaFenetrePharoApparaissent [
	"Même répertoire que AXPLFormApp : un dossier enregistré par la
	fenêtre Pharo s'ouvre dans le web."
	| server |
	server := self serverWithDossiers.
	(AXPLFramework for: ClientHopital new) saveTo: server dossiersDirectory / 'bureau.ston'.
	self assert: (server dossiersJson collect: [ :each | each at: #id ]) asArray equals: #( 'bureau' ).
	self assert: ((server dossier: 'bureau' do: [ server formJsonFor: #base ]) at: #fields) notEmpty.
]

{ #category : 'tests - messages' }
AXPLWebServerTest >> testLesErreursSontEnFrancais [
	| server result |
	server := AXPLWebServer new targetObject: client; yourself.
	result := server safely: [ server writeField: (AXPLFakeWebRequest withJson: '{"label":"Âge","value":-5}') ].
	self assert: (result at: #error) equals: 'Un nombre positif (ou zéro) est attendu.'.
	result := server safely: [ server writeField: (AXPLFakeWebRequest withJson: '{"label":"Nom"}') ].
	self assert: (result at: #error) equals: 'Donnée manquante dans la requête : value.'.
	result := server safely: [ server writeField: (AXPLFakeWebRequest withJson: '{pas du json') ].
	self assert: (result at: #error) equals: 'Le corps de la requête n''est pas du JSON valide.'.
]

{ #category : 'tests - générique' }
AXPLWebServerTest >> testLesModelesSontToutesLesClassesDecrites [
	"Le framework ne connaît aucune classe métier : il sert toutes celles
	qui déclarent descriptionForAXPL."
	| described |
	described := AXPLWebServer describedClasses.
	self assert: (described includes: ClientHopital).
	self assert: (described includes: Etudiant).
	self assert: (described allSatisfy: [ :each | each class canUnderstand: #descriptionForAXPL ]).
	self deny: (described includes: Object).
]

{ #category : 'tests - générique' }
AXPLWebServerTest >> testUnServeurSansObjetSertTousLesModeles [
	| server titles |
	server := AXPLWebServer new
		dossiersDirectory: FileSystem memory / 'dossiers';
		yourself.
	titles := server modelsJson collect: [ :each | each at: #model ].
	self assert: (titles includes: 'ClientHopital').
	self assert: (titles includes: 'Etudiant').
	"Les routes sans dossier ont quand même un objet : le premier modèle."
	self assert: (server defaultFramework targetObject class) equals: server models first.
]

{ #category : 'tests - générique' }
AXPLWebServerTest >> testCreerUnDossierDeChaqueModele [
	| server etudiant client2 |
	server := self serverWithDossiers.
	self assert: ((server createDossier: 'etu' model: 'Etudiant') at: #model) equals: 'Etudiant'.
	self assert: ((server createDossier: 'pat' model: 'ClientHopital') at: #model) equals: 'ClientHopital'.
	etudiant := server dossier: 'etu' do: [ server formJsonFor: #simple ].
	client2 := server dossier: 'pat' do: [ server formJsonFor: #simple ].
	self assert: (etudiant at: #title) equals: Etudiant descriptionForAXPL label.
	self assert: (client2 at: #title) equals: ClientHopital descriptionForAXPL label.
	self assert: ((etudiant at: #fields) anySatisfy: [ :f | (f at: #label) = 'Matricule' ]).
	self assert: ((server dossierInfo: 'etu') at: #model) equals: 'Etudiant'.
	self assert: ((server dossierInfo: 'etu') at: #modelTitle) equals: Etudiant descriptionForAXPL label.
	"Sans modèle : celui de l'objet donné au démarrage."
	self assert: ((server createDossier: 'defaut') at: #model) equals: 'ClientHopital'.
	self should: [ server createDossier: 'x' model: 'ClasseInconnue' ] raise: Error.
]

{ #category : 'tests - générique' }
AXPLWebServerTest >> testLeModeleParDefautVientEnPremier [
	| server |
	server := AXPLWebServer new targetObject: Etudiant new; yourself.
	self assert: (server modelsJson first at: #model) equals: 'Etudiant'.
	server models: { ClientHopital }.
	self
		assert: ((server modelsJson select: [ :each | (each at: #kind) = 'classe' ]) collect: [ :each | each at: #model ]) asArray
		equals: #( 'ClientHopital' ).
]

{ #category : 'tests - générique' }
AXPLWebServerTest >> testUnDossierEtudiantSeRelitCommeEtudiant [
	"Le type est enregistré avec le dossier : relu par un autre serveur
	(démarré sur ClientHopital), il reste un dossier Etudiant."
	| server other |
	server := self serverWithDossiers.
	server createDossier: 'etu' model: 'Etudiant'.
	"Un dossier vide d'Etudiant n'est pas valide (Matricule est obligatoire) :
	on remplit les champs obligatoires avant d'enregistrer."
	server dossier: 'etu' change: [
		#( 'Nom' 'Prénom' 'Matricule' ) do: [ :label |
			server writeField: (AXPLFakeWebRequest withJson: '{"label":"' , label , '","value":"X"}') ] ].
	self assert: ((server dossier: 'etu' do: [ server saveDossier: 'etu' ]) at: #saved).
	other := AXPLWebServer new
		targetObject: ClientHopital new;
		dossiersDirectory: server dossiersDirectory;
		yourself.
	self assert: ((other dossierInfo: 'etu') at: #model) equals: 'Etudiant'.
	self assert: ((other dossier: 'etu' do: [ other formJsonFor: #simple ]) at: #object) equals: 'Etudiant'.
]

{ #category : 'tests - générique' }
AXPLWebServerTest >> testChaqueDomaineDitSonTitreEtSonNombreDeChamps [
	"L'accueil web : une carte par domaine métier (classe décrite)."
	| server etudiant |
	server := AXPLWebServer new targetObject: client; yourself.
	etudiant := server modelsJson detect: [ :each | (each at: #model) = 'Etudiant' ].
	self assert: (etudiant at: #title) equals: Etudiant descriptionForAXPL label.
	self assert: (etudiant at: #fields) equals: Etudiant descriptionForAXPL children size.
]

{ #category : 'private' }
AXPLWebServerTest >> factureJson [
	^ '{"title":"Facture client","fields":[
		{"label":"Client","type":"string","section":"Client","required":true,"explanations":{"simple":"Le nom du client."}},
		{"label":"Montant","type":"number","section":"Paiement","level":"base"},
		{"label":"Mode","type":"select","options":["Espèces","Virement"],"section":"Paiement"}]}'
]

{ #category : 'private' }
AXPLWebServerTest >> createFactureOn: aServer [
	^ (aServer createDomain: (aServer jsonBodyOf: (AXPLFakeWebRequest withJson: self factureJson))) at: #id
]

{ #category : 'tests - domaines' }
AXPLWebServerTest >> testCreerUnDomaineSansClasse [
	| server id models facture json |
	server := self serverWithDossiers.
	id := self createFactureOn: server.
	self assert: id equals: 'facture-client'.
	self assert: (server domainsDirectory / 'facture-client.ston') exists.
	models := server modelsJson.
	facture := models detect: [ :each | (each at: #model) = id ].
	self assert: (facture at: #title) equals: 'Facture client'.
	self assert: (facture at: #fields) equals: 3.
	self assert: (facture at: #kind) equals: 'domaine'.
	self assert: ((models detect: [ :each | (each at: #model) = 'ClientHopital' ]) at: #kind) equals: 'classe'.
	"Un dossier de ce domaine : le même formulaire que pour une classe."
	self assert: ((server createDossier: 'f-001' model: id) at: #model) equals: id.
	json := server dossier: 'f-001' do: [ server formJsonFor: #simple ].
	self assert: (json at: #title) equals: 'Facture client'.
	self assert: (json at: #object) equals: id.
	self assert: ((json at: #fields) collect: [ :f | f at: #label ]) asArray equals: #( 'Client' 'Mode' ).
	self assert: (json at: #sections) asArray equals: #( 'Client' 'Paiement' ).
	self assert: ((server dossierInfo: 'f-001') at: #modelTitle) equals: 'Facture client'.
	"Un deuxième domaine du même nom reçoit un autre identifiant."
	self assert: (self createFactureOn: server) equals: 'facture-client-2'
]

{ #category : 'tests - domaines' }
AXPLWebServerTest >> testUnDossierDeDomaineSEnregistreEtSeRelit [
	| server other json |
	server := self serverWithDossiers.
	server createDossier: 'f-001' model: (self createFactureOn: server).
	server dossier: 'f-001' change: [
		server writeField: (AXPLFakeWebRequest withJson: '{"label":"Client","value":"Rakoto"}').
		server writeField: (AXPLFakeWebRequest withJson: '{"label":"Montant","value":1200}') ].
	self assert: ((server dossier: 'f-001' do: [ server saveDossier: 'f-001' ]) at: #saved).
	"Un autre serveur sur les mêmes répertoires (redémarrage de Pharo)."
	other := AXPLWebServer new
		targetObject: ClientHopital new;
		dossiersDirectory: server dossiersDirectory;
		yourself.
	self assert: (other modelsJson anySatisfy: [ :each | (each at: #model) = 'facture-client' ]).
	json := other dossier: 'f-001' do: [ other formJsonFor: #base ].
	self assert: (((json at: #fields) detect: [ :f | (f at: #label) = 'Client' ]) at: #value) equals: 'Rakoto'.
	self assert: (((json at: #fields) detect: [ :f | (f at: #label) = 'Montant' ]) at: #value) equals: 1200.
	"Réinitialiser repart d'un dossier vide du même domaine."
	other dossier: 'f-001' change: [ other reset ].
	json := other dossier: 'f-001' do: [ other formJsonFor: #base ].
	self assert: (json at: #title) equals: 'Facture client'.
	self assert: (((json at: #fields) detect: [ :f | (f at: #label) = 'Client' ]) at: #value) isNil
]

{ #category : 'tests - domaines' }
AXPLWebServerTest >> testModifierUnDomaineGardeLesValeurs [
	| server id json |
	server := self serverWithDossiers.
	id := self createFactureOn: server.
	server createDossier: 'f-001' model: id.
	server dossier: 'f-001' change: [
		server writeField: (AXPLFakeWebRequest withJson: '{"label":"Client","value":"Rakoto"}') ].
	server updateDomain: id with: (server jsonBodyOf: (AXPLFakeWebRequest withJson: '{"title":"Facture 2026","fields":[
		{"label":"Client","type":"string"},
		{"label":"Échéance","type":"date"}]}')).
	json := server dossier: 'f-001' do: [ server formJsonFor: #simple ].
	self assert: (json at: #title) equals: 'Facture 2026'.
	self assert: ((json at: #fields) collect: [ :f | f at: #label ]) asArray equals: #( 'Client' 'Échéance' ).
	self assert: ((json at: #fields) first at: #value) equals: 'Rakoto'.
	self assert: ((server definitionOf: id) at: #title) equals: 'Facture 2026'.
	self assert: ((server updateDomain: 'inconnu' with: Dictionary new) isKindOf: ZnResponse)
]

{ #category : 'tests - domaines' }
AXPLWebServerTest >> testSupprimerUnDomaineSansDossier [
	| server id |
	server := self serverWithDossiers.
	id := self createFactureOn: server.
	server createDossier: 'f-001' model: id.
	self assert: ((server deleteDomain: id) at: #error) equals: 'Ce domaine a encore 1 dossier(s) : supprimez-les d''abord.'.
	server deleteDossier: 'f-001'.
	self assert: ((server deleteDomain: id) at: #ok).
	self deny: (server domainsDirectory / (id , '.ston')) exists.
	self deny: (server modelsJson anySatisfy: [ :each | (each at: #model) = id ])
]

{ #category : 'tests - domaines' }
AXPLWebServerTest >> testUnDomaineIncoherentEstRefuseEnFrancais [
	| server result |
	server := self serverWithDossiers.
	result := server safely: [ server createDomain: (server jsonBodyOf: (AXPLFakeWebRequest withJson: '{"title":"","fields":[]}')) ].
	self assert: (result at: #error) equals: 'Le domaine doit avoir un nom.'.
	result := server safely: [ server createDomain: (server jsonBodyOf: (AXPLFakeWebRequest withJson: '{"title":"X","fields":[{"label":"A"},{"label":"A"}]}')) ].
	self assert: (result at: #error) equals: 'Deux champs s''appellent « A ».'.
	self deny: server domainsDirectory exists
]

{ #category : 'tests - domaines' }
AXPLWebServerTest >> testUneClasseDecriteSeLitEnDonnees [
	"Pour dupliquer ClientHopital en domaine modifiable."
	| server definition |
	server := self serverWithDossiers.
	definition := server definitionOf: 'ClientHopital'.
	self assert: (definition at: #kind) equals: 'classe'.
	self assert: (definition at: #title) equals: ClientHopital descriptionForAXPL label.
	self assert: (definition at: #fields) size equals: ClientHopital descriptionForAXPL children size.
	self assert: ((server createDomain: (definition at: #title put: 'Patients 2026'; yourself)) at: #id) equals: 'patients-2026'.
	self should: [ server definitionOf: 'ClasseInconnue' ] raise: Error
]

{ #category : 'tests - en-têtes' }
AXPLWebServerTest >> testChaqueDomaineASonEnTete [
	| server json id |
	server := self serverWithDossiers.
	json := server letterheadJsonOf: 'ClientHopital'.
	self assert: (json at: #name) equals: ''.
	self assert: (json at: #logo) isNil.
	self assert: (json at: #logoPosition) equals: 'droite'.
	self assert: (json at: #infoPosition) equals: 'droite'.
	server saveLetterhead: (server jsonBodyOf: (AXPLFakeWebRequest withJson:
		'{"name":"Hôpital AXPL","lines":["NIF : 123","","STAT : 456"],"logo":"data:image/png;base64,iVBORw0KGgo=","logoPosition":"gauche"}'))
		of: 'ClientHopital'.
	json := server letterheadJsonOf: 'ClientHopital'.
	self assert: (json at: #name) equals: 'Hôpital AXPL'.
	self assert: (json at: #lines) asArray equals: #( 'NIF : 123' 'STAT : 456' ).
	self assert: (json at: #logo) equals: 'data:image/png;base64,iVBORw0KGgo='.
	"Deux blocs, chacun de son côté."
	self assert: (json at: #logoPosition) equals: 'gauche'.
	self assert: (json at: #infoPosition) equals: 'droite'.
	"L'ancienne clé #position place les deux blocs."
	self assert: ((AXPLLetterhead fromDictionary: (Dictionary new at: #position put: 'gauche'; yourself)) infoPosition) equals: 'gauche'.
	"Un autre domaine garde le sien (vide)."
	self assert: ((server letterheadJsonOf: 'Etudiant') at: #name) equals: ''.
	"Un domaine créé sur le web aussi ; supprimé avec lui."
	id := self createFactureOn: server.
	server saveLetterhead: (Dictionary new at: #name put: 'INTIA'; yourself) of: id.
	self assert: ((server letterheadJsonOf: id) at: #name) equals: 'INTIA'.
	server deleteDomain: id.
	self deny: (server letterheadsDirectory / (id , '.ston')) exists.
	"Un en-tête vidé efface son fichier."
	server saveLetterhead: Dictionary new of: 'ClientHopital'.
	self deny: (server letterheadsDirectory / 'ClientHopital.ston') exists
]

{ #category : 'tests - en-têtes' }
AXPLWebServerTest >> testUnEnTeteDouteuxEstRefuse [
	| server |
	server := self serverWithDossiers.
	self should: [ server letterheadJsonOf: '../dossiers/x' ] raise: Error.
	self should: [ server saveLetterhead: Dictionary new of: 'ClasseInconnue' ] raise: Error.
	#( 'javascript:alert(1)' 'data:text/html;base64,PGgxPg==' 'data:image/png;base64,<script>' ) do: [ :logo |
		self
			should: [ server saveLetterhead: (Dictionary new at: #logo put: logo; yourself) of: 'ClientHopital' ]
			raise: Error ].
	self
		should: [ server saveLetterhead: (Dictionary new at: #infoPosition put: 'milieu'; yourself) of: 'ClientHopital' ]
		raise: Error.
	self deny: (server letterheadsDirectory / 'ClientHopital.ston') exists
]

{ #category : 'tests - page' }
AXPLWebServerTest >> testLeServeurCompresseLaPageEnGzip [
	"Un vrai serveur, un vrai client HTTP : le script arrive compressé
	(gzip) à un navigateur qui l'accepte, et se décompresse à l'identique."
	| server http |
	server := AXPLWebServer new
		targetObject: client;
		dossiersDirectory: FileSystem memory / 'dossiers';
		yourself.
	server start: 18765.
	[ http := ZnClient new.
	  http url: 'http://127.0.0.1:18765/app.js'.
	  http setAcceptEncodingGzip.
	  http get.
	  self assert: http response isSuccess.
	  self assert: (http response headers at: 'Content-Encoding' ifAbsent: [ nil ]) equals: 'gzip'.
	  self assert: http response contents equals: AXPLWebServer appScript.
	  http close.
	  "Sans Accept-Encoding : la réponse telle quelle."
	  http := ZnClient new.
	  http url: 'http://127.0.0.1:18765/app.css'.
	  http get.
	  self assert: http response contents equals: AXPLWebServer appStyle.
	  self assert: (http response headers at: 'Content-Encoding' ifAbsent: [ nil ]) isNil.
	  http close ]
		ensure: [ server stop ]
]

{ #category : 'tests - lignes et calculs' }
AXPLWebServerTest >> testUneFactureSeRemplitLigneParLigne [
	| server id result updates json |
	server := self serverWithDossiers.
	id := (server createDomain: (server jsonBodyOf: (AXPLFakeWebRequest withJson: '{"title":"Facture","fields":[
		{"label":"Articles","type":"table","columns":[
			{"label":"Désignation","type":"string"},
			{"label":"Quantité","type":"number"},
			{"label":"Prix unitaire","type":"number"},
			{"label":"Total","type":"computed","formula":"[Quantité] * [Prix unitaire]"}]},
		{"label":"Total HT","type":"computed","formula":"somme([Articles].[Total])"},
		{"label":"TVA","type":"computed","formula":"arrondi([Total HT] * 0,2; 2)"},
		{"label":"Total TTC","type":"computed","formula":"[Total HT] + [TVA]"}]}'))) at: #id.
	server createDossier: 'f-001' model: id.
	result := server dossier: 'f-001' change: [
		server writeField: (AXPLFakeWebRequest withJson:
			'{"label":"Articles","value":[{"Désignation":"Clavier","Quantité":2,"Prix unitaire":25.5},{"Désignation":"Souris","Quantité":3,"Prix unitaire":"9,99"}]}') ].
	self assert: (result at: #ok).
	"La réponse porte les nouveaux totaux : la page les affiche sans tout recharger."
	updates := result at: #updates.
	self assert: (updates at: 'Total TTC') equals: 97.16.
	self assert: ((updates at: 'Articles') collect: [ :row | row at: 'Total' ]) asArray equals: #( 51 29.97 ).
	"Un calcul ne se saisit pas."
	result := server dossier: 'f-001' change: [
		server writeField: (AXPLFakeWebRequest withJson: '{"label":"Total TTC","value":1}') ].
	self assert: (result at: #error) equals: 'Ce champ est calculé : il ne se saisit pas.'.
	"Une ligne incorrecte est refusée, avec sa raison."
	result := server dossier: 'f-001' change: [
		server writeField: (AXPLFakeWebRequest withJson: '{"label":"Articles","value":[{"Quantité":"beaucoup"}]}') ].
	self assert: (result at: #error) equals: 'Ligne 1, « Quantité » : un nombre est attendu.'.
	json := server dossier: 'f-001' do: [ server formJsonFor: #simple ].
	self assert: (((json at: #fields) detect: [ :f | (f at: #label) = 'TVA' ]) at: #value) equals: 16.19.
	self assert: (((json at: #fields) detect: [ :f | (f at: #label) = 'Articles' ]) at: #value) size equals: 2.
	"Le dossier s'enregistre et se relit avec ses lignes."
	self assert: ((server dossier: 'f-001' do: [ server saveDossier: 'f-001' ]) at: #saved)
]

{ #category : 'tests - secteurs' }
AXPLWebServerTest >> testUnDomaineDActiviteRegroupeSesDocuments [
	| server hopital facture sectors models printed |
	server := self serverWithDossiers.
	hopital := (server createSector: 'Hôpital') at: #id.
	self assert: hopital equals: 'hopital'.
	"Un modèle prêt de la bibliothèque devient un document du domaine."
	facture := (server addDocument: (Dictionary new at: #template put: 'facture'; at: #title put: 'Facture de soins'; yourself) toSector: hopital) at: #id.
	self assert: facture equals: 'facture-de-soins'.
	"Une classe décrite existante y est rangée."
	server addDocument: (Dictionary new at: #model put: 'ClientHopital'; yourself) toSector: hopital.
	sectors := server sectorsJson.
	self assert: sectors size equals: 1.
	self assert: ((sectors first at: #documents) collect: [ :each | each at: #model ]) asArray equals: { facture. 'ClientHopital' }.
	models := server modelsJson.
	self assert: ((models detect: [ :each | (each at: #model) = 'Etudiant' ]) at: #sector) isNil.
	self assert: ((models detect: [ :each | (each at: #model) = facture ]) at: #sector) equals: hopital.
	"Un dossier sait dans quel domaine il est."
	server createDossier: 'f-001' model: facture.
	self assert: ((server dossierInfo: 'f-001') at: #sectorTitle) equals: 'Hôpital'.
	"L'en-tête du domaine sert à ses documents qui n'en ont pas."
	server saveSectorLetterhead: (Dictionary new at: #name put: 'CHU Antananarivo'; yourself) of: hopital.
	printed := server printedLetterheadOf: facture.
	self assert: (printed at: #name) equals: 'CHU Antananarivo'.
	self assert: (printed at: #source) equals: 'secteur'.
	server saveLetterhead: (Dictionary new at: #name put: 'Service facturation'; yourself) of: facture.
	self assert: ((server printedLetterheadOf: facture) at: #name) equals: 'Service facturation'.
	"Ranger ailleurs, puis nulle part."
	server move: 'ClientHopital' toSector: nil.
	self deny: ((server sectorNamed: hopital) includes: 'ClientHopital').
	"Relu par un autre serveur (redémarrage)."
	self assert: ((AXPLWebServer new dossiersDirectory: server dossiersDirectory; yourself) sectorsJson first at: #title) equals: 'Hôpital'.
	"Supprimer le domaine garde ses documents."
	server renameSector: hopital to: 'CHU'.
	self assert: ((server sectorNamed: hopital) title) equals: 'CHU'.
	server deleteSector: hopital.
	self assert: server sectorsJson isEmpty.
	self assert: (server modelsJson anySatisfy: [ :each | (each at: #model) = facture ]).
	self should: [ server createSector: '' ] raise: Error.
	self should: [ server addDocument: (Dictionary new at: #template put: 'facture'; yourself) toSector: 'inconnu' ] raise: Error
]

{ #category : 'tests - numérotation' }
AXPLWebServerTest >> testChaqueDossierRecoitSonNumeroEtLaDateDuJour [
	| server sector id year json numero result |
	server := self serverWithDossiers.
	sector := (server createSector: 'Clinique') at: #id.
	id := (server addDocument: (Dictionary new at: #template put: 'facture'; yourself) toSector: sector) at: #id.
	year := Date today year printString.
	"Le prochain numéro se consulte sans être consommé."
	self assert: ((server nextNumberFor: (AXPLFramework for: (server newObjectFor: id)) consume: false)) equals: 'FAC-' , year , '-0001'.
	self assert: ((server nextNumberFor: (AXPLFramework for: (server newObjectFor: id)) consume: false)) equals: 'FAC-' , year , '-0001'.
	server createDossier: 'a' model: id.
	server createDossier: 'b' model: id.
	json := server dossier: 'b' do: [ server formJsonFor: #expert ].
	numero := (json at: #fields) detect: [ :f | (f at: #label) = 'N° de facture' ].
	self assert: (numero at: #value) equals: 'FAC-' , year , '-0002'.
	self assert: (numero at: #locked).
	self assert: (numero at: #numbering) equals: 'FAC-{AAAA}-{0000}'.
	self assert: (((json at: #fields) detect: [ :f | (f at: #label) = 'Date' ]) at: #value) equals: Date today yyyymmdd.
	"Un numéro attribué ne se modifie plus."
	result := server dossier: 'b' change: [
		server writeField: (AXPLFakeWebRequest withJson: '{"label":"N° de facture","value":"FAC-1"}') ].
	self assert: (result at: #error) equals: 'Ce champ ne se modifie plus une fois rempli.'.
	"Réinitialiser garde le numéro."
	server dossier: 'b' change: [ server reset ].
	json := server dossier: 'b' do: [ server formJsonFor: #expert ].
	self assert: (((json at: #fields) detect: [ :f | (f at: #label) = 'N° de facture' ]) at: #value) equals: 'FAC-' , year , '-0002'.
	"Le compteur survit au redémarrage."
	self
		assert: ((AXPLWebServer new dossiersDirectory: server dossiersDirectory; yourself)
			nextNumberFor: (AXPLFramework for: (server newObjectFor: id)) consume: false)
		equals: 'FAC-' , year , '-0003'.
	"Une classe décrite n'a pas de numérotation."
	self assert: (server nextNumberFor: (AXPLFramework for: ClientHopital new) consume: false) isNil
]

{ #category : 'private' }
AXPLWebServerTest >> createDomain: aJsonString on: aServer [
	^ (aServer createDomain: (aServer jsonBodyOf: (AXPLFakeWebRequest withJson: aJsonString))) at: #id
]

{ #category : 'private' }
AXPLWebServerTest >> patientAndInvoiceOn: aServer [
	"Une fiche patient et une facture qui la cite (le nom et le
	téléphone recopiés, l'âge écrit en texte)."
	| patient invoice |
	patient := self createDomain: '{"title":"Fiche patient","fields":[
		{"label":"Nom","type":"string"},
		{"label":"Prénom","type":"string"},
		{"label":"Téléphone","type":"string"},
		{"label":"Âge","type":"number"}]}' on: aServer.
	invoice := self createDomain: '{"title":"Facture de soins","fields":[
		{"label":"Patient","type":"reference","reference":"' , patient , '","display":["Nom","Prénom"],
		 "copies":[{"from":"Nom","to":"Client"},{"from":"Téléphone","to":"Téléphone"},{"from":"Âge","to":"Remarque"}]},
		{"label":"Client","type":"string"},
		{"label":"Téléphone","type":"string"},
		{"label":"Remarque","type":"string"}]}' on: aServer.
	^ patient -> invoice
]

{ #category : 'tests - références' }
AXPLWebServerTest >> testUneFactureCiteUneFichePatientEtLaRecopie [
	| server models json field result links |
	server := self serverWithDossiers.
	models := self patientAndInvoiceOn: server.
	server createDossier: 'p-1' model: models key.
	server createDossier: 'p-2' model: models key.
	server dossier: 'p-1' change: [
		server writeField: (AXPLFakeWebRequest withJson: '{"label":"Nom","value":"Rakoto"}').
		server writeField: (AXPLFakeWebRequest withJson: '{"label":"Prénom","value":"Jean"}').
		server writeField: (AXPLFakeWebRequest withJson: '{"label":"Téléphone","value":"034 00 000 00"}').
		server writeField: (AXPLFakeWebRequest withJson: '{"label":"Âge","value":42}') ].
	server createDossier: 'f-1' model: models value.
	"La référence propose les fiches du document cité, par leur nom."
	json := server dossier: 'f-1' do: [ server formJsonFor: #expert ].
	field := (json at: #fields) detect: [ :f | (f at: #label) = 'Patient' ].
	self assert: (field at: #type) equals: 'reference'.
	self assert: (field at: #target) equals: models key.
	self assert: (field at: #targetTitle) equals: 'Fiche patient'.
	self assert: ((field at: #choices) collect: [ :c | c at: #label ]) asArray equals: #( 'p-2' 'Rakoto Jean' ).
	self assert: (field at: #displayValue) isNil.
	"Choisir la fiche recopie ses valeurs."
	result := server dossier: 'f-1' change: [
		server writeField: (AXPLFakeWebRequest withJson: '{"label":"Patient","value":"p-1"}') ].
	self assert: (result at: #ok).
	self assert: ((result at: #copied) at: 'Client') equals: 'Rakoto'.
	self assert: ((result at: #copied) at: 'Téléphone') equals: '034 00 000 00'.
	self assert: ((result at: #copied) at: 'Remarque') equals: '42'.
	json := server dossier: 'f-1' do: [ server formJsonFor: #expert ].
	self assert: (((json at: #fields) detect: [ :f | (f at: #label) = 'Client' ]) at: #value) equals: 'Rakoto'.
	self assert: (((json at: #fields) detect: [ :f | (f at: #label) = 'Patient' ]) at: #displayValue) equals: 'Rakoto Jean'.
	"La fiche patient sait qui la cite (« Lié à »)."
	links := server backlinksOf: 'p-1'.
	self assert: links size equals: 1.
	self assert: (links first at: #id) equals: 'f-1'.
	self assert: (links first at: #modelTitle) equals: 'Facture de soins'.
	self assert: (server backlinksOf: 'p-2') isEmpty.
	"Une fiche d'un autre document, ou inconnue, est refusée."
	result := server dossier: 'f-1' change: [
		server writeField: (AXPLFakeWebRequest withJson: '{"label":"Patient","value":"f-1"}') ].
	self assert: (result at: #error) equals: 'Choisissez une fiche de « Fiche patient ».'.
	result := server dossier: 'f-1' change: [
		server writeField: (AXPLFakeWebRequest withJson: '{"label":"Patient","value":"../x"}') ].
	self assert: (result includesKey: #error).
	"Vider la référence garde les valeurs recopiées."
	result := server dossier: 'f-1' change: [
		server writeField: (AXPLFakeWebRequest withJson: '{"label":"Patient","value":""}') ].
	self assert: (result at: #ok).
	json := server dossier: 'f-1' do: [ server formJsonFor: #expert ].
	self assert: (((json at: #fields) detect: [ :f | (f at: #label) = 'Patient' ]) at: #value) isNil.
	self assert: (((json at: #fields) detect: [ :f | (f at: #label) = 'Client' ]) at: #value) equals: 'Rakoto'
]

{ #category : 'tests - références' }
AXPLWebServerTest >> testUneReferenceSurvitALEnregistrementEtProtegeSonDocument [
	| server models json result |
	server := self serverWithDossiers.
	models := self patientAndInvoiceOn: server.
	server createDossier: 'p-1' model: models key.
	server createDossier: 'f-1' model: models value.
	server dossier: 'f-1' change: [
		server writeField: (AXPLFakeWebRequest withJson: '{"label":"Patient","value":"p-1"}') ].
	server dossier: 'p-1' do: [ server saveDossier: 'p-1' ].
	server dossier: 'f-1' do: [ server saveDossier: 'f-1' ].
	"Relu par un autre serveur, le lien tient."
	server := AXPLWebServer new
		targetObject: client;
		dossiersDirectory: server dossiersDirectory;
		yourself.
	json := server dossier: 'f-1' do: [ server formJsonFor: #expert ].
	self assert: (((json at: #fields) detect: [ :f | (f at: #label) = 'Patient' ]) at: #value) equals: 'p-1'.
	self assert: ((server backlinksOf: 'p-1') collect: [ :each | each at: #id ]) asArray equals: #( 'f-1' ).
	"Le document cité ne se supprime pas tant qu'un autre le cite."
	server deleteDossier: 'p-1'.
	result := server deleteDomain: models key.
	self assert: (result at: #error) equals: 'Le document « Facture de soins » cite ce document : retirez d''abord sa référence.'.
	"La fiche citée supprimée : la facture le dit."
	json := server dossier: 'f-1' do: [ server formJsonFor: #expert ].
	self assert: (((json at: #fields) detect: [ :f | (f at: #label) = 'Patient' ]) at: #displayValue) equals: 'p-1 (fiche supprimée)'.
	"Une référence vers un document inconnu, ou un champ qu'il n'a pas, est refusée."
	self
		should: [ self createDomain: '{"title":"X","fields":[{"label":"R","type":"reference","reference":"inconnu"}]}' on: server ]
		raise: Error.
	self
		should: [ self createDomain: '{"title":"X","fields":[{"label":"R","type":"reference","reference":"' , models key , '","display":["Adresse"]}]}' on: server ]
		raise: Error.
	"Une classe décrite peut aussi être citée."
	self
		shouldnt: [ self createDomain: '{"title":"Rendez-vous","fields":[{"label":"Qui","type":"reference","reference":"ClientHopital","display":["Nom"]}]}' on: server ]
		raise: Error
]


{ #category : 'tests - types spécialisés' }
AXPLWebServerTest >> testLesTypesSpecialisesSeSaisissentEtSEnregistrent [
	| server model json field write result png response reread |
	server := self serverWithDossiers.
	model := self createDomain: '{"title":"Fiche fournisseur","fields":[
		{"label":"Plafond","type":"money","currency":"MGA"},
		{"label":"Courriel","type":"email"},
		{"label":"Téléphone","type":"phone"},
		{"label":"STAT","type":"identifier","mask":"00000 00 0000 0 00000"},
		{"label":"Remarques","type":"longtext"},
		{"label":"Logo","type":"image"},
		{"label":"Double","type":"computed","formula":"[Plafond] * 2","currency":"MGA"}]}' on: server.
	server createDossier: 'four-1' model: model.
	json := server dossier: 'four-1' do: [ server formJsonFor: #expert ].
	field := [ :label | (json at: #fields) detect: [ :f | (f at: #label) = label ] ].
	self assert: ((field value: 'Plafond') at: #type) equals: 'money'.
	self assert: (((field value: 'Plafond') at: #currency) at: #symbol) equals: 'Ar'.
	self assert: (((field value: 'Double') at: #currency) at: #code) equals: 'MGA'.
	self assert: ((field value: 'STAT') at: #maskHint) equals: '17 chiffres'.
	self assert: ((field value: 'Remarques') at: #type) equals: 'longtext'.
	self assert: ((field value: 'Logo') at: #type) equals: 'image'.
	self assert: ((field value: 'Logo') at: #value) isNil.
	write := [ :aJson | server dossier: 'four-1' change: [ server writeField: (AXPLFakeWebRequest withJson: aJson) ] ].
	"Un montant en Ariary n'a pas de décimales ; le calcul suit."
	self assert: ((write value: '{"label":"Plafond","value":12500.5}') includesKey: #error).
	result := write value: '{"label":"Plafond","value":12500}'.
	self assert: ((result at: #updates) at: 'Double') equals: 25000.
	"Courriel et téléphone vérifiés ; un identifiant tapé sans espaces est remis au format."
	self
		assert: ((write value: '{"label":"Courriel","value":"rakoto@intia"}') at: #error)
		equals: 'Adresse de courriel invalide (par exemple : nom@domaine.mg).'.
	self assert: ((write value: '{"label":"Courriel","value":" rakoto@intia.mg "}') at: #value) equals: 'rakoto@intia.mg'.
	self assert: ((write value: '{"label":"Téléphone","value":"034 abc"}') includesKey: #error).
	self assert: ((write value: '{"label":"Téléphone","value":"+261 34 12 345 67"}') at: #ok).
	self assert: ((write value: '{"label":"STAT","value":"12345671234512345"}') at: #value) equals: '12345 67 1234 5 12345'.
	self
		assert: ((write value: '{"label":"STAT","value":"123"}') at: #error)
		equals: 'Format attendu : 00000 00 0000 0 00000 (17 chiffres).'.
	"Une image : vérifiée d'après son contenu, puis servie avec son type."
	png := #[ 137 80 78 71 13 10 26 10 0 0 0 13 73 72 68 82 ] base64Encoded.
	self assert: ((write value: '{"label":"Logo","value":{"name":"logo.png","data":"' , 'bonjour' asByteArray base64Encoded , '"}}') includesKey: #error).
	result := write value: '{"label":"Logo","value":{"name":"logo.png","data":"data:image/png;base64,' , png , '"}}'.
	self assert: ((result at: #value) at: #name) equals: 'logo.png'.
	self assert: ((result at: #value) at: #size) equals: 16.
	response := server dossier: 'four-1' do: [ server fileResponse: 'Logo' ].
	self assert: response code equals: 200.
	self assert: response contentType sub equals: 'png'.
	self assert: response entity bytes equals: #[ 137 80 78 71 13 10 26 10 0 0 0 13 73 72 68 82 ].
	self assert: ((response headers at: 'Content-Disposition') beginsWith: 'inline').
	self assert: (server dossier: 'four-1' do: [ server fileResponse: 'Courriel' ]) code equals: 404.
	"Enregistré puis relu par un autre serveur : tout est là."
	self assert: ((server dossier: 'four-1' do: [ server saveDossier: 'four-1' ]) at: #saved).
	reread := AXPLWebServer new
		targetObject: client;
		dossiersDirectory: server dossiersDirectory;
		yourself.
	json := reread dossier: 'four-1' do: [ reread formJsonFor: #expert ].
	self assert: ((field value: 'Plafond') at: #value) equals: 12500.
	self assert: ((field value: 'STAT') at: #value) equals: '12345 67 1234 5 12345'.
	self assert: (((field value: 'Logo') at: #value) at: #name) equals: 'logo.png'.
	self assert: (reread dossier: 'four-1' do: [ reread fileResponse: 'Logo' ]) entity bytes size equals: 16.
	"Retirer l'image."
	self assert: ((reread dossier: 'four-1' change: [
		reread writeField: (AXPLFakeWebRequest withJson: '{"label":"Logo","value":null}') ]) at: #ok)
]

{ #category : 'tests - en direct' }
AXPLWebServerTest >> testLeCanalEnDirectPrevientLaPageAussitot [
	"Un vrai serveur, une page qui attend sur /api/live. Le Playground
	modifie le dossier par le moteur Ψ : la page l'apprend tout de suite,
	pas au bout de l'attente (25 s). Puis un autre onglet change quelque
	chose par le web : publié une seule fois, avec son onglet."
	| server version answer done start events request |
	server := self serverWithDossiers.
	server authentication: false.
	server createDossier: 'dupont'.
	server start: 18766.
	[ version := (NeoJSONReader fromString: (ZnClient new get: 'http://127.0.0.1:18766/api/live')) at: 'version'.
	  done := Semaphore new.
	  [ answer := NeoJSONReader fromString:
			(ZnClient new get: 'http://127.0.0.1:18766/api/live?since=' , version printString).
	    done signal ] fork.
	  (Delay forMilliseconds: 200) wait.
	  start := Time millisecondClockValue.
	  (server dossierNamed: 'dupont') psiEngine
		createField: 'Vu en direct' type: SRStringDescription level: #expert.
	  self deny: (done waitTimeoutMilliseconds: 5000).
	  self assert: Time millisecondClockValue - start < 1000.
	  events := answer at: 'events'.
	  self assert: (events collect: [ :each | each at: 'kind' ]) asArray equals: #( 'psi' ).
	  self assert: (events first at: 'text') equals: 'Création : Vu en direct'.
	  "Le web : un autre onglet crée un dossier."
	  version := answer at: 'version'.
	  request := ZnClient new
		url: 'http://127.0.0.1:18766/api/dossiers';
		headerAt: 'X-AXPL-Tab' put: 'onglet-1';
		entity: (ZnEntity with: '{"name":"martin"}' type: ZnMimeType applicationJson);
		yourself.
	  request post.
	  self assert: request response isSuccess.
	  answer := NeoJSONReader fromString:
		(ZnClient new get: 'http://127.0.0.1:18766/api/live?since=' , version printString).
	  events := answer at: 'events'.
	  self assert: events size equals: 1.
	  self assert: (events first at: 'kind') equals: 'web'.
	  self assert: (events first at: 'path') equals: '/api/dossiers'.
	  self assert: (events first at: 'origin') equals: 'onglet-1'.
	  "Une lecture ne publie rien."
	  ZnClient new get: 'http://127.0.0.1:18766/api/dossiers'.
	  self assert: AXPLLive default version equals: (answer at: 'version') ]
		ensure: [ server stop ]
]

{ #category : 'tests - en direct' }
AXPLWebServerTest >> testLeCanalEnDirectDemandeDEtreConnecte [
	| server http |
	server := self serverWithDossiers.
	server start: 18767.
	[ http := ZnClient new.
	  http url: 'http://127.0.0.1:18767/api/live'.
	  http get.
	  self assert: http response status equals: 401 ]
		ensure: [ server stop ]
]

{ #category : 'tests - en direct' }
AXPLWebServerTest >> testLeCanalEnDirectGardeChaqueOrganisationChezElle [
	| server snapshot visible |
	server := self serverWithDossiers.
	snapshot := Dictionary new
		at: #events put: {
			Dictionary new at: #v put: 1; at: #kind put: 'web'; at: #organisation put: 'org-a'; yourself.
			Dictionary new at: #v put: 2; at: #kind put: 'web'; at: #organisation put: 'org-b'; yourself.
			Dictionary new at: #v put: 3; at: #kind put: 'psi'; yourself };
		yourself.
	visible := server liveEventsOf: snapshot for: (AXPLUser new login: 'rabe'; organisation: 'org-b'; yourself).
	self assert: (visible collect: [ :each | each at: #v ]) asArray equals: #( 2 3 ).
	self deny: (visible anySatisfy: [ :each | each includesKey: #organisation ])
]

{ #category : 'tests - en direct' }
AXPLWebServerTest >> testUneCommandePsiDitSonTempsDansPharo [
	"La page affiche le temps passé dans le moteur Ψ, à côté du temps à
	l'écran et de la confirmation."
	| server result |
	server := AXPLWebServer new targetObject: client; yourself.
	result := server psiTimed: [
		server psiRename: (AXPLFakeWebRequest withJson: '{"oldLabel":"Nom","newLabel":"Nom (Ψ)"}') ].
	self assert: (result at: #ok).
	self assert: (result at: #pharoMicroseconds) isInteger.
	self assert: (result at: #pharoMicroseconds) >= 0.
	"Une erreur reste une erreur (la page remet alors l'écran comme avant)."
	self should: [ server psiTimed: [ Error signal: 'refusé' ] ] raise: Error
]
