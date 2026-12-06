"
Les messages envoyés depuis la page publique : « Nous contacter » et
« Demander un compte ». Chaque demande garde ce que le visiteur a écrit,
sa date et son état (nouvelle, traitée, acceptée, refusée), puis qui l'a
traitée. Aucun compte n'est créé sans la décision d'un administrateur de
la plateforme.

Les données d'un visiteur ne sont montrées qu'à l'administrateur : jamais
sur la page publique.
"
Class {
	#name : 'AXPLRequestBox',
	#superclass : 'Object',
	#instVars : [
		'requests'
	],
	#category : 'AXPL-Web',
	#package : 'AXPL-Web'
}

{ #category : 'instance creation' }
AXPLRequestBox class >> loadFrom: aFileReference [
	| box |
	box := self new.
	aFileReference exists ifTrue: [
		[ box setRequests: (STON fromString: aFileReference contents) ]
			on: Error
			do: [ :err | nil ] ].
	^ box
]

{ #category : 'normalizing' }
AXPLRequestBox class >> normalize: aDictionary [
	"Ce qu'un visiteur a envoyé, vérifié : genre, nom, adresse e-mail,
	message et consentement obligatoires ; longueurs limitées."
	| kind request text |
	aDictionary isDictionary ifFalse: [ Error signal: 'Le formulaire est attendu.' ].
	text := [ :key :max :label :required |
		| value |
		value := AXPLPortal text: (AXPLPortal value: key in: aDictionary) max: max label: label.
		(required and: [ value isNil ]) ifTrue: [ Error signal: 'À remplir : ' , label , '.' ].
		value ].
	kind := (AXPLPortal value: #kind in: aDictionary) ifNil: [ 'contact' ].
	(#( 'contact' 'compte' ) includes: kind) ifFalse: [ Error signal: 'Type de demande inconnu.' ].
	request := Dictionary new.
	request
		at: #kind put: kind;
		at: #name put: (text value: #name value: 120 value: 'Nom' value: true);
		at: #email put: (text value: #email value: 200 value: 'Adresse e-mail' value: true);
		at: #phone put: (text value: #phone value: 40 value: 'Téléphone' value: false);
		at: #organisation put: (text value: #organisation value: 120 value: 'Organisation' value: false);
		at: #message put: (text value: #message value: 3000 value: 'Message' value: true).
	(AXPLPublicSite isEmail: (request at: #email)) ifFalse: [
		Error signal: 'Adresse e-mail invalide : par exemple nom@exemple.mg.' ].
	(AXPLPortal value: #consent in: aDictionary) = true ifFalse: [
		Error signal: 'Cochez la case qui autorise l''usage de vos données pour vous répondre.' ].
	^ request
]

{ #category : 'statuses' }
AXPLRequestBox class >> statusTitles [
	^ Dictionary new
		at: 'nouvelle' put: 'Nouvelle';
		at: 'traitee' put: 'Traitée';
		at: 'acceptee' put: 'Acceptée';
		at: 'refusee' put: 'Refusée';
		yourself
]

{ #category : 'adding' }
AXPLRequestBox >> add: aNormalizedRequest at: aDateAndTime [
	"Rend la demande enregistrée (avec son identifiant)."
	| request |
	request := aNormalizedRequest copy.
	request
		at: #id put: ((UUID new asString reject: [ :c | c = $- ]) asLowercase first: 16);
		at: #date put: aDateAndTime asString;
		at: #status put: 'nouvelle';
		at: #handledBy put: nil;
		at: #handledAt put: nil;
		at: #login put: nil.
	self requests addFirst: request.
	^ request
]

{ #category : 'accessing' }
AXPLRequestBox >> at: anId [
	^ self requests
		detect: [ :each | (each at: #id) = anId ]
		ifNone: [ Error signal: 'Demande introuvable.' ]
]

{ #category : 'actions' }
AXPLRequestBox >> close: anId status: aStatus by: aName [
	"Une demande nouvelle seulement : traitée, acceptée ou refusée."
	| request |
	request := self at: anId.
	(request at: #status) = 'nouvelle' ifFalse: [
		Error signal: 'Cette demande a déjà été ' , ((self class statusTitles at: (request at: #status)) asLowercase) , '.' ].
	request
		at: #status put: aStatus;
		at: #handledBy put: aName;
		at: #handledAt put: DateAndTime now asString.
	^ request
]

{ #category : 'accessing' }
AXPLRequestBox >> countFrom: anEmail since: aDateAndTime [
	"Combien de demandes cette adresse a envoyées depuis ce moment."
	^ (self requests select: [ :each |
		(each at: #email) asLowercase = anEmail asLowercase
			and: [ (DateAndTime fromString: (each at: #date)) >= aDateAndTime ] ]) size
]

{ #category : 'accessing' }
AXPLRequestBox >> pendingCount [
	^ (self requests select: [ :each | (each at: #status) = 'nouvelle' ]) size
]

{ #category : 'accessing' }
AXPLRequestBox >> requests [
	^ requests ifNil: [ requests := OrderedCollection new ]
]

{ #category : 'persistence' }
AXPLRequestBox >> saveTo: aFileReference [
	aFileReference parent ensureCreateDirectory.
	aFileReference ensureDelete.
	aFileReference writeStreamDo: [ :stream | stream nextPutAll: (STON toStringPretty: self requests asArray) ]
]

{ #category : 'private' }
AXPLRequestBox >> setRequests: aCollection [
	requests := aCollection asOrderedCollection
]
