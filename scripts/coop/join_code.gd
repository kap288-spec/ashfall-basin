class_name JoinCode
extends RefCounted
## A short code that stands for a host's address, so a friend types
## "K7F2-9QXA" instead of 192.168.1.20. The code holds the address (IPv4),
## the port (BASE_PORT plus 0 to 15) and a check that catches most typing
## mistakes. Its bits are shuffled so neighbouring addresses don't give
## look-alike codes. It uses digits and capitals without I, L, O and U;
## typed I or L is read as 1 and O as 0, and case, spaces and dashes don't
## matter.
##
## No server is involved: a code only works where the address does (the
## same Wi-Fi, Tailscale, or the host's internet address once their router
## lets friends in; see RouterPort).

## The co-op port (Coop.PORT is this).
const BASE_PORT := 24680
const ALPHABET := "0123456789ABCDEFGHJKMNPQRSTVWXYZ"
const LENGTH := 8
## Ports a code can hold: BASE_PORT to BASE_PORT + PORT_SPAN - 1.
const PORT_SPAN := 16
const _MASK20 := 0xFFFFF
const _KEYS: Array[int] = [0x3C6EF, 0x8D2A1, 0x1F7B3, 0x6A09E]


## The code for an IPv4 address and port, like "K7F2-9QXA", or "" when a
## code can't hold them.
static func encode(address: String, port: int) -> String:
	var ip := _ip_number(address)
	var offset := port - BASE_PORT
	if ip < 0 or offset < 0 or offset >= PORT_SPAN:
		return ""
	var data := (ip << 4) | offset
	var value := _shuffle((data << 4) | _check(data), true)
	var out := ""
	for i in LENGTH:
		out += ALPHABET[(value >> (5 * (LENGTH - 1 - i))) & 31]
	return out.left(4) + "-" + out.right(4)


## [address, port] for a code, or [] when it isn't a valid one.
static func decode(text: String) -> Array:
	var clean := _clean(text)
	if clean.length() != LENGTH:
		return []
	var value := 0
	for ch in clean:
		var n := ALPHABET.find(ch)
		if n < 0:
			return []
		value = (value << 5) | n
	value = _shuffle(value, false)
	var data := value >> 4
	if _check(data) != value & 0xF:
		return []
	var ip := data >> 4
	return ["%d.%d.%d.%d" % [(ip >> 24) & 255, (ip >> 16) & 255, (ip >> 8) & 255, ip & 255],
		BASE_PORT + (data & 0xF)]


## True when the text is shaped like a code (eight code letters, with or
## without the dash), whether or not it's a valid one: an address has
## dots or a colon.
static func looks_like_code(text: String) -> bool:
	if text.contains(".") or text.contains(":"):
		return false
	var clean := _clean(text)
	if clean.length() != LENGTH:
		return false
	for ch in clean:
		if not ALPHABET.contains(ch):
			return false
	return true


## This computer's addresses that friends on the same network could reach,
## best first: home network ones (192.168, then 10, then 172.16 to 31)
## before others. Leaves out loopback, self-assigned, Tailscale and
## virtual-machine ones.
static func home_addresses() -> PackedStringArray:
	var found: Array = []
	for iface: Dictionary in IP.get_local_interfaces():
		if _is_virtual(str(iface.get("name", "")) + " " + str(iface.get("friendly", ""))):
			continue
		for a: String in iface.get("addresses", []):
			if _ip_number(a) < 0 or a.begins_with("127.") or a.begins_with("169.254.") or is_tailscale(a):
				continue
			if not found.has(a):
				found.append(a)
	found.sort_custom(func(a: String, b: String) -> bool: return _rank(a) < _rank(b))
	return PackedStringArray(found)


## This computer's Tailscale address (100.64.0.0/10), or "".
static func tailscale_address() -> String:
	for a in IP.get_local_addresses():
		if is_tailscale(a):
			return a
	return ""


static func is_tailscale(address: String) -> bool:
	var ip := _ip_number(address)
	return ip >= 0 and (ip >> 22) == ((100 << 2) | 1)


## An address that only works inside a home or provider network (so an
## internet address that is one of these is shared by many homes).
static func is_private(address: String) -> bool:
	var ip := _ip_number(address)
	if ip < 0:
		return false
	return (ip >> 24) == 10 or (ip >> 20) == ((172 << 4) | 1) or (ip >> 16) == ((192 << 8) | 168) \
		or is_tailscale(address)


static func _rank(address: String) -> int:
	if address.begins_with("192.168."):
		return 0
	if address.begins_with("10."):
		return 1
	if is_private(address):
		return 2
	return 3


static func _is_virtual(interface_name: String) -> bool:
	var lower := interface_name.to_lower()
	for word in ["bridge", "docker", "vbox", "virtualbox", "vmnet", "vmware", "vethernet", "hyper-v", "veth", "wsl"]:
		if lower.contains(word):
			return true
	return false


## The address as one number, or -1 when it isn't IPv4.
static func _ip_number(address: String) -> int:
	var parts := address.strip_edges().split(".")
	if parts.size() != 4:
		return -1
	var ip := 0
	for p in parts:
		if not p.is_valid_int() or int(p) < 0 or int(p) > 255:
			return -1
		ip = (ip << 8) | int(p)
	return ip


static func _clean(text: String) -> String:
	return text.strip_edges().to_upper().replace("-", "").replace(" ", "") \
		.replace("I", "1").replace("L", "1").replace("O", "0")


## Four check bits from the 36 bits of address and port.
static func _check(data: int) -> int:
	var h := (data ^ (data >> 17)) & 0xFFFFFFFF
	h = (h * 0x2C1B3C6D) & 0xFFFFFFFF
	h ^= h >> 15
	h = (h * 0x297A2D39) & 0xFFFFFFFF
	h ^= h >> 16
	return h & 0xF


## A reversible shuffle of 40 bits (a four-round Feistel network).
static func _shuffle(value: int, forward: bool) -> int:
	var left := (value >> 20) & _MASK20
	var right := value & _MASK20
	if forward:
		for i in _KEYS.size():
			var t := left ^ _round(right, i)
			left = right
			right = t
	else:
		for i in range(_KEYS.size() - 1, -1, -1):
			var t := right ^ _round(left, i)
			right = left
			left = t
	return (left << 20) | right


static func _round(half: int, i: int) -> int:
	return (((half + _KEYS[i]) * 0x2C1B3C6D) >> 11) & _MASK20
