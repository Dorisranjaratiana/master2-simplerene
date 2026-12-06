"
M04 — le studio : les types de champs (entier, date et heure, liste
multiple), les propriétés d'un champ (identifiant technique stable,
description, largeur, actif) et les sections masquées.
"
Class {
	#name : 'AXPLStudioTest',
	#superclass : 'TestCase',
	#instVars : [
		'server'
	],
	#category : 'AXPL-Web-Tests',
	#package : 'AXPL-Web-Tests'
}

{ #category : 'helpers' }
AXPLStudioTest >> createDomain: aJsonString [
	^ (server createDomain: (self json: aJsonString)) at: #id
]

{ #category : 'helpers' }
AXPLStudioTest >> field: aLabel of: aJson [
	^ (aJson at: #fields) detect: [ :each | (each at: #label) = aLabel ] ifNone: [ nil ]
]

{ #category : 'helpers' }
AXPLStudioTest >> formOf: anId [
	^ server dossier: anId do: [ server formJsonFor: #expert ]
]

{ #category : 'helpers' }
AXPLStudioTest >> json: aString [
	^ server jsonBodyOf: (AXPLFakeWebRequest withJson: aString)
]

{ #category : 'running' }
AXPLStudioTest >> setUp [
	super setUp.
	server := AXPLWebServer new
		targetObject: ClientHopital new;
		dossiersDirectory: FileSystem memory / 'axpl' / 'dossiers';
		yourself
]

{ #category : 'helpers' }
AXPLStudioTest >> write: aLabel value: aJsonValue in: anId [
	^ server dossier: anId change: [
		server writeField: (AXPLFakeWebRequest withJson: '{"label":"' , aLabel , '","value":' , aJsonValue , '}') ]
]

{ #category : 'tests' }
AXPLStudioTest >> testLesNouveauxTypesDeChamps [
	| id json |
	id := self createDomain: '{"title":"Rendez-vous","fields":[
		{"label":"Places","type":"integer","min":1},
		{"label":"Début","type":"datetime"},
		{"label":"Langues","type":"multiselect","options":["Français","Anglais","Malagasy"],"required":true}]}'.
	server createDossier: 'r-1' model: id.
	json := self formOf: 'r-1'.
	self assert: ((self field: 'Places' of: json) at: #type) equals: 'integer'.
	self assert: ((self field: 'Début' of: json) at: #type) equals: 'datetime'.
	self assert: ((self field: 'Langues' of: json) at: #type) equals: 'multiselect'.
	self assert: ((self field: 'Langues' of: json) at: #options) asArray equals: #( 'Français' 'Anglais' 'Malagasy' ).
	"Un entier : pas de décimale."
	self assert: ((self write: 'Places' value: '3' in: 'r-1') at: #ok).
	self assert: ((self write: 'Places' value: '2.5' in: 'r-1') includesKey: #error).
	"Date et heure : AAAA-MM-JJTHH:MM."
	self assert: ((self write: 'Début' value: '"2027-03-01T09:30"' in: 'r-1') at: #ok).
	self assert: ((self write: 'Début' value: '"01/03/2027"' in: 'r-1') includesKey: #error).
	"Liste multiple : des choix connus, dans l'ordre de la liste, sans doublon."
	self assert: ((self write: 'Langues' value: '["Malagasy","Français","Malagasy"]' in: 'r-1') at: #ok).
	self assert: ((self field: 'Langues' of: (self formOf: 'r-1')) at: #value) asArray equals: #( 'Français' 'Malagasy' ).
	self assert: ((self write: 'Langues' value: '["Allemand"]' in: 'r-1') includesKey: #error).
	self assert: ((AXPLMultipleChoiceDescription new options: #( 'a' 'b' ); beRequired; yourself) validationMessageFor: #())
		equals: 'Cochez au moins un choix.'.
	"Une liste multiple sans choix, ou avec une valeur par défaut, est refusée."
	self should: [ self createDomain: '{"title":"X","fields":[{"label":"L","type":"multiselect"}]}' ] raise: Error.
	self should: [ self createDomain: '{"title":"Y","fields":[{"label":"N","type":"integer","default":1.5}]}' ] raise: Error
]

{ #category : 'tests' }
AXPLStudioTest >> testRenommerUnChampGardeSonIdentifiantEtSesValeurs [
	| id def nom |
	id := self createDomain: '{"title":"Inscription","fields":[
		{"label":"Nom","type":"string","description":"Comme sur la pièce d''identité.","width":"large"},
		{"label":"Ville","type":"string"}]}'.
	def := server definitionOf: id.
	nom := (def at: #fields) first.
	self assert: (nom at: #key) equals: 'Nom'.
	self assert: (nom at: #description) equals: 'Comme sur la pièce d''identité.'.
	self assert: (nom at: #width) equals: 'large'.
	self assert: (nom at: #active).
	server createDossier: 'i-1' model: id.
	self write: 'Nom' value: '"Rabe"' in: 'i-1'.
	server dossier: 'i-1' do: [ server saveDossier: 'i-1' ].
	self assert: ((self field: 'Nom' of: (self formOf: 'i-1')) at: #description) equals: 'Comme sur la pièce d''identité.'.
	"Renommé (même identifiant) : le dossier garde sa valeur sous le nouveau libellé.
	Un nouveau champ qui prend l'ancien libellé reçoit un autre identifiant."
	server updateDomain: id with: (self json: '{"title":"Inscription","fields":[
		{"label":"Nom de famille","key":"Nom","type":"string"},
		{"label":"Ville","key":"Ville","type":"string"},
		{"label":"Nom","type":"string"}]}').
	def := server definitionOf: id.
	self assert: ((def at: #fields) collect: [ :f | f at: #key ]) asArray equals: #( 'Nom' 'Ville' 'Nom (2)' ).
	server := AXPLWebServer new
		targetObject: ClientHopital new;
		dossiersDirectory: server dossiersDirectory;
		yourself.
	self assert: ((self field: 'Nom de famille' of: (self formOf: 'i-1')) at: #value) equals: 'Rabe'.
	self assert: ((self field: 'Nom' of: (self formOf: 'i-1')) at: #value) isNil
]

{ #category : 'tests' }
AXPLStudioTest >> testChampInactifEtSectionMasquee [
	| id json domain |
	id := self createDomain: '{"title":"Dossier du personnel","hiddenSections":["Paie"],"fields":[
		{"label":"Nom","type":"string","required":true},
		{"label":"Ancien matricule","type":"string","required":true,"active":false},
		{"label":"Salaire","type":"number","section":"Paie","required":true},
		{"label":"Banque","type":"string","section":"Paie"}]}'.
	domain := server domains at: id.
	self assert: domain hiddenSections asArray equals: #( 'Paie' ).
	self deny: (((server definitionOf: id) at: #fields) second at: #active).
	server createDossier: 'p-1' model: id.
	json := self formOf: 'p-1'.
	"Inactif ou dans une section masquée : ni montré, ni vérifié."
	#( 'Ancien matricule' 'Salaire' 'Banque' ) do: [ :label |
		self assert: (self field: label of: json) isNil description: label.
		self deny: (((json at: #hidden) collect: [ :each | each at: #label ]) includes: label) description: label ].
	self assert: (self field: 'Nom' of: json) notNil.
	self write: 'Nom' value: '"Rasoa"' in: 'p-1'.
	self assert: ((server dossier: 'p-1' do: [ server saveDossier: 'p-1' ]) at: #saved).
	"La section réaffichée : son champ obligatoire compte de nouveau."
	server updateDomain: id with: (self json: '{"title":"Dossier du personnel","fields":[
		{"label":"Nom","type":"string","required":true},
		{"label":"Salaire","type":"number","section":"Paie","required":true}]}').
	server := AXPLWebServer new
		targetObject: ClientHopital new;
		dossiersDirectory: server dossiersDirectory;
		yourself.
	self deny: ((server dossier: 'p-1' do: [ server saveDossier: 'p-1' ]) at: #saved)
]
