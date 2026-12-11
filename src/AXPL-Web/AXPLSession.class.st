"
M10 — une session ouverte par une connexion. Le navigateur garde un jeton
aléatoire (cookie HttpOnly) ; le serveur n'en garde que l'empreinte
SHA-256 : une copie de sa mémoire ne suffit pas pour se faire passer pour
quelqu'un. id est un identifiant public, pour que l'administrateur la
désigne (révocation) sans voir le jeton.

Elle expire après 2 heures sans requête, et 12 heures après la connexion.
Les sessions ne sont gardées qu'en mémoire : redémarrer Pharo déconnecte
tout le monde.
"
Class {
	#name : 'AXPLSession',
	#superclass : 'Object',
	#instVars : [
		'id',
		'tokenHash',
		'login',
		'created',
		'lastSeen',
		'agent'
	],
	#category : 'AXPL-Web',
	#package : 'AXPL-Web'
}

{ #category : 'settings' }
AXPLSession class >> idleTimeout [
	^ 30 minutes
]

{ #category : 'settings' }
AXPLSession class >> lifetime [
	^ 12 hours
]

{ #category : 'instance creation' }
AXPLSession class >> login: aLogin tokenHash: aHashHex agent: anAgentString at: aDateAndTime [
	^ self new setLogin: aLogin tokenHash: aHashHex agent: anAgentString at: aDateAndTime
]

{ #category : 'converting' }
AXPLSession >> asJson [
	^ Dictionary new
		at: #id put: id;
		at: #login put: login;
		at: #created put: created printString;
		at: #lastSeen put: lastSeen printString;
		at: #agent put: agent;
		yourself
]

{ #category : 'accessing' }
AXPLSession >> id [
	^ id
]

{ #category : 'testing' }
AXPLSession >> isExpiredAt: aDateAndTime [
	^ aDateAndTime - lastSeen > self class idleTimeout
		or: [ aDateAndTime - created > self class lifetime ]
]

{ #category : 'accessing' }
AXPLSession >> login [
	^ login
]

{ #category : 'private' }
AXPLSession >> setLogin: aLogin tokenHash: aHashHex agent: anAgentString at: aDateAndTime [
	id := AXPLPassword randomHex: 8.
	login := aLogin.
	tokenHash := aHashHex.
	agent := (anAgentString ifNil: [ '' ]) truncateTo: 200.
	created := aDateAndTime.
	lastSeen := aDateAndTime
]

{ #category : 'accessing' }
AXPLSession >> tokenHash [
	^ tokenHash
]

{ #category : 'accessing' }
AXPLSession >> touch: aDateAndTime [
	lastSeen := aDateAndTime
]
