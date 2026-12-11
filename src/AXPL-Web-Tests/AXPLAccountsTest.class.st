"
M10 — comptes, mots de passe, sessions (AXPLAccounts, AXPLPassword,
AXPLRole, AXPLUser), sans serveur HTTP. Peu d'itérations PBKDF2 pour aller
vite, sauf dans le test qui mesure la vraie durée.
"
Class {
	#name : 'AXPLAccountsTest',
	#superclass : 'TestCase',
	#instVars : [
		'accounts',
		'now',
		'directory'
	],
	#category : 'AXPL-Web-Tests',
	#package : 'AXPL-Web-Tests'
}

{ #category : 'running' }
AXPLAccountsTest >> setUp [
	super setUp.
	AXPLPassword iterations: 3.
	directory := FileSystem memory / 'utilisateurs'.
	now := DateAndTime year: 2026 month: 12 day: 6 hour: 9 minute: 0 second: 0.
	accounts := AXPLAccounts on: directory.
	accounts clock: [ now ]
]

{ #category : 'running' }
AXPLAccountsTest >> tearDown [
	AXPLPassword iterations: nil.
	super tearDown
]

{ #category : 'tests' }
AXPLAccountsTest >> testHmacEtPbkdf2SuiventLesValeursDeReference [
	"RFC 7914 §11 (PBKDF2-HMAC-SHA256, P=passwd, S=salt, c=1), et des
	valeurs calculées par Python (hashlib, hmac)."
	self
		assert: (AXPLPassword hmac: 'key' utf8Encoded message: 'The quick brown fox jumps over the lazy dog' utf8Encoded) hex
		equals: 'f7bc83f430538424b13298e6aa6fb143ef4d59a14946175997479dbc2d1a3cd8'.
	self
		assert: (AXPLPassword pbkdf2: 'passwd' utf8Encoded salt: 'salt' utf8Encoded iterations: 1) hex
		equals: '55ac046e56e3089fec1691c22544b605f94185216dde0465e68b9d57c20dacbc'.
	self
		assert: (AXPLPassword pbkdf2: 'password' utf8Encoded salt: 'salt' utf8Encoded iterations: 2) hex
		equals: 'ae4d0c95af6b46d32d0adff928f06dd02a303f8ef3c251dfd6e2d85a95474c43'.
	self
		assert: (AXPLPassword hash: 'mot-de-passe-é' salt: '00ff10' iterations: 3)
		equals: 'cf46dc0e1ce075acfd4028a51778bab92aaa8c5cdaa1dbd8f3d15616315680b8'
]

{ #category : 'tests' }
AXPLAccountsTest >> testLaConnexionResteRapideAuNombreNormalDIterations [
	"La vraie durée d'une vérification : elle se fait à chaque connexion."
	| time |
	AXPLPassword iterations: nil.
	time := [ AXPLPassword hash: 'un mot de passe' salt: 'a1b2c3d4' iterations: AXPLPassword iterations ] timeToRun.
	self assert: time < 3 seconds description: 'PBKDF2 trop lent : ' , time printString
]

{ #category : 'tests' }
AXPLAccountsTest >> testLaPremiereInstallationCreeLAdministrateur [
	| user token |
	self assert: accounts isEmpty.
	self should: [ accounts setupLogin: 'Admin' name: 'Doris' password: 'court' ] raise: Error.
	"Au moins 12 caractères (EX-01-02) : 11 ne suffisent pas."
	self should: [ accounts setupLogin: 'Admin' name: 'Doris' password: 'onze-caract' ] raise: Error.
	self should: [ accounts setupLogin: 'Admin' name: 'Doris' password: 'admin' ] raise: Error.
	self should: [ accounts setupLogin: 'é' name: 'Doris' password: 'un-bon-mot-de-passe' ] raise: Error.
	user := accounts setupLogin: ' Admin ' name: ' Doris ' password: 'un-bon-mot-de-passe'.
	self assert: user login equals: 'admin'.
	self assert: user name equals: 'Doris'.
	self assert: user role equals: 'administrateur'.
	self deny: user mustChange.
	"Une seule fois."
	self should: [ accounts setupLogin: 'autre' name: '' password: 'un-bon-mot-de-passe' ] raise: Error.
	token := accounts login: 'ADMIN' password: 'un-bon-mot-de-passe' agent: 'test'.
	self assert: (accounts userForToken: token) equals: user.
	self assert: (accounts userForToken: 'faux') isNil.
	accounts logout: token.
	self assert: (accounts userForToken: token) isNil
]

{ #category : 'tests' }
AXPLAccountsTest >> testLeFichierNeContientNiMotDePasseNiJeton [
	| token contents again |
	accounts setupLogin: 'admin' name: 'Doris' password: 'secret-tres-long'.
	token := accounts login: 'admin' password: 'secret-tres-long' agent: 'test'.
	contents := (directory / 'utilisateurs.ston') contents.
	self deny: (contents includesSubstring: 'secret-tres-long').
	self deny: (contents includesSubstring: token).
	self assert: (contents includesSubstring: 'admin').
	"Relu par un autre AXPLAccounts (un redémarrage) : le compte existe,
	la session non (elle n'était qu'en mémoire)."
	again := AXPLAccounts on: directory.
	self deny: again isEmpty.
	self assert: (again userForToken: token) isNil.
	self assert: (again userForToken: (again login: 'admin' password: 'secret-tres-long' agent: 'test')) login equals: 'admin'
]

{ #category : 'tests' }
AXPLAccountsTest >> testLeMauvaisMotDePasseEstRefuseSansDireSiLeCompteExiste [
	| unknown wrong |
	accounts setupLogin: 'admin' name: '' password: 'un-bon-mot-de-passe'.
	unknown := [ accounts login: 'personne' password: 'x' agent: '' ] on: Error do: [ :err | err messageText ].
	wrong := [ accounts login: 'admin' password: 'x' agent: '' ] on: Error do: [ :err | err messageText ].
	self assert: unknown equals: 'Identifiant ou mot de passe incorrect.'.
	self assert: wrong equals: unknown
]

{ #category : 'tests' }
AXPLAccountsTest >> testLesRolesDonnentLeursPermissions [
	self assert: (AXPLRole permissionsOf: 'administrateur') asSet equals: AXPLRole permissions asSet.
	self assert: (AXPLRole permissionsOf: 'lecteur') equals: #( 'lecture' ).
	self assert: ((AXPLRole permissionsOf: 'concepteur') includes: 'publication').
	self deny: ((AXPLRole permissionsOf: 'agent') includes: 'publication').
	self deny: ((AXPLRole permissionsOf: 'agent') includes: 'suppression').
	self assert: ((AXPLRole permissionsOf: 'valideur') includes: 'validation').
	self should: [ AXPLRole permissionsOf: 'pirate' ] raise: Error.
	self assert: (AXPLRole all collect: [ :each | each at: #id ]) equals: AXPLRole ids.
	self assert: (AXPLRole titleOfPermission: 'suppression') equals: 'supprimer des dossiers'
]

{ #category : 'tests' }
AXPLAccountsTest >> testLaSessionExpireSansActivite [
	| token |
	accounts setupLogin: 'admin' name: '' password: 'un-bon-mot-de-passe'.
	token := accounts login: 'admin' password: 'un-bon-mot-de-passe' agent: ''.
	now := now + 20 minutes.
	self assert: (accounts userForToken: token) notNil.
	"Chaque requête la prolonge…"
	now := now + 20 minutes.
	self assert: (accounts userForToken: token) notNil.
	"… mais pas au-delà de 30 minutes sans rien faire."
	now := now + 31 minutes.
	self assert: (accounts userForToken: token) isNil.
	"Ni plus de 12 heures après la connexion, même avec une requête toutes
	les 20 minutes."
	token := accounts login: 'admin' password: 'un-bon-mot-de-passe' agent: ''.
	1 to: 39 do: [ :step |
		now := now + 20 minutes.
		step < 36 ifTrue: [ self assert: (accounts userForToken: token) notNil ] ].
	self assert: (accounts userForToken: token) isNil
]

{ #category : 'tests' }
AXPLAccountsTest >> testCinqEssaisFauxBloquentLeCompteQuinzeMinutes [
	| message |
	accounts setupLogin: 'admin' name: '' password: 'un-bon-mot-de-passe'.
	5 timesRepeat: [ self should: [ accounts login: 'admin' password: 'faux' agent: '' ] raise: Error ].
	"Même le bon mot de passe est refusé pendant 15 minutes."
	message := [ accounts login: 'admin' password: 'un-bon-mot-de-passe' agent: '' ] on: Error do: [ :err | err messageText ].
	self assert: (message includesSubstring: 'Trop d''essais').
	now := now + 14 minutes.
	message := [ accounts login: 'admin' password: 'un-bon-mot-de-passe' agent: '' ] on: Error do: [ :err | err messageText ].
	self assert: (message includesSubstring: 'Trop d''essais').
	now := now + 2 minutes.
	self assert: (accounts login: 'admin' password: 'un-bon-mot-de-passe' agent: '') notNil
]

{ #category : 'tests' }
AXPLAccountsTest >> testUnAdministrateurGereLesComptes [
	| admin created agent token adminToken temporary |
	admin := accounts setupLogin: 'admin' name: 'Doris' password: 'un-bon-mot-de-passe'.
	adminToken := accounts login: 'admin' password: 'un-bon-mot-de-passe' agent: ''.
	"Sans mot de passe donné : un mot de passe temporaire, à changer."
	created := accounts createLogin: 'rakoto' name: 'Jean Rakoto' role: 'agent' sectors: #() password: nil.
	agent := created key.
	temporary := created value.
	self assert: temporary size equals: 12.
	self assert: agent mustChange.
	self should: [ accounts createLogin: 'rakoto' name: '' role: 'agent' sectors: #() password: nil ] raise: Error.
	self should: [ accounts createLogin: 'autre' name: '' role: 'pirate' sectors: #() password: nil ] raise: Error.
	token := accounts login: 'rakoto' password: temporary agent: ''.
	"Il change son mot de passe : l'actuel d'abord, puis un nouveau valable."
	self should: [ accounts changePasswordOf: 'rakoto' current: 'faux' new: 'nouveau-mot-de-passe' keeping: token ] raise: Error.
	self should: [ accounts changePasswordOf: 'rakoto' current: temporary new: 'court' keeping: token ] raise: Error.
	accounts changePasswordOf: 'rakoto' current: temporary new: 'nouveau-mot-de-passe' keeping: token.
	self deny: agent mustChange.
	self assert: (accounts userForToken: token) equals: agent.
	"Réinitialisé par l'administrateur : ses sessions sont fermées."
	temporary := accounts resetPasswordOf: 'rakoto'.
	self assert: (accounts userForToken: token) isNil.
	self assert: agent mustChange.
	token := accounts login: 'rakoto' password: temporary agent: ''.
	"Désactivé : ses sessions sont fermées et il ne se connecte plus."
	accounts update: 'rakoto' with: (Dictionary new at: #active put: false; yourself) by: admin.
	self assert: (accounts userForToken: token) isNil.
	self should: [ accounts login: 'rakoto' password: temporary agent: '' ] raise: Error.
	"Le seul administrateur ne se désactive pas et ne perd pas son rôle."
	self should: [ accounts update: 'admin' with: (Dictionary new at: #active put: false; yourself) by: admin ] raise: Error.
	self should: [ accounts update: 'admin' with: (Dictionary new at: #role put: 'agent'; yourself) by: nil ] raise: Error.
	accounts update: 'rakoto' with: (Dictionary new at: #active put: true; at: #role put: 'administrateur'; yourself) by: admin.
	accounts update: 'admin' with: (Dictionary new at: #role put: 'concepteur'; yourself) by: nil.
	self assert: admin role equals: 'concepteur'.
	self assert: (accounts userForToken: adminToken) equals: admin.
	self deny: ((accounts userForToken: adminToken) can: 'administration')
]

{ #category : 'tests' }
AXPLAccountsTest >> testUnCompteRestreintNeVoitQueSesDomaines [
	| user |
	user := AXPLUser new login: 'infirmier'; role: 'agent'; yourself.
	self deny: user isRestricted.
	self assert: (user canSeeSector: nil).
	user sectors: #( 'hopital' ).
	self assert: (user canSeeSector: 'hopital').
	self deny: (user canSeeSector: 'ecole').
	self deny: (user canSeeSector: nil)
]
