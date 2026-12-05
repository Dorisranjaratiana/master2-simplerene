"
Un champ « Calcul » : sa valeur n'est jamais saisie, elle est calculée
par une formule (AXPLFormula) à partir des autres champs du formulaire,
y compris des colonnes d'un tableau :

	somme([Articles].[Total])
	arrondi([Total HT] * 0,2; 2)
	[Total HT] + [TVA]

Le formulaire (container) est donné après sa construction (AXPLDomain
>> descriptionForAXPL) : c'est là que la formule trouve les champs
qu'elle cite. Sous-classe de SRStringDescription, en lecture seule, pour
que la fenêtre Pharo l'affiche sans le connaître.
"
Class {
	#name : 'AXPLComputedDescription',
	#superclass : 'SRStringDescription',
	#instVars : [
		'formula',
		'container'
	],
	#category : 'AXPL-Descriptions',
	#package : 'AXPL-Descriptions'
}

{ #category : 'visiting' }
AXPLComputedDescription >> acceptAXPLVisitor: aVisitor [
	^ aVisitor visitComputedDescription: self
]

{ #category : 'accessing' }
AXPLComputedDescription >> container: aContainer [
	container := aContainer
]

{ #category : 'private' }
AXPLComputedDescription >> fieldNamed: aLabel [
	container ifNil: [ ^ nil ].
	^ container children detect: [ :each | each label = aLabel ] ifNone: [ nil ]
]

{ #category : 'accessing' }
AXPLComputedDescription >> formula [
	^ formula
]

{ #category : 'accessing' }
AXPLComputedDescription >> formula: anAXPLFormula [
	formula := anAXPLFormula
]

{ #category : 'testing' }
AXPLComputedDescription >> isReadOnly [
	^ true
]

{ #category : 'validating' }
AXPLComputedDescription >> validationMessageFor: aValue [
	"Rien à vérifier : la valeur n'est pas saisie."
	^ nil
]

{ #category : 'accessing' }
AXPLComputedDescription >> valueFor: aModel [
	"Le résultat de la formule pour cet objet (nil si une valeur manque)."
	formula ifNil: [ ^ nil ].
	^ formula
		valueWith: [ :name | (self fieldNamed: name) ifNotNil: [ :field | field read: aModel ] ]
		columns: [ :table :column |
			(self fieldNamed: table)
				ifNotNil: [ :field |
					(field respondsTo: #columnValues:of:)
						ifTrue: [ field columnValues: column of: aModel ]
						ifFalse: [ nil ] ] ]
]
