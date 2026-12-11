"
Une formule de calcul d'un domaine (champ « Calcul », colonne calculée
d'un tableau), écrite comme dans un tableur, à la française :

	[Quantité] * [Prix unitaire]
	somme([Articles].[Total])
	arrondi([Total HT] * 0,2; 2)

- nombres : 12, 12.5 ou 12,5 ;
- références entre crochets : un champ [Total HT], ou la colonne d'un
  tableau [Articles].[Total] (une liste de valeurs) ;
- opérateurs + - * / et parenthèses, avec la priorité habituelle ;
- fonctions : somme, moyenne, min, max, nombre (valeurs renseignées),
  arrondi(x; décimales), pourcentage(x; p) — arguments séparés par « ; ».
  Une colonne de tableau donnée à une fonction compte pour toutes ses
  valeurs ;
- taux nommés entre accolades : {TVA} vaut 0,2 si le taux « TVA » est
  réglé à 20 % dans les paramètres (M08 : les taux ne sont pas écrits en
  dur dans les formules). Un taux inconnu donne nil.

La formule est analysée par un petit analyseur propre à AXΨL : rien
n'est compilé ni exécuté, une formule ne peut que calculer. Une valeur
manquante, une division par zéro ou une liste dans une opération donne
nil (affiché « — »), jamais une erreur.

	(AXPLFormula parse: '[a] * 2') valueWith: [ :name | 21 ] columns: [ :table :column | #() ].   ""42""
"
Class {
	#name : 'AXPLFormula',
	#superclass : 'Object',
	#instVars : [
		'source',
		'tree',
		'tokens',
		'index'
	],
	#classVars : [
		'Rates'
	],
	#category : 'AXPL-Descriptions',
	#package : 'AXPL-Descriptions'
}

