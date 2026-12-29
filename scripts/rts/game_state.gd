extends Node
## Player-wide session state shared across levels: the selected faction, global
## mana (0..1000) and money, plus the dev-mode infinite toggles.

signal faction_changed(faction: Resource)
signal mana_changed(value: float)
signal money_changed(value: int)
signal infinite_mana_changed(enabled: bool)
signal infinite_money_changed(enabled: bool)
signal global_cast_began()
signal upgrade_changed(team: int, upgrade: StringName, enabled: bool)

const FACTION_IDS := [
	"warlocks", "elementalists", "fairy_fembois", "spiritualists",
]
const FACTION_DIR := "res://data/factions/"
const DEFAULT_FACTION := "elementalists"
const VOICE_SETTINGS := "user://voice.cfg"
const MONEY_INFINITE := 999999999

var command_voice_percent := 10
var faction: Resource = null
var factions: Array[Resource] = []
var opponents: Array[Resource] = []
var mana: float = 0.0
var max_mana: float = 1000.0
var money: int = 0
var infinite_mana: bool = false
var infinite_money: bool = false
var global_cooldown_remaining: float = 0.0
var secondary_cooldown_remaining := 0.0
var _research: Dictionary = {}


func has_upgrade(team: int, upgrade: StringName) -> bool:
	return upgrade == &"" or _research.get(team, {}).has(upgrade)


func set_upgrade(team: int, upgrade: StringName, enabled: bool) -> void:
	if upgrade == &"" or has_upgrade(team, upgrade) == enabled:
		return
	if enabled:
		_research.get_or_add(team, {})[upgrade] = true
	else:
		_research[team].erase(upgrade)
	upgrade_changed.emit(team, upgrade, enabled)


func save_command_voice_percent(percent: int) -> void:
	command_voice_percent = clampi(percent, 1, 100)
	var config := ConfigFile.new()
	config.set_value("voice", "command_percent", command_voice_percent)
	if config.save(VOICE_SETTINGS) != OK:
		push_warning("Could not save voice preferences")


func _ready() -> void:
	var config := ConfigFile.new()
	if config.load(VOICE_SETTINGS) == OK:
		command_voice_percent = clampi(int(config.get_value("voice", "command_percent", 10)), 1, 100)
	_load_factions()
	set_faction(&"elementalists")


func _process(delta: float) -> void:
	secondary_cooldown_remaining = maxf(0.0, secondary_cooldown_remaining - delta)
	if global_cooldown_remaining > 0.0:
		global_cooldown_remaining = maxf(0.0, global_cooldown_remaining - delta)


# --------------------------------------------------------------------- factions

func _load_factions() -> void:
	factions.clear()
	opponents.clear()
	for id: String in FACTION_IDS:
		var path := FACTION_DIR + id + ".tres"
		if ResourceLoader.exists(path):
			var res: Resource = load(path)
			if res != null:
				factions.append(res)
	# Preserve the tester's default enemy at index zero across faction changes.
	for faction_entry in factions:
		if faction_entry.id == DEFAULT_FACTION:
			opponents.append_array(faction_entry.units)
	for faction_entry in factions:
		if faction_entry.id != DEFAULT_FACTION:
			opponents.append_array(faction_entry.units)


func faction_ids() -> PackedStringArray:
	return PackedStringArray(FACTION_IDS)


func faction_index() -> int:
	var f: Resource = faction
	for i in factions.size():
		if factions[i] == f:
			return i
	return -1


func set_faction(id: StringName) -> void:
	for f: Resource in factions:
		if f.get("id") == id:
			faction = f
			faction_changed.emit(faction)
			return
	# Fall back to whichever faction resource was loaded first if the id is unknown.
	if faction == null and not factions.is_empty():
		faction = factions[0]
		faction_changed.emit(faction)


# ------------------------------------------------------------------------ mana

func is_mana_full() -> bool:
	return infinite_mana or mana >= max_mana


func has_mana(cost: float) -> bool:
	return infinite_mana or mana >= cost


func spend_mana(cost: float) -> bool:
	if not has_mana(cost):
		return false
	if not infinite_mana:
		mana = maxf(0.0, mana - cost)
		mana_changed.emit(mana)
	return true


func add_mana(amount: float) -> void:
	mana = clampf(mana + amount, 0.0, max_mana)
	mana_changed.emit(mana)


func set_infinite_mana(enabled: bool) -> void:
	infinite_mana = enabled
	if enabled:
		mana = max_mana
	mana_changed.emit(mana)
	infinite_mana_changed.emit(enabled)


func set_infinite_money(enabled: bool) -> void:
	infinite_money = enabled
	money = MONEY_INFINITE if enabled else 0
	money_changed.emit(money)
	infinite_money_changed.emit(enabled)


# ------------------------------------------------------------------ global spell

func current_global_spell(slot := 0) -> Resource:
	if faction == null:
		return null
	return faction.global_spell if slot == 0 else faction.secondary_global_spell


func can_cast_global(slot := 0) -> bool:
	var spell: Resource = current_global_spell(slot)
	if spell == null:
		return false
	if (global_cooldown_remaining if slot == 0 else secondary_cooldown_remaining) > 0.0:
		return false
	return has_mana(float(spell.get("mana_cost")))


func cast_global(slot := 0) -> bool:
	var spell: Resource = current_global_spell(slot)
	if spell == null or not can_cast_global(slot):
		return false
	spend_mana(float(spell.get("mana_cost")))
	if slot == 0:
		global_cooldown_remaining = spell.cooldown
	else:
		secondary_cooldown_remaining = spell.cooldown
	global_cast_began.emit()
	return true
