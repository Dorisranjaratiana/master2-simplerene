"
Le canal en direct d'AXΨL : chaque modification est publiée ici, et les
pages ouvertes l'apprennent aussitôt (AXPLWebServer, GET /api/live) et se
mettent à jour seules, sans clic. Il prouve la réflexivité en direct :
une modification faite dans le Playground, pendant que le serveur tourne,
apparaît dans le navigateur dans la seconde.

Ce qui publie :
  - le moteur Ψ (AXPLReflexivityEngine) : chaque intercession, d'où
    qu'elle vienne — la page, la fenêtre Pharo ou le Playground ;
  - le code : une méthode ou une classe AXPL (ou une classe qui se décrit
    pour AXΨL) ajoutée, modifiée ou supprimée (watchCode) ;
  - le serveur web : toute requête qui a changé quelque chose (une autre
    personne, un autre onglet) ;
  - vous, depuis le Playground, après une modification directe d'un objet :
      AXPLLive changed.
      AXPLLive changed: 'pharo' text: 'Prix mis à jour'.

Exemple, le serveur tournant et un dossier ouvert dans le navigateur :
  srv := AXPLWebServer running anyOne.
  (srv dossierNamed: 'FAC-2026-014') psiEngine
      createField: 'Remarque' type: SRStringDescription level: #simple.
La page du dossier montre le nouveau champ, sans recharger.

Une version croissante numérote les événements ; on garde les derniers
(keep). Une page demande « quoi de neuf depuis N ? » (waitAfter:timeout:) :
la réponse part tout de suite s'il y a du nouveau, sinon dès la
prochaine publication. epoch change à chaque redémarrage de l'image (ou
reset) : la page sait alors qu'elle a pu manquer quelque chose.
"
Class {
	#name : 'AXPLLive',
	#superclass : 'Object',
	#instVars : [
		'version',
		'events',
		'mutex',
		'waiters',
		'epoch'
	],
	#classVars : [
		'Default'
	],
	#category : 'AXPL-Core',
	#package : 'AXPL-Core'
}

