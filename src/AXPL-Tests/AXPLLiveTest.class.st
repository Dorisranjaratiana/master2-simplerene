"
Le canal en direct (AXPLLive) : une modification réveille aussitôt la
page qui attend, d'où qu'elle vienne — le moteur Ψ appelé depuis le
Playground, le code recompilé, ou AXPLLive changed.
"
Class {
	#name : 'AXPLLiveTest',
	#superclass : 'TestCase',
	#instVars : [
		'live'
	],
	#category : 'AXPL-Tests',
	#package : 'AXPL-Tests'
}

{ #category : 'running' }
AXPLLiveTest >> setUp [
	super setUp.
	live := AXPLLive new
]

{ #category : 'tests' }
AXPLLiveTest >> testSansNouveauLaPageAttendPuisRepondVide [
	| answer start |
	start := Time millisecondClockValue.
	answer := live waitAfter: 0 timeout: 50 milliSeconds.
	self assert: Time millisecondClockValue - start >= 40.
	self assert: (answer at: #events) isEmpty.
	self assert: (answer at: #version) equals: 0.
	self deny: (answer at: #missed)
]

{ #category : 'tests' }
AXPLLiveTest >> testSansVersionLaPageApprendLaVersionToutDeSuite [
	| answer |
	live publish: (Dictionary new at: #kind put: 'pharo'; yourself).
	answer := live waitAfter: -1 timeout: 5 seconds.
	self assert: (answer at: #version) equals: 1.
	self assert: (answer at: #events) isEmpty.
	self assert: (answer at: #epoch) equals: live epoch
]

{ #category : 'tests' }
AXPLLiveTest >> testUneModificationReveilleAussitotLaPageQuiAttend [
	"La page attend (jusqu'à 5 s) ; la modification la réveille tout de
	suite : bien avant la fin de l'attente."
	| answer done start elapsed |
	done := Semaphore new.
	[ answer := live waitAfter: 0 timeout: 5 seconds. done signal ] fork.
	Processor yield.
	(Delay forMilliseconds: 20) wait.
	start := Time millisecondClockValue.
	live publish: (Dictionary new at: #kind put: 'psi'; at: #text put: 'Création : Remarque'; yourself).
	self deny: (done waitTimeoutMilliseconds: 2000).
	elapsed := Time millisecondClockValue - start.
	self assert: elapsed < 500.
	self assert: (answer at: #version) equals: 1.
	self assert: ((answer at: #events) collect: [ :each | each at: #text ]) asArray equals: #( 'Création : Remarque' )
]

{ #category : 'tests' }
AXPLLiveTest >> testUnePageEnRetardRecoitToutCeQuiAChange [
	live publish: (Dictionary new at: #kind put: 'a'; yourself).
	live publish: (Dictionary new at: #kind put: 'b'; yourself).
	live publish: (Dictionary new at: #kind put: 'c'; yourself).
	self assert: (((live waitAfter: 1 timeout: 1 seconds) at: #events) collect: [ :each | each at: #kind ]) asArray
		equals: #( 'b' 'c' ).
	"Une version plus récente que celle de Pharo : l'image a redémarré."
	self assert: ((live waitAfter: 99 timeout: 1 seconds) at: #missed)
]

{ #category : 'tests' }
AXPLLiveTest >> testOnNeGardeQueLesDerniers [
	| answer |
	AXPLLive keep + 5 timesRepeat: [ live publish: (Dictionary new at: #kind put: 'x'; yourself) ].
	answer := live waitAfter: 0 timeout: 1 seconds.
	self assert: (answer at: #events) size equals: AXPLLive keep.
	"Les cinq premiers sont perdus : la page se remet entièrement à jour."
	self assert: (answer at: #missed)
]

{ #category : 'tests' }
AXPLLiveTest >> testLeMoteurPsiPublieChaqueIntercession [
	"Le Playground appelle le moteur Ψ : la modification est publiée."
	| engine before events |
	engine := (AXPLFramework for: ClientHopital new) psiEngine.
	before := AXPLLive default version.
	engine createField: 'Remarque en direct' type: SRStringDescription level: #expert.
	engine undoLast.
	events := ((AXPLLive default waitAfter: before timeout: 1 seconds) at: #events) asArray.
	self assert: (events collect: [ :each | each at: #kind ]) asArray equals: #( 'psi' 'psi' ).
	self assert: (events first at: #text) equals: 'Création : Remarque en direct'.
	self assert: ((events last at: #text) beginsWith: 'Annulation')
]

{ #category : 'tests' }
AXPLLiveTest >> testPendantUneRequeteRienNEstPublieTouteSeule [
	"Pendant une requête web, le serveur publie lui-même, une fois, à la
	fin : le moteur Ψ ne fait que le noter."
	| engine before note |
	engine := (AXPLFramework for: ClientHopital new) psiEngine.
	before := AXPLLive default version.
	note := Dictionary new.
	AXPLLiveRequest value: note during: [
		engine createField: 'Pendant la requête' type: SRStringDescription level: #expert ].
	self assert: AXPLLive default version equals: before.
	self assert: (note at: #changed ifAbsent: [ false ])
]

{ #category : 'tests' }
AXPLLiveTest >> testUnChangementDeCodeEstPublie [
	"Modification à chaud : une méthode compilée dans une classe qui se
	décrit pour AXΨL est publiée aussitôt."
	| before events |
	live watchCode.
	before := live version.
	[ ClientHopital compile: 'axplLiveProbe ^ 42' classified: 'axpl-live-test'.
	  events := ((live waitAfter: before timeout: 1 seconds) at: #events) asArray ]
		ensure: [
			ClientHopital removeSelector: #axplLiveProbe.
			live unwatchCode ].
	self assert: (events anySatisfy: [ :each |
		(each at: #kind) = 'code' and: [ ((each at: #text) ifNil: [ '' ]) includesSubstring: 'ClientHopital>>axplLiveProbe' ] ])
]
