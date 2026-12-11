"
M10 — les comptes (enregistrés dans <répertoire>/utilisateurs.ston) et les
sessions ouvertes (en mémoire).

- Première installation : tant qu'il n'y a aucun compte, setupLogin:… crée
  le premier administrateur ; ensuite, seul un administrateur crée des
  comptes.
- Connexion : après 5 essais faux pour un même identifiant, il est bloqué
  15 minutes. Le message est le même pour un identifiant inconnu et pour un
  mot de passe faux, et le calcul aussi (on ne devine pas quels comptes
  existent).
- Un compte désactivé ne se connecte plus, et ses sessions sont fermées ;
  un mot de passe réinitialisé aussi. Il reste toujours au moins un
  administrateur actif.
"
Class {
	#name : 'AXPLAccounts',
	#superclass : 'Object',
	#instVars : [
		'directory',
		'users',
		'sessions',
		'failures',
		'clock'
	],
	#category : 'AXPL-Web',
	#package : 'AXPL-Web'
}

{ #category : 'instance creation' }
AXPLAccounts class >> on: aDirectory [
	^ self new setDirectory: aDirectory
]

{ #category : 'settings' }
AXPLAccounts class >> lockDuration [
	^ 15 minutes
]

{ #category : 'settings' }
AXPLAccounts class >> maximumFailures [
	^ 5
]

{ #category : 'private' }
AXPLAccounts >> activeAdministratorsExcept: aLogin [
	"M01 : de la même organisation que ce compte."
	| organisation |
	organisation := (self userNamed: aLogin) ifNil: [ AXPLOrganisation platformId ] ifNotNil: [ :user | user organisation ].
	^ self users values select: [ :each |
		each login ~= aLogin and: [ each isAdministrator and: [ each organisation = organisation ] ] ]
]

{ #category : 'users' }
AXPLAccounts >> createLogin: aLogin name: aName role: aRoleId sectors: aCollection password: aPasswordOrNil organisation: anOrganisationId [
	"M01 : un compte d'une organisation."
	| created |
	created := self createLogin: aLogin name: aName role: aRoleId sectors: aCollection password: aPasswordOrNil.
	created key organisation: anOrganisationId.
	self save.
	^ created
]

{ #category : 'users' }
AXPLAccounts >> usersIn: anOrganisationId [
	^ (self users values select: [ :each | each organisation = anOrganisationId ])
		asSortedCollection: [ :a :b | a login <= b login ]
]

{ #category : 'users' }
AXPLAccounts >> changePasswordOf: aLogin current: aPassword new: aNewPassword keeping: aTokenOrNil [
	"Par l'utilisateur lui-même : son mot de passe actuel d'abord. Ses
	autres sessions sont fermées."
	| user |
	user := self userNamed: aLogin.
	(user notNil and: [ user checkPassword: aPassword ])
		ifFalse: [ Error signal: 'Le mot de passe actuel est incorrect.' ].
	aNewPassword = aPassword
		ifTrue: [ Error signal: 'Choisissez un mot de passe différent de l''actuel.' ].
	(AXPLPassword problemWith: aNewPassword login: aLogin) ifNotNil: [ :problem | Error signal: problem ].
	user password: aNewPassword; mustChange: false.
	self save.
	self revokeSessionsOf: aLogin except: (aTokenOrNil ifNotNil: [ :token | self hashOfToken: token ]).
	^ user
]

{ #category : 'clock' }
AXPLAccounts >> clock: aBlock [
	"Pour les tests : l'heure courante, rendue par aBlock."
	clock := aBlock
]

{ #category : 'users' }
AXPLAccounts >> createLogin: aLogin name: aName role: aRoleId sectors: aCollection password: aPasswordOrNil [
	"Un compte créé par un administrateur. Sans mot de passe donné, un mot
	de passe temporaire est tiré au hasard. Dans les deux cas, il se change
	à la première connexion. Rend login -> mot de passe temporaire (ou nil)."
	| login user temporary |
	login := self normalizedLogin: aLogin.
	(AXPLUser problemWithLogin: login) ifNotNil: [ :problem | Error signal: problem ].
	(self users includesKey: login) ifTrue: [ Error signal: 'L''identifiant « ' , login , ' » est déjà pris.' ].
	(AXPLRole isKnown: aRoleId) ifFalse: [ Error signal: 'Rôle inconnu : ' , aRoleId printString , '.' ].
	temporary := aPasswordOrNil ifNil: [ AXPLPassword temporaryPassword ].
	aPasswordOrNil ifNotNil: [
		(AXPLPassword problemWith: aPasswordOrNil login: login) ifNotNil: [ :problem | Error signal: problem ] ].
	user := AXPLUser new
		login: login;
		name: (self normalizedName: aName);
		role: aRoleId;
		sectors: (aCollection ifNil: [ #() ]);
		mustChange: true;
		created: self now printString;
		yourself.
	user password: temporary.
	self users at: login put: user.
	self save.
	^ user -> (aPasswordOrNil ifNil: [ temporary ])
]

{ #category : 'accessing' }
AXPLAccounts >> file [
	^ directory / 'utilisateurs.ston'
]

{ #category : 'sessions' }
AXPLAccounts >> hashOfToken: aToken [
	^ (AXPLPassword sha256: aToken asString utf8Encoded) hex
]

{ #category : 'testing' }
AXPLAccounts >> isEmpty [
	^ self users isEmpty
]

{ #category : 'sessions' }
AXPLAccounts >> isLocked: aLogin [
	| entry |
	entry := failures at: aLogin ifAbsent: [ ^ false ].
	^ (entry at: 2) notNil and: [ self now < (entry at: 2) ]
]

{ #category : 'sessions' }
AXPLAccounts >> login: aLogin password: aPassword agent: anAgentString [
	"Ouvre une session : rend le jeton à donner au navigateur (une seule
	fois), sinon signale une erreur en français."
	| login user token |
	login := self normalizedLogin: aLogin.
	(self isLocked: login) ifTrue: [
		Error signal: 'Trop d''essais pour ce compte : réessayez dans quelques minutes.' ].
	user := self userNamed: login.
	user
		ifNil: [
			"Le même calcul qu'un vrai compte : la durée de la réponse ne dit
			pas si l'identifiant existe."
			AXPLPassword hash: aPassword asString salt: '00' iterations: AXPLPassword iterations ]
		ifNotNil: [
			((user checkPassword: aPassword) and: [ user active ]) ifTrue: [
				failures removeKey: login ifAbsent: [ ].
				token := AXPLPassword randomHex: 32.
				self purgeExpiredSessions.
				sessions
					at: (self hashOfToken: token)
					put: (AXPLSession login: login tokenHash: (self hashOfToken: token) agent: anAgentString at: self now).
				user lastLogin: self now printString.
				self save.
				^ token ] ].
	self noteFailureOf: login.
	Error signal: 'Identifiant ou mot de passe incorrect.'
]

{ #category : 'sessions' }
AXPLAccounts >> logout: aToken [
	aToken ifNotNil: [ sessions removeKey: (self hashOfToken: aToken) ifAbsent: [ ] ]
]

{ #category : 'private' }
AXPLAccounts >> normalizedLogin: aLogin [
	^ aLogin isString
		ifTrue: [ aLogin trimBoth asLowercase ]
		ifFalse: [ '' ]
]

{ #category : 'private' }
AXPLAccounts >> normalizedName: aName [
	| name |
	name := aName isString ifTrue: [ aName trimBoth ] ifFalse: [ '' ].
	name size > 80 ifTrue: [ Error signal: 'Le nom a au plus 80 caractères.' ].
	^ name
]

{ #category : 'sessions' }
AXPLAccounts >> noteFailureOf: aLogin [
	| entry |
	entry := failures at: aLogin ifAbsentPut: [ Array with: 0 with: nil ].
	entry at: 1 put: (entry at: 1) + 1.
	(entry at: 1) >= self class maximumFailures ifTrue: [
		entry at: 1 put: 0.
		entry at: 2 put: self now + self class lockDuration ]
]

{ #category : 'clock' }
AXPLAccounts >> now [
	^ clock ifNil: [ DateAndTime now ] ifNotNil: [ clock value ]
]

{ #category : 'sessions' }
AXPLAccounts >> purgeExpiredSessions [
	| now |
	now := self now.
	(sessions values select: [ :each | each isExpiredAt: now ]) do: [ :each |
		sessions removeKey: each tokenHash ]
]

{ #category : 'users' }
AXPLAccounts >> resetPasswordOf: aLogin [
	"Par un administrateur : un mot de passe temporaire, à changer à la
	prochaine connexion ; les sessions du compte sont fermées."
	| user temporary |
	user := self userNamed: aLogin.
	user ifNil: [ Error signal: 'Compte inconnu : ' , aLogin asString , '.' ].
	temporary := AXPLPassword temporaryPassword.
	user password: temporary; mustChange: true.
	failures removeKey: user login ifAbsent: [ ].
	self save.
	self revokeSessionsOf: user login except: nil.
	^ temporary
]

{ #category : 'sessions' }
AXPLAccounts >> revokeSession: anId [
	| session |
	session := sessions values detect: [ :each | each id = anId ] ifNone: [
		Error signal: 'Cette session est déjà fermée.' ].
	sessions removeKey: session tokenHash.
	^ session
]

{ #category : 'sessions' }
AXPLAccounts >> revokeSessionsOf: aLogin except: aTokenHashOrNil [
	(sessions values select: [ :each | each login = aLogin and: [ each tokenHash ~= aTokenHashOrNil ] ])
		do: [ :each | sessions removeKey: each tokenHash ]
]

{ #category : 'persistence' }
AXPLAccounts >> save [
	"Écrit dans un fichier voisin, puis le met à la place : une coupure
	pendant l'écriture ne perd pas les comptes."
	| temporary |
	directory ensureCreateDirectory.
	temporary := directory / 'utilisateurs.ston.tmp'.
	temporary ensureDelete.
	temporary writeStreamDo: [ :stream |
		stream nextPutAll: (STON toStringPretty: ((self users values asSortedCollection: [ :a :b | a login <= b login ])
			collect: [ :each | each asStorage ]) asArray) ].
	self file ensureDelete.
	temporary renameTo: self file basename
]

{ #category : 'sessions' }
AXPLAccounts >> sessionFor: aToken [
	"La session de ce jeton si elle est encore valable (elle est prolongée),
	sinon nil."
	^ self sessionFor: aToken touch: true
]

{ #category : 'sessions' }
AXPLAccounts >> sessionFor: aToken touch: aBoolean [
	"La session de ce jeton si elle est encore valable, sinon nil. Sans
	touch, elle n'est pas prolongée (le canal en direct : une page ouverte
	sans rien faire expire quand même)."
	| session now |
	aToken isEmptyOrNil ifTrue: [ ^ nil ].
	session := sessions at: (self hashOfToken: aToken) ifAbsent: [ ^ nil ].
	now := self now.
	(session isExpiredAt: now) ifTrue: [
		sessions removeKey: session tokenHash.
		^ nil ].
	aBoolean ifTrue: [ session touch: now ].
	^ session
]

{ #category : 'sessions' }
AXPLAccounts >> sessions [
	self purgeExpiredSessions.
	^ sessions values asSortedCollection: [ :a :b | a login <= b login ]
]

{ #category : 'private' }
AXPLAccounts >> setDirectory: aDirectory [
	directory := aDirectory asFileReference.
	sessions := Dictionary new.
	failures := Dictionary new
]

{ #category : 'users' }
AXPLAccounts >> setupLogin: aLogin name: aName password: aPassword [
	"Le premier compte, administrateur, choisi par la personne qui installe
	AXΨL. Refusé dès qu'un compte existe."
	| login user |
	self isEmpty ifFalse: [ Error signal: 'AXΨL est déjà installé : connectez-vous.' ].
	login := self normalizedLogin: aLogin.
	(AXPLUser problemWithLogin: login) ifNotNil: [ :problem | Error signal: problem ].
	(AXPLPassword problemWith: aPassword login: login) ifNotNil: [ :problem | Error signal: problem ].
	user := AXPLUser new
		login: login;
		name: (self normalizedName: aName);
		role: 'administrateur';
		created: self now printString;
		yourself.
	user password: aPassword.
	self users at: login put: user.
	self save.
	^ user
]

{ #category : 'users' }
AXPLAccounts >> update: aLogin with: aDictionary by: anActingUserOrNil [
	"Nom, rôle, compte actif, domaines d'activité. Il reste toujours un
	administrateur actif ; on ne désactive pas son propre compte."
	| user role active |
	user := self userNamed: aLogin.
	user ifNil: [ Error signal: 'Compte inconnu : ' , aLogin asString , '.' ].
	role := aDictionary at: #role ifAbsent: [ user role ].
	(AXPLRole isKnown: role) ifFalse: [ Error signal: 'Rôle inconnu : ' , role printString , '.' ].
	active := aDictionary at: #active ifAbsent: [ user active ].
	(active == true or: [ active == false ]) ifFalse: [ Error signal: 'Compte actif : oui ou non.' ].
	(anActingUserOrNil notNil and: [ anActingUserOrNil login = user login and: [ active not ] ])
		ifTrue: [ Error signal: 'Vous ne pouvez pas désactiver votre propre compte.' ].
	(user isAdministrator
		and: [ (active and: [ (AXPLRole permissionsOf: role) includes: 'administration' ]) not
		and: [ (self activeAdministratorsExcept: user login) isEmpty ] ])
		ifTrue: [ Error signal: 'Il faut garder au moins un administrateur actif.' ].
	(aDictionary includesKey: #name) ifTrue: [ user name: (self normalizedName: (aDictionary at: #name)) ].
	(aDictionary includesKey: #sectors) ifTrue: [ user sectors: ((aDictionary at: #sectors) ifNil: [ #() ]) ].
	user role: role; active: active.
	self save.
	active ifFalse: [ self revokeSessionsOf: user login except: nil ].
	^ user
]

{ #category : 'sessions' }
AXPLAccounts >> userForToken: aToken [
	"L'utilisateur connecté avec ce jeton, s'il est toujours actif."
	^ self userForToken: aToken touch: true
]

{ #category : 'sessions' }
AXPLAccounts >> userForToken: aToken touch: aBoolean [
	| session user |
	session := self sessionFor: aToken touch: aBoolean.
	session ifNil: [ ^ nil ].
	user := self userNamed: session login.
	(user notNil and: [ user active ]) ifFalse: [
		sessions removeKey: session tokenHash ifAbsent: [ ].
		^ nil ].
	^ user
]

{ #category : 'users' }
AXPLAccounts >> userNamed: aLogin [
	^ self users at: (self normalizedLogin: aLogin) ifAbsent: [ nil ]
]

{ #category : 'users' }
AXPLAccounts >> users [
	"login -> AXPLUser, lus une fois dans le fichier."
	^ users ifNil: [
		users := Dictionary new.
		self file exists ifTrue: [
			(STON fromString: self file contents) do: [ :each |
				| user |
				user := AXPLUser fromStorage: each.
				users at: user login put: user ] ].
		users ]
]

{ #category : 'users' }
AXPLAccounts >> usersJson [
	^ ((self users values asSortedCollection: [ :a :b | a login <= b login ])
		collect: [ :each | each asJson ]) asArray
]
