"
M13 — le journal : ce qui a été fait, par qui, quand, sur quoi, avec les
valeurs avant et après quand elles comptent, et le résultat (fait ou
refusé, avec la raison). Rempli par AXPLWebServer >> guarded:do: pour
chaque requête qui change quelque chose, et pour chaque connexion.

Un fichier par mois, <répertoire>/journal-AAAA-MM.ston (des chaînes et des
nombres seulement). Le journal ne s'écrit que par ajout : aucune route ne
le modifie ni ne l'efface. Les mots de passe n'y entrent jamais (voir
AXPLWebServer >> auditBodyOf:).
"
Class {
	#name : 'AXPLJournal',
	#superclass : 'Object',
	#instVars : [
		'directory',
		'events',
		'clock',
		'mutex',
		'lastId'
	],
	#category : 'AXPL-Web',
	#package : 'AXPL-Web'
}

{ #category : 'instance creation' }
AXPLJournal class >> on: aDirectory [
	^ self new setDirectory: aDirectory
]

{ #category : 'settings' }
AXPLJournal class >> maximumResults [
	^ 500
]

{ #category : 'accessing' }
AXPLJournal >> clock: aBlock [
	clock := aBlock
]

{ #category : 'accessing' }
AXPLJournal >> directory [
	^ directory
]

{ #category : 'accessing' }
AXPLJournal >> events [
	"Tous les événements, du plus ancien au plus récent, relus des
	fichiers la première fois."
	^ events ifNil: [
		events := OrderedCollection new.
		directory exists ifTrue: [
			((directory files select: [ :each | each extension = 'ston' and: [ each basename beginsWith: 'journal-' ] ])
				asSortedCollection: [ :a :b | a basename <= b basename ]) do: [ :file |
					[ (STON fromString: file contents) do: [ :each |
						each isDictionary ifTrue: [ events add: each ] ] ]
						on: Error do: [ :err | nil ] ] ].
		lastId := events inject: 0 into: [ :max :each |
			max max: ((each at: #id ifAbsent: [ 0 ]) isInteger ifTrue: [ each at: #id ] ifFalse: [ 0 ]) ].
		events ]
]

{ #category : 'private' }
AXPLJournal >> fileForMonth: aMonthString [
	^ directory / ('journal-' , aMonthString , '.ston')
]

{ #category : 'testing' }
AXPLJournal >> matches: anEvent filter: aDictionary [
	"Filtres : q (texte libre), by (identifiant), action (début du code),
	objectType, object, result, from et to (dates AAAA-MM-JJ, incluses)."
	| at |
	at := (anEvent at: #at ifAbsent: [ '' ]) asString.
	(aDictionary at: #by ifAbsent: [ nil ]) ifNotNil: [ :by |
		by isEmpty ifFalse: [ (anEvent at: #by ifAbsent: [ nil ]) = by ifFalse: [ ^ false ] ] ].
	(aDictionary at: #action ifAbsent: [ nil ]) ifNotNil: [ :action |
		action isEmpty ifFalse: [ ((anEvent at: #action ifAbsent: [ '' ]) asString beginsWith: action) ifFalse: [ ^ false ] ] ].
	#( #objectType #object #result ) do: [ :key |
		(aDictionary at: key ifAbsent: [ nil ]) ifNotNil: [ :wanted |
			wanted isEmpty ifFalse: [ (anEvent at: key ifAbsent: [ nil ]) = wanted ifFalse: [ ^ false ] ] ] ].
	(aDictionary at: #from ifAbsent: [ nil ]) ifNotNil: [ :from |
		from isEmpty ifFalse: [ (at first: (10 min: at size)) < from ifTrue: [ ^ false ] ] ].
	(aDictionary at: #to ifAbsent: [ nil ]) ifNotNil: [ :to |
		to isEmpty ifFalse: [ (at first: (10 min: at size)) > to ifTrue: [ ^ false ] ] ].
	(aDictionary at: #q ifAbsent: [ nil ]) ifNotNil: [ :q |
		q isEmpty ifFalse: [
			(#( #actionTitle #object #name #by #detail #before #after #message ) anySatisfy: [ :key |
				((anEvent at: key ifAbsent: [ nil ]) ifNil: [ '' ]) asString asLowercase includesSubstring: q asLowercase ])
				ifFalse: [ ^ false ] ] ].
	^ true
]

{ #category : 'accessing' }
AXPLJournal >> now [
	^ clock ifNil: [ DateAndTime now ] ifNotNil: [ clock value ]
]

{ #category : 'querying' }
AXPLJournal >> query: aDictionary [
	"Les événements qui passent les filtres, du plus récent au plus
	ancien ; au plus limit (500 au plus)."
	| limit found |
	limit := ((aDictionary at: #limit ifAbsent: [ nil ]) ifNil: [ 200 ]) asString asInteger ifNil: [ 200 ].
	limit := (limit max: 1) min: self class maximumResults.
	found := OrderedCollection new.
	mutex critical: [
		self events reverseDo: [ :each |
			(found size < limit and: [ self matches: each filter: aDictionary ]) ifTrue: [ found add: each ] ] ].
	^ found asArray
]

{ #category : 'recording' }
AXPLJournal >> record: aDictionary [
	"Ajoute un événement (date et numéro posés ici) ; le rend."
	| event month |
	^ mutex critical: [
		self events.
		lastId := lastId + 1.
		event := Dictionary new.
		aDictionary keysAndValuesDo: [ :key :value | value ifNotNil: [ event at: key asSymbol put: value ] ].
		event at: #id put: lastId.
		event at: #at put: self now printString.
		events add: event.
		month := (event at: #at) first: 7.
		[ self saveMonth: month ] on: Error do: [ :err | nil ].
		event ]
]

{ #category : 'private' }
AXPLJournal >> saveMonth: aMonthString [
	"Réécrit le fichier du mois (dans un fichier voisin, puis à sa place)."
	| file temporary list |
	directory ensureCreateDirectory.
	list := (events select: [ :each | ((each at: #at) first: 7) = aMonthString ]) asArray.
	file := self fileForMonth: aMonthString.
	temporary := directory / (file basename , '.tmp').
	temporary ensureDelete.
	temporary writeStreamDo: [ :stream | stream nextPutAll: (STON toStringPretty: list) ].
	file ensureDelete.
	temporary renameTo: file basename
]

{ #category : 'private' }
AXPLJournal >> setDirectory: aDirectory [
	directory := aDirectory asFileReference.
	mutex := Mutex new.
	lastId := 0
]

{ #category : 'querying' }
AXPLJournal >> snapshot [
	"Une copie des événements, du plus ancien au plus récent."
	^ mutex critical: [ self events copy ]
]

{ #category : 'querying' }
AXPLJournal >> size [
	^ mutex critical: [ self events size ]
]
