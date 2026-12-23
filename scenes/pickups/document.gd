class_name Document
extends StaticBody3D
## Something to read: a clipping, a diary page, a printout. Interact (E)
## takes it and opens it on screen; E again puts it away. The world keeps
## moving while you read.
## Lives on physics layer 5 ("interactable").

@export var title := "NEWSPAPER CLIPPING"
@export_multiline var text := ""
@export var display_name := "CLIPPING"
