"
M09 — le circuit d'un dossier : ses statuts et les transitions de l'un à
l'autre, décrits en données (pas de bloc), pour qu'un éditeur puisse un
jour les modifier comme un domaine.

Le circuit par défaut (default) :

  Brouillon ──Soumettre──▶ Soumis ──Prendre en charge──▶ En validation ──Valider──▶ Validé ──Archiver──▶ Archivé
      ▲                      │  ╲                              │                    │
      │◀──Retirer────────────┘   ╲──Rejeter──▶ Rejeté ◀──Rejeter┘                    │
      │◀────────────────────────────Rouvrir (commentaire obligatoire)───────────────┘
  Rejeté ──Soumettre──▶ Soumis (après correction)
  Un dossier Soumis peut aussi être validé directement, sans « Prendre en charge ».

  EX-10-01 : Soumis ou En validation ──Demander une correction (motif
  obligatoire)──▶ En correction ──Renvoyer (par la personne qui l'a soumis,
  dossier complet)──▶ En validation, chez le même responsable. En
  correction, le dossier se modifie comme un brouillon.

Un dossier verrouillé (Soumis, En validation, Validé, Archivé) ne se
modifie plus : ni saisie, ni Ψ, ni Réinitialiser, ni suppression. Pour
changer un dossier validé, il faut le rouvrir, avec un commentaire qui
reste dans son historique : rien ne change en silence.

Chaque transition demande une permission d'AXPLRole (permission), parfois
un commentaire (comment : 'required' ou 'optional'), et parfois une règle
(rule, ou un tableau de règles) vérifiée par le serveur :
- 'complete'    : le dossier est enregistré, sans modification en cours,
                  et chaque champ respecte ses règles ;
- 'otherPerson' : pas la personne qui l'a soumis, même un administrateur ;
- 'submitter'   : seulement la personne qui l'a soumis (ou un administrateur).
"
Class {
	#name : 'AXPLWorkflow',
	#superclass : 'Object',
	#instVars : [
		'states',
		'transitions'
	],
	#category : 'AXPL-Core',
	#package : 'AXPL-Core'
}

{ #category : 'instance creation' }
AXPLWorkflow class >> default [
	^ self new
		setStates: {
			self state: 'brouillon' title: 'Brouillon' locked: false.
			self state: 'soumis' title: 'Soumis' locked: true.
			self state: 'en-validation' title: 'En validation' locked: true.
			self state: 'en-correction' title: 'En correction' locked: false.
			self state: 'valide' title: 'Validé' locked: true.
			self state: 'rejete' title: 'Rejeté' locked: false.
			self state: 'archive' title: 'Archivé' locked: true }
		transitions: {
			self transition: 'soumettre' title: 'Soumettre' from: #( 'brouillon' 'rejete' ) to: 'soumis'
				permission: 'modification' comment: 'optional' rule: 'complete'.
			self transition: 'retirer' title: 'Retirer la soumission' from: #( 'soumis' ) to: 'brouillon'
				permission: 'modification' comment: 'optional' rule: 'submitter'.
			self transition: 'prendre' title: 'Prendre en charge' from: #( 'soumis' ) to: 'en-validation'
				permission: 'validation' comment: 'optional' rule: 'otherPerson'.
			self transition: 'valider' title: 'Valider' from: #( 'soumis' 'en-validation' ) to: 'valide'
				permission: 'validation' comment: 'optional' rule: 'otherPerson'.
			self transition: 'rejeter' title: 'Rejeter' from: #( 'soumis' 'en-validation' ) to: 'rejete'
				permission: 'validation' comment: 'required' rule: 'otherPerson'.
			self transition: 'corriger' title: 'Demander une correction' from: #( 'soumis' 'en-validation' ) to: 'en-correction'
				permission: 'validation' comment: 'required' rule: 'otherPerson'.
			self transition: 'renvoyer' title: 'Renvoyer' from: #( 'en-correction' ) to: 'en-validation'
				permission: 'modification' comment: 'optional' rule: #( 'complete' 'submitter' ).
			self transition: 'archiver' title: 'Archiver' from: #( 'valide' ) to: 'archive'
				permission: 'validation' comment: 'optional' rule: nil.
			self transition: 'rouvrir' title: 'Rouvrir' from: #( 'valide' ) to: 'brouillon'
				permission: 'validation' comment: 'required' rule: nil }
]

{ #category : 'private' }
AXPLWorkflow class >> state: anId title: aTitle locked: aBoolean [
	^ Dictionary new
		at: #id put: anId;
		at: #title put: aTitle;
		at: #locked put: aBoolean;
		yourself
]

{ #category : 'private' }
AXPLWorkflow class >> transition: anId title: aTitle from: anArray to: aStateId permission: aPermission comment: aCommentRule rule: aRuleOrNil [
	^ Dictionary new
		at: #id put: anId;
		at: #title put: aTitle;
		at: #from put: anArray;
		at: #to put: aStateId;
		at: #permission put: aPermission;
		at: #comment put: aCommentRule;
		at: #rule put: aRuleOrNil;
		yourself
]

{ #category : 'converting' }
AXPLWorkflow >> asJson [
	^ Dictionary new
		at: #states put: states;
		at: #transitions put: transitions;
		yourself
]

{ #category : 'accessing' }
AXPLWorkflow >> initialState [
	^ 'brouillon'
]

{ #category : 'accessing' }
AXPLWorkflow >> rulesOf: aTransition [
	"Les règles d'une transition : aucune, une, ou un tableau."
	| rule |
	rule := aTransition at: #rule ifAbsent: [ nil ].
	rule ifNil: [ ^ #() ].
	^ rule isString ifTrue: [ { rule } ] ifFalse: [ rule asArray ]
]

{ #category : 'testing' }
AXPLWorkflow >> isLocked: aStateId [
	^ (self stateNamed: aStateId) at: #locked
]

{ #category : 'testing' }
AXPLWorkflow >> isKnownState: aStateId [
	^ states anySatisfy: [ :each | (each at: #id) = aStateId ]
]

{ #category : 'private' }
AXPLWorkflow >> setStates: aStateArray transitions: aTransitionArray [
	states := aStateArray.
	transitions := aTransitionArray
]

{ #category : 'accessing' }
AXPLWorkflow >> stateNamed: aStateId [
	"Un statut inconnu (fichier modifié à la main, circuit changé) est lu
	comme le statut initial : le dossier reste modifiable, rien ne bloque."
	^ states
		detect: [ :each | (each at: #id) = aStateId ]
		ifNone: [ states detect: [ :each | (each at: #id) = self initialState ] ]
]

{ #category : 'accessing' }
AXPLWorkflow >> states [
	^ states
]

{ #category : 'accessing' }
AXPLWorkflow >> titleOf: aStateId [
	^ (self stateNamed: aStateId) at: #title
]

{ #category : 'accessing' }
AXPLWorkflow >> transitionNamed: anId [
	^ transitions
		detect: [ :each | (each at: #id) = anId ]
		ifNone: [ Error signal: 'Action inconnue : ' , anId printString , '.' ]
]

{ #category : 'accessing' }
AXPLWorkflow >> transitions [
	^ transitions
]

{ #category : 'accessing' }
AXPLWorkflow >> transitionsFrom: aStateId [
	| state |
	state := (self stateNamed: aStateId) at: #id.
	^ transitions select: [ :each | (each at: #from) includes: state ]
]
