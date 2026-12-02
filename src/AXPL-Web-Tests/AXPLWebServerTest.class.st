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
	self assert: (page includesSubstring: '<title>AXΨL</title>').
	#( 'form?level=' 'psi/rename' 'psi/undo' 'field' 'save' 'reset' 'Pourquoi ce champ ?' ) do: [ :each |
		self assert: (page includesSubstring: each) description: each ].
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
	page := AXPLWebServer appPage.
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
	page := AXPLWebServer appPage.
	self assert: (page includesSubstring: '<dialog').
	#( 'Liste de choix' 'Oui / Non' 'Créer le champ' 'Visible à partir du niveau' ) do: [ :each |
		self assert: (page includesSubstring: each) description: each ].
	self deny: (page includesSubstring: 'prompt(').
	self deny: (page includesSubstring: 'confirm(').
]

