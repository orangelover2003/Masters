#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// The orb: a soft sphere of light with slow currents moving inside it.
// Returns premultiplied colour, as SwiftUI expects.
[[ stitchable ]] half4 tidelineOrb(float2 position, half4 color, float2 size, float time, half4 tint, float energy) {
    float2 uv = (position - size * 0.5) / (min(size.x, size.y) * 0.5);
    float r = length(uv);
    float a = atan2(uv.y, uv.x);

    // Slow currents.
    float n = 0.0;
    n += sin(a * 3.0 + time * 0.55 + r * 6.0) * 0.50;
    n += sin(a * 5.0 - time * 0.90 + r * 9.0) * 0.25;
    n += sin(a * 2.0 + time * 0.35 - r * 4.0) * 0.35;
    n += sin(uv.x * 7.0 + uv.y * 5.0 + time * 1.3) * 0.15;

    float e = clamp(energy, 0.0, 1.0);
    float radius = 0.56 + 0.025 * sin(time * 1.1) + e * 0.06 + n * 0.012 * (0.6 + e);

    float body = 1.0 - smoothstep(radius - 0.02, radius + 0.01, r);
    float core = 1.0 - smoothstep(0.0, radius * 0.85, r);
    float outside = max(r - radius, 0.0);
    float glow = exp(-outside * (5.2 - e * 1.6)) * (1.0 - body);

    float3 tintc = float3(tint.rgb);
    float3 white = float3(1.0, 0.98, 0.93);

    // Inner light: brighter towards the middle, with gentle currents.
    float currents = 0.5 + 0.5 * n;
    float3 inner = mix(tintc * 0.85, white, core * (0.65 + e * 0.25));
    inner *= 0.82 + 0.28 * currents;

    // A rim that makes it feel round, and a soft highlight up and to the left.
    float rim = smoothstep(radius * 0.55, radius, r) * body;
    inner = mix(inner, tintc * 1.15, rim * 0.45);
    float2 h = uv - float2(-0.20, -0.24);
    float spec = exp(-dot(h, h) * 22.0) * body * 0.55;

    float3 col = inner * body + spec + tintc * glow * (0.55 + e * 0.6);
    float alpha = clamp(body + glow * (0.85 + e * 0.15), 0.0, 1.0);
    return half4(half3(col * alpha), half(alpha));
}

// A drifting sparkle field used behind titles: tiny points of warm light.
[[ stitchable ]] half4 tidelineSparkle(float2 position, half4 color, float2 size, float time) {
    float2 cell = floor(position / 46.0);
    float2 local = fract(position / 46.0) - 0.5;
    float seed = fract(sin(dot(cell, float2(12.9898, 78.233))) * 43758.5453);
    float2 offset = float2(fract(seed * 7.13), fract(seed * 3.71)) - 0.5;
    float d = length(local - offset * 0.6);
    float twinkle = 0.5 + 0.5 * sin(time * (0.8 + seed * 1.6) + seed * 40.0);
    float star = smoothstep(0.06, 0.0, d) * twinkle * step(0.55, seed);
    float3 c = float3(1.0, 0.88, 0.66) * star;
    return half4(half3(c), half(star));
}
