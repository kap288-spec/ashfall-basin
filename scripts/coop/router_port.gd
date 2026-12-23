class_name RouterPort
extends RefCounted
## Asks the host's home router (by UPnP) to let friends from outside reach
## this computer on the co-op port, so the host can give them an internet
## join code, and asks it to stop again when the session ends. Asking takes
## a few seconds, so it runs on its own thread; `finished` comes back on
## the main thread.
##
## Problems: "no_router" (no answer, or UPnP is off), "shared_address" (the
## internet provider shares one address between homes, so friends can't
## reach this one) and "refused" (the router said no).

signal finished(address: String, problem: String)

## The internet address friends reach, once the router lets them in.
var address: String = ""
var problem: String = ""

var _port: int = 0
var _upnp: UPNP
var _thread: Thread
var _work: Callable
var _closed: bool = false
## What the router said (written by the thread, read after it ends).
var _result: Dictionary = {}


## `work` stands in for the router in tests: it takes the port and returns
## {"address"} or {"problem"} (and "upnp", to close it again). It runs on
## the thread.
func _init(work: Callable = Callable()) -> void:
	_work = work if work.is_valid() else ask_router


## Still waiting for the router.
func busy() -> bool:
	return _thread != null


## Asks the router to let friends in on `port`. Does nothing while an
## earlier ask is still out (whoever owns this keeps it while it's busy).
func open(port: int) -> void:
	if busy():
		return
	_closed = false
	_port = port
	address = ""
	problem = ""
	_thread = Thread.new()
	_thread.start(_ask.bind(port))


## Stops letting friends in (now, or as soon as the router answers).
func close() -> void:
	_closed = true
	address = ""
	problem = ""
	if not busy():
		_let_go()


## Quitting: waits for any answer still coming, then lets go.
func shut_down() -> void:
	_closed = true
	if busy():
		_thread.wait_to_finish()
		_thread = null
		_upnp = _result.get("upnp") as UPNP
	_let_go()


func _ask(port: int) -> void:
	_result = _work.call(port)
	_finish.call_deferred()


func _finish() -> void:
	if _thread == null:
		return
	_thread.wait_to_finish()
	_thread = null
	_upnp = _result.get("upnp") as UPNP
	if _closed:
		_let_go()
		return
	address = str(_result.get("address", ""))
	problem = "" if address != "" else str(_result.get("problem", "no_router"))
	finished.emit(address, problem)


func _let_go() -> void:
	if _upnp != null:
		_upnp.delete_port_mapping(_port, "UDP")
		_upnp = null
	address = ""


## The real router: find it, check its internet address is this home's own,
## and forward the port to this computer (until the session ends).
static func ask_router(port: int) -> Dictionary:
	var upnp := UPNP.new()
	if upnp.discover(2000, 2, "InternetGatewayDevice") != UPNP.UPNP_RESULT_SUCCESS:
		return {"problem": "no_router"}
	var gateway := upnp.get_gateway()
	if gateway == null or not gateway.is_valid_gateway():
		return {"problem": "no_router"}
	var outside := upnp.query_external_address()
	if JoinCode.encode(outside, JoinCode.BASE_PORT) == "":
		return {"problem": "no_router"}
	if JoinCode.is_private(outside):
		return {"problem": "shared_address"}
	if upnp.add_port_mapping(port, port, "Ashfall Basin co-op", "UDP", 0) != UPNP.UPNP_RESULT_SUCCESS:
		return {"problem": "refused"}
	return {"address": outside, "upnp": upnp}
