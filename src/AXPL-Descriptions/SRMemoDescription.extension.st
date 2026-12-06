Extension { #name : 'SRMemoDescription' }

{ #category : '*AXPL-Descriptions' }
SRMemoDescription >> acceptAXPLVisitor: aVisitor [
	"Un texte long (plusieurs lignes) : la page web l'affiche dans une
	zone de texte. Sans cette méthode, il hériterait du dispatch de
	SRStringDescription et serait saisi sur une seule ligne."
	^ aVisitor visitMemoDescription: self
]
