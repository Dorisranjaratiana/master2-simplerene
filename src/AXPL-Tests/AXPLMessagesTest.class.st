"
Les messages de validation de SimpleRene, montrés en français
(AXPLMessages), sans modifier SimpleRene.
"
Class {
	#name : 'AXPLMessagesTest',
	#superclass : 'TestCase',
	#category : 'AXPL-Tests',
	#package : 'AXPL-Tests'
}

{ #category : 'running' }
AXPLMessagesTest >> tearDown [
	AXPLMessages reset.
	super tearDown
]

{ #category : 'tests' }
AXPLMessagesTest >> testLesMessagesDeSimpleReneSontTraduits [
	self assert: (AXPLMessages translate: 'No positive number was entered') equals: 'Un nombre positif (ou zéro) est attendu.'.
	self assert: (AXPLMessages translate: 'Input is required but no input given') equals: 'Ce champ est obligatoire.'.
	self assert: (AXPLMessages translate: 'No integer was entered') equals: 'Un nombre entier est attendu.'.
	self assert: (AXPLMessages translate: 'Invalid input given') equals: 'Cette valeur n''a pas le bon type pour ce champ.'.
]

{ #category : 'tests' }
AXPLMessagesTest >> testLesMessagesAvecUneValeurGardentLaValeur [
	self assert: (AXPLMessages translate: 'Input must be between 1 and 10') equals: 'La valeur doit être comprise entre 1 et 10.'.
	self assert: (AXPLMessages translate: 'Input must be above or equeal to 18') equals: 'La valeur doit être supérieure ou égale à 18.'.
	self assert: (AXPLMessages translate: 'Input must be below or equal to 120') equals: 'La valeur doit être inférieure ou égale à 120.'.
]

{ #category : 'tests' }
AXPLMessagesTest >> testUnMessageInconnuResteTelQuel [
	self assert: (AXPLMessages translate: 'Moins de 10, s''il vous plaît') equals: 'Moins de 10, s''il vous plaît'.
	self assert: (AXPLMessages translate: nil) isNil.
]

{ #category : 'tests' }
AXPLMessagesTest >> testLangueEtTraductionsAjoutees [
	AXPLMessages language: #en.
	self assert: (AXPLMessages translate: 'No positive number was entered') equals: 'No positive number was entered'.
	AXPLMessages at: 'No positive number was entered' put: 'Positive only'.
	self assert: (AXPLMessages translate: 'No positive number was entered') equals: 'Positive only'.
	AXPLMessages reset.
	self assert: (AXPLMessages translate: 'No positive number was entered') equals: 'Un nombre positif (ou zéro) est attendu.'.
]

{ #category : 'tests' }
AXPLMessagesTest >> testLaValidationParleFrancais [
	"validationMessageFor: (fenêtre Pharo, Spec-Form, web) donne le message traduit."
	| age borne requis libre |
	age := (AXPLFramework for: ClientHopital new) psiEngine readDescription: 'Âge'.
	"SimpleRene signale un SRMultipleErrors dont le texte n'est que « Âge » :
	la raison montrée doit être la vraie."
	self assert: (age validationMessageFor: -5) equals: 'Un nombre positif (ou zéro) est attendu.'.
	self assert: (age validationMessageFor: 30) isNil.
	borne := SRNumberDescription new min: 1; max: 10; yourself.
	self assert: (borne validationMessageFor: 20) equals: 'La valeur doit être comprise entre 1 et 10.'.
	requis := SRStringDescription new beRequired; yourself.
	self assert: (requis validationMessageFor: nil) equals: 'Ce champ est obligatoire.'.
	"Un message écrit par l'application n'est pas touché."
	libre := SRNumberDescription new
		addCondition: [ :value | value < 10 ] labelled: 'Moins de 10, s''il vous plaît';
		yourself.
	self assert: (libre validationMessageFor: 20) equals: 'Moins de 10, s''il vous plaît'.
]
