"
EX-08-07 : un document archivé n'accepte plus de nouveaux dossiers ; ses
dossiers restent lisibles et exportables. Désarchivé, il s'utilise de
nouveau comme avant.
"
Class {
	#name : 'AXPLModelArchiveTest',
	#superclass : 'TestCase',
	#instVars : [
		'server'
	],
	#category : 'AXPL-Web-Tests',
	#package : 'AXPL-Web-Tests'
}

{ #category : 'helpers' }
AXPLModelArchiveTest >> json: aString [
	^ server jsonBodyOf: (AXPLFakeWebRequest withJson: aString)
]

{ #category : 'helpers' }
AXPLModelArchiveTest >> modelJsonOf: anId [
	^ server modelsJson detect: [ :each | (each at: #model) = anId ]
]

{ #category : 'helpers' }
AXPLModelArchiveTest >> restart [
	server := AXPLWebServer new
		targetObject: ClientHopital new;
		dossiersDirectory: server dossiersDirectory;
		authentication: false;
		yourself
]

{ #category : 'helpers' }
AXPLModelArchiveTest >> write: aLabel value: aJsonValue in: anId [
	^ server dossier: anId change: [
		server writeField: (AXPLFakeWebRequest withJson: '{"label":"' , aLabel , '","value":' , aJsonValue , '}') ]
]

{ #category : 'running' }
AXPLModelArchiveTest >> setUp [
	super setUp.
	server := AXPLWebServer new
		targetObject: ClientHopital new;
		dossiersDirectory: FileSystem memory / 'axpl' / 'dossiers';
		authentication: false;
		yourself
]

{ #category : 'tests' }
AXPLModelArchiveTest >> testUnDocumentArchiveNAcceptePlusDeDossier [
	| id answer csv |
	id := (server createDomain: (self json: '{"title":"Fiche","fields":[{"label":"Nom","type":"string"}]}')) at: #id.
	server createDossier: 'f-1' model: id.
	self write: 'Nom' value: '"Rabe"' in: 'f-1'.
	self assert: ((server dossier: 'f-1' do: [ server saveDossier: 'f-1' ]) at: #saved).
	self deny: ((self modelJsonOf: id) at: #archived).
	answer := server archiveDomain: id with: (self json: '{}').
	self assert: (answer at: #archived).
	self assert: ((self modelJsonOf: id) at: #archived).
	self assert: (((self modelJsonOf: id) at: #archive) includesKey: #at).
	"Création refusée : un nouveau dossier, ni une copie d'un ancien."
	self
		should: [ server createDossier: 'f-2' model: id ]
		raise: Error
		withExceptionDo: [ :err | self assert: (err messageText includesSubstring: 'est archivé') ].
	self should: [ server dossier: 'f-1' do: [ server saveDossier: 'f-1' as: 'f-3' ] ] raise: Error.
	self deny: (server fileForDossier: 'f-2') exists.
	self deny: (server fileForDossier: 'f-3') exists.
	"Ni une nouvelle version de sa description."
	answer := server updateDomain: id with: (self json: '{"title":"Fiche","fields":[{"label":"Nom","type":"string"},{"label":"Ville","type":"string"}]}').
	self assert: answer code equals: 409.
	self assert: (answer entity contents includesSubstring: 'désarchivez-le').
	self assert: (server domains at: id) version equals: 1.
	"Lecture possible : le dossier se lit, s'exporte, et suit son circuit."
	self assert: ((server dossier: 'f-1' do: [ server formJsonFor: #simple ]) at: #fields) notEmpty.
	csv := (server exportCsv: (Dictionary new at: #model put: id; yourself)) contents.
	self assert: (csv includesSubstring: 'Rabe').
	"Relu après un redémarrage : toujours archivé."
	self restart.
	self assert: ((self modelJsonOf: id) at: #archived).
	self should: [ server createDossier: 'f-2' model: id ] raise: Error.
	"Désarchivé : on y crée de nouveau des dossiers."
	answer := server archiveDomain: id with: (self json: '{"archived":false}').
	self deny: (answer at: #archived).
	self deny: ((self modelJsonOf: id) at: #archived).
	server createDossier: 'f-2' model: id.
	self assert: ((server updateDomain: id with: (self json: '{"title":"Fiche","fields":[{"label":"Nom","type":"string"},{"label":"Ville","type":"string"}]}')) at: #ok).
	self assert: (server domains at: id) version equals: 2
]

{ #category : 'tests' }
AXPLModelArchiveTest >> testArchiverUnDocumentInconnu [
	self assert: (server archiveDomain: 'inconnu' with: (self json: '{}')) code equals: 404.
	"Une classe décrite ne s'archive pas : elle n'est pas un document du web."
	self assert: (server archiveDomain: 'ClientHopital' with: (self json: '{}')) code equals: 404.
	self deny: ((self modelJsonOf: 'ClientHopital') at: #archived)
]

{ #category : 'tests' }
AXPLModelArchiveTest >> testSupprimerUnDocumentArchiveRetireSonEtat [
	| id |
	id := (server createDomain: (self json: '{"title":"Fiche","fields":[{"label":"Nom","type":"string"}]}')) at: #id.
	server archiveDomain: id with: (self json: '{}').
	self assert: (server fileForArchiveOf: id) exists.
	self assert: ((server deleteDomain: id) at: #ok).
	self deny: (server fileForArchiveOf: id) exists.
	"Recréé sous le même nom, il n'est pas archivé."
	id := (server createDomain: (self json: '{"title":"Fiche","fields":[{"label":"Nom","type":"string"}]}')) at: #id.
	self deny: ((self modelJsonOf: id) at: #archived)
]

{ #category : 'tests' }
AXPLModelArchiveTest >> testLeJournalNommeLArchivage [
	self assert: (AXPLWebServer auditTitles at: 'document.archiver') equals: 'Archivage d''un document'.
	self assert: (AXPLWebServer auditTitles at: 'document.desarchiver') equals: 'Désarchivage d''un document'.
	self assert: (AXPLWebServer auditTitles at: 'document.analyser') equals: 'Analyse d''impact d''une modification'
]
