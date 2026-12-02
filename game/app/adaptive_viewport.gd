class_name AdaptiveViewport
extends Node
## Production window policy, separate from UI density and simulation.
## Use the logical browser canvas extent rather than high-DPI backing pixels.
const REFERENCE := Vector2i(1280,720)
const MIN_LANDSCAPE := Vector2i(600,360)
var _window: Window
var _pending: bool=false

func configure(window: Window) -> void:
 _window=window
 _window.size_changed.connect(_queue)
 _apply()

static func logical_extent(available: Vector2i) -> Vector2i:
 # Portrait and extremely small windows keep the existing reference
 # fallback until a dedicated layout is qualified. No portrait promise.
 if available.x<MIN_LANDSCAPE.x or available.y<MIN_LANDSCAPE.y or available.x<available.y:
  return REFERENCE
 # Cap the logical height on high-resolution displays while preserving aspect.
 var factor := maxf(1.0,float(available.y)/float(REFERENCE.y))
 var target := Vector2i(roundi(float(available.x)/factor),roundi(float(available.y)/factor))
 if target.x<MIN_LANDSCAPE.x:return REFERENCE
 return target

func _available() -> Vector2i:
 if OS.has_feature("web"):
  var raw: Variant=JavaScriptBridge.eval("JSON.stringify((()=>{const c=document.querySelector('canvas');return c?[c.clientWidth,c.clientHeight]:[window.innerWidth,window.innerHeight]})())")
  if raw is String:
   var measured: Variant=JSON.parse_string(raw)
   if measured is Array and measured.size()==2:
    var extent := Vector2i(int(measured[0]),int(measured[1]))
    if extent.x>0 and extent.y>0:return extent
 return _window.size

func _queue() -> void:
 if _pending:return
 _pending=true
 _apply.call_deferred()

func _apply() -> void:
 _pending=false
 if not is_instance_valid(_window):return
 var target := logical_extent(_available())
 if _window.content_scale_size!=target:_window.content_scale_size=target

static func fit_camera(camera: Camera2D, extent: Vector2, vertical_anchor: float) -> void:
 # Match the reference world-space vertical field of view. Extra horizontal
 # space shows extra world, rather than coupling camera zoom to UI density.
 var factor := maxf(0.01,extent.y/float(REFERENCE.y))
 var desired_zoom := Vector2.ONE*factor
 if not camera.zoom.is_equal_approx(desired_zoom):camera.zoom=desired_zoom
 camera.offset.y=-(vertical_anchor-0.5)*float(REFERENCE.y)
