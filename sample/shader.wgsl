struct Uniforms {
    angle : f32,
    aspect : f32,
};
@group(0) @binding(0) var<uniform> u : Uniforms;

struct VertexOut {
    @builtin(position) position : vec4f,
    @location(0) color : vec3f,
};

@vertex fn vs_main(@builtin(vertex_index) i : u32) -> VertexOut {
    var positions = array<vec2f, 3>(vec2f(0.0, 0.6), vec2f(-0.52, -0.3), vec2f(0.52, -0.3));
    var colors = array<vec3f, 3>(vec3f(1.0, 0.0, 0.0), vec3f(0.0, 1.0, 0.0), vec3f(0.0, 0.0, 1.0));
    let s = sin(u.angle);
    let c = cos(u.angle);
    let p = mat2x2f(c, s, -s, c) * positions[i];
    var out : VertexOut;
    out.position = vec4f(p.x / u.aspect, p.y, 0.0, 1.0);
    out.color = colors[i];
    return out;
}

@fragment fn fs_main(in : VertexOut) -> @location(0) vec4f {
    return vec4f(in.color, 1.0);
}
