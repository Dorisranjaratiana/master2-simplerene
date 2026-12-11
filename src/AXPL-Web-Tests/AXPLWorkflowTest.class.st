"
M09 — le circuit des dossiers : AXPLWorkflow (statuts et transitions),
AXPLWorkflowStore (statut et historique de chaque dossier, permissions,
règles), et le serveur (un dossier soumis ou validé ne se modifie plus,
soumettre demande un dossier enregistré et valide).
"
Class {
	#name : 'AXPLWorkflowTest',
	#superclass : 'TestCase',
	#instVars : [
		'store',
		'now',
		'agent',
		'valideur',
		'admin',
		'lecteur'
	],
	#category : 'AXPL-Web-Tests',
	#package : 'AXPL-Web-Tests'
}

{ #category : 'helpers' }
AXPLWorkflowTest >> apply: anAction by: aUser [
	^ self apply: anAction by: aUser comment: nil
]

{ #category : 'helpers' }
AXPLWorkflowTest >> apply: anAction by: aUser comment: aComment [
	^ store apply: anAction to: 'facture-1' by: aUser comment: aComment complete: [ nil ]
]

{ #category : 'helpers' }
AXPLWorkflowTest >> errorOf: aBlock [
	^ aBlock on: Error do: [ :err | err messageText ]
]

{ #category : 'helpers' }
AXPLWorkflowTest >> serverWithSavedDossier [
	"Un serveur sans authentification, avec un dossier enregistré et valide."
	| server |
	server := AXPLWebServer new
		targetObject: ClientHopital new;
		dossiersDirectory: FileSystem memory / 'dossiers';
		authentication: false;
		yourself.
	server createDossier: 'dupont'.
	server dossier: 'dupont' change: [
		server writeField: (AXPLFakeWebRequest withJson: '{"label":"Nom","value":"Dupont"}') ].
	server dossier: 'dupont' do: [ server saveDossier: 'dupont' ].
	^ server
]

{ #category : 'running' }
AXPLWorkflowTest >> setUp [
	super setUp.
	now := DateAndTime year: 2026 month: 12 day: 6 hour: 9 minute: 0 second: 0.
	store := AXPLWorkflowStore on: FileSystem memory / 'statuts'.
	store clock: [ now ].
	agent := AXPLUser new login: 'rakoto'; name: 'Jean Rakoto'; role: 'agent'; yourself.
	valideur := AXPLUser new login: 'rabe'; name: 'Marie Rabe'; role: 'valideur'; yourself.
	admin := AXPLUser new login: 'admin'; name: 'Doris'; role: 'administrateur'; yourself.
	lecteur := AXPLUser new login: 'lecteur'; name: 'Lecteur'; role: 'lecteur'; yourself
]

{ #category : 'tests' }
AXPLWorkflowTest >> testLeCircuitParDefaut [
	| workflow |
	workflow := AXPLWorkflow default.
	self assert: workflow initialState equals: 'brouillon'.
	self assert: (workflow states collect: [ :each | each at: #id ]) asArray
		equals: #( 'brouillon' 'soumis' 'en-validation' 'valide' 'rejete' 'archive' ).
	self deny: (workflow isLocked: 'brouillon').
	self deny: (workflow isLocked: 'rejete').
	self assert: (workflow isLocked: 'soumis').
	self assert: (workflow isLocked: 'valide').
	self assert: (workflow isLocked: 'archive').
	self assert: ((workflow transitionsFrom: 'brouillon') collect: [ :each | each at: #id ]) asArray equals: #( 'soumettre' ).
	self assert: ((workflow transitionsFrom: 'archive') isEmpty).
	self assert: ((workflow transitionNamed: 'rejeter') at: #comment) equals: 'required'.
	self should: [ workflow transitionNamed: 'pirater' ] raise: Error.
	"Chaque transition mène à un statut connu, et chaque permission existe."
	workflow transitions do: [ :each |
		self assert: (workflow isKnownState: (each at: #to)).
		self assert: (AXPLRole permissions includes: (each at: #permission)) ]
]

{ #category : 'tests' }
AXPLWorkflowTest >> testDuBrouillonALArchive [
	| flow |
	self assert: (store flowOf: 'facture-1') status equals: 'brouillon'.
	self deny: (store isLocked: 'facture-1').
	self apply: 'soumettre' by: agent comment: '  Pour validation  '.
	self assert: (store isLocked: 'facture-1').
	now := now + 1 hour.
	self apply: 'prendre' by: valideur.
	self apply: 'valider' by: valideur.
	self apply: 'archiver' by: valideur.
	flow := store flowOf: 'facture-1'.
	self assert: flow status equals: 'archive'.
	self assert: flow submittedBy equals: 'rakoto'.
	self assert: flow responsible equals: 'rabe'.
	self assert: (flow history collect: [ :each | each at: #action ]) asArray
		equals: #( 'soumettre' 'prendre' 'valider' 'archiver' ).
	self assert: (flow history first at: #comment) equals: 'Pour validation'.
	self assert: (flow history first at: #by) equals: 'rakoto'.
	self assert: (flow history first at: #name) equals: 'Jean Rakoto'.
	self assert: (flow history first at: #from) equals: 'brouillon'.
	self assert: (flow history first at: #to) equals: 'soumis'.
	self assert: (flow history second at: #at) equals: (now printString).
	"Archivé : plus aucune action."
	self assert: (store actionsFor: 'facture-1' by: admin) isEmpty.
	self assert: ((self errorOf: [ self apply: 'rouvrir' by: admin comment: 'oups' ]) includesSubstring: 'ne s''y applique pas')
]

{ #category : 'tests' }
AXPLWorkflowTest >> testLesPermissionsEtLesRegles [
	| actions |
	"Un lecteur ne soumet pas ; un agent ne valide pas."
	self assert: (self errorOf: [ self apply: 'soumettre' by: lecteur ])
		equals: 'Votre rôle (Lecteur) ne permet pas de « Soumettre ».'.
	self apply: 'soumettre' by: agent.
	self assert: ((self errorOf: [ self apply: 'valider' by: agent ]) includesSubstring: 'Agent de saisie').
	"Les actions proposées suivent le rôle."
	self assert: ((store actionsFor: 'facture-1' by: agent) collect: [ :each | each at: #id ]) asArray equals: #( 'retirer' ).
	actions := store actionsFor: 'facture-1' by: valideur.
	self assert: (actions collect: [ :each | each at: #id ]) asArray equals: #( 'prendre' 'valider' 'rejeter' ).
	"Rejeter demande un commentaire."
	self assert: (self errorOf: [ self apply: 'rejeter' by: valideur ])
		equals: 'Un commentaire est obligatoire pour « Rejeter ».'.
	self apply: 'rejeter' by: valideur comment: 'Il manque le numéro NIF.'.
	self assert: (store flowOf: 'facture-1') status equals: 'rejete'.
	self deny: (store isLocked: 'facture-1').
	"Corrigé puis soumis à nouveau."
	self apply: 'soumettre' by: agent.
	self assert: (store flowOf: 'facture-1') status equals: 'soumis'
]

{ #category : 'tests' }
AXPLWorkflowTest >> testPersonneNeValideSonPropreDossier [
	| other actions |
	other := AXPLUser new login: 'autre'; role: 'agent'; yourself.
	valideur role: 'valideur'.
	"Un valideur qui soumet lui-même (il a aussi le droit de modifier)."
	self apply: 'soumettre' by: valideur.
	self assert: (self errorOf: [ self apply: 'valider' by: valideur ])
		equals: 'Vous avez soumis ce dossier : une autre personne doit le valider ou le rejeter.'.
	actions := store actionsFor: 'facture-1' by: valideur.
	self deny: ((actions detect: [ :each | (each at: #id) = 'valider' ]) at: #allowed).
	"Seule la personne qui a soumis retire la soumission."
	self assert: (self errorOf: [ self apply: 'retirer' by: other ])
		equals: 'Seule la personne qui a soumis ce dossier peut retirer la soumission.'.
	"Un administrateur valide le dossier soumis par une autre personne."
	self apply: 'valider' by: admin.
	self assert: (store flowOf: 'facture-1') status equals: 'valide'
]

{ #category : 'tests' }
AXPLWorkflowTest >> testUnAdministrateurNeValidePasNonPlusSonPropreDossier [
	"Séparation des tâches (AC-03) : aucune exception pour l'administrateur."
	| actions |
	self apply: 'soumettre' by: admin.
	#( 'prendre' 'valider' ) do: [ :action |
		self assert: (self errorOf: [ self apply: action by: admin ])
			equals: 'Vous avez soumis ce dossier : une autre personne doit le valider ou le rejeter.' ].
	self assert: (self errorOf: [ self apply: 'rejeter' by: admin comment: 'Erreur.' ])
		equals: 'Vous avez soumis ce dossier : une autre personne doit le valider ou le rejeter.'.
	actions := store actionsFor: 'facture-1' by: admin.
	self deny: ((actions detect: [ :each | (each at: #id) = 'valider' ]) at: #allowed).
	self assert: (store flowOf: 'facture-1') status equals: 'soumis'.
	"Une autre personne valide."
	self apply: 'valider' by: valideur.
	self assert: (store flowOf: 'facture-1') status equals: 'valide'
]

{ #category : 'tests' }
AXPLWorkflowTest >> testUnAdministrateurRetireLaSoumissionDUnAutre [
	self apply: 'soumettre' by: agent.
	self apply: 'retirer' by: admin.
	self assert: (store flowOf: 'facture-1') status equals: 'brouillon'
]

{ #category : 'tests' }
AXPLWorkflowTest >> testRouvrirUnDossierValideLaisseUneTrace [
	| flow |
	self apply: 'soumettre' by: agent.
	self apply: 'valider' by: valideur.
	self assert: (store lockMessageFor: 'facture-1')
		equals: 'Ce dossier est « Validé » : il ne se modifie plus. Pour le changer : « Rouvrir ».'.
	self assert: (self errorOf: [ self apply: 'rouvrir' by: valideur comment: '   ' ])
		equals: 'Un commentaire est obligatoire pour « Rouvrir ».'.
	self apply: 'rouvrir' by: valideur comment: 'Erreur sur le montant.'.
	flow := store flowOf: 'facture-1'.
	self assert: flow status equals: 'brouillon'.
	self assert: flow submittedBy isNil.
	self assert: (flow history last at: #comment) equals: 'Erreur sur le montant.'.
	self assert: (store lockMessageFor: 'facture-1') isNil
]

{ #category : 'tests' }
AXPLWorkflowTest >> testLeStatutEstEnregistreEtRelu [
	| again |
	self apply: 'soumettre' by: agent comment: 'Voir la pièce jointe'.
	store comment: 'Une question sur la date' on: 'facture-1' by: valideur.
	self should: [ store comment: '  ' on: 'facture-1' by: valideur ] raise: Error.
	self should: [ store comment: 'non' on: 'facture-1' by: lecteur ] raise: Error.
	self should: [ store comment: (String new: 2001 withAll: $a) on: 'facture-1' by: valideur ] raise: Error.
	again := AXPLWorkflowStore on: (store fileFor: 'facture-1') parent.
	self assert: (again flowOf: 'facture-1') status equals: 'soumis'.
	self assert: (again flowOf: 'facture-1') submittedBy equals: 'rakoto'.
	self assert: ((again flowOf: 'facture-1') history collect: [ :each | each at: #action ]) asArray
		equals: #( 'soumettre' 'commentaire' ).
	self assert: ((again flowOf: 'facture-1') history last at: #from) equals: 'soumis'.
	"Oublié : il repart en Brouillon, sans historique."
	again forget: 'facture-1'.
	self deny: (again fileFor: 'facture-1') exists.
	self assert: (again flowOf: 'facture-1') status equals: 'brouillon'.
	self assert: (again flowOf: 'facture-1') history isEmpty
]

{ #category : 'tests' }
AXPLWorkflowTest >> testUnFichierDeStatutIlliblePasseEnBrouillon [
	| file |
	file := store fileFor: 'abime'.
	file parent ensureCreateDirectory.
	file writeStreamDo: [ :stream | stream nextPutAll: '{#status:''pirate''}' ].
	self assert: (store flowOf: 'abime') status equals: 'brouillon'.
	file := store fileFor: 'casse'.
	file writeStreamDo: [ :stream | stream nextPutAll: '{{{ pas du STON' ].
	self assert: (store flowOf: 'casse') status equals: 'brouillon'
]

{ #category : 'tests - serveur' }
AXPLWorkflowTest >> testSoumettreDemandeUnDossierEnregistreEtValide [
	| server result |
	server := AXPLWebServer new
		targetObject: ClientHopital new;
		dossiersDirectory: FileSystem memory / 'dossiers';
		authentication: false;
		yourself.
	server createDossier: 'dupont'.
	result := server safely: [ server dossier: 'dupont' do: [
		server applyWorkflow: (Dictionary new at: #action put: 'soumettre'; yourself) to: 'dupont' ] ].
	self assert: (result at: #error) equals: 'Enregistrez le dossier avant de le soumettre.'.
	server dossier: 'dupont' change: [
		server writeField: (AXPLFakeWebRequest withJson: '{"label":"Nom","value":"Dupont"}') ].
	server dossier: 'dupont' do: [ server saveDossier: 'dupont' ].
	server dossier: 'dupont' change: [
		server writeField: (AXPLFakeWebRequest withJson: '{"label":"Nom","value":"Durand"}') ].
	result := server safely: [ server dossier: 'dupont' do: [
		server applyWorkflow: (Dictionary new at: #action put: 'soumettre'; yourself) to: 'dupont' ] ].
	self assert: (result at: #error) equals: 'Enregistrez vos modifications avant de soumettre le dossier.'.
	server dossier: 'dupont' do: [ server saveDossier: 'dupont' ].
	result := server safely: [ server dossier: 'dupont' do: [
		server applyWorkflow: (Dictionary new at: #action put: 'soumettre'; yourself) to: 'dupont' ] ].
	self assert: (result at: #status) equals: 'soumis'.
	self assert: ((result at: #dossier) at: #statusTitle) equals: 'Soumis'.
	self assert: ((server dossiersJson first) at: #status) equals: 'soumis'
]

{ #category : 'tests - serveur' }
AXPLWorkflowTest >> testUnDossierSoumisNeSeModifiePlus [
	| server refused copy |
	server := self serverWithSavedDossier.
	server dossier: 'dupont' do: [
		server applyWorkflow: (Dictionary new at: #action put: 'soumettre'; yourself) to: 'dupont' ].
	"Ni saisie, ni Ψ, ni Réinitialiser, ni Enregistrer, ni suppression : 409."
	refused := server dossier: 'dupont' change: [
		server writeField: (AXPLFakeWebRequest withJson: '{"label":"Nom","value":"Pirate"}') ].
	self assert: refused code equals: 409.
	self assert: ((NeoJSONReader fromString: refused contents) at: 'error')
		equals: 'Ce dossier est « Soumis » : il ne se modifie plus. Pour le changer : « Retirer la soumission ».'.
	self assert: (server dossier: 'dupont' change: [ server reset ]) code equals: 409.
	self assert: (server dossier: 'dupont' change: [
		server psiCreateField: (AXPLFakeWebRequest withJson: '{"label":"Note","type":"string","level":"simple"}') ]) code equals: 409.
	self assert: (server dossier: 'dupont' do: [ server saveDossier: 'dupont' ]) code equals: 409.
	self assert: (server deleteDossier: 'dupont') code equals: 409.
	self assert: (server dossierNamed: 'dupont') targetObject nom equals: 'Dupont'.
	self assert: (server dossiersDirectory / 'dupont.ston') exists.
	"Enregistrer sous : une copie, en Brouillon."
	copy := server dossier: 'dupont' do: [ server saveDossier: 'dupont' as: 'dupont-copie' ].
	self assert: (copy at: #saved).
	self assert: ((server dossierInfo: 'dupont-copie') at: #status) equals: 'brouillon'.
	"Retirée : le dossier se modifie de nouveau."
	server dossier: 'dupont' do: [
		server applyWorkflow: (Dictionary new at: #action put: 'retirer'; yourself) to: 'dupont' ].
	server dossier: 'dupont' change: [
		server writeField: (AXPLFakeWebRequest withJson: '{"label":"Nom","value":"Durand"}') ].
	self assert: (server dossierNamed: 'dupont') targetObject nom equals: 'Durand'
]

{ #category : 'tests - serveur' }
AXPLWorkflowTest >> testUnNouveauDossierDuMemeNomRepartEnBrouillon [
	| server |
	server := self serverWithSavedDossier.
	server dossier: 'dupont' do: [
		server applyWorkflow: (Dictionary new at: #action put: 'soumettre'; yourself) to: 'dupont' ].
	server dossier: 'dupont' do: [
		server applyWorkflow: (Dictionary new at: #action put: 'retirer'; yourself) to: 'dupont' ].
	self assert: ((server deleteDossier: 'dupont') at: #ok).
	self deny: (server dossiersDirectory / 'statuts' / 'dupont.ston') exists.
	server createDossier: 'dupont'.
	self assert: ((server workflowJsonOf: 'dupont') at: #history) isEmpty
]

{ #category : 'tests - serveur' }
AXPLWorkflowTest >> testLesRoutesDuCircuit [
	| server json |
	server := self serverWithSavedDossier.
	self assert: (server requiredPermissionFor: (ZnRequest post: 'http://127.0.0.1/api/dossiers/dupont/workflow')) equals: 'lecture'.
	self assert: (server requiredPermissionFor: (ZnRequest post: 'http://127.0.0.1/api/dossiers/dupont/comments')) equals: 'lecture'.
	json := server dossier: 'dupont' do: [ server workflowJsonOf: 'dupont' ].
	self assert: (json at: #status) equals: 'brouillon'.
	self assert: (json at: #statusTitle) equals: 'Brouillon'.
	self deny: (json at: #locked).
	self assert: ((json at: #actions) collect: [ :each | each at: #id ]) asArray equals: #( 'soumettre' ).
	json := server dossier: 'dupont' do: [
		server comment: (Dictionary new at: #text put: 'Bonjour'; yourself) on: 'dupont' ].
	self assert: ((json at: #history) first at: #comment) equals: 'Bonjour'.
	"Le JSON du circuit passe par NeoJSON."
	self assert: ((NeoJSONReader fromString: (NeoJSONWriter toString: json)) at: 'status') equals: 'brouillon'
]
