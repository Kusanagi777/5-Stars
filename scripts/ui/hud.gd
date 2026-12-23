extends CanvasLayer
## On-screen display: wanted stars, cash and loot, how close witnesses are to
## noticing a crime, and the prompt for whatever the player can interact with.

@onready var _stars: Control = $Stars
@onready var _money: Label = $Money
@onready var _detection: ProgressBar = $Detection
@onready var _notice: Label = $Notice
@onready var _prompt: Label = $Prompt
@onready var _progress: ProgressBar = $Progress


func _ready() -> void:
	Heat.stars_changed.connect(func(stars: int) -> void: _stars.stars = stars)
	Wallet.changed.connect(_update_money)
	_stars.stars = Heat.stars
	_update_money()


func _process(_delta: float) -> void:
	_update_witnesses()
	_update_prompt()


func _update_money() -> void:
	_money.text = "Cash $%d    Loot $%d" % [Wallet.cash, Wallet.loot_value]


func _update_witnesses() -> void:
	var awareness := 0.0
	var reporting := false
	for civilian: Civilian in get_tree().get_nodes_in_group(&"civilians"):
		match civilian.state:
			Civilian.State.ROUTINE:
				awareness = maxf(awareness, civilian.perception.awareness)
			Civilian.State.ALARMED:
				reporting = true
	_detection.visible = awareness > 0.0 and not reporting
	_detection.value = awareness
	_notice.visible = reporting
	if Heat.in_safe_place:
		_notice.visible = true
		_notice.text = "Safe: heat is cooling off"
	else:
		_notice.text = "A witness is calling the police!"


func _update_prompt() -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	var focused := player.focused if player != null else null
	_prompt.visible = focused != null
	_progress.visible = focused != null and player.interact_progress > 0.0
	if focused != null:
		_prompt.text = focused.prompt
		_progress.value = player.interact_progress
