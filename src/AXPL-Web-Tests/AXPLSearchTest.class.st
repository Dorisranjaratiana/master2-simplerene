"
M11 — recherche de dossiers, tableau de bord et export CSV.
"
Class {
	#name : 'AXPLSearchTest',
	#superclass : 'TestCase',
	#instVars : [
		'server'
	],
	#category : 'AXPL-Web-Tests',
	#package : 'AXPL-Web-Tests'
}

{ #category : 'helpers' }
AXPLSearchTest >> dossier: anId nom: aName [
	server createDossier: anId.
	server dossier: anId change: [
		server writeField: (AXPLFakeWebRequest withJson: '{"label":"Nom","value":"' , aName , '"}') ].
	server dossier: anId do: [ server saveDossier: anId ]
]

{ #category : 'running' }
AXPLSearchTest >> setUp [
	super setUp.
	server := AXPLWebServer new
		targetObject: ClientHopital new;
		dossiersDirectory: FileSystem memory / 'dossiers';
		authentication: false;
		yourself.
	self dossier: 'dupont' nom: 'Dupont'.
	self dossier: 'martin' nom: 'Martin'.
	self dossier: 'zola' nom: '=HYPERLINK(1)'.
	server dossier: 'dupont' do: [
		server applyWorkflow: (Dictionary new at: #action put: 'soumettre'; yourself) to: 'dupont' ]
]

{ #category : 'tests' }
AXPLSearchTest >> testChercherParValeurStatutEtTri [
	| ids |
	ids := [ :filter | ((server searchJson: filter) at: #dossiers) collect: [ :each | each at: #id ] ].
	self assert: (ids value: (Dictionary new at: #sort put: 'id'; yourself)) asArray equals: #( 'dupont' 'martin' 'zola' ).
	"Une valeur saisie, sans tenir compte des majuscules."
	self assert: (ids value: (Dictionary new at: #q put: 'mart'; yourself)) asArray equals: #( 'martin' ).
	self assert: (ids value: (Dictionary new at: #status put: 'soumis'; yourself)) asArray equals: #( 'dupont' ).
	self assert: (ids value: (Dictionary new at: #status put: 'brouillon'; at: #sort put: 'id'; yourself)) asArray equals: #( 'martin' 'zola' ).
	self assert: (ids value: (Dictionary new at: #model put: 'Etudiant'; yourself)) isEmpty.
	self assert: (ids value: (Dictionary new at: #to put: '2000-01-01'; yourself)) isEmpty.
	self assert: ((server searchJson: Dictionary new) at: #total) equals: 3.
	self assert: (((server searchJson: Dictionary new) at: #dossiers) first includesKey: #updated)
]

{ #category : 'tests' }
AXPLSearchTest >> testLesDossiersDUnDocumentEnTableau [
	| table dupont |
	table := server tableJsonOf: 'ClientHopital'.
	self assert: (table at: #total) equals: 3.
	self assert: ((table at: #columns) includes: 'Nom').
	self assert: (table at: #columns) size <= 6.
	"Le type de chaque colonne, pour l'affichage des nombres."
	self assert: (table at: #kinds) size equals: (table at: #columns) size.
	self assert: ((table at: #kinds) at: ((table at: #columns) indexOf: 'Nom')) equals: 'string'.
	self assert: (((table at: #states) collect: [ :each | each at: #status ]) includes: 'soumis').
	dupont := (table at: #dossiers) detect: [ :each | (each at: #id) = 'dupont' ].
	self assert: ((dupont at: #values) at: 'Nom') equals: 'Dupont'.
	self assert: (dupont at: #status) equals: 'soumis'.
	"Un autre document : aucune ligne."
	self assert: ((server tableJsonOf: 'Etudiant') at: #total) equals: 0.
	self assert: (server requiredPermissionFor: (ZnRequest get: 'http://127.0.0.1/api/models/ClientHopital/table')) equals: 'lecture'
]

{ #category : 'tests' }
AXPLSearchTest >> testLeTableauDeBordCompteParStatut [
	| board soumis |
	board := server dashboardJson.
	self assert: (board at: #total) equals: 3.
	soumis := (board at: #byStatus) detect: [ :each | (each at: #status) = 'soumis' ].
	self assert: (soumis at: #count) equals: 1.
	self assert: (soumis at: #title) equals: 'Soumis'.
	self assert: (((board at: #byStatus) detect: [ :each | (each at: #status) = 'brouillon' ]) at: #count) equals: 2.
	self assert: ((board at: #toValidate) collect: [ :each | each at: #id ]) asArray equals: #( 'dupont' ).
	self assert: ((board at: #byModel) first at: #count) equals: 3.
	self assert: (board at: #recent) size equals: 3.
	"Un agent ne voit pas la liste « à valider »."
	AXPLCurrentUser value: (AXPLUser new login: 'rakoto'; role: 'agent'; yourself) during: [
		board := server dashboardJson.
		self deny: (board at: #canValidate).
		self assert: (board at: #toValidate) isEmpty.
		self assert: (board at: #activity) isEmpty ]
]

{ #category : 'tests' }
AXPLSearchTest >> testExporterEnCsv [
	| response text lines |
	response := server exportCsv: (Dictionary new at: #model put: 'ClientHopital'; at: #sort put: 'id'; yourself).
	self assert: response code equals: 200.
	self assert: (response contentType printString includesSubstring: 'text/csv').
	self assert: ((response headers at: 'Content-Disposition') includesSubstring: 'axpl-dossiers.csv').
	text := response contents.
	lines := (text lines reject: [ :each | each isEmpty ]).
	self assert: lines size equals: 4.
	self assert: (lines first includesSubstring: 'Dossier;Document;Statut').
	self assert: (lines first includesSubstring: 'Nom').
	self assert: (lines second beginsWith: 'dupont;').
	self assert: (lines second includesSubstring: ';Soumis;').
	self assert: (lines second includesSubstring: 'Dupont').
	"Une formule n'est jamais exportée telle quelle."
	self assert: (lines fourth includesSubstring: ';''=HYPERLINK(1)').
	"L'export est noté au journal."
	self assert: ((server journal query: Dictionary new) first at: #action) equals: 'export'.
	self assert: (((server journal query: Dictionary new) first at: #detail) beginsWith: '3 dossier(s)')
]

{ #category : 'tests' }
AXPLSearchTest >> testLesCellulesCsvSontSures [
	self assert: (server csvCell: 'simple') equals: 'simple'.
	self assert: (server csvCell: 'a;b') equals: '"a;b"'.
	self assert: (server csvCell: 'il dit "oui"') equals: '"il dit ""oui"""'.
	self assert: (server csvCell: '=1+1') equals: '''=1+1'.
	self assert: (server csvCell: '-5') equals: '''-5'.
	self assert: (server csvCell: '@SUM(A1)') equals: '''@SUM(A1)'.
	self assert: (server csvCell: nil) equals: ''.
	self assert: (server csvCell: 42) equals: '42'
]

{ #category : 'tests' }
AXPLSearchTest >> testLesDroitsDeLaRecherche [
	self assert: (server requiredPermissionFor: (ZnRequest get: 'http://127.0.0.1/api/search')) equals: 'lecture'.
	self assert: (server requiredPermissionFor: (ZnRequest get: 'http://127.0.0.1/api/dashboard')) equals: 'lecture'.
	self assert: (server requiredPermissionFor: (ZnRequest get: 'http://127.0.0.1/api/export.csv')) equals: 'exportation'
]
