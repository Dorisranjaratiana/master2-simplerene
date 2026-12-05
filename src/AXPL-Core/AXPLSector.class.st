"
Un domaine d'activité (Hôpital, École, Commerce…) : il regroupe des
documents — les formulaires d'un même métier (Fiche patient, Facture,
Fiche d'inscription…), classes décrites ou documents créés sur le web —,
et leur donne un en-tête imprimé commun. Un document appartient à un
domaine au plus.

	sector := AXPLSector fromDictionary: { #title -> 'Hôpital' } asDictionary.
	sector add: 'facture'; add: 'ClientHopital'.
"
Class {
	#name : 'AXPLSector',
	#superclass : 'Object',
	#instVars : [
		'id',
		'title',
		'documents'
	],
	#category : 'AXPL-Core',
	#package : 'AXPL-Core'
}

{ #category : 'instance creation' }
AXPLSector class >> fromDictionary: aDictionary [
	^ self new
		setId: (AXPLDomain valueOf: #id in: aDictionary)
		title: (AXPLDomain valueOf: #title in: aDictionary)
		documents: ((AXPLDomain valueOf: #documents in: aDictionary) ifNil: [ #() ]);
		validate;
		yourself
]

{ #category : 'persistence' }
AXPLSector class >> loadFrom: aFileReference [
	^ self fromDictionary: (STON fromString: aFileReference asFileReference contents)
]

{ #category : 'accessing' }
AXPLSector >> add: aModelName [
	"Ajoute un document (sans doublon), à la fin."
	(documents includes: aModelName asString) ifFalse: [
		documents := documents copyWith: aModelName asString ]
]

{ #category : 'converting' }
AXPLSector >> asDictionary [
	^ Dictionary new
		at: #format put: 'AXPL-secteur';
		at: #version put: 1;
		at: #id put: id;
		at: #title put: title;
		at: #documents put: documents;
		yourself
]

{ #category : 'accessing' }
AXPLSector >> documents [
	"Les noms des documents (classe décrite ou identifiant d'un document
	créé sur le web), dans l'ordre où ils ont été ajoutés."
	^ documents
]

{ #category : 'testing' }
AXPLSector >> includes: aModelName [
	^ documents includes: aModelName asString
]

{ #category : 'accessing' }
AXPLSector >> id [
	^ id
]

{ #category : 'accessing' }
AXPLSector >> id: aString [
	(AXPLDomain isValidId: aString) ifFalse: [
		Error signal: 'Identifiant de domaine invalide : ' , aString printString ].
	id := aString
]

{ #category : 'accessing' }
AXPLSector >> remove: aModelName [
	documents := documents copyWithout: aModelName asString
]

{ #category : 'persistence' }
AXPLSector >> saveTo: aFileReference [
	| file |
	file := aFileReference asFileReference.
	file parent ensureCreateDirectory.
	file ensureDelete.
	file writeStreamDo: [ :stream | stream nextPutAll: (STON toStringPretty: self asDictionary) ].
	^ file
]

{ #category : 'private' }
AXPLSector >> setId: anIdOrNil title: aTitle documents: aCollection [
	id := anIdOrNil ifNotNil: [ :value | value asString ].
	title := (aTitle ifNil: [ '' ]) asString trimBoth.
	documents := (aCollection collect: [ :each | each asString ]) asArray
]

{ #category : 'accessing' }
AXPLSector >> title [
	^ title
]

{ #category : 'accessing' }
AXPLSector >> title: aString [
	title := (aString ifNil: [ '' ]) asString trimBoth.
	self validate
]

{ #category : 'validating' }
AXPLSector >> validate [
	title isEmpty ifTrue: [ Error signal: 'Le domaine doit avoir un nom.' ].
	title size > 80 ifTrue: [ Error signal: 'Le nom du domaine est trop long (80 caractères au plus).' ].
	(id isNil or: [ AXPLDomain isValidId: id ]) ifFalse: [
		Error signal: 'Identifiant de domaine invalide : ' , id printString ]
]
