"
Un champ « Montant » : un nombre dans une devise (AXPLCurrency), par
exemple 12 500 Ar. La valeur reste un nombre : les calculs (Total HT,
TVA…) le citent comme un champ Nombre. Ce qui change : la devise, imprimée
avec le montant, et le nombre de décimales permis (pas de centimes
d'Ariary).

Sous-classe de SRNumberDescription, et non de SRMoneyDescription :
celle de SimpleRene attend un objet Money d'une bibliothèque à choisir,
que les formules ne savent pas additionner. La fenêtre Pharo (Spec-Form)
l'affiche comme un nombre.
"
Class {
	#name : 'AXPLMoneyDescription',
	#superclass : 'SRNumberDescription',
	#instVars : [
		'currency'
	],
	#category : 'AXPL-Descriptions',
	#package : 'AXPL-Descriptions'
}

{ #category : 'visiting' }
AXPLMoneyDescription >> acceptAXPLVisitor: aVisitor [
	^ aVisitor visitMoneyDescription: self
]

{ #category : 'accessing' }
AXPLMoneyDescription >> currency [
	"Le code ISO de la devise (MGA par défaut)."
	^ currency ifNil: [ AXPLCurrency default ]
]

{ #category : 'accessing' }
AXPLMoneyDescription >> currency: aCode [
	currency := aCode
]

{ #category : 'validating' }
AXPLMoneyDescription >> validationMessageFor: aValue [
	"Les règles d'un nombre, puis : pas plus de décimales que la devise."
	(super validationMessageFor: aValue) ifNotNil: [ :message | ^ message ].
	(aValue isNumber and: [ (AXPLCurrency hasValidDecimals: aValue for: self currency) not ]) ifTrue: [
		^ (AXPLCurrency decimalsOf: self currency) = 0
			ifTrue: [ 'Un montant en ' , (AXPLCurrency nameOf: self currency) , ' s''écrit sans décimales.' ]
			ifFalse: [ 'Un montant a au plus ' , (AXPLCurrency decimalsOf: self currency) printString , ' chiffres après la virgule.' ] ].
	^ nil
]
