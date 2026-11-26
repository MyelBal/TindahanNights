class_name PortOpener
extends RefCounted
## Asks the home router (UPnP) to pass the game's UDP port through to this PC, so a partner on the internet can
## reach the host, and reads the router's internet address for the invite code. Runs off the main thread:
## discovery waits up to DISCOVER_MS for routers to answer. close() takes the port back down.
##
## Results (`done`, on the main thread): {state, external_ip} with state
##   "open"       the port is open and external_ip is a real internet address: the invite code works
##   "cgnat"      the router's own address is shared by the provider (100.64.x or private): nobody outside
##                can reach this home whatever is opened
##   "no_router"  no router answered (UPnP turned off, or none on this network)
##   "refused"    the router answered but would not open the port (a port forwarded by hand still works)
##
## Lifetime: the owner keeps the opener referenced until busy() is false. A Thread freed while it runs crashes,
## and a Callable does not keep its object alive.

signal done(result: Dictionary)

const DESCRIPTION := "Tindahan Nights"
const DISCOVER_MS := 2000
## What --upnp-fake=STATE stands in with: a test launch must never open a real port on the user's router.
## 203.0.113.x is the documentation range, never a real host.
const FAKES := {
	"open": {"state": "open", "external_ip": "203.0.113.7"},
	"cgnat": {"state": "cgnat", "external_ip": "100.72.1.9"},
	"no_router": {"state": "no_router", "external_ip": ""},
	"refused": {"state": "refused", "external_ip": "203.0.113.7"},
}

var _upnp: UPNP
var _thread: Thread
var _port := 0
var _pending := false     # start() ran and _finish() has not: the router's answer is still on its way
var _cancelled := false   # close() ran: report nothing, undo any mapping as soon as it is known
var _added := false       # the router accepted our mapping (written by the worker thread before _finish)
var _removed := false     # the mapping's removal has been started


## The router holds a mapping this opener made and close() has not started taking it down.
var mapped: bool:
	get:
		return _added and not _removed


func start(port: int, fake := "") -> void:
	_port = port
	_pending = true
	if fake != "":
		_finish.call_deferred(FAKES.get(fake, FAKES.no_router).duplicate())
		return
	_thread = Thread.new()
	_thread.start(_open)


## Take the port back down, in the background. Called while the router is still being asked, the removal
## happens when its answer arrives (_finish).
func close() -> void:
	_cancelled = true
	if _pending or not mapped:
		return
	_removed = true
	_reap()
	_thread = Thread.new()
	_thread.start(_upnp.delete_port_mapping.bind(_port, "UDP"))


## Quitting: wait for any router work and remove the mapping before returning (blocks up to a few seconds).
func shutdown() -> void:
	_cancelled = true
	if _thread != null and _thread.is_started():
		_thread.wait_to_finish()
	if mapped:
		_removed = true
		_upnp.delete_port_mapping(_port, "UDP")


## Still working in the background; the owner must keep this object until it is false.
func busy() -> bool:
	_reap()
	return _pending or (_thread != null and _thread.is_started())


## The verdict from what the router said. Pure, so every branch is tested without a router.
static func classify(gateway_ok: bool, external_ip: String, map_result: int) -> Dictionary:
	if not gateway_ok:
		return {"state": "no_router", "external_ip": ""}
	if not is_public(external_ip):
		return {"state": "cgnat", "external_ip": external_ip}
	if map_result != UPNP.UPNP_RESULT_SUCCESS:
		return {"state": "refused", "external_ip": external_ip}
	return {"state": "open", "external_ip": external_ip}


## A plain IPv4 address that the internet can route to this home: not private, shared (100.64/10, the
## provider's CGNAT), loopback, link-local, multicast or unspecified.
static func is_public(ip: String) -> bool:
	var p := ip.split(".")
	if p.size() != 4:
		return false
	for part in p:
		if not part.is_valid_int() or int(part) < 0 or int(part) > 255:
			return false
	var a := int(p[0])
	var b := int(p[1])
	return not (a == 0 or a == 10 or a == 127 or a >= 224 or (a == 192 and b == 168) \
		or (a == 172 and b >= 16 and b <= 31) or (a == 100 and b >= 64 and b <= 127) or (a == 169 and b == 254))


## Joins a finished worker thread (a Thread that ended but was never waited for warns when freed).
func _reap() -> void:
	if _thread != null and _thread.is_started() and not _thread.is_alive():
		_thread.wait_to_finish()


## Worker thread.
func _open() -> void:
	var u := UPNP.new()
	var ok := u.discover(DISCOVER_MS, 2, "InternetGatewayDevice") == UPNP.UPNP_RESULT_SUCCESS
	var gw: UPNPDevice = u.get_gateway() if ok else null
	var gateway_ok := gw != null and gw.is_valid_gateway()
	var ext := u.query_external_address() if gateway_ok else ""
	var map_result := UPNP.UPNP_RESULT_SUCCESS
	if gateway_ok and is_public(ext):   # behind CGNAT an open port reaches no one: leave the router alone
		map_result = u.add_port_mapping(_port, _port, DESCRIPTION, "UDP", 0)
		_added = map_result == UPNP.UPNP_RESULT_SUCCESS
	_upnp = u
	_finish.call_deferred(classify(gateway_ok, ext, map_result))


func _finish(result: Dictionary) -> void:
	if not _pending:
		return   # shutdown() already settled everything
	_pending = false
	if _thread != null and _thread.is_started():
		_thread.wait_to_finish()
	if _cancelled:   # the host screen was closed while the router was being asked: undo, report nothing
		close()
		return
	done.emit(result)
