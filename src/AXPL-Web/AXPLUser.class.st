"
M10 — un compte : identifiant (stable, en minuscules), nom affiché, rôle
(AXPLRole), actif ou désactivé, domaines d'activité accessibles (vide :
tous), et l'empreinte de son mot de passe (AXPLPassword) — jamais le mot
de passe. mustChange : un mot de passe donné par un administrateur
(création, réinitialisation) se change à la première connexion.

Enregistré en STON par AXPLAccounts ; asJson ne donne jamais l'empreinte.
"
Class {
	#name : 'AXPLUser',
	#superclass : 'Object',
	#instVars : [
		'login',
		'name',
		'role',
		'active',
		'sectors',
		'salt',
		'hash',
		'iterations',
		'mustChange',
		'created',
		'lastLogin',
		'organisation',
		'language'
	],
	#category : 'AXPL-Web',
	#package : 'AXPL-Web'
}

{ #category : 'validating' }
AXPLUser class >> problemWithLogin: aLogin [
	"nil si l'identifiant convient : 2 à 40 lettres minuscules, chiffres,
	points, tirets ou soulignés, commençant par une lettre."
	(aLogin isString and: [ aLogin size between: 2 and: 40 ])
		ifFalse: [ ^ 'L''identifiant a de 2 à 40 caractères.' ].
	(aLogin first between: $a and: $z)
		ifFalse: [ ^ 'L''identifiant commence par une lettre minuscule.' ].
	(aLogin allSatisfy: [ :char |
		(char between: $a and: $z) or: [ (char between: $0 and: $9) or: [ '._-' includes: char ] ] ])
		ifFalse: [ ^ 'L''identifiant ne contient que des lettres minuscules sans accent, des chiffres, et . _ -' ].
	^ nil
]

{ #category : 'accessing' }
AXPLUser class >> languages [
	"Les langues de l'interface."
	^ #( 'fr' 'en' )
]

{ #category : 'instance creation' }
AXPLUser class >> fromStorage: aDictionary [
	"Relu depuis le fichier des comptes (voir asStorage)."
	| user |
	user := self new.
	user
		login: (aDictionary at: #login);
		name: (aDictionary at: #name ifAbsent: [ nil ]);
		role: ((AXPLRole isKnown: (aDictionary at: #role ifAbsent: [ nil ]))
			ifTrue: [ aDictionary at: #role ]
			ifFalse: [ 'lecteur' ]);
		active: (aDictionary at: #active ifAbsent: [ true ]) = true;
		sectors: (aDictionary at: #sectors ifAbsent: [ #() ]);
		mustChange: (aDictionary at: #mustChange ifAbsent: [ false ]) = true;
		created: (aDictionary at: #created ifAbsent: [ nil ]);
		lastLogin: (aDictionary at: #lastLogin ifAbsent: [ nil ]);
		organisation: (aDictionary at: #organisation ifAbsent: [ nil ]).
	(self languages includes: (aDictionary at: #language ifAbsent: [ nil ])) ifTrue: [
		user language: (aDictionary at: #language) ].
	user
		setSalt: (aDictionary at: #salt ifAbsent: [ nil ])
		hash: (aDictionary at: #hash ifAbsent: [ nil ])
		iterations: (aDictionary at: #iterations ifAbsent: [ nil ]).
	^ user
]

{ #category : 'accessing' }
AXPLUser >> active [
	^ active ifNil: [ true ]
]

{ #category : 'accessing' }
AXPLUser >> active: aBoolean [
	active := aBoolean
]

{ #category : 'converting' }
AXPLUser >> asJson [
	^ Dictionary new
		at: #login put: login;
		at: #name put: self name;
		at: #role put: self role;
		at: #roleTitle put: (AXPLRole titleOf: self role);
		at: #permissions put: self permissions;
		at: #active put: self active;
		at: #sectors put: self sectors asArray;
		at: #mustChange put: self mustChange;
		at: #created put: created;
		at: #lastLogin put: lastLogin;
		at: #organisation put: self organisation;
		at: #language put: language;
		yourself
]

{ #category : 'converting' }
AXPLUser >> asStorage [
	"Ce qui est écrit dans le fichier des comptes : des chaînes, des
	nombres, des booléens — pas d'objet Pharo (le fichier se relit sans
	instancier de classe choisie par son contenu)."
	^ Dictionary new
		at: #login put: login;
		at: #name put: name;
		at: #role put: self role;
		at: #active put: self active;
		at: #sectors put: self sectors asArray;
		at: #mustChange put: self mustChange;
		at: #salt put: salt;
		at: #hash put: hash;
		at: #iterations put: iterations;
		at: #created put: created;
		at: #lastLogin put: lastLogin;
		at: #organisation put: self organisation;
		at: #language put: language;
		yourself
]

{ #category : 'testing' }
AXPLUser >> can: aPermission [
	^ self active and: [ self permissions includes: aPermission asString ]
]

{ #category : 'testing' }
AXPLUser >> canSeeSector: aSectorIdOrNil [
	"Sans restriction, tous les documents ; sinon ceux des domaines
	d'activité donnés (un document hors de tout domaine n'en fait pas partie)."
	self isRestricted ifFalse: [ ^ true ].
	^ aSectorIdOrNil notNil and: [ self sectors includes: aSectorIdOrNil ]
]

{ #category : 'testing' }
AXPLUser >> checkPassword: aPassword [
	(hash isNil or: [ salt isNil ]) ifTrue: [ ^ false ].
	^ AXPLPassword verify: aPassword salt: salt iterations: self iterations hash: hash
]

{ #category : 'accessing' }
AXPLUser >> created: aStringOrNil [
	"Horodatage ISO 8601, en texte."
	created := aStringOrNil
]

{ #category : 'testing' }
AXPLUser >> isAdministrator [
	^ self active and: [ self can: 'administration' ]
]

{ #category : 'testing' }
AXPLUser >> isRestricted [
	^ self sectors notEmpty
]

{ #category : 'accessing' }
AXPLUser >> iterations [
	^ iterations ifNil: [ AXPLPassword iterations ]
]

{ #category : 'accessing' }
AXPLUser >> lastLogin: aStringOrNil [
	lastLogin := aStringOrNil
]

{ #category : 'accessing' }
AXPLUser >> login [
	^ login
]

{ #category : 'accessing' }
AXPLUser >> login: aString [
	login := aString
]

{ #category : 'accessing' }
AXPLUser >> mustChange [
	^ mustChange ifNil: [ false ]
]

{ #category : 'accessing' }
AXPLUser >> mustChange: aBoolean [
	mustChange := aBoolean
]

{ #category : 'accessing' }
AXPLUser >> name [
	^ (name isNil or: [ name isEmpty ]) ifTrue: [ login ] ifFalse: [ name ]
]

{ #category : 'accessing' }
AXPLUser >> name: aString [
	name := aString
]

{ #category : 'accessing' }
AXPLUser >> password: aPassword [
	"Une nouvelle empreinte, avec un nouveau sel."
	salt := AXPLPassword randomHex: 16.
	iterations := AXPLPassword iterations.
	hash := AXPLPassword hash: aPassword salt: salt iterations: iterations
]

{ #category : 'accessing' }
AXPLUser >> permissions [
	^ AXPLRole permissionsOf: self role
]

{ #category : 'printing' }
AXPLUser >> printOn: aStream [
	aStream nextPutAll: self name; nextPutAll: ' ('; nextPutAll: (login ifNil: [ '?' ]); nextPut: $)
]

{ #category : 'accessing' }
AXPLUser >> role [
	^ role ifNil: [ AXPLRole default ]
]

{ #category : 'accessing' }
AXPLUser >> role: aRoleId [
	role := aRoleId
]

{ #category : 'private' }
AXPLUser >> setSalt: aSaltHex hash: aHashHex iterations: anInteger [
	salt := aSaltHex.
	hash := aHashHex.
	iterations := anInteger
]

{ #category : 'accessing' }
AXPLUser >> sectors [
	^ sectors ifNil: [ #() ]
]

{ #category : 'accessing' }
AXPLUser >> organisation [
	"M01 : l'identifiant de son organisation (la principale par défaut,
	pour les comptes d'avant M01)."
	^ organisation ifNil: [ AXPLOrganisation platformId ]
]

{ #category : 'accessing' }
AXPLUser >> organisation: anIdOrNil [
	organisation := (anIdOrNil isNil or: [ anIdOrNil asString isEmpty ]) ifTrue: [ nil ] ifFalse: [ anIdOrNil asString ]
]

{ #category : 'accessing' }
AXPLUser >> language [
	"La langue de son interface : 'fr', 'en', ou nil (celle choisie dans le
	navigateur)."
	^ language
]

{ #category : 'accessing' }
AXPLUser >> language: aLanguageOrNil [
	(aLanguageOrNil isNil or: [ self class languages includes: aLanguageOrNil ])
		ifFalse: [ Error signal: 'Langue inconnue : ' , aLanguageOrNil asString , ' (fr ou en).' ].
	language := aLanguageOrNil
]

{ #category : 'testing' }
AXPLUser >> isPlatformAdministrator [
	"Un administrateur de l'organisation principale : il gère les organisations."
	^ self isAdministrator and: [ self organisation = AXPLOrganisation platformId ]
]

{ #category : 'accessing' }
AXPLUser >> sectors: aCollection [
	sectors := aCollection asArray
]
