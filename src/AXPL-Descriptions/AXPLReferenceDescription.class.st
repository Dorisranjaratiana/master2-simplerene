"
Un champ « Référence à une autre fiche » : la facture cite le patient,
le bon de livraison cite la commande. La valeur est le nom (identifiant)
d'un dossier d'un autre document, la cible (target : une classe décrite
ou un document créé sur le web).

- display : les champs de la fiche citée qui la nomment (« Nom »,
  « Prénom ») ;
- copies : ce qui est recopié de la fiche citée quand on la choisit, une
  suite de dictionnaires #from (champ de la fiche citée) -> #to (champ de
  ce document).

Le serveur (AXPLWebServer) vérifie que la fiche existe, recopie les
valeurs et retrouve les fiches qui citent un dossier (« Lié à »). Sous-
classe de SRStringDescription : la fenêtre Pharo l'affiche comme un texte.
"
Class {
	#name : 'AXPLReferenceDescription',
	#superclass : 'SRStringDescription',
	#instVars : [
		'target',
		'display',
		'copies'
	],
	#category : 'AXPL-Descriptions',
	#package : 'AXPL-Descriptions'
}

{ #category : 'visiting' }
AXPLReferenceDescription >> acceptAXPLVisitor: aVisitor [
	^ aVisitor visitReferenceDescription: self
]

{ #category : 'accessing' }
AXPLReferenceDescription >> copies [
	^ copies ifNil: [ #() ]
]

{ #category : 'accessing' }
AXPLReferenceDescription >> copies: anArray [
	copies := anArray asArray
]

{ #category : 'accessing' }
AXPLReferenceDescription >> display [
	^ display ifNil: [ #() ]
]

{ #category : 'accessing' }
AXPLReferenceDescription >> display: anArray [
	display := anArray asArray
]

{ #category : 'accessing' }
AXPLReferenceDescription >> target [
	^ target
]

{ #category : 'accessing' }
AXPLReferenceDescription >> target: aModelName [
	target := aModelName
]

{ #category : 'validating' }
AXPLReferenceDescription >> validationMessageFor: aValue [
	"Requis ou non ; l'existence de la fiche citée est vérifiée par le
	serveur, qui connaît les dossiers."
	((aValue isNil or: [ aValue isString and: [ aValue isEmpty ] ]) and: [ self isRequired ]) ifTrue: [
		^ 'Choisissez une fiche.' ].
	(aValue isNil or: [ aValue isString ]) ifFalse: [ ^ 'Une fiche est attendue.' ].
	^ nil
]
