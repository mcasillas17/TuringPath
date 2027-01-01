class_name ConfirmDialogScreen
extends Control

## Reusable themed confirmation dialog (leave walk / restart both boards / exit).
signal confirmed
signal cancelled

@onready var heading_label: Label = %HeadingLabel
@onready var detail_label: Label = %DetailLabel
@onready var cancel_button: Button = %CancelButton
@onready var confirm_button: Button = %ConfirmButton

func _ready() -> void:
	cancel_button.set_meta(&"ui_id", "stay")
	confirm_button.set_meta(&"ui_id", "confirm")
	cancel_button.pressed.connect(func() -> void: cancelled.emit())
	confirm_button.pressed.connect(func() -> void: confirmed.emit())

func configure(heading: String, detail: String, stay_text := "Keep playing", confirm_text := "Leave walk") -> void:
	heading_label.text = heading
	detail_label.text = detail
	cancel_button.text = stay_text
	cancel_button.accessibility_name = stay_text
	confirm_button.text = confirm_text
	confirm_button.accessibility_name = confirm_text
