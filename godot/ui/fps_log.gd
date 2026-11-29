class_name FpsLog
extends Node
## Debug builds on a phone only: the frame rate and frame time to the log (`adb logcat -s godot`), every two seconds. Release builds never create it.
var _t := 0.0
var _vp := RID()
var _mx := 0.0   ## the longest frame of the last two seconds (the spikes)
func _process(dt: float) -> void:
	if not _vp.is_valid(): _vp = get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(_vp, true)
	_t += dt; _mx = maxf(_mx, dt)
	if _t >= 2.0:
		_t = 0.0
		print("FPS ", Engine.get_frames_per_second(), " frame_ms ", snappedf(dt * 1000.0, 0.1), " draw_calls ", int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)), " prims ", int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)), " objs ", int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)), " vram_mb ", int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0), " scale ", get_viewport().scaling_3d_scale, " dt_max ", snappedf(_mx * 1000.0, 0.1), " gpu_ms ", snappedf(RenderingServer.viewport_get_measured_render_time_gpu(_vp), 0.1), " cpu_ms ", snappedf(RenderingServer.viewport_get_measured_render_time_cpu(_vp), 0.1))
		_mx = 0.0
