class_name FileSignature
extends RefCounted
## Firma de los archivos del jugador (partidas, estadísticas globales y reloj): un HMAC del
## contenido con una clave del juego. Si alguien edita el archivo, la firma deja de cuadrar.
## No es infranqueable (la clave viaja dentro del juego); en el Hito 9 se cifra el juego
## exportado para que no sea trivial sacarla.
##
## La firma se calcula sobre una forma canónica del contenido: el diccionario pasado por
## JSON y de vuelta (así los enteros quedan como al leerlos del archivo) y con las claves
## ordenadas. Al leer se calcula igual, así que los dos lados siempre coinciden.

enum Result { VALID, UNSIGNED_OLD, INVALID }

const FIELD: String = "signature"
## Los archivos de versiones anteriores a esta pueden no tener firma.
const REQUIRED_FROM: String = "0.5.0"
const _KEY: String = "tc-7f3a9e21c4b8d05e6a1f2c9d8b7e4a30-taqueria"


## Añade (o rehace) la firma del diccionario.
static func sign_data(data: Dictionary) -> void:
	data.erase(FIELD)
	var round_trip: Variant = JSON.parse_string(JSON.stringify(data))
	data[FIELD] = _digest(_canonical(round_trip))


## Comprueba la firma de un diccionario leído de un archivo.
static func check(data: Dictionary) -> Result:
	if not data.has(FIELD):
		return Result.UNSIGNED_OLD if is_older_than_required(str(data.get("game_version", ""))) \
				else Result.INVALID
	var copy: Dictionary = data.duplicate(true)
	copy.erase(FIELD)
	return Result.VALID if _digest(_canonical(copy)) == str(data[FIELD]) else Result.INVALID


## ¿La versión es anterior a REQUIRED_FROM? (vacía = muy antigua)
static func is_older_than_required(version: String) -> bool:
	if version.is_empty():
		return true
	var mine: PackedStringArray = version.split(".")
	var required: PackedStringArray = REQUIRED_FROM.split(".")
	for i: int in required.size():
		var a: int = int(mine[i]) if i < mine.size() else 0
		var b: int = int(required[i])
		if a != b:
			return a < b
	return false


static func _canonical(value: Variant) -> String:
	return JSON.stringify(value, "", true)


static func _digest(text: String) -> String:
	var crypto := Crypto.new()
	return crypto.hmac_digest(HashingContext.HASH_SHA256, _KEY.to_utf8_buffer(), text.to_utf8_buffer()).hex_encode()
