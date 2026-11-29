class_name FpsLog
extends Node
## Debug builds on a phone only: the frame rate and frame time to the log (`adb logcat -s godot`), every two seconds. Release builds never create it.
var _t := 0.0
func _process(dt: float) -> void:
	_t += dt
	if _t >= 2.0:
		_t = 0.0
		print("FPS ", Engine.get_frames_per_second(), " frame_ms ", snappedf(dt * 1000.0, 0.1), " draw_calls ", int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)), " prims ", int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)))
