"
M09 — le statut et l'historique de chaque dossier (AXPLDossierFlow),
selon un circuit (AXPLWorkflow, par défaut AXPLWorkflow default).

Un fichier par dossier, <répertoire>/<id>.ston, à côté du fichier du
dossier mais séparé de lui : passer d'un statut à l'autre n'enregistre pas
la saisie en cours, et le fichier du dossier garde le format que lit aussi
la fenêtre Pharo. Un dossier sans fichier de statut est un Brouillon.

apply:to:by:comment:complete: vérifie tout ce qui ne dépend que du
circuit et de la personne : statut de départ, permission du rôle,
commentaire obligatoire, règle 'otherPerson' ou 'submitter'. La règle
'complete' (le dossier est enregistré et valide) dépend du dossier : le
serveur la passe en bloc (nil si tout va bien, sinon le message).

Sans personne (by: nil : serveur sans authentification, tests), seules
les règles du circuit s'appliquent.
"
Class {
	#name : 'AXPLWorkflowStore',
	#superclass : 'Object',
	#instVars : [
		'directory',
		'flows',
		'workflow',
		'clock'
	],
	#category : 'AXPL-Web',
	#package : 'AXPL-Web'
}

{ #category : 'instance creation' }
AXPLWorkflowStore class >> on: aDirectory [
	^ self new setDirectory: aDirectory
]

{ #category : 'settings' }
AXPLWorkflowStore class >> maximumCommentSize [
	^ 2000
]

{ #category : 'json' }
AXPLWorkflowStore >> actionsFor: anId by: anAXPLUserOrNil [
	"Les transitions possibles depuis le statut du dossier que le rôle de
	cette personne permet ; allowed est faux, avec la raison, quand une
	règle l'en empêche (la règle 'complete' est vérifiée au moment même).
	« Retirer la soumission » n'est proposé qu'à qui a soumis."
	| flow |
	flow := self flowOf: anId.
	^ ((self workflow transitionsFrom: flow status)
		select: [ :each |
			(anAXPLUserOrNil isNil or: [ anAXPLUserOrNil can: (each at: #permission) ])
				and: [ "Retirer la soumission : seulement pour qui l'a faite."
					(each at: #rule) ~= 'submitter' or: [ (self ruleProblemOf: each flow: flow by: anAXPLUserOrNil) isNil ] ] ])
		collect: [ :each |
			| reason |
			reason := self ruleProblemOf: each flow: flow by: anAXPLUserOrNil.
			Dictionary new
				at: #id put: (each at: #id);
				at: #title put: (each at: #title);
				at: #to put: (each at: #to);
				at: #toTitle put: (self workflow titleOf: (each at: #to));
				at: #comment put: (each at: #comment);
				at: #allowed put: reason isNil;
				at: #reason put: reason;
				yourself ]
]

{ #category : 'transitions' }
AXPLWorkflowStore >> apply: anActionId to: anId by: anAXPLUserOrNil comment: aCommentOrNil complete: aProblemBlock [
	"Fait passer le dossier au statut suivant, ou signale pourquoi c'est
	impossible (Error, message en français). Rend son AXPLDossierFlow."
	| flow transition comment from problem |
	flow := self flowOf: anId.
	transition := self workflow transitionNamed: anActionId asString.
	from := (self workflow stateNamed: flow status) at: #id.
	((transition at: #from) includes: from) ifFalse: [
		Error signal: 'Ce dossier est « ' , (self workflow titleOf: from) , ' » : « '
			, (transition at: #title) , ' » ne s''y applique pas.' ].
	(anAXPLUserOrNil notNil and: [ (anAXPLUserOrNil can: (transition at: #permission)) not ]) ifTrue: [
		Error signal: 'Votre rôle (' , (AXPLRole titleOf: anAXPLUserOrNil role) , ') ne permet pas de « '
			, (transition at: #title) , ' ».' ].
	(self ruleProblemOf: transition flow: flow by: anAXPLUserOrNil) ifNotNil: [ :message | Error signal: message ].
	comment := self checkedComment: aCommentOrNil.
	((transition at: #comment) = 'required' and: [ comment isNil ]) ifTrue: [
		Error signal: 'Un commentaire est obligatoire pour « ' , (transition at: #title) , ' ».' ].
	(transition at: #rule) = 'complete' ifTrue: [
		problem := aProblemBlock value.
		problem ifNotNil: [ Error signal: problem ] ].
	flow status: (transition at: #to).
	(transition at: #id) = 'soumettre' ifTrue: [
		flow submittedBy: (anAXPLUserOrNil ifNotNil: [ :user | user login ]).
		flow responsible: nil ].
	(transition at: #id) = 'prendre' ifTrue: [
		flow responsible: (anAXPLUserOrNil ifNotNil: [ :user | user login ]) ].
	(transition at: #to) = self workflow initialState ifTrue: [
		flow submittedBy: nil.
		flow responsible: nil ].
	flow record: (self eventBy: anAXPLUserOrNil
		action: (transition at: #id)
		title: (transition at: #title)
		from: from
		to: (transition at: #to)
		comment: comment).
	self save: flow of: anId.
	^ flow
]

{ #category : 'private' }
AXPLWorkflowStore >> checkedComment: aStringOrNil [
	"nil pour un commentaire vide ; refusé au-delà de 2000 caractères."
	| text |
	aStringOrNil isString ifFalse: [ ^ nil ].
	text := aStringOrNil trimBoth.
	text isEmpty ifTrue: [ ^ nil ].
	text size > self class maximumCommentSize ifTrue: [
		Error signal: 'Commentaire trop long (' , self class maximumCommentSize printString , ' caractères au plus).' ].
	^ text
]

{ #category : 'accessing' }
AXPLWorkflowStore >> clock: aBlock [
	"Pour les tests : l'heure de chaque événement."
	clock := aBlock
]

{ #category : 'transitions' }
AXPLWorkflowStore >> comment: aString on: anId by: anAXPLUserOrNil [
	"Un commentaire sans changer de statut (une question, une précision) :
	pour qui peut modifier ou valider les dossiers."
	| flow comment status |
	(anAXPLUserOrNil notNil and: [
		((anAXPLUserOrNil can: 'modification') or: [ anAXPLUserOrNil can: 'validation' ]) not ]) ifTrue: [
			Error signal: 'Votre rôle (' , (AXPLRole titleOf: anAXPLUserOrNil role) , ') ne permet pas de commenter les dossiers.' ].
	comment := self checkedComment: aString.
	comment ifNil: [ Error signal: 'Le commentaire est vide.' ].
	flow := self flowOf: anId.
	status := (self workflow stateNamed: flow status) at: #id.
	flow record: (self eventBy: anAXPLUserOrNil action: 'commentaire' title: 'Commentaire' from: status to: status comment: comment).
	self save: flow of: anId.
	^ flow
]

{ #category : 'transitions' }
AXPLWorkflowStore >> note: anActionId title: aTitle comment: aComment on: anId by: anAXPLUserOrNil [
	"Un événement de l'historique sans changement de statut (EX-08-03 :
	le dossier passe à une autre version de son modèle)."
	| flow status |
	flow := self flowOf: anId.
	status := (self workflow stateNamed: flow status) at: #id.
	flow record: (self eventBy: anAXPLUserOrNil action: anActionId title: aTitle from: status to: status comment: aComment).
	self save: flow of: anId.
	^ flow
]

{ #category : 'private' }
AXPLWorkflowStore >> eventBy: anAXPLUserOrNil action: anActionId title: aTitle from: aFromState to: aToState comment: aCommentOrNil [
	^ Dictionary new
		at: #at put: self now printString;
		at: #by put: (anAXPLUserOrNil ifNotNil: [ :user | user login ]);
		at: #name put: (anAXPLUserOrNil ifNotNil: [ :user | user name ]);
		at: #action put: anActionId;
		at: #title put: aTitle;
		at: #from put: aFromState;
		at: #to put: aToState;
		at: #comment put: aCommentOrNil;
		yourself
]

{ #category : 'accessing' }
AXPLWorkflowStore >> fileFor: anId [
	^ directory / (anId , '.ston')
]

{ #category : 'accessing' }
AXPLWorkflowStore >> flowOf: anId [
	"Le statut du dossier, relu de son fichier la première fois ; un
	dossier sans fichier de statut est au statut initial."
	^ flows at: anId ifAbsentPut: [
		| file flow |
		file := self fileFor: anId.
		flow := file exists
			ifTrue: [ [ AXPLDossierFlow fromStorage: (STON fromString: file contents) ] on: Error do: [ nil ] ]
			ifFalse: [ nil ].
		flow ifNil: [ flow := AXPLDossierFlow status: self workflow initialState ].
		(self workflow isKnownState: flow status) ifFalse: [ flow status: self workflow initialState ].
		flow ]
]

{ #category : 'accessing' }
AXPLWorkflowStore >> forget: anId [
	"Le dossier est supprimé, ou un nouveau dossier prend ce nom : il
	repart de zéro (pas l'historique d'un autre)."
	flows removeKey: anId ifAbsent: [ ].
	(self fileFor: anId) ensureDelete
]

{ #category : 'testing' }
AXPLWorkflowStore >> isLocked: anId [
	^ self workflow isLocked: (self flowOf: anId) status
]

{ #category : 'json' }
AXPLWorkflowStore >> jsonFor: anId by: anAXPLUserOrNil [
	| flow |
	flow := self flowOf: anId.
	^ Dictionary new
		at: #status put: flow status;
		at: #statusTitle put: (self workflow titleOf: flow status);
		at: #locked put: (self workflow isLocked: flow status);
		at: #submittedBy put: flow submittedBy;
		at: #responsible put: flow responsible;
		at: #history put: flow history asArray;
		at: #actions put: (self actionsFor: anId by: anAXPLUserOrNil) asArray;
		at: #canComment put: (anAXPLUserOrNil isNil
			or: [ (anAXPLUserOrNil can: 'modification') or: [ anAXPLUserOrNil can: 'validation' ] ]);
		yourself
]

{ #category : 'accessing' }
AXPLWorkflowStore >> lockMessageFor: anId [
	"nil si le dossier se modifie, sinon pourquoi pas."
	| flow |
	(self isLocked: anId) ifFalse: [ ^ nil ].
	flow := self flowOf: anId.
	^ 'Ce dossier est « ' , (self workflow titleOf: flow status)
		, ' » : il ne se modifie plus.'
		, ((self workflow transitionsFrom: flow status)
			detect: [ :each | (each at: #to) = self workflow initialState ]
			ifFound: [ :each | ' Pour le changer : « ' , (each at: #title) , ' ».' ]
			ifNone: [ '' ])
]

{ #category : 'accessing' }
AXPLWorkflowStore >> now [
	^ clock ifNil: [ DateAndTime now ] ifNotNil: [ clock value ]
]

{ #category : 'private' }
AXPLWorkflowStore >> ruleProblemOf: aTransition flow: aFlow by: anAXPLUserOrNil [
	"Les règles qui dépendent de la personne. Séparation des tâches (AC-03) :
	personne, administrateur compris, ne prend en charge, ne valide ni ne
	rejette un dossier qu'il a soumis. Un administrateur peut en revanche
	retirer la soumission d'un autre."
	| rule |
	rule := aTransition at: #rule.
	anAXPLUserOrNil isNil ifTrue: [ ^ nil ].
	(rule = 'otherPerson' and: [ aFlow submittedBy = anAXPLUserOrNil login ]) ifTrue: [
		^ 'Vous avez soumis ce dossier : une autre personne doit le valider ou le rejeter.' ].
	anAXPLUserOrNil isAdministrator ifTrue: [ ^ nil ].
	(rule = 'submitter' and: [ aFlow submittedBy notNil and: [ aFlow submittedBy ~= anAXPLUserOrNil login ] ]) ifTrue: [
		^ 'Seule la personne qui a soumis ce dossier peut retirer la soumission.' ].
	^ nil
]

{ #category : 'private' }
AXPLWorkflowStore >> save: aFlow of: anId [
	"Écrit dans un fichier voisin, puis le met à la place."
	| file temporary |
	directory ensureCreateDirectory.
	file := self fileFor: anId.
	temporary := directory / (anId , '.ston.tmp').
	temporary ensureDelete.
	temporary writeStreamDo: [ :stream | stream nextPutAll: (STON toStringPretty: aFlow asStorage) ].
	file ensureDelete.
	temporary renameTo: file basename
]

{ #category : 'private' }
AXPLWorkflowStore >> setDirectory: aDirectory [
	directory := aDirectory asFileReference.
	flows := Dictionary new
]

{ #category : 'json' }
AXPLWorkflowStore >> statusJsonOf: anId [
	"Pour la liste des dossiers."
	| flow |
	flow := self flowOf: anId.
	^ Dictionary new
		at: #status put: flow status;
		at: #statusTitle put: (self workflow titleOf: flow status);
		at: #locked put: (self workflow isLocked: flow status);
		yourself
]

{ #category : 'accessing' }
AXPLWorkflowStore >> workflow [
	^ workflow ifNil: [ workflow := AXPLWorkflow default ]
]

{ #category : 'accessing' }
AXPLWorkflowStore >> workflow: anAXPLWorkflow [
	workflow := anAXPLWorkflow
]
