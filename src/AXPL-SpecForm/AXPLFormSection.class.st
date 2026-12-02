"
Une section du formulaire AXΨL (Identité, Suivi hospitalier…) : ses
champs affichés, et ses champs masqués avec la raison donnée par le
contexte (objectif 2). La section d'un champ est une propriété de sa
description (SRDescription >> section:).

AXPLSpecFormPresenter >> sections les calcule ; AXPLSpecFormBuilder en
dessine une carte par section.
"
Class {
	#name : 'AXPLFormSection',
	#superclass : 'Object',
	#instVars : [
		'title',
		'fields',
		'hidden'
	],
	#category : 'AXPL-SpecForm',
	#package : 'AXPL-SpecForm'
}

{ #category : 'instance creation' }
AXPLFormSection class >> titled: aString [
	^ self new setTitle: aString
]

{ #category : 'adding' }
AXPLFormSection >> addField: aDescription [
	fields add: aDescription
]

{ #category : 'adding' }
AXPLFormSection >> addHidden: aDescription reason: aString [
	hidden add: aDescription -> aString
]

{ #category : 'accessing' }
AXPLFormSection >> countText [
	"« 4 champs », ou « 1 sur 5 » quand une partie est masquée."
	| total |
	total := fields size + hidden size.
	^ hidden isEmpty
		ifTrue: [ total printString , (total > 1 ifTrue: [ ' champs' ] ifFalse: [ ' champ' ]) ]
		ifFalse: [ fields size printString , ' sur ' , total printString ]
]

{ #category : 'accessing' }
AXPLFormSection >> fields [
	"Les descriptions affichées, dans l'ordre du formulaire."
	^ fields
]

{ #category : 'accessing' }
AXPLFormSection >> hidden [
	"description -> raison du masquage"
	^ hidden
]

{ #category : 'accessing' }
AXPLFormSection >> hiddenNotes [
	"Une ligne par raison : « Allergies, Diagnostic — visible à partir du
	niveau Expert ». Les champs masqués pour la même raison sont groupés."
	| byReason |
	byReason := OrderedDictionary new.
	hidden do: [ :each |
		(byReason at: each value ifAbsentPut: [ OrderedCollection new ]) add: each key label ].
	^ byReason associations collect: [ :each |
		(', ' join: each value) , ' — ' , each key ]
]

{ #category : 'initialization' }
AXPLFormSection >> initialize [
	super initialize.
	fields := OrderedCollection new.
	hidden := OrderedCollection new
]

{ #category : 'testing' }
AXPLFormSection >> isEmpty [
	^ fields isEmpty and: [ hidden isEmpty ]
]

{ #category : 'accessing' }
AXPLFormSection >> rows [
	"Les champs affichés, par lignes de AXPLSpecFormBuilder columns."
	| columns |
	columns := AXPLSpecFormBuilder columns.
	^ (1 to: fields size by: columns) collect: [ :start |
		fields copyFrom: start to: (start + columns - 1 min: fields size) ]
]

{ #category : 'initialization' }
AXPLFormSection >> setTitle: aString [
	title := aString
]

{ #category : 'accessing' }
AXPLFormSection >> title [
	^ title
]
