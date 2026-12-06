"
M09 — où en est un dossier dans son circuit (AXPLWorkflow) : son statut,
qui l'a soumis, qui l'a pris en charge, et son historique (chaque
transition et chaque commentaire : date, personne, action, statut avant
et après, commentaire). Des chaînes seulement (asStorage) : le fichier se
relit sans instancier de classe choisie par son contenu.
"
Class {
	#name : 'AXPLDossierFlow',
	#superclass : 'Object',
	#instVars : [
		'status',
		'submittedBy',
		'responsible',
		'history'
	],
	#category : 'AXPL-Core',
	#package : 'AXPL-Core'
}

{ #category : 'instance creation' }
AXPLDossierFlow class >> fromStorage: aDictionary [
	^ self new
		status: (aDictionary at: #status ifAbsent: [ nil ]);
		submittedBy: (aDictionary at: #submittedBy ifAbsent: [ nil ]);
		responsible: (aDictionary at: #responsible ifAbsent: [ nil ]);
		setHistory: (aDictionary at: #history ifAbsent: [ #() ]);
		yourself
]

{ #category : 'instance creation' }
AXPLDossierFlow class >> status: aStateId [
	^ self new status: aStateId; yourself
]

{ #category : 'converting' }
AXPLDossierFlow >> asStorage [
	^ Dictionary new
		at: #status put: status;
		at: #submittedBy put: submittedBy;
		at: #responsible put: responsible;
		at: #history put: self history asArray;
		yourself
]

{ #category : 'accessing' }
AXPLDossierFlow >> history [
	^ history ifNil: [ history := OrderedCollection new ]
]

{ #category : 'accessing' }
AXPLDossierFlow >> record: anEventDictionary [
	self history add: anEventDictionary
]

{ #category : 'accessing' }
AXPLDossierFlow >> responsible [
	^ responsible
]

{ #category : 'accessing' }
AXPLDossierFlow >> responsible: aLoginOrNil [
	responsible := aLoginOrNil
]

{ #category : 'private' }
AXPLDossierFlow >> setHistory: aCollection [
	history := (aCollection select: [ :each | each isDictionary ]) asOrderedCollection
]

{ #category : 'accessing' }
AXPLDossierFlow >> status [
	^ status
]

{ #category : 'accessing' }
AXPLDossierFlow >> status: aStateId [
	status := aStateId
]

{ #category : 'accessing' }
AXPLDossierFlow >> submittedBy [
	^ submittedBy
]

{ #category : 'accessing' }
AXPLDossierFlow >> submittedBy: aLoginOrNil [
	submittedBy := aLoginOrNil
]
