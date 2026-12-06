"
M04 — une « Liste multiple » : on coche un ou plusieurs choix parmi les
options ; la valeur est la liste des choix cochés, dans l'ordre des
options. Sous-classe de SRStringDescription : la fenêtre Pharo l'affiche
comme un texte.
"
Class {
	#name : 'AXPLMultipleChoiceDescription',
	#superclass : 'SRStringDescription',
	#instVars : [
		'options'
	],
	#category : 'AXPL-Descriptions',
	#package : 'AXPL-Descriptions'
}

{ #category : 'visiting' }
AXPLMultipleChoiceDescription >> acceptAXPLVisitor: aVisitor [
	^ aVisitor visitMultipleChoiceDescription: self
]

{ #category : 'accessing' }
AXPLMultipleChoiceDescription >> options [
	^ options ifNil: [ #() ]
]

{ #category : 'accessing' }
AXPLMultipleChoiceDescription >> options: aCollection [
	options := aCollection asArray
]

{ #category : 'converting' }
AXPLMultipleChoiceDescription >> ordered: aCollection [
	"Les choix cochés, sans doublon, dans l'ordre des options."
	^ (self options select: [ :each | aCollection includes: each ]) asArray
]

{ #category : 'validating' }
AXPLMultipleChoiceDescription >> validationMessageFor: aValue [
	| empty |
	empty := aValue isNil or: [ aValue isEmpty ].
	(empty and: [ self isRequired ]) ifTrue: [ ^ 'Cochez au moins un choix.' ].
	aValue isNil ifTrue: [ ^ nil ].
	((aValue isCollection and: [ aValue isString not ]) and: [ aValue allSatisfy: [ :each | each isString ] ])
		ifFalse: [ ^ 'Une liste de choix est attendue.' ].
	(aValue allSatisfy: [ :each | self options includes: each ]) ifFalse: [
		^ 'Choisissez parmi : ' , (', ' join: self options) , '.' ].
	^ nil
]
