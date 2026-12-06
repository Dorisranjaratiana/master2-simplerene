"
La valeur d'un champ Pièce jointe, Image ou Signature
(AXPLAttachmentDescription) : un nom de fichier, son type et son contenu
(en base64, pour être enregistré dans le fichier STON du dossier comme
toute autre valeur).

Le type est reconnu d'après le CONTENU (les premiers octets), jamais
d'après le nom ou ce que dit le navigateur : un fichier .png qui n'est pas
une image PNG est refusé. Seuls sont acceptés PDF, PNG, JPEG et WebP — pas
de SVG ni de HTML, qui peuvent contenir du code. La taille est limitée
(2 Mo, 200 Ko pour une signature).

	AXPLAttachment fromJson: { #name -> 'scan.pdf'. #data -> '<base64>' } asDictionary kind: 'file'.
"
Class {
	#name : 'AXPLAttachment',
	#superclass : 'Object',
	#instVars : [
		'name',
		'mimeType',
		'data',
		'size'
	],
	#category : 'AXPL-Descriptions',
	#package : 'AXPL-Descriptions'
}

{ #category : 'private' }
AXPLAttachment class >> cleanName: aNameOrNil type: aMimeType [
	"Un nom affichable et sans danger dans un en-tête HTTP : sans chemin,
	sans caractère de contrôle ni guillemet, 120 caractères au plus."
	| text |
	text := aNameOrNil isString ifTrue: [ aNameOrNil ] ifFalse: [ '' ].
	(text includes: $/) ifTrue: [ text := text copyAfterLast: $/ ].
	(text includes: $\) ifTrue: [ text := text copyAfterLast: $\ ].
	text := text select: [ :char | char asInteger >= 32 and: [ char asInteger ~= 127 and: [ ('"<>:|?*' includes: char) not ] ] ].
	text := text trimBoth.
	text := text first: (text size min: 120).
	^ text ifEmpty: [ 'fichier.' , (self extensionOf: aMimeType) ]
]

{ #category : 'private' }
AXPLAttachment class >> extensionOf: aMimeType [
	aMimeType = 'application/pdf' ifTrue: [ ^ 'pdf' ].
	aMimeType = 'image/jpeg' ifTrue: [ ^ 'jpg' ].
	aMimeType = 'image/webp' ifTrue: [ ^ 'webp' ].
	^ 'png'
]

{ #category : 'instance creation' }
AXPLAttachment class >> fromJson: aDictionary kind: aKind [
	"Un fichier reçu du web : {name, data}, data étant le contenu en base64
	(avec ou sans le préfixe data:…;base64,). Signale une erreur claire,
	en français, si le fichier ne convient pas."
	| data bytes type limit |
	aDictionary isDictionary ifFalse: [ Error signal: 'Un fichier est attendu.' ].
	data := aDictionary at: #data ifAbsent: [ aDictionary at: 'data' ifAbsent: [ nil ] ].
	data isString ifFalse: [ Error signal: 'Le contenu du fichier manque.' ].
	(data beginsWith: 'data:') ifTrue: [ data := data copyAfter: $, ].
	limit := self maximumSizeFor: aKind.
	data size > (limit * 4 // 3 + 8) ifTrue: [
		Error signal: 'Le fichier dépasse la taille permise (' , (self sizeText: limit) , ').' ].
	bytes := [ data base64Decoded ] on: Error do: [ :err | nil ].
	bytes ifNil: [ Error signal: 'Le contenu du fichier est illisible.' ].
	bytes isEmpty ifTrue: [ Error signal: 'Le fichier est vide.' ].
	bytes size > limit ifTrue: [
		Error signal: 'Le fichier dépasse la taille permise (' , (self sizeText: limit) , ').' ].
	type := self mimeTypeOf: bytes.
	((self typesFor: aKind) includes: type) ifFalse: [ Error signal: (self refusalFor: aKind) ].
	^ self new
		setName: (self cleanName: (aDictionary at: #name ifAbsent: [ aDictionary at: 'name' ifAbsent: [ nil ] ]) type: type)
		mimeType: type
		data: bytes base64Encoded
		size: bytes size
]

{ #category : 'accessing' }
AXPLAttachment class >> kinds [
	^ #( 'file' 'image' 'signature' )
]

{ #category : 'accessing' }
AXPLAttachment class >> maximumSizeFor: aKind [
	"2 Mo ; 200 Ko pour une signature (une image PNG dessinée à l'écran)."
	^ aKind = 'signature'
		ifTrue: [ 200 * 1024 ]
		ifFalse: [ 2 * 1024 * 1024 ]
]

{ #category : 'private' }
AXPLAttachment class >> mimeTypeOf: aByteArray [
	"Le type d'après les premiers octets du contenu, ou nil."
	| startsWith |
	startsWith := [ :prefix |
		aByteArray size >= prefix size and: [ (aByteArray first: prefix size) asByteArray = prefix asByteArray ] ].
	(startsWith value: #[ 137 80 78 71 13 10 26 10 ]) ifTrue: [ ^ 'image/png' ].
	(startsWith value: #[ 255 216 255 ]) ifTrue: [ ^ 'image/jpeg' ].
	(startsWith value: '%PDF-' asByteArray) ifTrue: [ ^ 'application/pdf' ].
	((startsWith value: 'RIFF' asByteArray)
		and: [ aByteArray size >= 12 and: [ (aByteArray copyFrom: 9 to: 12) asByteArray = 'WEBP' asByteArray ] ])
		ifTrue: [ ^ 'image/webp' ].
	^ nil
]

{ #category : 'accessing' }
AXPLAttachment class >> refusalFor: aKind [
	aKind = 'signature' ifTrue: [ ^ 'Une signature est une image PNG dessinée à l''écran.' ].
	aKind = 'image' ifTrue: [ ^ 'Image refusée : seuls les formats PNG, JPEG et WebP sont acceptés.' ].
	^ 'Fichier refusé : seuls les PDF et les images PNG, JPEG ou WebP sont acceptés.'
]

{ #category : 'printing' }
AXPLAttachment class >> sizeText: aNumber [
	"« 830 o », « 12 Ko », « 1,5 Mo »."
	| tenths |
	aNumber < 1024 ifTrue: [ ^ aNumber printString , ' o' ].
	aNumber < (1024 * 1024) ifTrue: [ ^ (aNumber / 1024) rounded printString , ' Ko' ].
	tenths := (aNumber * 10 / (1024 * 1024)) rounded.
	^ (tenths // 10) printString , (tenths \\ 10 = 0 ifTrue: [ '' ] ifFalse: [ ',' , (tenths \\ 10) printString ]) , ' Mo'
]

{ #category : 'accessing' }
AXPLAttachment class >> typesFor: aKind [
	aKind = 'signature' ifTrue: [ ^ #( 'image/png' ) ].
	aKind = 'image' ifTrue: [ ^ #( 'image/png' 'image/jpeg' 'image/webp' ) ].
	^ #( 'application/pdf' 'image/png' 'image/jpeg' 'image/webp' )
]

{ #category : 'converting' }
AXPLAttachment >> asJson [
	"Ce que la page reçoit : pas le contenu, qui se télécharge à part
	(GET /api/dossiers/<id>/file?label=…) ; stamp change avec le contenu."
	^ Dictionary new
		at: #name put: name;
		at: #type put: mimeType;
		at: #size put: size;
		at: #sizeText put: (self class sizeText: size);
		at: #stamp put: self stamp;
		yourself
]

{ #category : 'accessing' }
AXPLAttachment >> bytes [
	^ data base64Decoded
]

{ #category : 'accessing' }
AXPLAttachment >> contentDisposition [
	"Une image s'affiche dans la page ; un PDF se télécharge. Le nom est
	donné en ASCII, puis exact (RFC 6266)."
	^ (self isImage ifTrue: [ 'inline' ] ifFalse: [ 'attachment' ]) ,
		'; filename="' , (name collect: [ :char | (char asInteger between: 32 and: 126) ifTrue: [ char ] ifFalse: [ $_ ] ]) ,
		'"; filename*=UTF-8''''' , name urlEncoded
]

{ #category : 'testing' }
AXPLAttachment >> isImage [
	^ mimeType beginsWith: 'image/'
]

{ #category : 'testing' }
AXPLAttachment >> isValidFor: aKind [
	"Un fichier relu (dossier enregistré) est revérifié comme à l'envoi."
	^ ((self class typesFor: aKind) includes: mimeType)
		and: [ size isInteger
		and: [ size <= (self class maximumSizeFor: aKind)
		and: [ data isString ] ] ]
]

{ #category : 'accessing' }
AXPLAttachment >> mimeType [
	^ mimeType
]

{ #category : 'accessing' }
AXPLAttachment >> name [
	^ name
]

{ #category : 'printing' }
AXPLAttachment >> printOn: aStream [
	"« scan.pdf (12 Ko) » : ce que montre la fenêtre Pharo."
	aStream
		nextPutAll: (name ifNil: [ 'fichier' ]);
		nextPutAll: ' (';
		nextPutAll: (self class sizeText: (size ifNil: [ 0 ]));
		nextPut: $)
]

{ #category : 'private' }
AXPLAttachment >> setName: aName mimeType: aMimeType data: aBase64String size: anInteger [
	name := aName.
	mimeType := aMimeType.
	data := aBase64String.
	size := anInteger
]

{ #category : 'accessing' }
AXPLAttachment >> byteSize [
	"La taille du fichier, en octets (pas #size : un Object y répond déjà)."
	^ size
]

{ #category : 'accessing' }
AXPLAttachment >> stamp [
	^ (data hash bitAnd: 16rFFFFFF) printStringBase: 16
]
