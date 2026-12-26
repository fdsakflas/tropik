/// Shader kompilowany przy pierwszym pokazaniu postaci. Światła i kolory są takie same jak w pierwszej wersji aplikacji.
let postacShader = """
#include <metal_stdlib>
using namespace metal;
struct U { float4x4 vp, lp; float4 eye, keyDir, rimDir, floorPos; float4 body, heat, cloth, trim; uint4 n; uint4 f; float4 w; };
// n: kości w klatce, wierzchołki ciała, 0, 0; f: klatka ruchu a i b, klatka korekty a i b; w: wagi tych klatek
struct V { packed_float3 p; packed_float3 n; uchar4 c; uchar4 j; uchar4 w; };
struct B { packed_float4 x, y, z; };
struct O { float4 pos [[position]]; float3 world, normal; float2 rest; float heat; float3 color; float prop [[flat]]; };

static void skin(uint i, constant U &u, device const V *v, device const B *b, device const packed_short4 *dp, device const packed_char4 *dn, thread float3 &p, thread float3 &n) {
  V q = v[i]; float3 rp = q.p, rn = q.n;
  if (i < u.n.y) {
    rp += mix(float3(short4(dp[u.f.z * u.n.y + i]).xyz), float3(short4(dp[u.f.w * u.n.y + i]).xyz), u.w.y) / 20000.0;
    rn += mix(float3(char4(dn[u.f.z * u.n.y + i]).xyz), float3(char4(dn[u.f.w * u.n.y + i]).xyz), u.w.y) / 63.0;
  }
  float4 x = 0, y = 0, z = 0;
  for (int k = 0; k < 4; k++) {
    float w = float(q.w[k]) / 255.0; if (w == 0) continue;
    B a = b[u.f.x * u.n.x + q.j[k]], c = b[u.f.y * u.n.x + q.j[k]];
    x += w * mix(float4(a.x), float4(c.x), u.w.x); y += w * mix(float4(a.y), float4(c.y), u.w.x); z += w * mix(float4(a.z), float4(c.z), u.w.x);
  }
  float4 h = float4(rp, 1); p = float3(dot(x, h), dot(y, h), dot(z, h));
  n = normalize(float3(dot(x.xyz, rn), dot(y.xyz, rn), dot(z.xyz, rn)));
}
static float3 lin(float3 c) { return pow(c, 2.2); }

vertex O figura(uint i [[vertex_id]], constant U &u [[buffer(0)]], device const V *v [[buffer(1)]], device const B *b [[buffer(2)]], device const packed_short4 *dp [[buffer(3)]], device const packed_char4 *dn [[buffer(4)]], device const uchar *heat [[buffer(5)]]) {
  O o; float3 p, n; skin(i, u, v, b, dp, dn, p, n);
  o.pos = u.vp * float4(p, 1); o.world = p; o.normal = n; V q = v[i];
  o.rest = float2(q.p[1], abs(q.p[0])); o.prop = q.c.w > 0 ? 1 : 0; o.heat = i < u.n.y ? float(heat[i]) / 255.0 : 0;
  o.color = lin(float3(q.c.xyz) / 255.0); return o;
}
vertex float4 cienFigury(uint i [[vertex_id]], constant U &u [[buffer(0)]], device const V *v [[buffer(1)]], device const B *b [[buffer(2)]], device const packed_short4 *dp [[buffer(3)]], device const packed_char4 *dn [[buffer(4)]]) {
  float3 p, n; skin(i, u, v, b, dp, dn, p, n); return u.lp * float4(p, 1);
}
static float lit(float3 p, constant U &u, depth2d<float> map) {
  constexpr sampler s(coord::normalized, filter::linear, address::clamp_to_edge, compare_func::less_equal);
  float4 q = u.lp * float4(p, 1); float2 t = float2(q.x * 0.5 + 0.5, 0.5 - q.y * 0.5);
  if (any(t < 0) || any(t > 1)) return 1;
  float r = 0; for (int x = -2; x <= 2; x++) for (int y = -2; y <= 2; y++) r += map.sample_compare(s, t + float2(x, y) * 1.6 / 1024.0, q.z - 0.002);
  return r / 25.0;
}
static float3 light(float3 c, float3 n, float3 v, float3 l, float power) {
  float d = saturate(dot(n, l)); if (d <= 0) return 0;
  float3 h = normalize(l + v); float a = 0.36, a2 = a * a, nh = saturate(dot(n, h)), nv = saturate(dot(n, v)) + 1e-4, k = nh * nh * (a2 - 1) + 1;
  float spec = a2 / (M_PI_F * k * k) * 0.5 / mix(2 * d * nv, d + nv, a) * (0.04 + 0.96 * pow(1 - saturate(dot(v, h)), 5));
  return power * d * (c / M_PI_F + spec);
}
fragment float4 figuraKolor(O i [[stage_in]], constant U &u [[buffer(0)]], depth2d<float> map [[texture(0)]]) {
  float3 c = i.color;
  if (i.prop < 0.5) {
    float k = i.heat, e = max(fwidth(i.rest.x), 0.0008);
    float s = smoothstep(0.635 - e, 0.635 + e, i.rest.x) * (1 - smoothstep(0.985 - e, 0.985 + e, i.rest.x)) * step(i.rest.y, 0.235);
    float3 wear = mix(u.cloth.rgb, u.trim.rgb, smoothstep(0.962 - e, 0.962 + e, i.rest.x));
    c = mix(mix(u.body.rgb, u.heat.rgb, k), mix(wear, u.heat.rgb, k * 0.9), s);
  }
  float3 n = normalize(i.normal), v = normalize(u.eye.xyz - i.world);
  float3 sky = float3(0.905, 0.922, 0.939), ground = float3(0.061, 0.067, 0.078);
  float3 o = c / M_PI_F * 1.8 * mix(ground, sky, 0.5 * n.y + 0.5);
  o += light(c, n, v, u.keyDir.xyz, 2.1) * lit(i.world + n * 0.02, u, map) + light(c, n, v, u.rimDir.xyz, 1.9);
  return float4(o, 1);
}
struct F { float4 pos [[position]]; float3 world; float2 at; };
vertex F podloga(uint i [[vertex_id]], constant U &u [[buffer(0)]]) {
  float2 c[6] = { {-1,-1}, {1,-1}, {-1,1}, {1,-1}, {1,1}, {-1,1} };
  F o; o.at = c[i]; o.world = float3(u.floorPos.x + c[i].x * u.floorPos.z, 0, u.floorPos.y + c[i].y * u.floorPos.z); o.pos = u.vp * float4(o.world, 1); return o;
}
fragment float4 podlogaKolor(F i [[stage_in]], constant U &u [[buffer(0)]], depth2d<float> map [[texture(0)]]) {
  return float4(0, 0, 0, 0.45 * (1 - lit(i.world, u, map)) * (1 - smoothstep(0.75, 1.0, length(i.at))));
}
"""
