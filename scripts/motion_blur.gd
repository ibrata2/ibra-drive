extends CompositorEffect
## ضبابية حركة (Forward+ بالحاسبة فقط) — تقرا متجهات السرعة اللي يرسمها المحرك وتسحب الصورة باتجاهها

var strength := 0.0
var max_len := 0.035

const GLSL := """#version 450

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

layout(set = 0, binding = 0) uniform sampler2D src_color;
layout(set = 0, binding = 1) uniform sampler2D velocity_tex;
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2D dst_color;

layout(push_constant, std430) uniform Params {
	vec2 size;
	float strength;
	float max_len;
} p;

const int SAMPLES = 10;

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (px.x >= int(p.size.x) || px.y >= int(p.size.y)) {
		return;
	}
	vec2 uv = (vec2(px) + 0.5) / p.size;
	vec4 base = texture(src_color, uv);
	vec2 vel = texture(velocity_tex, uv).xy * p.strength;
	float l = length(vel);
	if (l > p.max_len) {
		vel *= p.max_len / l;
		l = p.max_len;
	}
	if (l * max(p.size.x, p.size.y) < 1.0) {
		imageStore(dst_color, px, base);
		return;
	}
	vec4 acc = base;
	float wsum = 1.0;
	for (int i = 0; i < SAMPLES; i++) {
		float t = (float(i) + 0.5) / float(SAMPLES) - 0.5;
		vec2 suv = uv - vel * t;
		float sl = length(texture(velocity_tex, suv).xy * p.strength);
		float w = clamp(sl / l, 0.0, 1.0);
		acc += texture(src_color, suv) * w;
		wsum += w;
	}
	imageStore(dst_color, px, acc / wsum);
}
"""

const GLSL_COPY := """#version 450
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba16f, set = 0, binding = 0) uniform restrict readonly image2D src_img;
layout(rgba16f, set = 0, binding = 1) uniform restrict writeonly image2D dst_img;
layout(push_constant, std430) uniform Params {
	vec2 size;
	float a;
	float b;
} p;
void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (px.x >= int(p.size.x) || px.y >= int(p.size.y)) {
		return;
	}
	imageStore(dst_img, px, imageLoad(src_img, px));
}
"""

var rd: RenderingDevice
var copy_shader: RID
var copy_pipeline: RID
var shader: RID
var pipeline: RID
var sampler: RID


func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	needs_motion_vectors = true
	access_resolved_color = true
	access_resolved_depth = true
	rd = RenderingServer.get_rendering_device()
	if rd:
		RenderingServer.call_on_render_thread(_init_compute)


func _init_compute() -> void:
	# الشيدر يتجمع وقت التشغيل (ملفات .glsl ما تنستورد بالتصدير بدون شاشة)
	copy_shader = _compile(GLSL_COPY)
	shader = _compile(GLSL)
	if not shader.is_valid() or not copy_shader.is_valid():
		return
	copy_pipeline = rd.compute_pipeline_create(copy_shader)
	pipeline = rd.compute_pipeline_create(shader)
	var ss := RDSamplerState.new()
	ss.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	ss.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	ss.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	ss.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	sampler = rd.sampler_create(ss)


func _compile(code: String) -> RID:
	var src := RDShaderSource.new()
	src.language = RenderingDevice.SHADER_LANGUAGE_GLSL
	src.source_compute = code
	var spirv := rd.shader_compile_spirv_from_source(src)
	if spirv.compile_error_compute != "":
		push_error(spirv.compile_error_compute)
		return RID()
	return rd.shader_create_from_spirv(spirv)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and rd:
		if sampler.is_valid():
			rd.free_rid(sampler)
		if shader.is_valid():
			rd.free_rid(shader)
		if copy_shader.is_valid():
			rd.free_rid(copy_shader)


func _render_callback(_type: int, render_data: RenderData) -> void:
	if strength < 0.02 or rd == null or not pipeline.is_valid():
		return
	var buffers := render_data.get_render_scene_buffers() as RenderSceneBuffersRD
	if buffers == null:
		return
	var size := buffers.get_internal_size()
	if size.x == 0 or size.y == 0:
		return
	if not buffers.has_texture("render_buffers", "velocity"):
		return
	if not buffers.has_texture("ibra_mb", "copy"):
		var fmt := rd.texture_get_format(buffers.get_color_layer(0)).format
		buffers.create_texture("ibra_mb", "copy", fmt,
			RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT,
			RenderingDevice.TEXTURE_SAMPLES_1, size, 1, 1, true, false)
	var copy := buffers.get_texture("ibra_mb", "copy")
	var groups := Vector2i((size.x + 7) / 8, (size.y + 7) / 8)
	var pc := PackedFloat32Array([size.x, size.y, strength, max_len]).to_byte_array()
	for view in buffers.get_view_count():
		var color := buffers.get_color_layer(view)
		var vel := buffers.get_velocity_layer(view)
		var c0 := RDUniform.new()
		c0.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
		c0.binding = 0
		c0.add_id(color)
		var c1 := RDUniform.new()
		c1.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
		c1.binding = 1
		c1.add_id(copy)
		var cset := UniformSetCacheRD.get_cache(copy_shader, 0, [c0, c1])
		var cl0 := rd.compute_list_begin()
		rd.compute_list_bind_compute_pipeline(cl0, copy_pipeline)
		rd.compute_list_bind_uniform_set(cl0, cset, 0)
		rd.compute_list_set_push_constant(cl0, pc, pc.size())
		rd.compute_list_dispatch(cl0, groups.x, groups.y, 1)
		rd.compute_list_end()
		var u0 := RDUniform.new()
		u0.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
		u0.binding = 0
		u0.add_id(sampler)
		u0.add_id(copy)
		var u1 := RDUniform.new()
		u1.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
		u1.binding = 1
		u1.add_id(sampler)
		u1.add_id(vel)
		var u2 := RDUniform.new()
		u2.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
		u2.binding = 2
		u2.add_id(color)
		var uset := UniformSetCacheRD.get_cache(shader, 0, [u0, u1, u2])
		var cl := rd.compute_list_begin()
		rd.compute_list_bind_compute_pipeline(cl, pipeline)
		rd.compute_list_bind_uniform_set(cl, uset, 0)
		rd.compute_list_set_push_constant(cl, pc, pc.size())
		rd.compute_list_dispatch(cl, groups.x, groups.y, 1)
		rd.compute_list_end()
