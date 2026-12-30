class_name AmmoRules
extends RefCounted
## Ammunition bookkeeping: which magazine to take, and how a kit is laid out. Pure.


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
