#include <metal_stdlib>
using namespace metal;

struct VOut { float4 pos [[position]]; float2 uv; };
struct U { float k1; float k2; float sbs; float aspect; };

vertex VOut vs(uint vid [[vertex_id]]) {
    float2 p = float2((vid << 1) & 2, vid & 2);
    VOut o;
    o.pos = float4(p * 2.0 - 1.0, 0, 1);
    o.uv  = float2(p.x, 1.0 - p.y);
    return o;
}

fragment float4 fs(VOut in [[stage_in]],
                   texture2d<float> yT  [[texture(0)]],
                   texture2d<float> cT  [[texture(1)]],
                   constant U &u        [[buffer(0)]]) {
    constexpr sampler s(filter::linear, address::clamp_to_edge);

    int eye = in.uv.x < 0.5 ? 0 : 1;
    float2 local = float2(fract(in.uv.x * 2.0), in.uv.y);

    float2 c = local * 2.0 - 1.0;
    c.x *= u.aspect;
    float r2 = dot(c, c);
    c *= 1.0 + u.k1 * r2 + u.k2 * r2 * r2;
    c.x /= u.aspect;
    float2 p = c * 0.5 + 0.5;

    if (p.x < 0.0 || p.x > 1.0 || p.y < 0.0 || p.y > 1.0)
        return float4(0, 0, 0, 1);

    float2 vuv = (u.sbs > 0.5) ? float2(p.x * 0.5 + 0.5 * eye, p.y) : p;

    float y  = (yT.sample(s, vuv).r - 16.0/255.0) * (255.0/219.0);
    float2 cc = (cT.sample(s, vuv).rg - 128.0/255.0) * (255.0/224.0);
    float3 rgb = float3(y + 1.5748 * cc.y,
                        y - 0.1873 * cc.x - 0.4681 * cc.y,
                        y + 1.8556 * cc.x);
    return float4(saturate(rgb), 1);
}
