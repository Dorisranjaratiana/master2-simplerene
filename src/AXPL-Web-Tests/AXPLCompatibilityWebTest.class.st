"
EX-08-10 et EX-08-06 côté serveur : la matrice de compatibilité décide
avant toute publication (refus, justification) et, dossier par dossier,
qui passe seul à la nouvelle version, qui attend la confirmation de son
auteur, et qui garde sa version (soumis ou clos).
"
Class {
	#name : 'AXPLCompatibilityWebTest',
	#superclass : 'TestCase',
	#instVars : [
		'server',
		'agent',
		'valideur'
	],
	#category : 'AXPL-Web-Tests',
	#package : 'AXPL-Web-Tests'
}

{ #category : 'helpers' }
AXPLCompatibilityWebTest >> createDomain: aJsonString [
	^ (server createDomain: (self json: aJsonString)) at: #id
]

{ #category : 'helpers' }
AXPLCompatibilityWebTest >> dossier: anId with: aName model: aModel [
	server createDossier: anId model: aModel.
	self write: 'Nom' value: '"' , aName , '"' in: anId.
	self assert: ((server dossier: anId do: [ server saveDossier: anId ]) at: #saved)
]

{ #category : 'helpers' }
AXPLCompatibilityWebTest >> flow: anAction on: anId by: aUser [
	server workflows apply: anAction to: anId by: aUser comment: 'Motif' complete: [ nil ]
]

{ #category : 'helpers' }
AXPLCompatibilityWebTest >> json: aString [
	^ server jsonBodyOf: (AXPLFakeWebRequest withJson: aString)
]

{ #category : 'helpers' }
AXPLCompatibilityWebTest >> labelsOf: anId [
	^ (((server dossier: anId do: [ server formJsonFor: #expert ]) at: #fields) collect: [ :each | each at: #label ]) asArray
]

{ #category : 'helpers' }
AXPLCompatibilityWebTest >> versionOf: anId [
	^ (server dossier: anId do: [ server workflowJsonOf: anId ]) at: #modelVersion
]

{ #category : 'helpers' }
AXPLCompatibilityWebTest >> write: aLabel value: aJsonValue in: anId [
	^ server dossier: anId change: [
		server writeField: (AXPLFakeWebRequest withJson: '{"label":"' , aLabel , '","value":' , aJsonValue , '}') ]
]

{ #category : 'running' }
AXPLCompatibilityWebTest >> setUp [
	super setUp.
	server := AXPLWebServer new
		targetObject: ClientHopital new;
		dossiersDirectory: FileSystem memory / 'axpl' / 'dossiers';
		authentication: false;
		yourself.
	agent := AXPLUser new login: 'rakoto'; name: 'Jean Rakoto'; role: 'agent'; yourself.
	valideur := AXPLUser new login: 'rabe'; name: 'Marie Rabe'; role: 'valideur'; yourself
]

{ #category : 'tests' }
AXPLCompatibilityWebTest >> testSupprimerUnChampRempliEstRefuse [
	"RP : la publication est refusée avec son explication, et rien ne
	change (ni la description, ni ses versions)."
	| id refusal |
	id := self createDomain: '{"title":"Fiche","fields":[{"label":"Nom","type":"string"},{"label":"Ville","type":"string"}]}'.
	self dossier: 'f-1' with: 'Rabe' model: id.
	self write: 'Ville' value: '"Antsirabe"' in: 'f-1'.
	server dossier: 'f-1' do: [ server saveDossier: 'f-1' ].
	refusal := server updateDomain: id with: (self json: '{"title":"Fiche","fields":[{"label":"Nom","type":"string"}]}').
	self assert: refusal code equals: 409.
	self assert: (refusal entity contents includesSubstring: 'Publication refusée par la matrice de compatibilité').
	self assert: (refusal entity contents includesSubstring: 'Ville').
	self assert: (server domains at: id) version equals: 1.
	self assert: ((server versionsJsonOf: id) at: #versions) isEmpty.
	"Désactivé, il est accepté : sa valeur reste dans le dossier."
	self assert: ((server updateDomain: id with: (self json: '{"title":"Fiche","fields":[{"label":"Nom","type":"string"},{"label":"Ville","type":"string","active":false}]}')) at: #ok).
	self assert: (server domains at: id) version equals: 2.
	"Un type changé sans conversion, alors que des dossiers ont une valeur : refusé aussi."
	self assert: (server updateDomain: id with: (self json: '{"title":"Fiche","fields":[{"label":"Nom","type":"date"},{"label":"Ville","type":"string","active":false}]}')) code equals: 409
]

{ #category : 'tests' }
AXPLCompatibilityWebTest >> testUneModificationARisqueDemandeUneJustification [
	| id refusal |
	id := self createDomain: '{"title":"Fiche","fields":[{"label":"Nom","type":"string"},{"label":"Ville","type":"string"}]}'.
	refusal := server updateDomain: id with: (self json: '{"title":"Fiche","fields":[{"label":"Nom","type":"string"},{"label":"Ville","type":"string","required":true}]}').
	self assert: refusal code equals: 422.
	self assert: (refusal entity contents includesSubstring: 'Une justification est obligatoire').
	self assert: (server domains at: id) version equals: 1.
	self assert: ((server updateDomain: id with: (self json: '{"title":"Fiche","note":"Exigé par le service.","fields":[{"label":"Nom","type":"string"},{"label":"Ville","type":"string","required":true}]}')) at: #ok).
	self assert: ((server domains at: id) publication at: #note) equals: 'Exigé par le service.'
]

{ #category : 'tests' }
AXPLCompatibilityWebTest >> testLAnalyseDImpactNePublieRien [
	| id check |
	id := self createDomain: '{"title":"Fiche","fields":[{"label":"Nom","type":"string"},{"label":"Ville","type":"string"}]}'.
	self dossier: 'rempli' with: 'Rabe' model: id.
	self write: 'Ville' value: '"Antsirabe"' in: 'rempli'.
	server dossier: 'rempli' do: [ server saveDossier: 'rempli' ].
	self dossier: 'vide' with: 'Rakoto' model: id.
	self dossier: 'soumis' with: 'Rasoa' model: id.
	self flow: 'soumettre' on: 'soumis' by: agent.
	check := server checkDomain: id with: (self json: '{"title":"Fiche","fields":[{"label":"Nom","type":"string"},{"label":"Ville","type":"string","required":true},{"label":"Pays","type":"string"}]}').
	self assert: (check at: #result) equals: 'MC'.
	self deny: (check at: #refused).
	self assert: (check at: #justification).
	self assert: ((check at: #changes) collect: [ :each | each at: #row ]) asArray equals: #( 'rendre-obligatoire' 'ajout-facultatif' ).
	self assert: ((check at: #impact) at: #automatic) equals: 1.
	self assert: ((check at: #impact) at: #confirm) equals: 1.
	self assert: ((check at: #impact) at: #kept) equals: 1.
	self assert: (server domains at: id) version equals: 1.
	check := server checkDomain: id with: (self json: '{"title":"Fiche","fields":[{"label":"Nom","type":"string"}]}').
	self assert: (check at: #result) equals: 'RP'.
	self assert: (check at: #refused).
	self assert: (server checkDomain: 'inconnu' with: Dictionary new) code equals: 404.
	self assert: (server requiredPermissionFor: (ZnRequest post: 'http://127.0.0.1/api/domains/x/check')) equals: 'publication'.
	self assert: (server requiredPermissionFor: (ZnRequest post: 'http://127.0.0.1/api/dossiers/x/migrate')) equals: 'modification'.
	self assert: (server requiredPermissionFor: (ZnRequest get: 'http://127.0.0.1/api/compatibility')) equals: 'lecture'
]

{ #category : 'tests' }
AXPLCompatibilityWebTest >> testLaRegleParEtatDeDossier [
	"EX-08-06 (critère : règle vérifiée par état de dossier). Une
	modification compatible : les brouillons et les dossiers rejetés y
	passent seuls ; une modification qui demande confirmation : ils
	attendent leur auteur ; soumis, en validation, validé ou archivé :
	jamais migrés."
	| id states upgrade |
	id := self createDomain: '{"title":"Fiche","fields":[{"label":"Nom","type":"string"},{"label":"Ville","type":"string"}]}'.
	states := #( 'brouillon' 'rejete' 'soumis' 'en-validation' 'valide' 'archive' ).
	states do: [ :each | self dossier: each with: 'Rabe' model: id ].
	#( 'rejete' 'soumis' 'en-validation' 'valide' 'archive' ) do: [ :each | self flow: 'soumettre' on: each by: agent ].
	#( 'rejete' 'en-validation' 'valide' 'archive' ) do: [ :each | self flow: 'prendre' on: each by: valideur ].
	self flow: 'rejeter' on: 'rejete' by: valideur.
	#( 'valide' 'archive' ) do: [ :each | self flow: 'valider' on: each by: valideur ].
	self flow: 'archiver' on: 'archive' by: valideur.
	states do: [ :each | self assert: (server workflows flowOf: each) status equals: each ].
	"MA : un champ facultatif ajouté."
	server updateDomain: id with: (self json: '{"title":"Fiche","fields":[{"label":"Nom","type":"string"},{"label":"Ville","type":"string"},{"label":"Pays","type":"string"}]}').
	self assert: (states collect: [ :each | self versionOf: each ]) equals: #( 2 2 1 1 1 1 ).
	"Relu après un redémarrage : la même règle."
	server := AXPLWebServer new
		targetObject: ClientHopital new;
		dossiersDirectory: server dossiersDirectory;
		authentication: false;
		yourself.
	self assert: (states collect: [ :each | self versionOf: each ]) equals: #( 2 2 1 1 1 1 ).
	"MC : « Ville », vide partout, devient obligatoire."
	server updateDomain: id with: (self json: '{"title":"Fiche","note":"Exigé.","fields":[{"label":"Nom","type":"string"},{"label":"Ville","type":"string","required":true},{"label":"Pays","type":"string"}]}').
	self assert: (states collect: [ :each | self versionOf: each ]) equals: #( 2 2 1 1 1 1 ).
	upgrade := server dossier: 'brouillon' do: [ server upgradeJson ].
	self assert: (upgrade at: #from) equals: 2.
	self assert: (upgrade at: #to) equals: 3.
	self assert: (((upgrade at: #changes) select: [ :each | each at: #confirm ]) collect: [ :each | each at: #row ]) asArray equals: #( 'rendre-obligatoire' ).
	"À la demande de son auteur, le brouillon y passe ; un dossier soumis, jamais."
	self assert: ((server dossier: 'brouillon' do: [ server migrateDossier: 'brouillon' ]) at: #modelVersion) equals: 3.
	self assert: (self versionOf: 'brouillon') equals: 3.
	self assert: (server dossier: 'brouillon' do: [ server upgradeJson ]) isNil.
	self assert: (server dossier: 'soumis' do: [ server migrateDossier: 'soumis' ]) code equals: 409.
	self assert: (self versionOf: 'soumis') equals: 1.
	"Migré et réécrit : il le reste après un redémarrage. Le dossier
	rejeté, passé seul à la version 2 sans être réenregistré, repart de
	la version de son fichier : la version 3 attend aussi sa confirmation."
	server := AXPLWebServer new
		targetObject: ClientHopital new;
		dossiersDirectory: server dossiersDirectory;
		authentication: false;
		yourself.
	self assert: (states collect: [ :each | self versionOf: each ]) equals: #( 3 1 1 1 1 1 )
]
