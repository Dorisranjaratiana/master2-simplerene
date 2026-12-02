"Démarre l'application web AXΨL dans une image Pharo neuve (utilisé par la CI,
utilisable aussi en local) : charge AXΨL depuis ce dépôt, puis le serveur
sur le port 8080 avec l'exemple ClientHopital."
| root |
root := (Smalltalk os environment at: 'AXPL_REPO' ifAbsent: [ FileLocator workingDirectory fullName ]).
Metacello new
	baseline: 'AXPL';
	repository: 'tonel://' , root , '/src';
	onConflict: [ :ex | ex useIncoming ];
	onUpgrade: [ :ex | ex useIncoming ];
	load: #( 'core' 'web' ).
(Smalltalk at: #AXPLWebServer) onPort: 8080 forTargetObject: (Smalltalk at: #ClientHopital) new.
Transcript show: 'AXPL web prêt sur http://127.0.0.1:8080/'; cr.
