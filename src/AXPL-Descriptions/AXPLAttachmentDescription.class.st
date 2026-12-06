"
Un champ « Pièce jointe », « Image » ou « Signature » (attachmentKind :
'file', 'image' ou 'signature'). Sa valeur est un AXPLAttachment : un PDF
ou une image (pièce jointe), une image PNG, JPEG ou WebP (image), une
image PNG dessinée à l'écran (signature).

Le fichier est vérifié par AXPLAttachment (type reconnu d'après son
contenu, taille limitée) ; il est enregistré avec le dossier et se
télécharge par GET /api/dossiers/<id>/file?label=…

Sous-classe de SRStringDescription, en lecture seule, comme le tableau :
la fenêtre Pharo (Spec-Form) l'affiche sans le connaître, par son nom et
sa taille (« scan.pdf (12 Ko) ») ; on l'envoie depuis l'application web.
SimpleRene a bien une SRFileDescription, mais Spec-Form ne sait pas
l'afficher : le champ disparaîtrait de la fenêtre.
"
Class {
	#name : 'AXPLAttachmentDescription',
	#superclass : 'SRStringDescription',
	#instVars : [
		'attachmentKind'
	],
	#category : 'AXPL-Descriptions',
	#package : 'AXPL-Descriptions'
}

{ #category : 'visiting' }
AXPLAttachmentDescription >> acceptAXPLVisitor: aVisitor [
	^ aVisitor visitAttachmentDescription: self
]

{ #category : 'accessing' }
AXPLAttachmentDescription >> attachmentKind [
	"'file', 'image' ou 'signature' (pas #kind : SimpleRene l'emploie
	pour la classe des valeurs)."
	^ attachmentKind ifNil: [ 'file' ]
]

{ #category : 'accessing' }
AXPLAttachmentDescription >> attachmentKind: aString [
	(AXPLAttachment kinds includes: aString) ifFalse: [
		Error signal: 'Sorte de fichier inconnue : ' , aString printString , '.' ].
	attachmentKind := aString
]

{ #category : 'testing' }
AXPLAttachmentDescription >> isReadOnly [
	"Dans la fenêtre Pharo : le fichier s'envoie depuis l'application web."
	^ true
]

{ #category : 'accessing' }
AXPLAttachmentDescription >> requiredMessage [
	self attachmentKind = 'signature' ifTrue: [ ^ 'La signature est obligatoire.' ].
	self attachmentKind = 'image' ifTrue: [ ^ 'Ajoutez une image.' ].
	^ 'Joignez un fichier.'
]

{ #category : 'validating' }
AXPLAttachmentDescription >> validationMessageFor: aValue [
	aValue isNil ifTrue: [ ^ self isRequired ifTrue: [ self requiredMessage ] ifFalse: [ nil ] ].
	((aValue isKindOf: AXPLAttachment) and: [ aValue isValidFor: self attachmentKind ])
		ifFalse: [ ^ AXPLAttachment refusalFor: self attachmentKind ].
	^ nil
]
