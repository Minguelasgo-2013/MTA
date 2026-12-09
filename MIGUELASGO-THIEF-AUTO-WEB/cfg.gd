extends RefCounted
# Constantes compartidas de la ciudad y modos de coche

const N := 8            # bloques por lado
const B := 72.0         # distancia entre calles
const RW := 14.0        # ancho de calle
const SW := 3.0         # ancho de acera
const HALF := 288.0     # N * B / 2
const LANE := 3.6       # distancia del carril al centro de la calle
const WALK := 8.6       # distancia de la acera al centro de la calle

const PARKED := 0
const TRAFFIC := 1
const POLICE := 2
const PLAYER := 3
const WRECK := 4


static func road_snap(v: float) -> float:
	return roundf(v / B) * B


static func near_inter(v: float, margin: float) -> bool:
	return absf(fposmod(v + B * 0.5, B) - B * 0.5) < margin
