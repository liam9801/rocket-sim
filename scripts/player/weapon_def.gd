class_name WeaponDef
extends RefCounted
## One carried weapon: magazine, reserve ammo, fire rate and spread.

var id: String = "pistol"
var display_name: String = "PISTOL"
var mag: int = 12
var mag_size: int = 12
var reserve: int = 48
var automatic: bool = false
var fire_interval: float = 0.22
var reload_time: float = 1.3
var spread_hip: float = 0.035
var spread_aim: float = 0.006


func _init(
	p_id: String, p_name: String, p_mag_size: int, p_mag: int, p_reserve: int,
	p_automatic: bool, p_fire_interval: float, p_reload_time: float,
	p_spread_hip: float, p_spread_aim: float
) -> void:
	id = p_id
	display_name = p_name
	mag_size = p_mag_size
	mag = p_mag
	reserve = p_reserve
	automatic = p_automatic
	fire_interval = p_fire_interval
	reload_time = p_reload_time
	spread_hip = p_spread_hip
	spread_aim = p_spread_aim


static func pistol() -> WeaponDef:
	return WeaponDef.new("pistol", "PISTOL", 12, 12, 48, false, 0.22, 1.3, 0.035, 0.006)


static func smg() -> WeaponDef:
	return WeaponDef.new("smg", "SMG", 30, 30, 90, true, 0.085, 1.7, 0.06, 0.018)