{ #category : 'functions' }
AXPLFormula class >> functionNames [
	^ #( 'somme' 'moyenne' 'min' 'max' 'nombre' 'arrondi' 'pourcentage' )
]

{ #category : 'rates' }
AXPLFormula class >> rateNamed: aName [
	"Le taux en fraction (20 % -> 1/5), ou nil s'il n'est pas défini."
	^ (Rates ifNil: [ Dictionary new ]) at: aName asString trimBoth asLowercase ifAbsent: [ nil ]
]

{ #category : 'rates' }
AXPLFormula class >> rates: aCollectionOfAssociations [
	"Nom -> pourcentage (TVA -> 20). nil : aucun taux."
	Rates := Dictionary new.
	(aCollectionOfAssociations ifNil: [ #() ]) do: [ :each |
		| percent |
		"Exact : 10,5 % vaut 21/200, pas une approximation binaire."
		percent := each value isFloat ifTrue: [ each value asMinimalDecimalFraction ] ifFalse: [ each value ].
		Rates at: each key asString trimBoth asLowercase put: percent / 100 ]
]

{ #category : 'converting' }
AXPLFormula class >> jsonNumber: aNumberOrNil [
	"Un résultat pour le JSON : entier tel quel, sinon arrondi au
	centime (pas de 0,30000000000000004)."
	aNumberOrNil isNumber ifFalse: [ ^ nil ].
	aNumberOrNil isInteger ifTrue: [ ^ aNumberOrNil ].
	(aNumberOrNil isFloat and: [ aNumberOrNil isNaN or: [ aNumberOrNil isInfinite ] ]) ifTrue: [ ^ nil ].
	"roundTo: avec une fraction donne un résultat exact (Integer * Fraction)."
	^ (aNumberOrNil roundTo: 1 / 100) asFloat
]

{ #category : 'converting' }
AXPLFormula class >> source: aString renaming: aDictionary [
	"La même formule où chaque champ [ancien libellé] cité devient [nouveau
	libellé] (EX-04-03 : un champ renommé ne casse pas les calculs qui le
	citent). La colonne d'un tableau ([Tableau].[colonne]) n'est pas un
	champ : elle reste telle quelle. Le reste du texte est gardé à
	l'identique ; rien n'est analysé ni évalué."
	| out index previous |
	out := WriteStream on: String new.
	index := 1.
	previous := nil.
	[ index <= aString size ] whileTrue: [
		| char close |
		char := aString at: index.
		close := char = $[
			ifTrue: [ aString indexOf: $] startingAt: index + 1 ]
			ifFalse: [ 0 ].
		(close > 0 and: [ previous ~= $. ])
			ifTrue: [
				| name |
				name := aString copyFrom: index + 1 to: close - 1.
				out nextPut: $[; nextPutAll: (aDictionary at: name trimBoth ifAbsent: [ name ]); nextPut: $].
				previous := $].
				index := close + 1 ]
			ifFalse: [
				out nextPut: char.
				char isSeparator ifFalse: [ previous := char ].
				index := index + 1 ] ].
	^ out contents
]

{ #category : 'instance creation' }
AXPLFormula class >> parse: aString [
	"Signale une erreur claire, en français, si la formule est mal écrite."
	^ self new setSource: aString
]

{ #category : 'evaluating' }
AXPLFormula >> apply: aName to: aCollection [
	| values |
	values := OrderedCollection new.
	aCollection do: [ :each |
		(each isCollection and: [ each isString not ])
			ifTrue: [ each do: [ :value | value isNumber ifTrue: [ values add: value ] ] ]
			ifFalse: [ each isNumber ifTrue: [ values add: each ] ] ].
	aName = 'nombre' ifTrue: [ ^ values size ].
	aName = 'somme' ifTrue: [ ^ values inject: 0 into: [ :sum :each | sum + each ] ].
	values isEmpty ifTrue: [ ^ nil ].
	aName = 'moyenne' ifTrue: [ ^ (values inject: 0 into: [ :sum :each | sum + each ]) / values size ].
	aName = 'min' ifTrue: [ ^ values inject: values first into: [ :a :b | a min: b ] ].
	aName = 'max' ifTrue: [ ^ values inject: values first into: [ :a :b | a max: b ] ].
	aName = 'pourcentage' ifTrue: [
		(aCollection size = 2 and: [ aCollection first isNumber and: [ aCollection second isNumber ] ]) ifFalse: [ ^ nil ].
		^ aCollection first * aCollection second / 100 ].
	aName = 'arrondi' ifTrue: [
		| digits |
		(aCollection first isNumber) ifFalse: [ ^ nil ].
		digits := aCollection size > 1
			ifTrue: [ (aCollection second isNumber) ifTrue: [ aCollection second rounded ] ifFalse: [ 0 ] ]
			ifFalse: [ 0 ].
		^ aCollection first roundTo: (1 / (10 raisedTo: (digits max: 0))) ].
	^ nil
]

{ #category : 'evaluating' }
AXPLFormula >> evaluate: aNode with: aScalarBlock columns: aColumnBlock [
	| kind |
	kind := aNode first.
	kind = #num ifTrue: [ ^ aNode second ].
	kind = #ref ifTrue: [ ^ aScalarBlock value: aNode second ].
	kind = #rate ifTrue: [ ^ self class rateNamed: aNode second ].
	kind = #col ifTrue: [ ^ aColumnBlock value: aNode second value: aNode third ].
	kind = #neg ifTrue: [
		| value |
		value := self evaluate: aNode second with: aScalarBlock columns: aColumnBlock.
		^ value isNumber ifTrue: [ value negated ] ifFalse: [ nil ] ].
	kind = #call ifTrue: [
		^ self
			apply: aNode second
			to: (aNode third collect: [ :each | self evaluate: each with: aScalarBlock columns: aColumnBlock ]) ].
	kind = #bin ifTrue: [
		| a b |
		a := self evaluate: aNode third with: aScalarBlock columns: aColumnBlock.
		b := self evaluate: aNode fourth with: aScalarBlock columns: aColumnBlock.
		(a isNumber and: [ b isNumber ]) ifFalse: [ ^ nil ].
		aNode second = $+ ifTrue: [ ^ a + b ].
		aNode second = $- ifTrue: [ ^ a - b ].
		aNode second = $* ifTrue: [ ^ a * b ].
		aNode second = $/ ifTrue: [ ^ b = 0 ifTrue: [ nil ] ifFalse: [ a / b ] ] ].
	^ nil
]

{ #category : 'parsing' }
AXPLFormula >> expect: aToken [
	(self peek = aToken) ifFalse: [
		self fail: 'il manque « ' , aToken asString , ' »' ].
	index := index + 1
]

{ #category : 'parsing' }
AXPLFormula >> fail: aMessage [
	^ Error signal: 'Formule « ' , source , ' » : ' , aMessage , '.'
]

{ #category : 'parsing' }
AXPLFormula >> next [
	| token |
	token := self peek.
	index := index + 1.
	^ token
]

{ #category : 'parsing' }
AXPLFormula >> parseExpression [
	| node |
	node := self parseTerm.
	[ #( $+ $- ) includes: self peek ] whileTrue: [
		node := { #bin. self next. node. self parseTerm } ].
	^ node
]

{ #category : 'parsing' }
AXPLFormula >> parseFactor [
	| token |
	token := self next.
	token ifNil: [ self fail: 'la formule est incomplète' ].
	token = $- ifTrue: [ ^ { #neg. self parseFactor } ].
	token = $( ifTrue: [
		| node |
		node := self parseExpression.
		self expect: $).
		^ node ].
	token isCharacter ifTrue: [ self fail: '« ' , token asString , ' » inattendu' ].
	token first = #num ifTrue: [ ^ token ].
	token first = #rate ifTrue: [ ^ token ].
	token first = #ref ifTrue: [
		(self peek = $.) ifTrue: [
			| column |
			self next.
			column := self next.
			(column notNil and: [ column isArray and: [ column first = #ref ] ]) ifFalse: [
				self fail: 'après « [' , token second , '] . », il faut une colonne entre crochets' ].
			^ { #col. token second. column second } ].
		^ token ].
	token first = #name ifTrue: [
		| arguments |
		(self class functionNames includes: token second) ifFalse: [
			self fail: 'fonction inconnue « ' , token second , ' » (connues : ' , (', ' join: self class functionNames) , ')' ].
		self expect: $(.
		arguments := OrderedCollection new.
		self peek = $) ifFalse: [
			arguments add: self parseExpression.
			[ self peek = $; ] whileTrue: [
				self next.
				arguments add: self parseExpression ] ].
		self expect: $).
		^ { #call. token second. arguments asArray } ].
	^ self fail: '« ' , token asString , ' » inattendu'
]

{ #category : 'parsing' }
AXPLFormula >> parseTerm [
	| node |
	node := self parseFactor.
	[ #( $* $/ ) includes: self peek ] whileTrue: [
		node := { #bin. self next. node. self parseFactor } ].
	^ node
]

{ #category : 'parsing' }
AXPLFormula >> peek [
	^ index <= tokens size ifTrue: [ tokens at: index ] ifFalse: [ nil ]
]

{ #category : 'accessing' }
AXPLFormula >> references [
	"Les champs cités ({ 'Total HT' }) et les colonnes de tableau citées
	({ 'Articles' -> 'Total' }), pour vérifier la formule."
	| found |
	found := OrderedCollection new.
	self references: tree into: found.
	^ found asArray
]

{ #category : 'accessing' }
AXPLFormula >> rateNames [
	"Les taux cités ({TVA}), dans l'ordre."
	| found |
	found := OrderedCollection new.
	self rates: tree into: found.
	^ found asArray
]

{ #category : 'private' }
AXPLFormula >> rates: aNode into: aCollection [
	aNode first = #rate ifTrue: [ ^ aCollection add: aNode second ].
	aNode first = #neg ifTrue: [ ^ self rates: aNode second into: aCollection ].
	aNode first = #bin ifTrue: [
		self rates: aNode third into: aCollection.
		^ self rates: aNode fourth into: aCollection ].
	aNode first = #call ifTrue: [
		aNode third do: [ :each | self rates: each into: aCollection ] ]
]

{ #category : 'private' }
AXPLFormula >> references: aNode into: aCollection [
	aNode first = #ref ifTrue: [ ^ aCollection add: aNode second ].
	aNode first = #col ifTrue: [ ^ aCollection add: aNode second -> aNode third ].
	aNode first = #neg ifTrue: [ ^ self references: aNode second into: aCollection ].
	aNode first = #bin ifTrue: [
		self references: aNode third into: aCollection.
		^ self references: aNode fourth into: aCollection ].
	aNode first = #call ifTrue: [
		aNode third do: [ :each | self references: each into: aCollection ] ]
]

{ #category : 'private' }
AXPLFormula >> setSource: aString [
	source := (aString ifNil: [ '' ]) asString trimBoth.
	source isEmpty ifTrue: [ self fail: 'la formule est vide' ].
	source size > 300 ifTrue: [ self fail: 'la formule est trop longue (300 caractères au plus)' ].
	tokens := self tokenize.
	index := 1.
	tree := self parseExpression.
	self peek ifNotNil: [ :extra | self fail: '« ' , extra asString , ' » en trop' ].
	tokens := nil
]

{ #category : 'accessing' }
AXPLFormula >> source [
	^ source
]

{ #category : 'parsing' }
AXPLFormula >> tokenize [
	"Nombres, [références], {taux}, noms de fonction, opérateurs et ponctuation."
	| result stream |
	result := OrderedCollection new.
	stream := ReadStream on: source.
	[ stream atEnd ] whileFalse: [
		| char |
		char := stream peek.
		char isSeparator ifTrue: [ stream next ].
		(char isSeparator not and: [ char isDigit ]) ifTrue: [ result add: (self tokenizeNumber: stream) ].
		char = $[ ifTrue: [ result add: (self tokenizeEnclosed: stream closing: $] kind: #ref) ].
		char = ${ ifTrue: [ result add: (self tokenizeEnclosed: stream closing: $} kind: #rate) ].
		char isLetter ifTrue: [
			| name |
			name := String new writeStream.
			[ stream atEnd not and: [ stream peek isLetter ] ] whileTrue: [ name nextPut: stream next ].
			result add: { #name. name contents asLowercase } ].
		(char isSeparator or: [ char isDigit or: [ char isLetter or: [ '[{' includes: char ] ] ]) ifFalse: [
			('+-*/();.' includes: char) ifFalse: [
				self fail: 'caractère « ' , char asString , ' » inattendu' ].
			result add: stream next ] ].
	^ result asArray
]

{ #category : 'parsing' }
AXPLFormula >> tokenizeEnclosed: aStream closing: aCharacter kind: aSymbol [
	"[Total HT] -> { #ref. 'Total HT' } ; {TVA} -> { #rate. 'TVA' }."
	| name |
	aStream next.
	((source copyFrom: aStream position + 1 to: source size) includes: aCharacter) ifFalse: [
		self fail: (aSymbol = #ref
			ifTrue: [ 'un crochet [ n''est pas fermé' ]
			ifFalse: [ 'une accolade { n''est pas fermée' ]) ].
	name := (aStream upTo: aCharacter) trimBoth.
	name isEmpty ifTrue: [
		self fail: (aSymbol = #ref ifTrue: [ 'une référence [ ] est vide' ] ifFalse: [ 'un taux { } est vide' ]) ].
	^ { aSymbol. name }
]

{ #category : 'parsing' }
AXPLFormula >> tokenizeNumber: aStream [
	"12, 12.5 ou 12,5 (la virgule décimale française, entre deux chiffres),
	lu exactement : 0,2 vaut 1/5, pas une approximation binaire."
	| integer decimals |
	integer := String new writeStream.
	decimals := String new writeStream.
	[ aStream atEnd not and: [ aStream peek isDigit ] ] whileTrue: [ integer nextPut: aStream next ].
	(aStream atEnd not and: [ '.,' includes: aStream peek ]) ifTrue: [
		aStream next.
		(aStream atEnd not and: [ aStream peek isDigit ])
			ifTrue: [ [ aStream atEnd not and: [ aStream peek isDigit ] ] whileTrue: [ decimals nextPut: aStream next ] ]
			ifFalse: [ aStream skip: -1 ] ].
	^ { #num. (integer contents , decimals contents) asNumber / (10 raisedTo: decimals contents size) }
]

{ #category : 'evaluating' }
AXPLFormula >> valueWith: aScalarBlock columns: aColumnBlock [
	"aScalarBlock : nom -> valeur d'un champ (ou d'une colonne de la même
	ligne) ; aColumnBlock : tableau, colonne -> liste de valeurs."
	^ self evaluate: tree with: aScalarBlock columns: aColumnBlock
]
