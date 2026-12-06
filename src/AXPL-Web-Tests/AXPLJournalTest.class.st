"
M13 — le journal (AXPLJournal) et son remplissage par le serveur, et les
versions des documents décrits en données (comparer, restaurer).
"
Class {
	#name : 'AXPLJournalTest',
	#superclass : 'TestCase',
	#instVars : [
		'server',
		'now'
	],
	#category : 'AXPL-Web-Tests',
	#package : 'AXPL-Web-Tests'
}

{ #category : 'helpers' }
AXPLJournalTest >> domainJson: aTitle labels: anArray [
	^ Dictionary new
		at: #title put: aTitle;
		at: #fields put: (anArray collect: [ :each |
			Dictionary new at: #label put: each; at: #type put: 'string'; yourself ]);
		yourself
]

{ #category : 'helpers' }
AXPLJournalTest >> method: aMethod path: aPath json: aStringOrNil token: aTokenOrNil [
	| request |
	request := ZnRequest method: aMethod asUppercase asSymbol url: 'http://127.0.0.1:8080' , aPath.
	request headers at: 'Host' put: '127.0.0.1:8080'.
	aTokenOrNil ifNotNil: [ :token | request headers at: 'Cookie' put: 'axpl_session=' , token ].
	aStringOrNil ifNotNil: [ request entity: (ZnEntity with: aStringOrNil type: ZnMimeType applicationJson) ].
	^ request
]

{ #category : 'running' }
AXPLJournalTest >> setUp [
	super setUp.
	AXPLPassword iterations: 3.
	now := DateAndTime year: 2026 month: 12 day: 6 hour: 9 minute: 0 second: 0.
	server := AXPLWebServer new
		targetObject: ClientHopital new;
		dossiersDirectory: FileSystem memory / 'dossiers';
		yourself.
	server journal clock: [ now ]
]

{ #category : 'running' }
AXPLJournalTest >> tearDown [
	AXPLPassword iterations: nil.
	super tearDown
]

{ #category : 'tests' }
AXPLJournalTest >> testLeJournalSeFiltreEtSeRelit [
	| journal again |
	journal := AXPLJournal on: FileSystem memory / 'journal'.
	journal clock: [ now ].
	journal record: (Dictionary new at: #action put: 'connexion'; at: #by put: 'admin'; at: #result put: 'ok'; yourself).
	now := now + 1 day.
	journal record: (Dictionary new at: #action put: 'dossier.champ'; at: #by put: 'rakoto'; at: #objectType put: 'dossier';
		at: #object put: 'dupont'; at: #after put: 'Durand'; at: #result put: 'ok'; yourself).
	journal record: (Dictionary new at: #action put: 'dossier.supprimer'; at: #by put: 'rakoto'; at: #objectType put: 'dossier';
		at: #object put: 'dupont'; at: #result put: 'refuse'; at: #message put: 'Ce dossier est « Soumis »'; yourself).
	self assert: journal size equals: 3.
	"Du plus récent au plus ancien, numérotés."
	self assert: ((journal query: Dictionary new) collect: [ :each | each at: #id ]) asArray equals: #( 3 2 1 ).
	self assert: (journal query: (Dictionary new at: #by put: 'rakoto'; yourself)) size equals: 2.
	self assert: (journal query: (Dictionary new at: #action put: 'dossier.'; yourself)) size equals: 2.
	self assert: (journal query: (Dictionary new at: #result put: 'refuse'; yourself)) size equals: 1.
	self assert: (journal query: (Dictionary new at: #q put: 'durand'; yourself)) size equals: 1.
	self assert: (journal query: (Dictionary new at: #to put: '2026-12-06'; yourself)) size equals: 1.
	self assert: (journal query: (Dictionary new at: #from put: '2026-12-07'; yourself)) size equals: 2.
	self assert: (journal query: (Dictionary new at: #limit put: '1'; yourself)) size equals: 1.
	"Relu par un autre journal (redémarrage) : tout est là, et la numérotation continue."
	again := AXPLJournal on: journal directory.
	self assert: again size equals: 3.
	self assert: ((again record: (Dictionary new at: #action put: 'deconnexion'; yourself)) at: #id) equals: 4
]

{ #category : 'tests' }
AXPLJournalTest >> testUneSaisieEstNoteeAvecLAvantEtLApres [
	| token event |
	server accounts setupLogin: 'admin' name: 'Doris' password: 'un-bon-mot-de-passe'.
	token := server accounts login: 'admin' password: 'un-bon-mot-de-passe' agent: 'test'.
	server createDossier: 'dupont'.
	server dossier: 'dupont' change: [
		server writeField: (AXPLFakeWebRequest withJson: '{"label":"Nom","value":"Dupont"}') ].
	server
		guarded: (self method: 'POST' path: '/api/dossiers/dupont/field' json: '{"label":"Nom","value":"Durand"}' token: token)
		do: [ server dossier: 'dupont' change: [
			server writeField: (AXPLFakeWebRequest withJson: '{"label":"Nom","value":"Durand"}') ] ].
	event := (server journal query: Dictionary new) first.
	self assert: (event at: #action) equals: 'dossier.champ'.
	self assert: (event at: #actionTitle) equals: 'Saisie d''un champ'.
	self assert: (event at: #objectType) equals: 'dossier'.
	self assert: (event at: #object) equals: 'dupont'.
	self assert: (event at: #before) equals: 'Dupont'.
	self assert: (event at: #after) equals: 'Durand'.
	self assert: (event at: #by) equals: 'admin'.
	self assert: (event at: #name) equals: 'Doris'.
	self assert: (event at: #result) equals: 'ok'.
	self assert: ((event at: #detail) includesSubstring: 'label : Nom').
	"Une lecture (GET) n'est pas notée."
	server guarded: (self method: 'GET' path: '/api/dossiers' json: nil token: token) do: [ #() ].
	self assert: server journal size equals: 1
]

{ #category : 'tests' }
AXPLJournalTest >> testConnexionsEtRefusSontNotesSansMotDePasse [
	| agent events contents |
	server accounts setupLogin: 'admin' name: 'Doris' password: 'un-bon-mot-de-passe'.
	server
		guarded: (self method: 'POST' path: '/api/session' json: '{"login":"admin","password":"mauvais-secret"}' token: nil)
		do: [ server loginFrom: (self method: 'POST' path: '/api/session' json: '{"login":"admin","password":"mauvais-secret"}' token: nil) ].
	server
		guarded: (self method: 'POST' path: '/api/session' json: '{"login":"Admin","password":"un-bon-mot-de-passe"}' token: nil)
		do: [ server loginFrom: (self method: 'POST' path: '/api/session' json: '{"login":"Admin","password":"un-bon-mot-de-passe"}' token: nil) ].
	(server accounts createLogin: 'lecteur' name: 'Lecteur' role: 'lecteur' sectors: #() password: 'mot-de-passe-lecteur') key mustChange: false.
	agent := server accounts login: 'lecteur' password: 'mot-de-passe-lecteur' agent: 'test'.
	server guarded: (self method: 'DELETE' path: '/api/dossiers/dupont' json: nil token: agent) do: [ self fail ].
	events := server journal query: Dictionary new.
	self assert: (events collect: [ :each | each at: #action ]) asArray
		equals: #( 'dossier.supprimer' 'connexion' 'connexion' ).
	self assert: (events first at: #result) equals: 'refuse'.
	self assert: (events first at: #message) equals: 'Votre rôle (Lecteur) ne permet pas de supprimer des dossiers.'.
	self assert: (events first at: #by) equals: 'lecteur'.
	self assert: (events second at: #result) equals: 'ok'.
	self assert: (events second at: #by) equals: 'admin'.
	self assert: (events second at: #name) equals: 'Doris'.
	self assert: (events third at: #result) equals: 'refuse'.
	self deny: (events third includesKey: #by).
	self assert: (events third at: #object) equals: 'admin'.
	"Aucun mot de passe dans le fichier du journal."
	contents := (server dossiersDirectory parent / 'axpl-journal') files
		inject: '' into: [ :all :file | all , file contents ].
	self deny: (contents includesSubstring: 'mauvais-secret').
	self deny: (contents includesSubstring: 'un-bon-mot-de-passe').
	self assert: (contents includesSubstring: 'connexion')
]

{ #category : 'tests' }
AXPLJournalTest >> testLeJournalEstReserveAuxAdministrateurs [
	self assert: (server requiredPermissionFor: (ZnRequest get: 'http://127.0.0.1/api/journal')) equals: 'administration'.
	self assert: (server requiredPermissionFor: (ZnRequest get: 'http://127.0.0.1/api/dossiers/x/journal')) equals: 'lecture'.
	self assert: (server requiredPermissionFor: (ZnRequest get: 'http://127.0.0.1/api/domains/x/versions')) equals: 'lecture'.
	self assert: (server requiredPermissionFor: (ZnRequest post: 'http://127.0.0.1/api/domains/x/versions/1/restore')) equals: 'publication'
]

{ #category : 'tests' }
AXPLJournalTest >> testUnDocumentGardeSesVersions [
	| id versions version restored |
	server authentication: false.
	id := (server createDomain: (self domainJson: 'Fiche test' labels: #( 'Nom' 'Ville' ))) at: #id.
	self assert: ((server versionsJsonOf: id) at: #versions) isEmpty.
	server updateDomain: id with: (self domainJson: 'Fiche test' labels: #( 'Nom' 'Téléphone' )).
	server updateDomain: id with: (self domainJson: 'Fiche client' labels: #( 'Nom' 'Téléphone' 'Courriel' )).
	versions := (server versionsJsonOf: id) at: #versions.
	self assert: (versions collect: [ :each | each at: #number ]) asArray equals: #( 2 1 ).
	self assert: (versions second at: #fields) equals: 2.
	"Ce qui a changé depuis la version 1 jusqu'à aujourd'hui."
	self assert: ((versions second at: #diff) at: #added) asArray equals: #( 'Téléphone' 'Courriel' ).
	self assert: ((versions second at: #diff) at: #removed) asArray equals: #( 'Ville' ).
	self assert: (((versions second at: #diff) at: #title) at: #before) equals: 'Fiche test'.
	version := server version: '1' of: id.
	self assert: (((version at: #definition) at: #fields) collect: [ :each | each at: #label ]) asArray equals: #( 'Nom' 'Ville' ).
	self assert: (server version: '9' of: id) code equals: 404.
	self assert: (server version: '../x' of: id) code equals: 404.
	"Restaurer : la version 1 revient, la description actuelle devient la version 3."
	restored := server restoreVersion: '1' of: id.
	self assert: (restored at: #restored) equals: 1.
	self assert: ((server domains at: id) fields collect: [ :each | each at: #label ]) asArray equals: #( 'Nom' 'Ville' ).
	self assert: (((server versionsJsonOf: id) at: #versions) collect: [ :each | each at: #number ]) asArray equals: #( 3 2 1 ).
	"Supprimé : ses versions aussi."
	server deleteDomain: id.
	self deny: (server domainsDirectory / 'versions' / id) exists
]
