"
M07 — les relations entre documents : le type de relation (une fiche ou
plusieurs), la nature du lien (copie historique ou lien dynamique), la
recherche des fiches et les permissions.
"
Class {
	#name : 'AXPLRelationsTest',
	#superclass : 'TestCase',
	#instVars : [
		'server'
	],
	#category : 'AXPL-Web-Tests',
	#package : 'AXPL-Web-Tests'
}

{ #category : 'helpers' }
AXPLRelationsTest >> createDomain: aJsonString [
	^ (server createDomain: (server jsonBodyOf: (AXPLFakeWebRequest withJson: aJsonString))) at: #id
]

{ #category : 'helpers' }
AXPLRelationsTest >> field: aLabel of: aJson [
	^ (aJson at: #fields) detect: [ :each | (each at: #label) = aLabel ]
]

{ #category : 'helpers' }
AXPLRelationsTest >> formOf: anId [
	^ server dossier: anId do: [ server formJsonFor: #expert ]
]

{ #category : 'helpers' }
AXPLRelationsTest >> patient [
	^ self createDomain: '{"title":"Fiche patient","fields":[
		{"label":"Nom","type":"string"},
		{"label":"Téléphone","type":"string"}]}'
]

{ #category : 'running' }
AXPLRelationsTest >> setUp [
	super setUp.
	server := AXPLWebServer new
		targetObject: ClientHopital new;
		dossiersDirectory: FileSystem memory / 'axpl' / 'dossiers';
		yourself
]

{ #category : 'helpers' }
AXPLRelationsTest >> write: aLabel value: aJsonValue in: anId [
	^ server dossier: anId change: [
		server writeField: (AXPLFakeWebRequest withJson: '{"label":"' , aLabel , '","value":' , aJsonValue , '}') ]
]

{ #category : 'tests' }
AXPLRelationsTest >> testCopieHistoriqueOuLienDynamique [
	| patient consultation facture json changed |
	patient := self patient.
	"La consultation suit le patient ; la facture garde les valeurs du jour."
	consultation := self createDomain: '{"title":"Consultation","fields":[
		{"label":"Patient","type":"reference","reference":"' , patient , '","display":["Nom"],"link":"dynamique",
		 "copies":[{"from":"Téléphone","to":"Téléphone"}]},
		{"label":"Téléphone","type":"string"}]}'.
	facture := self createDomain: '{"title":"Facture","fields":[
		{"label":"Patient","type":"reference","reference":"' , patient , '","display":["Nom"],
		 "copies":[{"from":"Téléphone","to":"Téléphone"}]},
		{"label":"Téléphone","type":"string"}]}'.
	self assert: (((server definitionOf: consultation) at: #fields) first at: #link) equals: 'dynamique'.
	self assert: (((server definitionOf: facture) at: #fields) first at: #link) equals: 'copie'.
	server createDossier: 'p-1' model: patient.
	self write: 'Nom' value: '"Rakoto"' in: 'p-1'.
	self write: 'Téléphone' value: '"034 00 000 01"' in: 'p-1'.
	server dossier: 'p-1' do: [ server saveDossier: 'p-1' ].
	server createDossier: 'c-1' model: consultation.
	server createDossier: 'f-1' model: facture.
	self write: 'Patient' value: '"p-1"' in: 'c-1'.
	self write: 'Patient' value: '"p-1"' in: 'f-1'.
	server dossier: 'c-1' do: [ server saveDossier: 'c-1' ].
	server dossier: 'f-1' do: [ server saveDossier: 'f-1' ].
	"Le champ repris par le lien dynamique ne se saisit pas ici."
	json := self formOf: 'c-1'.
	self assert: ((self field: 'Téléphone' of: json) at: #follows) equals: 'Patient'.
	self assert: ((self field: 'Patient' of: json) at: #link) equals: 'dynamique'.
	self assert: ((self write: 'Téléphone' value: '"autre"' in: 'c-1') at: #error)
		equals: 'Ce champ suit la fiche citée par « Patient » : il se modifie sur elle.'.
	self deny: ((self field: 'Téléphone' of: (self formOf: 'f-1')) includesKey: #follows).
	"Le patient change de numéro."
	self write: 'Téléphone' value: '"034 00 000 02"' in: 'p-1'.
	server dossier: 'p-1' do: [ server saveDossier: 'p-1' ].
	changed := server dossier: 'c-1' do: [ server refreshLinksOf: 'c-1' ].
	self assert: changed asArray equals: #( 'Téléphone' ).
	self assert: ((self field: 'Téléphone' of: (self formOf: 'c-1')) at: #value) equals: '034 00 000 02'.
	"La facture garde la copie historique."
	server dossier: 'f-1' do: [ server refreshLinksOf: 'f-1' ].
	self assert: ((self field: 'Téléphone' of: (self formOf: 'f-1')) at: #value) equals: '034 00 000 01'.
	"Enregistrée et sans modification en cours, la consultation est réécrite."
	server := AXPLWebServer new
		targetObject: ClientHopital new;
		dossiersDirectory: server dossiersDirectory;
		yourself.
	self assert: ((self field: 'Téléphone' of: (self formOf: 'c-1')) at: #value) equals: '034 00 000 02'.
	"Rien de changé : rien à réécrire."
	self assert: (server dossier: 'c-1' do: [ server refreshLinksOf: 'c-1' ]) isEmpty
]

{ #category : 'tests' }
AXPLRelationsTest >> testUneCommandeCitePlusieursProduits [
	| produit commande json field result |
	produit := self createDomain: '{"title":"Produit","fields":[{"label":"Nom","type":"string"}]}'.
	commande := self createDomain: '{"title":"Commande","fields":[
		{"label":"Produits","type":"reference","reference":"' , produit , '","display":["Nom"],"multiple":true}]}'.
	self assert: (((server definitionOf: commande) at: #fields) first at: #multiple).
	#( 'pr-1' 'Vis' 'pr-2' 'Clou' 'pr-3' 'Écrou' ) pairsDo: [ :id :name |
		server createDossier: id model: produit.
		self write: 'Nom' value: '"' , name , '"' in: id ].
	server createDossier: 'cmd-1' model: commande.
	json := self formOf: 'cmd-1'.
	field := self field: 'Produits' of: json.
	self assert: (field at: #multiple).
	self assert: (field at: #canChoose).
	self assert: ((field at: #choices) collect: [ :each | each at: #label ]) asArray equals: #( 'Clou' 'Écrou' 'Vis' ).
	"Plusieurs fiches, sans doublon ni nom vide."
	result := self write: 'Produits' value: '["pr-1"," pr-2 ","pr-1",""]' in: 'cmd-1'.
	self assert: (result at: #ok).
	self assert: (result at: #copied) isEmpty.
	field := self field: 'Produits' of: (self formOf: 'cmd-1').
	self assert: (field at: #value) asArray equals: #( 'pr-1' 'pr-2' ).
	self assert: (field at: #displayValue) equals: 'Vis, Clou'.
	"Chaque produit sait qu'une commande le cite."
	self assert: ((server backlinksOf: 'pr-2') collect: [ :each | each at: #id ]) asArray equals: #( 'cmd-1' ).
	self assert: (server backlinksOf: 'pr-3') isEmpty.
	"Une fiche d'un autre document dans la liste : tout est refusé."
	result := self write: 'Produits' value: '["pr-3","cmd-1"]' in: 'cmd-1'.
	self assert: (result at: #error) equals: 'Choisissez une fiche de « Produit ».'.
	self assert: ((self field: 'Produits' of: (self formOf: 'cmd-1')) at: #value) asArray equals: #( 'pr-1' 'pr-2' ).
	"Une liste vide : plus aucune fiche."
	self assert: ((self write: 'Produits' value: '[]' in: 'cmd-1') at: #ok).
	self assert: ((self field: 'Produits' of: (self formOf: 'cmd-1')) at: #value) isNil.
	"Enregistrée puis relue, la liste tient."
	self write: 'Produits' value: '["pr-3"]' in: 'cmd-1'.
	server dossier: 'cmd-1' do: [ server saveDossier: 'cmd-1' ].
	server := AXPLWebServer new
		targetObject: ClientHopital new;
		dossiersDirectory: server dossiersDirectory;
		yourself.
	self assert: ((self field: 'Produits' of: (self formOf: 'cmd-1')) at: #value) asArray equals: #( 'pr-3' )
]

{ #category : 'tests' }
AXPLRelationsTest >> testLesReglesDUneRelation [
	| patient |
	patient := self patient.
	"Plusieurs fiches : on ne recopie rien (de laquelle ?)."
	self
		should: [ self createDomain: '{"title":"Commande","fields":[
			{"label":"Patients","type":"reference","reference":"' , patient , '","multiple":true,
			 "copies":[{"from":"Nom","to":"Client"}]},
			{"label":"Client","type":"string"}]}' ]
		raise: Error
		withExceptionDo: [ :err |
			self assert: err messageText equals: 'La référence « Patients » cite plusieurs fiches : elle ne recopie rien (de laquelle ?).' ].
	"Un lien inconnu est refusé."
	self
		should: [ self createDomain: '{"title":"Consultation","fields":[
			{"label":"Patient","type":"reference","reference":"' , patient , '","link":"miroir"}]}' ]
		raise: Error
		withExceptionDo: [ :err |
			self assert: err messageText equals: 'La référence « Patient » : lien « miroir » inconnu (copie ou dynamique).' ].
	"La description seule : une liste attendue, au moins une fiche si obligatoire."
	self assert: ((AXPLReferenceDescription new multiple: true; yourself) validationMessageFor: 'p-1')
		equals: 'Une liste de fiches est attendue.'.
	self assert: ((AXPLReferenceDescription new multiple: true; beRequired; yourself) validationMessageFor: #())
		equals: 'Choisissez au moins une fiche.'.
	self assert: ((AXPLReferenceDescription new multiple: true; yourself) validationMessageFor: #( 'a' 'b' )) isNil.
	self assert: ((AXPLReferenceDescription new) validationMessageFor: #( 'a' )) equals: 'Une fiche est attendue.'.
	self assert: AXPLReferenceDescription new link equals: 'copie'
]

{ #category : 'tests' }
AXPLRelationsTest >> testLesPermissionsDesRelations [
	| patient facture hopital compta infirmier comptable json field |
	patient := self patient.
	facture := self createDomain: '{"title":"Facture","fields":[
		{"label":"Patient","type":"reference","reference":"' , patient , '","display":["Nom"]}]}'.
	hopital := (server createSector: 'Hôpital') at: #id.
	compta := (server createSector: 'Comptabilité') at: #id.
	server addDocument: (Dictionary new at: #model put: patient; yourself) toSector: hopital.
	server addDocument: (Dictionary new at: #model put: facture; yourself) toSector: compta.
	server createDossier: 'p-1' model: patient.
	self write: 'Nom' value: '"Rakoto"' in: 'p-1'.
	server createDossier: 'f-1' model: facture.
	self write: 'Patient' value: '"p-1"' in: 'f-1'.
	infirmier := AXPLUser new login: 'infirmier'; role: 'agent'; sectors: { hopital }; yourself.
	comptable := AXPLUser new login: 'comptable'; role: 'agent'; sectors: { compta }; yourself.
	"« Lié à » ne montre que les documents que la personne peut voir."
	self assert: (server backlinksOf: 'p-1') size equals: 1.
	AXPLCurrentUser value: infirmier during: [
		self assert: (server backlinksOf: 'p-1') isEmpty ].
	"Sans accès aux patients : la facture nomme sa fiche, sans proposer de choix."
	AXPLCurrentUser value: comptable during: [
		json := self formOf: 'f-1'.
		field := self field: 'Patient' of: json.
		self deny: (field at: #canChoose).
		self assert: (field at: #choices) isEmpty.
		self assert: (field at: #displayValue) equals: 'Rakoto'.
		self assert: ((self write: 'Patient' value: '"p-1"' in: 'f-1') at: #error) equals: 'Choisissez une fiche de « Fiche patient ».' ]
]
