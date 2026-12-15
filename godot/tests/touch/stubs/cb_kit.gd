class_name CbKit
static var pad_mode := false
static func fs(n: int) -> int: return n
static func focus_mode() -> int: return Control.FOCUS_ALL
static func num(v: float, decimals: int) -> String: return String.num(v, decimals)
static func fmt(v: float, decimals: int, _s = null) -> String: return String.num(v, decimals)
