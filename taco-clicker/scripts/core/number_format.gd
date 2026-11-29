class_name NumberFormat
extends RefCounted
## Convierte números del juego en texto legible.
## Menores a 1 millón: completos con separador de miles (1,023 / 890,010).
## Desde 1 millón: compactos y truncados, sin ceros sobrantes (1M, 1.01M, 4.5B).

const SUFFIXES: Array[String] = [
	"", "K", "M", "B", "T", "Qa", "Qn", "Sx", "Sp", "Oc", "No", "De"
]
const DECIMAL_SEPARATOR: String = "."
const THOUSANDS_SEPARATOR: String = ","
const COMPACT_FROM: float = 1000000.0


static func compact(value: float) -> String:
	if value < COMPACT_FROM:
		return _group_thousands(int(value))

	var tier: int = 0
	var scaled: float = value
	while scaled >= 1000.0 and tier < SUFFIXES.size() - 1:
		scaled /= 1000.0
		tier += 1

	if scaled >= 1000.0:
		return String.num_scientific(value)

	# Truncamos a centésimas (nunca mostramos más de lo que hay).
	var hundredths: int = mini(floori(scaled * 100.0 + 0.000000001), 99999)
	var whole: int = floori(hundredths / 100.0)
	var fraction: int = hundredths - whole * 100

	var text: String = str(whole)
	if fraction > 0:
		text += DECIMAL_SEPARATOR + ("%02d" % fraction).rstrip("0")
	return text + SUFFIXES[tier]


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
