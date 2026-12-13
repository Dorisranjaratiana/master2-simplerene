"
M08 — les versions d'un document (EX-08-01, 08-02, 08-03) : chaque
enregistrement publie une version numérotée, scellée par son empreinte
SHA-256 ; un dossier soumis, validé ou archivé garde la version avec
laquelle il a été soumis, un brouillon suit la version actuelle.
"
Class {
	#name : 'AXPLModelVersionTest',
	#superclass : 'TestCase',
	#instVars : [
		'server'
	],
	#category : 'AXPL-Web-Tests',
	#package : 'AXPL-Web-Tests'
}

{ #category : 'helpers' }
AXPLModelVersionTest >> apply: anAction to: anId [
	^ server dossier: anId do: [ server applyWorkflow: (Dictionary new at: #action put: anAction; yourself) to: anId ]
]

{ #category : 'helpers' }
AXPLModelVersionTest >> createDomain: aJsonString [
	^ (server createDomain: (self json: aJsonString)) at: #id
]

{ #category : 'helpers' }
AXPLModelVersionTest >> labelsOf: anId [
	^ (((self formOf: anId) at: #fields) collect: [ :each | each at: #label ]) asArray
]

{ #category : 'helpers' }
AXPLModelVersionTest >> formOf: anId [
	^ server dossier: anId do: [ server formJsonFor: #expert ]
]

{ #category : 'helpers' }
AXPLModelVersionTest >> json: aString [
	^ server jsonBodyOf: (AXPLFakeWebRequest withJson: aString)
]

{ #category : 'helpers' }
AXPLModelVersionTest >> restart [
	server := AXPLWebServer new
		targetObject: ClientHopital new;
		dossiersDirectory: server dossiersDirectory;
		authentication: false;
		yourself
]

{ #category : 'helpers' }
AXPLModelVersionTest >> valueOf: aLabel in: anId [
	^ (((self formOf: anId) at: #fields) detect: [ :each | (each at: #label) = aLabel ] ifNone: [ ^ nil ]) at: #value
]

{ #category : 'helpers' }
AXPLModelVersionTest >> versionsOf: anId [
	^ server dossier: anId do: [ server workflowJsonOf: anId ]
]

{ #category : 'helpers' }
AXPLModelVersionTest >> write: aLabel value: aJsonValue in: anId [
	^ server dossier: anId change: [
		server writeField: (AXPLFakeWebRequest withJson: '{"label":"' , aLabel , '","value":' , aJsonValue , '}') ]
]

{ #category : 'running' }
AXPLModelVersionTest >> setUp [
	super setUp.
	server := AXPLWebServer new
		targetObject: ClientHopital new;
		dossiersDirectory: FileSystem memory / 'axpl' / 'dossiers';
		authentication: false;
		yourself
]

{ #category : 'tests' }
AXPLModelVersionTest >> testChaquePublicationEstNumeroteeEtScellee [
	"EX-08-01 et 08-02 : 1, 2, 3… sans trou ni doublon, chacune avec sa
	date, sa note et son empreinte."
	| id json versions |
	id := self createDomain: '{"title":"Badge","fields":[{"label":"Nom","type":"string"}]}'.
	self assert: (server domains at: id) version equals: 1.
	self assert: (server domains at: id) isIntact.
	self assert: ((server domains at: id) publication at: #sha256) size equals: 64.
	self assert: ((server domains at: id) publication at: #at) notNil.
	server updateDomain: id with: (self json: '{"title":"Badge","note":"Ajout de la ville.","fields":[{"label":"Nom","type":"string"},{"label":"Ville","type":"string"}]}').
	server updateDomain: id with: (self json: '{"title":"Badge","fields":[{"label":"Nom","type":"string"}]}').
	json := server versionsJsonOf: id.
	self assert: (json at: #version) equals: 3.
	self assert: (json at: #intact).
	versions := json at: #versions.
	self assert: (versions collect: [ :each | each at: #number ]) asArray equals: #( 2 1 ).
	self assert: (versions allSatisfy: [ :each | each at: #intact ]).
	self assert: ((versions first at: #publication) at: #number) equals: 2.
	self assert: ((versions first at: #publication) at: #note) equals: 'Ajout de la ville.'.
	"La note n'est pas un élément de la description."
	self deny: ((server definitionOf: id) includesKey: #note).
	"Relu après un redémarrage : mêmes numéros, toujours intactes."
	self restart.
	self assert: (server domains at: id) version equals: 3.
	self assert: (server domains at: id) isIntact.
	server updateDomain: id with: (self json: '{"title":"Badge","fields":[{"label":"Nom","type":"string"}]}').
	self assert: (server domains at: id) version equals: 4.
	"Restaurer publie une version de plus, identique à l'ancienne (EX-07-09)."
	server restoreVersion: '2' of: id.
	self assert: (server domains at: id) version equals: 5.
	self assert: (((server domains at: id) fields collect: [ :each | each at: #label ]) asArray) equals: #( 'Nom' 'Ville' ).
	self assert: (((server versionsJsonOf: id) at: #versions) collect: [ :each | each at: #number ]) asArray equals: #( 4 3 2 1 )
]

{ #category : 'tests' }
AXPLModelVersionTest >> testUneVersionAltereeEstDetectee [
	"EX-08-02 : une version modifiée hors d'AXΨL ne correspond plus à son
	empreinte ; elle est signalée et ne se restaure plus."
	| id file data definition |
	id := self createDomain: '{"title":"Badge","fields":[{"label":"Nom","type":"string"}]}'.
	server updateDomain: id with: (self json: '{"title":"Badge","fields":[{"label":"Nom","type":"string"},{"label":"Ville","type":"string"}]}').
	file := (server domainsDirectory / 'versions' / id) / '1.ston'.
	data := STON fromString: file contents.
	definition := data at: #definition.
	definition at: #title put: 'Badge falsifié'.
	file ensureDelete.
	file writeStreamDo: [ :stream | stream nextPutAll: (STON toStringPretty: data) ].
	self deny: (((server versionsJsonOf: id) at: #versions) first at: #intact).
	self deny: ((server version: '1' of: id) at: #intact).
	self assert: (server restoreVersion: '1' of: id) code equals: 409.
	self assert: (server domains at: id) version equals: 2.
	"La description actuelle, modifiée sur le disque, est signalée aussi."
	file := server domainsDirectory / (id , '.ston').
	data := STON fromString: file contents.
	data at: #title put: 'Autre titre'.
	file ensureDelete.
	file writeStreamDo: [ :stream | stream nextPutAll: (STON toStringPretty: data) ].
	self restart.
	self deny: ((server versionsJsonOf: id) at: #intact)
]

{ #category : 'tests' }
AXPLModelVersionTest >> testUnDossierSoumisResteIdentiqueApresTroisPublications [
	"EX-08-03 (TEST-V-001) : le modèle change trois fois ; le dossier
	soumis s'affiche toujours avec sa version, même après un redémarrage.
	Un brouillon du même modèle passe à la version actuelle, ici à sa
	demande (un champ obligatoire est ajouté : EX-08-06)."
	| id before |
	id := self createDomain: '{"title":"Demande","fields":[{"label":"Nom","type":"string","required":true},{"label":"Ville","type":"string"}]}'.
	server createDossier: 'd-1' model: id.
	self write: 'Nom' value: '"Rabe"' in: 'd-1'.
	self write: 'Ville' value: '"Antsirabe"' in: 'd-1'.
	server dossier: 'd-1' do: [ server saveDossier: 'd-1' ].
	server createDossier: 'b-1' model: id.
	self write: 'Nom' value: '"Rakoto"' in: 'b-1'.
	server dossier: 'b-1' do: [ server saveDossier: 'b-1' ].
	self apply: 'soumettre' to: 'd-1'.
	before := self labelsOf: 'd-1'.
	self assert: before equals: #( 'Nom' 'Ville' ).
	server updateDomain: id with: (self json: '{"title":"Demande","fields":[{"label":"Nom","type":"string","required":true},{"label":"Ville","type":"string"},{"label":"Téléphone","type":"string","required":true}]}').
	server updateDomain: id with: (self json: '{"title":"Demande","fields":[{"label":"Nom complet","key":"' , ((server domains at: id) fields first at: #key) , '","type":"string","required":true},{"label":"Ville","type":"string"},{"label":"Téléphone","type":"string","required":true}]}').
	"Un champ rempli dans un dossier ne se supprime pas (EX-08-10) : il se désactive."
	server updateDomain: id with: (self json: '{"title":"Demande","fields":[{"label":"Nom complet","type":"string","required":true},{"label":"Ville","type":"string","active":false},{"label":"Téléphone","type":"string","required":true}]}').
	self assert: (server domains at: id) version equals: 4.
	self assert: (self labelsOf: 'd-1') equals: before.
	self assert: (self valueOf: 'Ville' in: 'd-1') equals: 'Antsirabe'.
	self assert: ((self versionsOf: 'd-1') at: #modelVersion) equals: 1.
	self assert: ((self versionsOf: 'd-1') at: #modelLatest) equals: 4.
	"EX-08-06 : un champ obligatoire ajouté demande la confirmation du
	brouillon ; il garde sa version jusque-là, puis y passe à sa demande."
	self assert: ((self versionsOf: 'b-1') at: #modelVersion) equals: 1.
	server dossier: 'b-1' do: [ server migrateDossier: 'b-1' ].
	self assert: (self labelsOf: 'b-1') equals: #( 'Nom complet' 'Téléphone' ).
	self assert: (self valueOf: 'Nom complet' in: 'b-1') equals: 'Rakoto'.
	self assert: ((self versionsOf: 'b-1') at: #modelVersion) equals: 4.
	self restart.
	self assert: (self labelsOf: 'd-1') equals: before.
	self assert: (self valueOf: 'Nom' in: 'd-1') equals: 'Rabe'.
	self assert: ((self versionsOf: 'd-1') at: #modelVersion) equals: 1.
	self assert: (self labelsOf: 'b-1') equals: #( 'Nom complet' 'Téléphone' )
]

{ #category : 'tests' }
AXPLModelVersionTest >> testSoumettreFigeLaVersionAffichee [
	"Un brouillon enregistré avec la version 1, puis affiché avec la
	version 2 : soumis, il garde la version 2 (celle qu'on a vue et
	vérifiée), et son historique le dit."
	| id history |
	id := self createDomain: '{"title":"Demande","fields":[{"label":"Nom","type":"string"}]}'.
	server createDossier: 'd-1' model: id.
	self write: 'Nom' value: '"Rabe"' in: 'd-1'.
	server dossier: 'd-1' do: [ server saveDossier: 'd-1' ].
	server updateDomain: id with: (self json: '{"title":"Demande","fields":[{"label":"Nom","type":"string"},{"label":"Ville","type":"string"}]}').
	self apply: 'soumettre' to: 'd-1'.
	server updateDomain: id with: (self json: '{"title":"Demande","fields":[{"label":"Nom","type":"string"}]}').
	self restart.
	self assert: (self labelsOf: 'd-1') equals: #( 'Nom' 'Ville' ).
	self assert: ((self versionsOf: 'd-1') at: #modelVersion) equals: 2.
	history := (self versionsOf: 'd-1') at: #history.
	self assert: (history anySatisfy: [ :each |
		(each at: #action) = 'version' and: [ (each at: #comment) beginsWith: 'Le dossier passe de la version 1 à la version 2 de son modèle.' ] ])
]

{ #category : 'tests' }
AXPLModelVersionTest >> testRetirerLaSoumissionPasseALaVersionActuelle [
	"Déverrouillé, le dossier suit de nouveau la version actuelle ; il y
	passe pour de bon (et c'est tracé) à son enregistrement."
	| id history |
	id := self createDomain: '{"title":"Demande","fields":[{"label":"Nom","type":"string"}]}'.
	server createDossier: 'd-1' model: id.
	self write: 'Nom' value: '"Rabe"' in: 'd-1'.
	server dossier: 'd-1' do: [ server saveDossier: 'd-1' ].
	self apply: 'soumettre' to: 'd-1'.
	server updateDomain: id with: (self json: '{"title":"Demande","fields":[{"label":"Nom","type":"string"},{"label":"Ville","type":"string"}]}').
	self assert: (self labelsOf: 'd-1') equals: #( 'Nom' ).
	self apply: 'retirer' to: 'd-1'.
	self assert: (self labelsOf: 'd-1') equals: #( 'Nom' 'Ville' ).
	self assert: (self valueOf: 'Nom' in: 'd-1') equals: 'Rabe'.
	self assert: ((self versionsOf: 'd-1') at: #modelVersion) equals: 2.
	server dossier: 'd-1' do: [ server saveDossier: 'd-1' ].
	history := (self versionsOf: 'd-1') at: #history.
	self assert: (history last at: #action) equals: 'version'.
	self assert: (history last at: #title) equals: 'Version 2 du modèle'
]

{ #category : 'tests' }
AXPLModelVersionTest >> testUnDocumentDAvantLesVersionsEstScelleAuChargement [
	"Un document et sa version gardée, écrits avant EX-08 (sans
	publication) : au premier chargement, la version gardée reçoit son
	empreinte et la description actuelle le numéro suivant."
	| directory definition legacy |
	directory := server domainsDirectory.
	directory ensureCreateDirectory.
	definition := Dictionary new
		at: #format put: 'AXPL-domaine';
		at: #version put: 1;
		at: #id put: 'ancien';
		at: #title put: 'Ancien';
		at: #fields put: { Dictionary new at: #label put: 'Nom'; at: #type put: 'string'; yourself };
		yourself.
	legacy := AXPLDomain fromDictionary: definition.
	(directory / 'ancien.ston') writeStreamDo: [ :stream |
		stream nextPutAll: (STON toStringPretty: (legacy asDictionary removeKey: #publication; yourself)) ].
	(directory / 'versions' / 'ancien') ensureCreateDirectory.
	(directory / 'versions' / 'ancien' / '1.ston') writeStreamDo: [ :stream |
		stream nextPutAll: (STON toStringPretty: (Dictionary new
			at: #number put: 1;
			at: #replacedAt put: '2026-01-01T10:00:00+03:00';
			at: #definition put: (legacy asDictionary removeKey: #publication; yourself);
			yourself)) ].
	self restart.
	self assert: (server domains at: 'ancien') version equals: 2.
	self assert: (((server versionsJsonOf: 'ancien') at: #versions) first at: #intact).
	self assert: (((server versionsJsonOf: 'ancien') at: #versions) first at: #publication) notNil.
	"Scellée une fois pour toutes : relue, elle reste intacte et numérotée 1."
	self restart.
	self assert: (server domains at: 'ancien') version equals: 2.
	self assert: (((server versionsJsonOf: 'ancien') at: #versions) first at: #number) equals: 1
]
