"
M14 — paramètres de l'organisation, sauvegarde et restauration, état du
serveur.
"
Class {
	#name : 'AXPLSettingsTest',
	#superclass : 'TestCase',
	#instVars : [
		'server'
	],
	#category : 'AXPL-Web-Tests',
	#package : 'AXPL-Web-Tests'
}

{ #category : 'helpers' }
AXPLSettingsTest >> dossier: anId nom: aName [
	server createDossier: anId.
	server dossier: anId change: [
		server writeField: (AXPLFakeWebRequest withJson: '{"label":"Nom","value":"' , aName , '"}') ].
	server dossier: anId do: [ server saveDossier: anId ]
]

{ #category : 'helpers' }
AXPLSettingsTest >> found: aText [
	| filter |
	filter := Dictionary new at: #sort put: 'id'; yourself.
	aText ifNotEmpty: [ filter at: #q put: aText ].
	^ ((server searchJson: filter) at: #dossiers)
		collect: [ :each | each at: #id ]
]

{ #category : 'helpers' }
AXPLSettingsTest >> viaJson: aDictionary [
	"Comme une requête : écrit en JSON puis relu avec des clés Symbol."
	^ (NeoJSONReader on: (NeoJSONWriter toString: aDictionary) readStream)
		propertyNamesAsSymbols: true;
		next
]

{ #category : 'running' }
AXPLSettingsTest >> setUp [
	super setUp.
	server := AXPLWebServer new
		targetObject: ClientHopital new;
		dossiersDirectory: FileSystem memory / 'axpl' / 'dossiers';
		authentication: false;
		yourself
]

{ #category : 'running' }
AXPLSettingsTest >> tearDown [
	AXPLCurrency default: nil.
	AXPLFormula rates: nil.
	super tearDown
]

{ #category : 'tests' }
AXPLSettingsTest >> testLesParametresSeVerifientEtSeRelisent [
	| json again |
	self assert: (server settings at: #currency) equals: 'MGA'.
	self assert: (server settings at: #country) equals: 'Madagascar'.
	json := server updateSettings: (Dictionary new
		at: #organisation put: '  Clinique Ambohimanarina  ';
		at: #currency put: 'EUR';
		at: #inconnu put: 'ignoré';
		yourself).
	self assert: (json at: #organisation) equals: 'Clinique Ambohimanarina'.
	self assert: (json at: #currency) equals: 'EUR'.
	self deny: (json includesKey: #inconnu).
	self assert: ((json at: #currencies) anySatisfy: [ :each | (each at: #code) = 'MGA' ]).
	"La devise par défaut des nouveaux montants suit."
	self assert: AXPLCurrency default equals: 'EUR'.
	"Refusé en français, et rien ne change."
	self
		should: [ server updateSettings: (Dictionary new at: #currency put: 'BTC'; at: #country put: 'France'; yourself) ]
		raise: Error
		withExceptionDo: [ :err | self assert: err messageText equals: 'Devise inconnue : « BTC ».' ].
	self
		should: [ server updateSettings: (Dictionary new at: #organisation put: (String new: 121 withAll: $a); yourself) ]
		raise: Error
		withExceptionDo: [ :err | self assert: err messageText equals: '« Nom de l''organisation » : 120 caractères au plus.' ].
	self assert: (server settings at: #country) equals: 'Madagascar'.
	"Relu par un autre serveur sur les mêmes fichiers."
	AXPLCurrency default: nil.
	again := AXPLWebServer new dossiersDirectory: server dossiersDirectory; yourself.
	self assert: (again settings at: #organisation) equals: 'Clinique Ambohimanarina'.
	self assert: AXPLCurrency default equals: 'EUR'
]

{ #category : 'tests' }
AXPLSettingsTest >> testSauvegarderPuisRestaurer [
	| backup result kept |
	server updateSettings: (Dictionary new at: #organisation put: 'Clinique'; yourself).
	self dossier: 'dupont' nom: 'Dupont'.
	server dossier: 'dupont' do: [
		server applyWorkflow: (Dictionary new at: #action put: 'soumettre'; yourself) to: 'dupont' ].
	backup := self viaJson: server backupJson.
	self assert: (backup at: #format) equals: 'axpl-sauvegarde'.
	self assert: (((backup at: #files) keys collect: [ :each | each asString ]) asSet
		includesAll: #( 'dossiers/dupont.ston' 'dossiers/statuts/dupont.ston' 'parametres.ston' )).
	"Après la sauvegarde : un autre dossier, et les paramètres changent."
	server updateSettings: (Dictionary new at: #organisation put: 'Autre'; yourself).
	self dossier: 'martin' nom: 'Martin'.
	self assert: (self found: '') asArray equals: #( 'dupont' 'martin' ).
	result := server restoreBackup: backup.
	self assert: (result at: #restored) equals: (backup at: #files) size.
	"Tout revient comme à la sauvegarde."
	self assert: (self found: '') asArray equals: #( 'dupont' ).
	self assert: (self found: 'dupont') asArray equals: #( 'dupont' ).
	self assert: ((server dossierInfo: 'dupont') at: #status) equals: 'soumis'.
	self assert: (server settings at: #organisation) equals: 'Clinique'.
	"L'état d'avant est gardé."
	kept := server dossiersDirectory parent / 'axpl-sauvegardes' / (result at: #kept).
	self assert: kept exists.
	self assert: (kept contents includesSubstring: 'dossiers/martin.ston')
]

{ #category : 'tests' }
AXPLSettingsTest >> testUneSauvegardeAbimeeNeToucheARien [
	| bad |
	self dossier: 'dupont' nom: 'Dupont'.
	self
		should: [ server restoreBackup: (Dictionary new at: #format put: 'autre'; yourself) ]
		raise: Error
		withExceptionDo: [ :err | self assert: err messageText equals: 'Ce fichier n''est pas une sauvegarde AXΨL.' ].
	#( '../dehors.ston' 'dossiers/../../dehors.ston' 'comptes/utilisateurs.ston' '/etc/passwd' ) do: [ :path |
		bad := Dictionary new
			at: #format put: 'axpl-sauvegarde';
			at: #files put: (Dictionary new
				at: #'dossiers/neuf.ston' put: 'abc' asByteArray base64Encoded;
				at: path asSymbol put: 'abc' asByteArray base64Encoded;
				yourself);
			yourself.
		self should: [ server restoreBackup: bad ] raise: Error ].
	"Rien n'a été effacé ni écrit."
	self assert: (server dossiersDirectory / 'dupont.ston') exists.
	self deny: (server dossiersDirectory / 'neuf.ston') exists.
	self deny: (server dossiersDirectory parent / 'axpl-sauvegardes') exists
]

{ #category : 'tests' }
AXPLSettingsTest >> testDroitsEtEtatDuServeur [
	| status |
	self assert: (server requiredPermissionFor: (ZnRequest get: 'http://127.0.0.1/api/settings')) equals: 'lecture'.
	self assert: (server requiredPermissionFor: (ZnRequest post: 'http://127.0.0.1/api/settings')) equals: 'administration'.
	self assert: (server requiredPermissionFor: (ZnRequest get: 'http://127.0.0.1/api/backup')) equals: 'administration'.
	self assert: (server requiredPermissionFor: (ZnRequest post: 'http://127.0.0.1/api/backup/restore')) equals: 'administration'.
	self assert: (server requiredPermissionFor: (ZnRequest get: 'http://127.0.0.1/api/status')) equals: 'administration'.
	self dossier: 'dupont' nom: 'Dupont'.
	status := server statusJson.
	self assert: (status at: #dossiers) equals: 1.
	self assert: (status at: #storage) size equals: 3.
	self assert: ((status at: #storage) first at: #bytes) > 0.
	self assert: (status at: #lastBackup) isNil.
	server backupResponse.
	self assert: (server statusJson at: #lastBackup) notNil
]

{ #category : 'tests - taux' }
AXPLSettingsTest >> testLesFormulesCitentDesTauxNommes [
	| formula |
	AXPLFormula rates: { 'TVA' -> 20. 'Remise fidélité' -> 5 }.
	formula := AXPLFormula parse: 'arrondi([Total HT] * {tva}; 2) - pourcentage([Total HT]; 10)'.
	self assert: formula rateNames equals: #( 'tva' ).
	self assert: formula references equals: #( 'Total HT' 'Total HT' ).
	self assert: (formula valueWith: [ :name | 1000 ] columns: [ :table :column | #() ]) equals: 100.
	self assert: ((AXPLFormula parse: '[a] * { Remise fidélité }') valueWith: [ :name | 200 ] columns: [ :t :c | #() ]) equals: 10.
	"Un taux inconnu donne une valeur vide, jamais une erreur."
	self assert: ((AXPLFormula parse: '[a] * {IR}') valueWith: [ :name | 200 ] columns: [ :t :c | #() ]) isNil.
	self
		should: [ AXPLFormula parse: '[a] * {TVA' ]
		raise: Error
		withExceptionDo: [ :err | self assert: err messageText equals: 'Formule « [a] * {TVA » : une accolade { n''est pas fermée.' ].
	self
		should: [ AXPLFormula parse: '[a] * { }' ]
		raise: Error
		withExceptionDo: [ :err | self assert: err messageText equals: 'Formule « [a] * { } » : un taux { } est vide.' ]
]

{ #category : 'tests - taux' }
AXPLSettingsTest >> testLesTauxSeReglentDansLesParametres [
	| json id |
	"Par défaut : TVA 20 %, appliquée dès la lecture des paramètres."
	self assert: ((server settings at: #taxes) collect: [ :each | each at: #name ]) asArray equals: #( 'TVA' ).
	self assert: (AXPLFormula rateNamed: 'tva') equals: 1 / 5.
	"La facture prête cite {TVA} : son calcul suit le taux réglé."
	id := (server addDocument: (Dictionary new at: #template put: 'facture'; yourself) toSector: ((server createSector: 'Boutique') at: #id)) at: #id.
	server createDossier: 'f-1' model: id.
	server dossier: 'f-1' change: [
		server writeField: (AXPLFakeWebRequest withJson: '{"label":"Articles","value":[{"Désignation":"Sac de riz","Quantité":2,"Prix unitaire":50000}]}') ].
	self assert: (self tvaOf: 'f-1') equals: 20000.
	json := server updateSettings: (self viaJson: (Dictionary new
		at: #taxes put: {
			Dictionary new at: #name put: ' TVA '; at: #rate put: '10,5'; yourself.
			Dictionary new at: #name put: 'IR'; at: #rate put: 2; yourself };
		yourself)).
	self assert: ((json at: #taxes) collect: [ :each | each at: #rate ]) asArray equals: #( 10.5 2 ).
	self assert: (self tvaOf: 'f-1') equals: 10500.
	"Relus par un autre serveur (redémarrage)."
	AXPLFormula rates: nil.
	self assert: (((AXPLWebServer new dossiersDirectory: server dossiersDirectory; yourself) settings at: #taxes) first at: #rate) equals: 10.5.
	self assert: (AXPLFormula rateNamed: 'TVA') equals: 21 / 200.
	"Refusés en français, et rien ne change."
	self
		should: [ server updateSettings: (self viaJson: (Dictionary new at: #taxes put: { Dictionary new at: #name put: 'TVA'; at: #rate put: 120; yourself }; yourself)) ]
		raise: Error
		withExceptionDo: [ :err | self assert: err messageText equals: 'Le taux « TVA » doit être un pourcentage entre 0 et 100.' ].
	self
		should: [ server updateSettings: (self viaJson: (Dictionary new at: #taxes put: {
			Dictionary new at: #name put: 'TVA'; at: #rate put: 20; yourself.
			Dictionary new at: #name put: 'tva'; at: #rate put: 5; yourself }; yourself)) ]
		raise: Error
		withExceptionDo: [ :err | self assert: err messageText equals: 'Le taux « tva » est en double.' ].
	self assert: (self tvaOf: 'f-1') equals: 10500
]

{ #category : 'helpers' }
AXPLSettingsTest >> tvaOf: anId [
	^ ((server dossier: anId do: [ server formJsonFor: #expert ]) at: #fields)
		detect: [ :f | (f at: #label) = 'TVA' ]
		ifFound: [ :f | f at: #value ]
		ifNone: [ nil ]
]
