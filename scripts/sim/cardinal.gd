class_name Cardinal
extends RefCounted
## Modelo cardinal con inflexión (temperatura y pH).
## f(x) = (x−xmax)(x−xmin)² / ((xopt−xmin)[(xopt−xmin)(x−xopt) − (xopt−xmax)(xopt+xmin−2x)])
## Devuelve 0 fuera de (xmin, xmax).


static func f(x: float, xmin: float, xopt: float, xmax: float) -> float:
	if x <= xmin or x >= xmax:
		return 0.0
	var num: float = (x - xmax) * pow(x - xmin, 2.0)
	var den: float = (xopt - xmin) * ((xopt - xmin) * (x - xopt) - (xopt - xmax) * (xopt + xmin - 2.0 * x))
	if is_zero_approx(den):
		return 0.0
	return clampf(num / den, 0.0, 1.0)


## Monod: S / (Ks + S)
static func monod(s: float, ks: float) -> float:
	if s <= 0.0:
		return 0.0
	return s / (ks + s)


## Freno por desechos: 1 − (W/100)²; 'suavizado' < 1 para la mutación Biopelícula.
static func waste(w: float, suavizado: float = 1.0) -> float:
	return clampf(1.0 - suavizado * pow(w / 100.0, 2.0), 0.0, 1.0)
