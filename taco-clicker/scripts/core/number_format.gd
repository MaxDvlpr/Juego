class_name NumberFormat
extends RefCounted
## Convierte números del juego en texto legible.
## compact(): contador principal. Completo con separador hasta 1M (890,010), luego 1.01M.
## short():   espacios pequeños. Abrevia desde 1K (1.5K, 2.35M).
## rate():    producción por segundo. Decimales bajo 1K (0.1 / 3.75), luego como short().

const SUFFIXES: Array[String] = [
	"", "K", "M", "B", "T", "Qt", "Qn", "Sx", "Sp", "Oct", "No", "De"
]
const DECIMAL_SEPARATOR: String = "."
const THOUSANDS_SEPARATOR: String = ","
const COMPACT_FROM: float = 1000000.0
const SHORT_FROM: float = 1000.0


static func compact(value: float) -> String:
	if value < COMPACT_FROM:
		return _group_thousands(int(value))
	return _abbreviate(value)


static func short(value: float) -> String:
	if value < SHORT_FROM:
		return str(int(value))
	return _abbreviate(value)


static func rate(value: float) -> String:
	if value >= SHORT_FROM:
		return _abbreviate(value)
	return _with_decimals(floori(value * 100.0 + 0.000000001))


static func _abbreviate(value: float) -> String:
	var tier: int = 0
	var scaled: float = value
	while scaled >= 1000.0 and tier < SUFFIXES.size() - 1:
		scaled /= 1000.0
		tier += 1

	if scaled >= 1000.0:
		return String.num_scientific(value)

	var hundredths: int = mini(floori(scaled * 100.0 + 0.000000001), 99999)
	return _with_decimals(hundredths) + SUFFIXES[tier]


static func _with_decimals(hundredths: int) -> String:
	var whole: int = floori(hundredths / 100.0)
	var fraction: int = hundredths - whole * 100
	var text: String = str(whole)
	if fraction > 0:
		text += DECIMAL_SEPARATOR + ("%02d" % fraction).rstrip("0")
	return text


static func _group_thousands(n: int) -> String:
	var digits: String = str(n)
	var result: String = ""
	var count: int = 0
	for i in range(digits.length() - 1, -1, -1):
		result = digits[i] + result
		count += 1
		if count % 3 == 0 and i > 0:
			result = THOUSANDS_SEPARATOR + result
	return result
