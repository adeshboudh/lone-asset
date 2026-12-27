class_name AmmoRules
extends RefCounted
## Ammunition bookkeeping: which magazine to take, and how much ammunition another gun gets. Pure.


## Index of the spare magazine with the most rounds; -1 when there is none.
static func fullest(magazines: Array[int]) -> int:
	var best: int = -1
	for i: int in magazines.size():
		if best < 0 or magazines[i] > magazines[best]:
			best = i
	return best


## Rounds in the fullest spare magazine; 0 when there is none.
static func best_spare(magazines: Array[int]) -> int:
	var best: int = fullest(magazines)
	return magazines[best] if best >= 0 else 0


## Every round of a gun: chamber, magazine or tube, and spares.
static func total(amount: int, chambered: bool, magazines: Array[int], loose: int) -> int:
	var rounds: int = amount + loose + (1 if chambered else 0)
	for magazine: int in magazines:
		rounds += magazine
	return rounds


## Rounds of a full kit that a share (0-1) of the ammunition buys. Rounded down, so swapping guns never adds rounds.
static func rounds_of(share: float, full: int) -> int:
	return floori(clampf(share, 0.0, 1.0) * full + 0.001)


## Puts rounds into a gun: the chamber first, then the magazine or tube, then spare magazines (or loose rounds for a
## manual gun, `spare_magazines` 0). Returns {"chamber": bool, "amount": int, "magazines": Array[int], "loose": int}.
static func distribute(rounds: int, capacity: int, spare_magazines: int) -> Dictionary:
	var chambered: bool = rounds > 0
	var rest: int = maxi(rounds - 1, 0)
	var amount: int = mini(rest, capacity)
	rest -= amount
	var magazines: Array[int] = []
	while magazines.size() < spare_magazines and rest > 0:
		magazines.append(mini(rest, capacity))
		rest -= magazines[-1]
	return {"chamber": chambered, "amount": amount, "magazines": magazines, "loose": rest}
