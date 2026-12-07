class_name UpgradeCard
extends PanelContainer

@onready var _title_label: Label = $MarginContainer/VBox/Title
@onready var _desc_label: Label = $MarginContainer/VBox/Description
@onready var _icon_tex: TextureRect = $MarginContainer/VBox/IconBackground/Icon

const REACTION_PAIR_INDICATOR_SCRIPT := preload("res://scripts/ui/reaction_pair_indicator.gd")

var _reaction_visual: Control
var _rank_pips: Label
var default_bg_color = Color(0.12, 0.14, 0.18)
var selected_bg_color = Color(0.12, 0.22, 0.3)
var default_border = Color(0.34, 0.39, 0.46)
var selected_border = Color(0.45, 0.82, 1.0)

func _ready() -> void:
	_reaction_visual = REACTION_PAIR_INDICATOR_SCRIPT.new()
	_reaction_visual.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	$MarginContainer/VBox/IconBackground.add_child(_reaction_visual)
	_rank_pips = Label.new()
	_rank_pips.name = "RankPips"
	_rank_pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rank_pips.anchor_left = 1.0
	_rank_pips.anchor_right = 1.0
	_rank_pips.offset_left = -42.0
	_rank_pips.offset_right = -6.0
	_rank_pips.offset_top = 4.0
	_rank_pips.offset_bottom = 24.0
	_rank_pips.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_rank_pips.add_theme_font_size_override("font_size", 13)
	_rank_pips.add_theme_color_override("font_color", Color(1.0, 0.86, 0.48))
	_rank_pips.add_theme_color_override("font_shadow_color", Color(0.05, 0.04, 0.03, 0.95))
	_rank_pips.add_theme_constant_override("shadow_offset_x", 1)
	_rank_pips.add_theme_constant_override("shadow_offset_y", 1)
	_rank_pips.visible = false
	$MarginContainer/VBox/IconBackground.add_child(_rank_pips)

func set_upgrade(title: String, desc: String, icon: Texture2D = null) -> void:
	_title_label.text = title
	_desc_label.text = desc
	if icon != null:
		_icon_tex.texture = icon
	else:
		_icon_tex.texture = null

func set_reaction_visual(pair: Array, rank: int, favored: StringName = &"") -> void:
	if _reaction_visual != null:
		_reaction_visual.call("set_reaction", pair, rank, favored)


func set_rank_pips(rank: int, max_rank: int = 2) -> void:
	if _rank_pips == null:
		return
	var safe_max := maxi(max_rank, 1)
	var safe_rank := clampi(rank, 0, safe_max)
	_rank_pips.text = "●".repeat(safe_rank) + "○".repeat(safe_max - safe_rank)
	_rank_pips.visible = true


func clear_rank_pips() -> void:
	if _rank_pips != null:
		_rank_pips.visible = false

func set_selected(selected: bool) -> void:
	if not has_theme_stylebox_override("panel"):
		var base_style = get_theme_stylebox("panel")
		if base_style != null:
			add_theme_stylebox_override("panel", base_style.duplicate())
		else:
			var new_style = StyleBoxFlat.new()
			new_style.set_border_width_all(2)
			add_theme_stylebox_override("panel", new_style)
	
	var style = get_theme_stylebox("panel")
	if style is StyleBoxFlat:
		style.bg_color = selected_bg_color if selected else default_bg_color
		style.border_color = selected_border if selected else default_border
	elif style is StyleBoxTexture:
		style.modulate_color = selected_bg_color if selected else Color.WHITE
