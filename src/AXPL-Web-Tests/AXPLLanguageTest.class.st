"
La langue de l'interface, gardée avec chaque compte : l'administrateur
peut travailler en anglais pendant qu'un concepteur garde le français.
"
Class {
	#name : 'AXPLLanguageTest',
	#superclass : 'TestCase',
	#instVars : [
		'server'
	],
	#category : 'AXPL-Web-Tests',
	#package : 'AXPL-Web-Tests'
}

{ #category : 'running' }
AXPLLanguageTest >> setUp [
	super setUp.
	server := AXPLWebServer new
		targetObject: ClientHopital new;
		dossiersDirectory: FileSystem memory / 'axpl' / 'dossiers';
		yourself.
	server accounts setupLogin: 'admin' name: 'Admin' password: 'un-bon-mot-de-passe'.
	server accounts createLogin: 'hery' name: 'Hery' role: 'concepteur' sectors: #() password: 'Un-secret-solide-1'
]

{ #category : 'tests' }
AXPLLanguageTest >> testChaqueCompteGardeSaLangue [
	| reread |
	self assert: (server accounts userNamed: 'admin') language isNil.
	(server accounts userNamed: 'admin') language: 'en'.
	(server accounts userNamed: 'hery') language: 'fr'.
	server accounts save.
	self assert: ((server accounts userNamed: 'admin') asJson at: #language) equals: 'en'.
	"Relus depuis le fichier des comptes."
	reread := AXPLAccounts on: server dossiersDirectory parent / 'axpl-utilisateurs'.
	self assert: (reread userNamed: 'admin') language equals: 'en'.
	self assert: (reread userNamed: 'hery') language equals: 'fr'.
	"Revenir au choix du navigateur."
	(server accounts userNamed: 'admin') language: nil.
	self assert: (server accounts userNamed: 'admin') language isNil
]

{ #category : 'tests' }
AXPLLanguageTest >> testUneLangueInconnueEstRefusee [
	self should: [ (server accounts userNamed: 'admin') language: 'de' ] raise: Error.
	self assert: (server accounts userNamed: 'admin') language isNil.
	"Le droit : toute personne connectée choisit la sienne."
	self assert: (server requiredPermissionFor: (ZnRequest post: 'http://127.0.0.1/api/me/language')) equals: #signedIn
]