{ #category : 'publishing' }
AXPLLive class >> changed [
	"À appeler depuis le Playground après une modification directe d'un
	objet : les pages ouvertes se remettent à jour."
	^ self changed: 'pharo' text: nil
]

{ #category : 'publishing' }
AXPLLive class >> changed: aKind text: aTextOrNil [
	^ self default changed: aKind text: aTextOrNil
]

{ #category : 'accessing' }
AXPLLive class >> default [
	^ Default ifNil: [ Default := self new ]
]

{ #category : 'accessing' }
AXPLLive class >> keep [
	"Le nombre d'événements gardés pour une page qui revient."
	^ 200
]

{ #category : 'accessing' }
AXPLLive class >> reset [
	"Repart de zéro (tests) : les pages ouvertes le voient (epoch change)."
	Default ifNotNil: [ :old | old unwatchCode ].
	Default := nil
]

{ #category : 'publishing' }
AXPLLive class >> silently: aBlock [
	"Exécute aBlock sans rien publier (le rejeu d'un dossier lu dans son
	fichier, par exemple : rien n'a changé pour personne)."
	^ AXPLLiveRequest value: Dictionary new during: aBlock
]

{ #category : 'code' }
AXPLLive >> classChanged: anAnnouncement [
	self codeChanged: anAnnouncement classAffected selector: nil
]

{ #category : 'code' }
AXPLLive >> codeChanged: aClass selector: aSelectorOrNil [
	"Une méthode ou une classe a changé : si elle compte pour AXΨL, les
	pages se mettent à jour (une description recompilée se voit aussitôt)."
	| text |
	[ (self isWatched: aClass) ifFalse: [ ^ self ].
	  text := aClass name asString.
	  aSelectorOrNil ifNotNil: [ :selector | text := text , '>>' , selector asString ].
	  self changed: 'code' text: 'Code modifié : ' , text ]
		on: Error do: [ :err | nil ]
]

{ #category : 'publishing' }
AXPLLive >> changed: aKind text: aTextOrNil [
	"Une modification vient d'avoir lieu. Pendant une requête web, on la
	note seulement : le serveur la publie à la fin, une seule fois."
	AXPLLiveRequest value ifNotNil: [ :note |
		note at: #changed put: true.
		^ nil ].
	^ self publish: (Dictionary new
		at: #kind put: aKind asString;
		at: #text put: aTextOrNil;
		yourself)
]

{ #category : 'accessing' }
AXPLLive >> epoch [
	^ epoch
]

{ #category : 'private' }
AXPLLive >> eventsAfter: aVersion [
	"Sous le mutex."
	^ (events select: [ :each | (each at: #v) > aVersion ]) asArray
]

{ #category : 'initialization' }
AXPLLive >> initialize [
	super initialize.
	version := 0.
	events := OrderedCollection new.
	mutex := Mutex new.
	waiters := OrderedCollection new.
	epoch := UUID new asString
]

{ #category : 'code' }
AXPLLive >> isWatched: aClass [
	| base |
	base := aClass instanceSide.
	(base package notNil and: [ base package name beginsWith: 'AXPL' ]) ifTrue: [ ^ true ].
	^ base class canUnderstand: #descriptionForAXPL
]

{ #category : 'code' }
AXPLLive >> methodChanged: anAnnouncement [
	self codeChanged: anAnnouncement classAffected selector: anAnnouncement selector
]

{ #category : 'publishing' }
AXPLLive >> publish: anEvent [
	"Numérote l'événement, le garde, et réveille les pages qui attendent."
	| toWake |
	mutex critical: [
		version := version + 1.
		anEvent at: #v put: version.
		events addLast: anEvent.
		[ events size > self class keep ] whileTrue: [ events removeFirst ].
		toWake := waiters.
		waiters := OrderedCollection new ].
	toWake do: [ :each | each signal ].
	^ anEvent
]

{ #category : 'reading' }
AXPLLive >> snapshotAfter: aVersion [
	"{version, epoch, events (après aVersion), missed}. missed : des
	événements trop anciens ne sont plus gardés (ou l'image a redémarré) :
	la page se remet entièrement à jour."
	^ mutex critical: [
		Dictionary new
			at: #version put: version;
			at: #epoch put: epoch;
			at: #events put: (aVersion < 0 ifTrue: [ #() ] ifFalse: [ self eventsAfter: aVersion ]);
			at: #missed put: (aVersion > version or: [
				aVersion >= 0 and: [ events notEmpty and: [ (events first at: #v) > (aVersion + 1) ] ] ]);
			yourself ]
]

{ #category : 'code' }
AXPLLive >> unwatchCode [
	SystemAnnouncer uniqueInstance unsubscribe: self
]

{ #category : 'reading' }
AXPLLive >> version [
	^ version
]

{ #category : 'reading' }
AXPLLive >> waitAfter: aVersion timeout: aDuration [
	"Les événements après aVersion. S'il n'y en a pas encore, le processus
	de la requête dort jusqu'à la prochaine publication (au plus
	aDuration) : aucun autre n'est bloqué. aVersion négatif : répondre
	tout de suite (la page apprend la version actuelle)."
	| semaphore |
	mutex critical: [
		(aVersion >= 0 and: [ aVersion = version ]) ifTrue: [
			semaphore := Semaphore new.
			waiters add: semaphore ] ].
	semaphore ifNotNil: [
		semaphore waitTimeoutMilliseconds: aDuration asMilliSeconds.
		mutex critical: [ waiters remove: semaphore ifAbsent: [ ] ] ].
	^ self snapshotAfter: aVersion
]

{ #category : 'code' }
AXPLLive >> watchCode [
	"Écoute les changements de code de l'image (une fois)."
	self unwatchCode.
	SystemAnnouncer uniqueInstance
		when: MethodAdded , MethodModified , MethodRemoved send: #methodChanged: to: self;
		when: ClassAdded , ClassModifiedClassDefinition , ClassRemoved send: #classChanged: to: self
]
