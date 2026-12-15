class_name RunnerController
extends Node
## Contrato común de control: el Runner pide un InputFrame por fotograma de física.
## PlayerInput lee el InputMap; BotBrain decide con percepción y navegación.


func sample() -> InputFrame:
	return InputFrame.new()
