"
Un domaine d'activité (Hôpital, École, Commerce…) : il regroupe des
documents — les formulaires d'un même métier (Fiche patient, Facture,
Fiche d'inscription…), classes décrites ou documents créés sur le web —,
et leur donne un en-tête imprimé commun. Un document appartient à un
domaine au plus.

M02 : une description, une catégorie (commerce, santé, éducation…) et un
état. Actif : tout est permis. Désactivé : on n'y crée plus de dossiers.
Archivé : de plus on n'y range plus de documents ; il se rouvre en le
remettant actif.

	sector := AXPLSector fromDictionary: { #title -> 'Hôpital' } asDictionary.
	sector add: 'facture'; add: 'ClientHopital'.
"
Class {
	#name : 'AXPLSector',
	#superclass : 'Object',
	#instVars : [
		'id',
		'title',
		'documents',
		'description',
		'category',
		'state'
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
		setDescription: (AXPLDomain valueOf: #description in: aDictionary)
		category: (AXPLDomain valueOf: #category in: aDictionary)
		state: (AXPLDomain valueOf: #state in: aDictionary);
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
		at: #description put: description;
		at: #category put: category;
		at: #state put: state;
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
	(description ifNil: [ '' ]) size > 500 ifTrue: [
		Error signal: 'La description du domaine est trop longue (500 caractères au plus).' ].
	(self class categoryIds includes: self category) ifFalse: [
		Error signal: 'Catégorie de domaine inconnue : « ' , self category asString , ' ».' ].
	(self class stateIds includes: self state) ifFalse: [
		Error signal: 'État de domaine inconnu : « ' , self state asString , ' ».' ].
	title size > 80 ifTrue: [ Error signal: 'Le nom du domaine est trop long (80 caractères au plus).' ].
	(id isNil or: [ AXPLDomain isValidId: id ]) ifFalse: [
		Error signal: 'Identifiant de domaine invalide : ' , id printString ]
]

{ #category : 'settings' }
AXPLSector class >> categories [
	"Identifiant et titre ; « autre » si rien n'est choisi."
	^ #(
		#( 'commerce' 'Commerce' )
		#( 'sante' 'Santé' )
		#( 'education' 'Éducation' )
		#( 'rh' 'Ressources humaines' )
		#( 'administration' 'Administration' )
		#( 'finance' 'Finance' )
		#( 'stocks' 'Stocks' )
		#( 'projets' 'Projets' )
		#( 'associations' 'Associations' )
		#( 'autre' 'Autre' ) )
]

{ #category : 'settings' }
AXPLSector class >> categoryIds [
	^ (self categories collect: [ :each | each first ]) asArray
]

{ #category : 'settings' }
AXPLSector class >> categoryTitleOf: anId [
	^ (self categories detect: [ :each | each first = anId ] ifNone: [ #( 'autre' 'Autre' ) ]) second
]

{ #category : 'settings' }
AXPLSector class >> states [
	^ #(
		#( 'actif' 'Actif' )
		#( 'inactif' 'Désactivé' )
		#( 'archive' 'Archivé' ) )
]

{ #category : 'settings' }
AXPLSector class >> stateIds [
	^ (self states collect: [ :each | each first ]) asArray
]

{ #category : 'settings' }
AXPLSector class >> stateTitleOf: anId [
	^ (self states detect: [ :each | each first = anId ] ifNone: [ #( 'actif' 'Actif' ) ]) second
]

{ #category : 'converting' }
AXPLSector >> asJson [
	^ Dictionary new
		at: #id put: id;
		at: #title put: title;
		at: #description put: self description;
		at: #category put: self category;
		at: #categoryTitle put: (self class categoryTitleOf: self category);
		at: #state put: self state;
		at: #stateTitle put: (self class stateTitleOf: self state);
		yourself
]

{ #category : 'accessing' }
AXPLSector >> category [
	^ category ifNil: [ 'autre' ]
]

{ #category : 'accessing' }
AXPLSector >> description [
	^ description ifNil: [ '' ]
]

{ #category : 'testing' }
AXPLSector >> isActive [
	^ self state = 'actif'
]

{ #category : 'testing' }
AXPLSector >> isArchived [
	^ self state = 'archive'
]

{ #category : 'private' }
AXPLSector >> setDescription: aStringOrNil category: aCategoryOrNil state: aStateOrNil [
	description := (aStringOrNil ifNil: [ '' ]) asString trimBoth.
	category := (aCategoryOrNil isNil or: [ aCategoryOrNil asString isEmpty ])
		ifTrue: [ 'autre' ] ifFalse: [ aCategoryOrNil asString ].
	state := (aStateOrNil isNil or: [ aStateOrNil asString isEmpty ])
		ifTrue: [ 'actif' ] ifFalse: [ aStateOrNil asString ]
]

{ #category : 'accessing' }
AXPLSector >> state [
	^ state ifNil: [ 'actif' ]
]

{ #category : 'updating' }
AXPLSector >> update: aDictionary [
	"Change ce qui est donné (titre, description, catégorie, état), après
	vérification : rien ne change si une valeur est refusée."
	| previous |
	previous := { title. description. category. state }.
	[ (aDictionary at: #title ifAbsent: [ nil ]) ifNotNil: [ :value | title := value asString trimBoth ].
	  self
		setDescription: (aDictionary at: #description ifAbsent: [ self description ])
		category: (aDictionary at: #category ifAbsent: [ self category ])
		state: (aDictionary at: #state ifAbsent: [ self state ]).
	  self validate ]
		on: Error
		do: [ :err |
			title := previous first.
			description := previous second.
			category := previous third.
			state := previous fourth.
			err pass ]
]
