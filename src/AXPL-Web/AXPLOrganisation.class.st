"
M01 — une organisation (un espace de travail) : son identifiant, son nom
et son état. Actif : ses comptes se connectent. Suspendu : ses comptes ne
se connectent plus, ses données restent intactes.

Ses données sont isolées : un répertoire à elle
(<image>/axpl-organisations/<id>/), avec ses dossiers, ses documents, ses
paramètres (adresse, langue, devise, logo, taux), son journal. Le serveur
ne sert à un compte que les données de son organisation.

L'organisation « principale » est celle de l'installation (les données
d'avant M01, à leur place) : ses administrateurs gèrent la plateforme.
"
Class {
	#name : 'AXPLOrganisation',
	#superclass : 'Object',
	#instVars : [
		'id',
		'name',
		'state',
		'created'
	],
	#category : 'AXPL-Web',
	#package : 'AXPL-Web'
}

{ #category : 'instance creation' }
AXPLOrganisation class >> fromStorage: aDictionary [
	^ self new
		setId: (AXPLDomain valueOf: #id in: aDictionary)
		name: (AXPLDomain valueOf: #name in: aDictionary)
		state: (AXPLDomain valueOf: #state in: aDictionary)
		created: (AXPLDomain valueOf: #created in: aDictionary);
		yourself
]

{ #category : 'instance creation' }
AXPLOrganisation class >> id: anId name: aName [
	^ self new
		setId: anId name: aName state: 'actif' created: DateAndTime now printString;
		validate;
		yourself
]

{ #category : 'settings' }
AXPLOrganisation class >> platformId [
	"L'organisation de l'installation."
	^ 'principale'
]

{ #category : 'settings' }
AXPLOrganisation class >> stateTitleOf: aState [
	^ aState = 'suspendu' ifTrue: [ 'Suspendue' ] ifFalse: [ 'Active' ]
]

{ #category : 'converting' }
AXPLOrganisation >> asStorage [
	^ Dictionary new
		at: #id put: id;
		at: #name put: name;
		at: #state put: self state;
		at: #created put: created;
		yourself
]

{ #category : 'accessing' }
AXPLOrganisation >> created [
	^ created
]

{ #category : 'accessing' }
AXPLOrganisation >> id [
	^ id
]

{ #category : 'testing' }
AXPLOrganisation >> isActive [
	^ self state = 'actif'
]

{ #category : 'accessing' }
AXPLOrganisation >> name [
	^ name
]

{ #category : 'private' }
AXPLOrganisation >> setId: anId name: aName state: aState created: aTimestamp [
	id := anId asString.
	name := (aName ifNil: [ '' ]) asString trimBoth.
	state := (aState isNil or: [ aState asString isEmpty ]) ifTrue: [ 'actif' ] ifFalse: [ aState asString ].
	created := aTimestamp
]

{ #category : 'accessing' }
AXPLOrganisation >> state [
	^ state ifNil: [ 'actif' ]
]

{ #category : 'updating' }
AXPLOrganisation >> update: aDictionary [
	"Nom et état, vérifiés : rien ne change si une valeur est refusée."
	| previous |
	previous := { name. state }.
	[ (aDictionary at: #name ifAbsent: [ nil ]) ifNotNil: [ :value | name := value asString trimBoth ].
	  (aDictionary at: #state ifAbsent: [ nil ]) ifNotNil: [ :value | state := value asString ].
	  self validate ]
		on: Error
		do: [ :err |
			name := previous first.
			state := previous second.
			err pass ]
]

{ #category : 'validating' }
AXPLOrganisation >> validate [
	name isEmpty ifTrue: [ Error signal: 'Donnez un nom à l''organisation.' ].
	name size > 120 ifTrue: [ Error signal: 'Le nom de l''organisation est trop long (120 caractères au plus).' ].
	(#( 'actif' 'suspendu' ) includes: self state) ifFalse: [
		Error signal: 'État d''organisation inconnu : « ' , self state , ' » (actif ou suspendu).' ].
	(id = self class platformId and: [ self isActive not ]) ifTrue: [
		Error signal: 'L''organisation principale ne se suspend pas.' ]
]
