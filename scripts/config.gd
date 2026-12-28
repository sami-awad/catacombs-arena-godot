extends Node
## Weapon table, match settings and palette rules. The host owns settings;
## they are copied to clients when a match starts.

const WEAPON_ORDER := ["pistol", "smg", "shotgun", "rocket", "blade"]

const WEAPONS := {
	"pistol": {
		"title": "Pistol", "dmg": 17.0, "rpm": 320.0, "spread": 1.6, "speed": 1650.0,
		"pellets": 1, "splash": 0.0, "splash_r": 0.0, "melee": false, "reach": 0.0,
		"ammo": 9999, "mag": 12, "reload": 1.1, "auto": true, "kick": 26.0, "sound": "pistol", "flash": 0,
	},
	"smg": {
		"title": "SMG", "dmg": 8.5, "rpm": 780.0, "spread": 4.2, "speed": 1550.0,
		"pellets": 1, "splash": 0.0, "splash_r": 0.0, "melee": false, "reach": 0.0,
		"ammo": 200, "mag": 30, "reload": 1.6, "auto": true, "kick": 12.0, "sound": "smg", "flash": 1,
	},
	"shotgun": {
		"title": "Shotgun", "dmg": 8.0, "rpm": 78.0, "spread": 9.0, "speed": 1350.0,
		"pellets": 7, "splash": 0.0, "splash_r": 0.0, "melee": false, "reach": 0.0,
		"ammo": 28, "mag": 6, "reload": 1.9, "auto": false, "kick": 120.0, "sound": "shotgun", "flash": 2,
	},
	"rocket": {
		"title": "Rocket", "dmg": 42.0, "rpm": 52.0, "spread": 0.6, "speed": 900.0,
		"pellets": 1, "splash": 46.0, "splash_r": 108.0, "melee": false, "reach": 0.0,
		"ammo": 7, "mag": 1, "reload": 2.2, "auto": false, "kick": 90.0, "sound": "rocket", "flash": 2,
	},
	"blade": {
		"title": "Blade", "dmg": 36.0, "rpm": 150.0, "spread": 0.0, "speed": 0.0,
		"pellets": 1, "splash": 0.0, "splash_r": 0.0, "melee": true, "reach": 52.0,
		"ammo": 9999, "mag": 9999, "reload": 0.0, "auto": true, "kick": 0.0, "sound": "blade", "flash": -1,
	},
}

# Feel values (movement, jetpack, aiming, camera) live in scripts/tuning.gd.
# Weapon stats and match settings live here.

# ---- match settings (host owned) ----
var enabled := {"pistol": true, "smg": true, "shotgun": true, "rocket": true, "blade": true}
var bots := 3
var score_limit := 20
var time_limit := 240.0
var mode := 0            # 0 = free for all, 1 = two teams
var friendly_fire := false
var max_players := 12

const TEAM_COLORS := [Color("3b82f6"), Color("ef4444")]
const FFA_COLORS := [Color("22d3ee"), Color("f59e0b"), Color("a78bfa"), Color("34d399")]


func enabled_list() -> Array:
	var out := []
	for k in WEAPON_ORDER:
		if enabled.get(k, false):
			out.append(k)
	if out.is_empty():
		out.append("pistol")
	return out


func weapon(id: String) -> Dictionary:
	return WEAPONS.get(id, WEAPONS["pistol"])


func palette_for(team: int, slot: int) -> String:
	if mode == 1:
		return "team_blue" if team == 0 else "team_red"
	return "ffa_%d" % ((slot % 4) + 1)


func color_for(team: int, slot: int) -> Color:
	if mode == 1:
		return TEAM_COLORS[clampi(team, 0, 1)]
	return FFA_COLORS[slot % 4]


func settings_dict() -> Dictionary:
	return {
		"enabled": enabled.duplicate(),
		"bots": bots,
		"score_limit": score_limit,
		"time_limit": time_limit,
		"mode": mode,
		"friendly_fire": friendly_fire,
		"max_players": max_players,
	}


func apply_settings(d: Dictionary) -> void:
	enabled = d.get("enabled", enabled).duplicate()
	bots = int(d.get("bots", bots))
	score_limit = int(d.get("score_limit", score_limit))
	time_limit = float(d.get("time_limit", time_limit))
	mode = int(d.get("mode", mode))
	friendly_fire = bool(d.get("friendly_fire", friendly_fire))
	max_players = int(d.get("max_players", max_players))
