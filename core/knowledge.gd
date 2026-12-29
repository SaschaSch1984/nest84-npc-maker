extends RefCounted
## Per-owner observations. Caller is responsible for consent and visibility.
var limit:=12
var _books:={}

func observe(owner: String, topic: String, fact: String, source: String, slot: int, ttl: int=0) -> bool:
	if owner=="" or topic=="" or source=="" or fact=="" or fact.length()>384 or slot<0 or ttl<0 or limit<1:
		return false
	var pages: Dictionary=_books.get(owner,{})
	if pages.has(topic) and pages[topic].slot>=slot:return false
	pages.erase(topic)
	while pages.size()>=limit:
		pages.erase(pages.keys()[0])
	pages[topic]={"topic":topic,"fact":fact,"source":source,"slot":slot,"until":slot+ttl if ttl>0 else -1}
	_books[owner]=pages
	return true

func recall(owner: String, topic: String, slot: int) -> Dictionary:
	var note: Dictionary=_books.get(owner,{}).get(topic,{})
	if note.is_empty() or note.slot>slot or (note.until>=0 and slot>=note.until):return {}
	return note.duplicate(true)

func share(from: String, to: String, topic: String, slot: int, allowed: Callable) -> bool:
	if from==to or not allowed.is_valid():return false
	var note:=recall(from,topic,slot)
	if note.is_empty():return false
	var permission: Variant=allowed.call(from,to,topic)
	if not permission is bool or not permission:return false
	return observe(to,topic,note.fact,from,slot,maxi(0,note.until-slot))

func forget(owner: String) -> void:
	_books.erase(owner)
