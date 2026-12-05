class_name SupplyService
extends RefCounted
## Entry points share travel and commerce; no instantaneous stock/furniture grants.
var _travel: TravelService
var _home: HomeService
var _shops: ShopService
func _init(travel: TravelService, home: HomeService, shops: ShopService) -> void:
 _travel=travel
 _home=home
 _shops=shops
func buy_stock() -> ActionResult:
 return _travel.depart(&"market")
func buy_fan() -> ActionResult:
 if not _shops.referral_known(&"KNOWN_CHEAP_FAN"):return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"fan_unknown")
 if _home.has_fan:return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"already_owned")
 if not _shops.offer_available("appliances","amgad_fan"):return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"shop_unavailable")
 return _travel.depart(&"appliances")
