"
M08 — les valeurs non reprises (EX-08-09) et l'enregistrement des
migrations (EX-08-08) : quand un brouillon passe à une nouvelle version
de son document, une valeur sans place n'est jamais perdue ; le passage
est noté champ par champ, daté, avec la personne.
"
Class {
	#name : 'AXPLNotCarriedTest',
	#superclass : 'TestCase',
	#instVars : [
		'server'
	],
	#category : 'AXPL-Web-Tests',
	#package : 'AXPL-Web-Tests'
}

{ #category : 'helpers' }
AXPLNotCarriedTest >> apply: anAction to: anId [
	^ server dossier: anId do: [ server applyWorkflow: (Dictionary new at: #action put: anAction; yourself) to: anId ]
]

{ #category : 'helpers' }
AXPLNotCarriedTest >> createDomain: aJsonString [
	^ (server createDomain: (self json: aJsonString)) at: #id
]

{ #category : 'helpers' }
AXPLNotCarriedTest >> json: aString [
	^ server jsonBodyOf: (AXPLFakeWebRequest withJson: aString)
]

{ #category : 'helpers' }
AXPLNotCarriedTest >> migrationsOf: anId [
	^ server dossier: anId do: [ server migrationsJson ]
]

{ #category : 'helpers' }
AXPLNotCarriedTest >> panelOf: anId [
	"Ce que montre le panneau « Valeurs non reprises »."
	^ server dossier: anId do: [ server notCarriedJsonIgnored: false ]
]

{ #category : 'helpers' }
AXPLNotCarriedTest >> restart [
	server := AXPLWebServer new
		targetObject: ClientHopital new;
		dossiersDirectory: server dossiersDirectory;
		authentication: false;
		yourself
]

{ #category : 'helpers' }
AXPLNotCarriedTest >> save: anId [
	^ server dossier: anId do: [ server saveDossier: anId ]
]

{ #category : 'helpers' }
AXPLNotCarriedTest >> write: aLabel value: aJsonValue in: anId [
	^ server dossier: anId change: [
		server writeField: (AXPLFakeWebRequest withJson: '{"label":"' , aLabel , '","value":' , aJsonValue , '}') ]
]

{ #category : 'running' }
AXPLNotCarriedTest >> setUp [
	super setUp.
	server := AXPLWebServer new
		targetObject: ClientHopital new;
		dossiersDirectory: FileSystem memory / 'axpl' / 'dossiers';
		authentication: false;
		yourself
]

{ #category : 'helpers' }
AXPLNotCarriedTest >> migrate: anId [
	^ server dossier: anId do: [ server migrateDossier: anId ]
]

{ #category : 'helpers' }
AXPLNotCarriedTest >> withVille [
	"Un document « Nom, Ville » et un brouillon enregistré ; puis « Ville »,
	remplie, est désactivée (la matrice refuse de la supprimer) et le
	brouillon passe à cette version, à la demande de son auteur."
	| id |
	id := self createDomain: '{"title":"Fiche","fields":[{"label":"Nom","type":"string"},{"label":"Ville","type":"string"}]}'.
	server createDossier: 'f-1' model: id.
	self write: 'Nom' value: '"Rabe"' in: 'f-1'.
	self write: 'Ville' value: '"Antsirabe"' in: 'f-1'.
	self save: 'f-1'.
	server updateDomain: id with: (self json: '{"title":"Fiche","fields":[{"label":"Nom","type":"string"},{"label":"Ville","type":"string","active":false}]}').
	self assert: (self panelOf: 'f-1') isEmpty.
	self migrate: 'f-1'.
	^ id
]

{ #category : 'tests' }
AXPLNotCarriedTest >> testUnChampDesactiveGardeSaValeur [
	| panel migration history |
	self withVille.
	panel := self panelOf: 'f-1'.
	self assert: panel size equals: 1.
	self assert: (panel first at: #label) equals: 'Ville'.
	self assert: (panel first at: #text) equals: 'Antsirabe'.
	self assert: (panel first at: #reason) equals: 'Champ désactivé : sa valeur reste gardée dans le dossier.'.
	self assert: (panel first at: #from) equals: 1.
	self assert: (panel first at: #to) equals: 2.
	"Le dossier n'avait pas d'autre modification : migré, il est réécrit,
	et le passage est daté."
	self deny: (panel first at: #pending).
	self restart.
	panel := self panelOf: 'f-1'.
	self assert: panel size equals: 1.
	migration := ((self migrationsOf: 'f-1') at: #migrations) first.
	self assert: (migration at: #from) equals: 1.
	self assert: (migration at: #to) equals: 2.
	self assert: (migration at: #at) notNil.
	self
		assert: ((migration at: #fields) collect: [ :each | (each at: #label) -> (each at: #result) ]) asArray
		equals: { 'Nom' -> 'repris'. 'Ville' -> 'non repris' }.
	history := (server dossier: 'f-1' do: [ server workflowJsonOf: 'f-1' ]) at: #history.
	self assert: (history anySatisfy: [ :each |
		(each at: #comment ifAbsent: [ nil ]) = 'Le dossier passe de la version 1 à la version 2 de son modèle. Repris : 1 ; non repris (voir « Valeurs non reprises ») : « Ville ».' ])
]

{ #category : 'tests' }
AXPLNotCarriedTest >> testUneVersionCompatiblePuisUneAConfirmer [
	"Une version compatible : le brouillon y passe seul, en attendant son
	enregistrement ; la suivante demande sa confirmation. Migré, les deux
	passages sont notés et datés, la valeur est là."
	| id migrations |
	id := self createDomain: '{"title":"Fiche","fields":[{"label":"Nom","type":"string"},{"label":"Ville","type":"string"}]}'.
	server createDossier: 'f-1' model: id.
	self write: 'Nom' value: '"Rabe"' in: 'f-1'.
	self write: 'Ville' value: '"Antsirabe"' in: 'f-1'.
	self save: 'f-1'.
	server updateDomain: id with: (self json: '{"title":"Fiche","fields":[{"label":"Nom","type":"string"},{"label":"Ville","type":"string"},{"label":"Pays","type":"string"}]}').
	self assert: ((server dossier: 'f-1' do: [ server workflowJsonOf: 'f-1' ]) at: #modelVersion) equals: 2.
	server updateDomain: id with: (self json: '{"title":"Fiche","fields":[{"label":"Nom","type":"string"},{"label":"Ville","type":"string","active":false},{"label":"Pays","type":"string"}]}').
	self assert: ((server dossier: 'f-1' do: [ server workflowJsonOf: 'f-1' ]) at: #modelVersion) equals: 2.
	self migrate: 'f-1'.
	migrations := (self migrationsOf: 'f-1') at: #migrations.
	self assert: (migrations collect: [ :each | (each at: #from) -> (each at: #to) ]) asArray equals: { 1 -> 2. 2 -> 3 }.
	self assert: (migrations allSatisfy: [ :each | (each at: #at) notNil ]).
	self restart.
	self assert: ((self panelOf: 'f-1') collect: [ :each | each at: #text ]) asArray equals: #( 'Antsirabe' )
]
{ #category : 'tests' }
AXPLNotCarriedTest >> testIgnorerGardeLaValeur [
	| entry json all |
	self withVille.
	self save: 'f-1'.
	entry := (self panelOf: 'f-1') first.
	json := server dossier: 'f-1' do: [ server ignoreNotCarried: (entry at: #id) printString of: 'f-1' ].
	self assert: (json at: #notCarried) isEmpty.
	"Rien d'autre n'était en cours : le fichier est réécrit aussitôt."
	self restart.
	self assert: (self panelOf: 'f-1') isEmpty.
	all := (self migrationsOf: 'f-1') at: #notCarried.
	self assert: all size equals: 1.
	self assert: (all first at: #text) equals: 'Antsirabe'.
	self assert: (all first at: #ignoredAt) notNil.
	self assert: (server dossier: 'f-1' do: [ server ignoreNotCarried: '42' of: 'f-1' ]) code equals: 404
]

{ #category : 'tests' }
AXPLNotCarriedTest >> testIgnorerEstRefuseSurUnDossierSoumis [
	| entry |
	self withVille.
	self save: 'f-1'.
	self apply: 'soumettre' to: 'f-1'.
	entry := (self panelOf: 'f-1') first.
	self assert: (server dossier: 'f-1' do: [ server ignoreNotCarried: (entry at: #id) printString of: 'f-1' ]) code equals: 409.
	self assert: (self panelOf: 'f-1') size equals: 1
]
