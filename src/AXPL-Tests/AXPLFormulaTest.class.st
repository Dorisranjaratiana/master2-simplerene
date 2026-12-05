"
Les formules des champs « Calcul » et des colonnes calculées
(AXPLFormula) : écrites à la française, analysées sans rien compiler,
et prudentes (une valeur manquante donne nil, jamais une erreur).
"
Class {
	#name : 'AXPLFormulaTest',
	#superclass : 'TestCase',
	#category : 'AXPL-Tests',
	#package : 'AXPL-Tests'
}

{ #category : 'private' }
AXPLFormulaTest >> value: aString [
	^ self value: aString fields: Dictionary new
]

{ #category : 'private' }
AXPLFormulaTest >> value: aString fields: aDictionary [
	^ (AXPLFormula parse: aString)
		valueWith: [ :name | aDictionary at: name ifAbsent: [ nil ] ]
		columns: [ :table :column | aDictionary at: table , '.' , column ifAbsent: [ nil ] ]
]

{ #category : 'tests' }
AXPLFormulaTest >> testLArithmetiqueSuitLesPrioritesHabituelles [
	self assert: (self value: '2 + 3 * 4') equals: 14.
	self assert: (self value: '(2 + 3) * 4') equals: 20.
	self assert: (self value: '10 - 4 - 3') equals: 3.
	self assert: (self value: '-2 * 3') equals: -6.
	self assert: (self value: '7 / 2') equals: 7 / 2
]

{ #category : 'tests' }
AXPLFormulaTest >> testLaVirguleDecimaleEstExacte [
	"0,2 vaut exactement 1/5 : pas d'approximation binaire."
	self assert: (self value: '0,2') equals: 1 / 5.
	self assert: (self value: '0.1 + 0.2') equals: 3 / 10.
	self assert: (AXPLFormula jsonNumber: (self value: '100 * 0,2')) equals: 20.
	self assert: (AXPLFormula jsonNumber: 1 / 3) equals: 0.33
]

{ #category : 'tests' }
AXPLFormulaTest >> testLesReferencesLisentLesChamps [
	| fields |
	fields := Dictionary new
		at: 'Quantité' put: 3;
		at: 'Prix unitaire' put: 12.5;
		at: 'Articles.Total' put: #( 10 20 nil 5 );
		yourself.
	self assert: (self value: '[Quantité] * [Prix unitaire]' fields: fields) equals: 37.5.
	self assert: (self value: 'somme([Articles].[Total])' fields: fields) equals: 35.
	self assert: (self value: 'nombre([Articles].[Total])' fields: fields) equals: 3.
	self assert: (self value: 'moyenne([Articles].[Total])' fields: fields) equals: 35 / 3.
	self assert: (self value: 'max([Articles].[Total]; 40)' fields: fields) equals: 40.
	self assert: (self value: 'min([Articles].[Total])' fields: fields) equals: 5.
	self assert: (self value: 'arrondi(10 / 3; 2)' fields: fields) equals: 333 / 100.
	self
		assert: ((AXPLFormula parse: 'somme([Articles].[Total]) * [Taux]') references) asArray
		equals: { 'Articles' -> 'Total'. 'Taux' }
]

{ #category : 'tests' }
AXPLFormulaTest >> testUneValeurManquanteDonneNil [
	self assert: (self value: '[Absent] * 2') isNil.
	self assert: (self value: '5 / 0') isNil.
	self assert: (self value: 'somme([T].[C])') equals: 0.
	self assert: (self value: 'moyenne([T].[C])') isNil
]

{ #category : 'tests' }
AXPLFormulaTest >> testUneFormuleMalEcriteEstRefuseeEnFrancais [
	#( '' '2 +' '[Total' '[] * 2' 'calcule(2)' '2 $ 3' '(2 + 3' '2 3' '* 2' '[A].2' ) do: [ :source |
		self
			should: [ AXPLFormula parse: source ]
			raise: Error
			withExceptionDo: [ :error | self assert: (error messageText beginsWith: 'Formule « ') ] ]
]
