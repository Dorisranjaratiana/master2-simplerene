"
M10 — les mots de passe ne sont jamais gardés : seulement leur empreinte
PBKDF2-HMAC-SHA256 (RFC 8018), avec un sel aléatoire propre à chaque
compte et un nombre d'itérations enregistré avec elle (il peut augmenter
plus tard sans invalider les comptes existants).

HMAC et PBKDF2 sont écrits ici sur le SHA256 de Pharo, et vérifiés dans
AXPLAccountsTest contre les valeurs de référence (RFC 7914 §11, et Python
hashlib) : on ne dépend pas d'une classe PBKDF2 qui n'existe pas dans
toutes les images.

Aléa (sels, jetons de session, mots de passe temporaires) : /dev/urandom
quand le système l'offre ; sinon une empreinte d'UUID, de l'horloge et de
Random — moins sûr, signalé par isStrongRandom.
"
Class {
	#name : 'AXPLPassword',
	#superclass : 'Object',
	#classVars : [
		'Iterations'
	],
	#category : 'AXPL-Web',
	#package : 'AXPL-Web'
}

{ #category : 'comparing' }
AXPLPassword class >> constantTimeEquals: aString to: anotherString [
	"Compare deux empreintes sans s'arrêter au premier caractère différent :
	le temps de réponse ne dit pas combien de caractères étaient justes."
	| difference |
	(aString isNil or: [ anotherString isNil ]) ifTrue: [ ^ false ].
	aString size = anotherString size ifFalse: [ ^ false ].
	difference := 0.
	1 to: aString size do: [ :i |
		difference := difference bitOr: ((aString at: i) asInteger bitXor: (anotherString at: i) asInteger) ].
	^ difference = 0
]

{ #category : 'hashing' }
AXPLPassword class >> hash: aPassword salt: aSaltHex iterations: anInteger [
	"L'empreinte enregistrée, en hexadécimal (32 octets)."
	^ (self
		pbkdf2: aPassword utf8Encoded
		salt: (ByteArray readHexFrom: aSaltHex)
		iterations: anInteger) hex
]

{ #category : 'hashing' }
AXPLPassword class >> hmac: aKeyBytes message: aMessageBytes [
	"HMAC-SHA256 (RFC 2104) : blocs de 64 octets."
	| key inner outer |
	key := aKeyBytes size > 64
		ifTrue: [ self sha256: aKeyBytes ]
		ifFalse: [ aKeyBytes ].
	key := key , (ByteArray new: 64 - key size).
	inner := key collect: [ :byte | byte bitXor: 16r36 ].
	outer := key collect: [ :byte | byte bitXor: 16r5C ].
	^ self sha256: outer , (self sha256: inner , aMessageBytes)
]

{ #category : 'settings' }
AXPLPassword class >> iterations [
	"Pour les nouveaux mots de passe. Le SHA256 de Pharo est écrit en
	Smalltalk, bien plus lent qu'en C : 5 000 itérations gardent une
	connexion sous la seconde (mesuré par AXPLAccountsTest). Un compte
	garde le nombre avec lequel son empreinte a été faite."
	^ Iterations ifNil: [ 5000 ]
]

{ #category : 'settings' }
AXPLPassword class >> iterations: anIntegerOrNil [
	"Les tests en demandent très peu ; nil revient à la valeur normale."
	Iterations := anIntegerOrNil
]

{ #category : 'random' }
AXPLPassword class >> isStrongRandom [
	^ (self systemRandomBytes: 4) notNil
]

{ #category : 'hashing' }
AXPLPassword class >> pbkdf2: aPasswordBytes salt: aSaltBytes iterations: anInteger [
	"PBKDF2-HMAC-SHA256 (RFC 8018), une clé de 32 octets : un seul bloc."
	| u result |
	u := self hmac: aPasswordBytes message: aSaltBytes , #[0 0 0 1].
	result := u copy.
	2 to: anInteger do: [ :i |
		u := self hmac: aPasswordBytes message: u.
		1 to: result size do: [ :k | result at: k put: ((result at: k) bitXor: (u at: k)) ] ].
	^ result
]

{ #category : 'policy' }
AXPLPassword class >> problemWith: aPassword login: aLogin [
	"nil si le mot de passe convient, sinon la raison, en français."
	(aPassword isString and: [ aPassword size >= 12 ])
		ifFalse: [ ^ 'Le mot de passe doit avoir au moins 12 caractères.' ].
	aPassword size > 200 ifTrue: [ ^ 'Le mot de passe a au plus 200 caractères.' ].
	(aLogin notNil and: [ aPassword asLowercase = aLogin asLowercase ])
		ifTrue: [ ^ 'Le mot de passe ne doit pas être l''identifiant.' ].
	(aPassword allSatisfy: [ :char | char = aPassword first ])
		ifTrue: [ ^ 'Le mot de passe ne doit pas répéter un seul caractère.' ].
	^ nil
]

{ #category : 'random' }
AXPLPassword class >> randomBytes: anInteger [
	"anInteger octets aléatoires."
	| bytes seed |
	(self systemRandomBytes: anInteger) ifNotNil: [ :system | ^ system ].
	bytes := ByteArray new.
	[ bytes size < anInteger ] whileTrue: [
		seed := UUID new asString , Time microsecondClockValue printString , Random new next printString , bytes hex.
		bytes := bytes , (self sha256: seed utf8Encoded) ].
	^ bytes copyFrom: 1 to: anInteger
]

{ #category : 'random' }
AXPLPassword class >> randomHex: aByteCount [
	^ (self randomBytes: aByteCount) hex
]

{ #category : 'random' }
AXPLPassword class >> temporaryPassword [
	"Donné une fois à l'administrateur, à changer à la première connexion :
	12 caractères faciles à recopier (sans 0/O, 1/l/I)."
	| alphabet bytes |
	alphabet := 'abcdefghjkmnpqrstuvwxyzABCDEFGHJKMNPQRSTUVWXYZ23456789'.
	bytes := self randomBytes: 12.
	^ String new: 12 streamContents: [ :stream |
		bytes do: [ :byte | stream nextPut: (alphabet at: byte \\ alphabet size + 1) ] ]
]

{ #category : 'hashing' }
AXPLPassword class >> sha256: aByteArray [
	^ (SHA256 hashMessage: aByteArray) asByteArray
]

{ #category : 'random' }
AXPLPassword class >> systemRandomBytes: anInteger [
	"Lus dans /dev/urandom (Linux, macOS), ou nil."
	| file bytes |
	file := '/dev/urandom' asFileReference.
	bytes := [ file exists
			ifTrue: [ file binaryReadStreamDo: [ :stream | stream next: anInteger ] ]
			ifFalse: [ nil ] ]
		on: Error
		do: [ nil ].
	^ (bytes notNil and: [ bytes size = anInteger ])
		ifTrue: [ bytes asByteArray ]
		ifFalse: [ nil ]
]

{ #category : 'hashing' }
AXPLPassword class >> verify: aPassword salt: aSaltHex iterations: anInteger hash: aHashHex [
	aPassword isString ifFalse: [ ^ false ].
	^ self
		constantTimeEquals: (self hash: aPassword salt: aSaltHex iterations: anInteger)
		to: aHashHex
]
