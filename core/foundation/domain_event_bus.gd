class_name DomainEventBus
extends RefCounted

const MAX_HISTORY := 256

var _listeners: Dictionary = {} # event_name -> Array[Callable]
var _history: Array[Dictionary] = []

func subscribe(event_name: String, callable: Callable) -> void:
	if not _listeners.has(event_name):
		_listeners[event_name] = []
	var arr: Array = _listeners[event_name]
	if not arr.has(callable):
		arr.append(callable)

func unsubscribe(event_name: String, callable: Callable) -> void:
	if not _listeners.has(event_name):
		return
	var arr: Array = _listeners[event_name]
	arr.erase(callable)

func emit_event(event_name: String, payload: Dictionary = {}) -> void:
	var record := {
		"event": event_name,
		"payload": payload.duplicate(true),
	}
	_history.append(record)
	if _history.size() > MAX_HISTORY:
		_history.pop_front()
	if not _listeners.has(event_name):
		return
	var snapshot: Array = (_listeners[event_name] as Array).duplicate()
	for cb in snapshot:
		if cb is Callable and (cb as Callable).is_valid():
			(cb as Callable).call(payload)

func get_history() -> Array[Dictionary]:
	return _history.duplicate(true)

func clear() -> void:
	_listeners.clear()
	_history.clear()
