// Therminal effects, a pixel shader for Windows Terminal 1.6 and newer.
// Therminal fills in the names between double underscores.

Texture2D shaderTexture : register(t0);
SamplerState samplerState : register(s0);

cbuffer PixelShaderSettings : register(b0) {
    float  Time;
    float  Scale;
    float2 Resolution;
    float4 Background;
};

static const float  FX_SCANLINES     = __SCANLINES__;
static const float  FX_SCANLINE_STEP = __SCANLINE_STEP__;
static const float  FX_GLOW          = __GLOW__;
static const float  FX_GLOW_RADIUS   = __GLOW_RADIUS__;
static const float  FX_CHROMATIC     = __CHROMATIC__;
static const float  FX_VIGNETTE      = __VIGNETTE__;
static const float  FX_CURVATURE     = __CURVATURE__;
static const float  FX_GRAIN         = __GRAIN__;
static const float  FX_SCANBEAM      = __SCANBEAM__;
static const float  FX_CYBERGRID     = __CYBERGRID__;
static const float  FX_EDGEGLOW      = __EDGEGLOW__;
static const float3 FX_ACCENT_COLOR  = float3(__ACCENT_R__, __ACCENT_G__, __ACCENT_B__);
static const float  FX_GLITCH        = __GLITCH__;

float hash12(float2 p) {
    float3 p3 = frac(float3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return frac((p3.x + p3.y) * p3.z);
}

float4 main(float4 pos : SV_POSITION, float2 tex : TEXCOORD) : SV_TARGET {
    float2 uv = tex;
    float2 invRes = 1.0 / max(Resolution, float2(1.0, 1.0));
    float dpr = max(Scale, 1.0);

    // Curved glass
    float bezelMask = 1.0;
    if (FX_CURVATURE > 0.001) {
        float2 centered = uv * 2.0 - 1.0;
        float r2 = dot(centered, centered);
        float k = FX_CURVATURE * 0.18;
        centered *= (1.0 + k * r2);
        centered /= (1.0 + k * 0.65);
        uv = centered * 0.5 + 0.5;
        // two pixels wide: text starts right at the edge, so a softer border would hide letters
        float2 edge = saturate(uv * Resolution * 0.5) * saturate((1.0 - uv) * Resolution * 0.5);
        bezelMask = edge.x * edge.y;
    }

    // Glitch
    if (FX_GLITCH > 0.001) {
        float tSlot = floor(Time * 4.0);
        float pulse = step(0.84 - FX_GLITCH * 0.25, hash12(float2(tSlot, 17.3)));
        float band = floor(uv.y * 28.0);
        float bandTrigger = step(0.82, hash12(float2(band, tSlot * 3.7)));
        float shift = (hash12(float2(band, tSlot)) - 0.5) * 0.022 * FX_GLITCH * pulse * bandTrigger;
        uv.x = saturate(uv.x + shift);
    }

    float4 base = shaderTexture.Sample(samplerState, saturate(uv));
    float3 bg = Background.rgb;
    float3 col = base.rgb;
    float3 fgDelta = max(base.rgb - bg, 0.0);

    // Color fringe, only near text
    if (FX_CHROMATIC > 0.001) {
        float caPx = FX_CHROMATIC * 2.6 * dpr;
        float2 caOff = float2(caPx * invRes.x, 0.0);
        float rS = shaderTexture.Sample(samplerState, saturate(uv - caOff)).r;
        float bS = shaderTexture.Sample(samplerState, saturate(uv + caOff)).b;
        float3 caCol = float3(rS, col.g, bS);
        float textMask = saturate(length(caCol - bg) * 3.5);
        col = lerp(col, caCol, textMask * saturate(FX_CHROMATIC * 1.1));
    }

    // Glow: a 7x7 blur. Steps stay under two pixels, or the text would show double.
    if (FX_GLOW > 0.001) {
        float stepPx = clamp(FX_GLOW_RADIUS * 0.36, 0.75, 1.85) * dpr;
        float sigma = 1.45 + FX_GLOW_RADIUS * 0.22;
        float inv2Sig2 = 1.0 / (2.0 * sigma * sigma);

        float3 bloomSum = float3(0.0, 0.0, 0.0);
        float wSum = 0.0;

        [unroll]
        for (int dy = -3; dy <= 3; dy++) {
            [unroll]
            for (int dx = -3; dx <= 3; dx++) {
                float dist2 = (float)(dx * dx + dy * dy);
                float w = exp(-dist2 * inv2Sig2);
                float2 off = float2((float)dx, (float)dy) * stepPx * invRes;
                float3 s = shaderTexture.Sample(samplerState, saturate(uv + off)).rgb;
                bloomSum += max(s - bg, 0.0) * w;
                wSum += w;
            }
        }

        float3 gBlur = bloomSum / max(wSum, 0.0001);
        float3 haloOnly = max(gBlur - fgDelta * 0.55, 0.0);
        float3 bloomAdd = (gBlur * 0.42 + haloOnly * 1.18) * (FX_GLOW * 1.25);
        col = col + bloomAdd * (1.0 - col * 0.74);
    }

    // Grid, only behind text
    if (FX_CYBERGRID > 0.001) {
        float cell = 36.0 * dpr;
        float2 p = uv * Resolution;
        float2 gp = abs(frac(p / cell - 0.5) - 0.5) * cell;
        float lineMask = 1.0 - smoothstep(0.0, 1.35, min(gp.x, gp.y));
        float bgOnly = 1.0 - saturate(length(base.rgb - bg) * 4.5);
        col += FX_ACCENT_COLOR * lineMask * bgOnly * (FX_CYBERGRID * 0.24);
    }

    // Edge light
    if (FX_EDGEGLOW > 0.001) {
        float2 dEdge = min(uv, 1.0 - uv);
        float edgeDist = min(dEdge.x, dEdge.y);
        float aura = exp(-edgeDist * 14.0);
        col += FX_ACCENT_COLOR * aura * (FX_EDGEGLOW * 0.42);
    }

    // Moving beam
    if (FX_SCANBEAM > 0.001) {
        float beamPos = frac(Time * 0.18);
        float dist = abs(uv.y - beamPos);
        dist = min(dist, 1.0 - dist);
        float beam = exp(-dist * 18.0);
        col += (FX_ACCENT_COLOR * 0.45 + float3(0.55, 0.55, 0.55)) * beam * (FX_SCANBEAM * 0.16);
    }

    // Scanlines
    if (FX_SCANLINES > 0.001) {
        float py = uv.y * Resolution.y;
        float wave = 0.5 + 0.5 * sin(py * (6.2831853 / max(FX_SCANLINE_STEP, 2.0)));
        float scan = lerp(1.0, 1.0 - FX_SCANLINES * 0.50, wave);
        col *= scan;
    }

    // Grain
    if (FX_GRAIN > 0.001) {
        float n = hash12(floor(uv * Resolution) + frac(Time * 7.13) * 100.0) - 0.5;
        col += n * (FX_GRAIN * 0.11);
    }

    // Dark corners
    if (FX_VIGNETTE > 0.001) {
        float2 vc = uv * 2.0 - 1.0;
        float vDist = dot(vc, vc);
        float vig = saturate(1.0 - vDist * (FX_VIGNETTE * 0.48));
        col *= lerp(1.0, vig, 0.92);
    }

    col = saturate(col) * bezelMask;
    float outAlpha = max(base.a, saturate(max(col.r, max(col.g, col.b))));
    return float4(col, outAlpha);
}
