Extension { #name : 'AXPLFramework' }

{ #category : '*AXPL-SpecForm' }
AXPLFramework >> specFormPresenterAt: aLevel [
	"Le formulaire de ce niveau, dessiné par Spec-Form (au lieu d'AXPLSpecVisitor),
	avec sous chaque section les champs que ce niveau masque."
	^ AXPLSpecFormPresenter
		on: self
		context: (AXPLContext level: aLevel)
		owner: nil
		validationHandler: nil
]
