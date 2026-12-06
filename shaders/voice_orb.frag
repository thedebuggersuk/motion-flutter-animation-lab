// MOTION — Voice Orb fragment shader.
// Copyright (c) 2026 The Debuggers LTD. MIT licence.
//
// A lit fluid sphere: domain-warped fBm drives layered colour fields inside
// a disc whose silhouette is displaced by angular noise and audio amplitude.
// Fresnel rim, specular highlight and an exponential outer glow complete the
// material. Output is premultiplied alpha, as Flutter expects.

#version 460 core

#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform float uTime;
uniform float uAmp;        // 0..1 smoothed audio amplitude
uniform float uProcessing; // 0..1 "thinking" blend
uniform float uSpeaking;   // 0..1 "speaking" blend
uniform float uRadius;     // orb radius as a fraction of the shortest side

out vec4 fragColor;

float hash(vec2 p) {
  p = fract(p * vec2(123.34, 456.21));
  p += dot(p, p + 45.32);
  return fract(p.x * p.y);
}

float noise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  vec2 u = f * f * (3.0 - 2.0 * f);
  float a = hash(i);
  float b = hash(i + vec2(1.0, 0.0));
  float c = hash(i + vec2(0.0, 1.0));
  float d = hash(i + vec2(1.0, 1.0));
  return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
  float v = 0.0;
  float a = 0.5;
  mat2 m = mat2(1.6, 1.2, -1.2, 1.6);
  for (int i = 0; i < 5; i++) {
    v += a * noise(p);
    p = m * p;
    a *= 0.5;
  }
  return v;
}

mat2 rot(float a) {
  float c = cos(a);
  float s = sin(a);
  return mat2(c, -s, s, c);
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  float side = min(uSize.x, uSize.y);
  vec2 uv = (frag - 0.5 * uSize) / side;
  float t = uTime;

  float len = length(uv);
  vec2 dir = len > 0.0001 ? uv / len : vec2(1.0, 0.0);

  // Silhouette: seamless angular noise (sampled on a circle) + amplitude.
  float wobble = noise(dir * 1.7 + vec2(t * 0.45, -t * 0.31)) - 0.5;
  wobble += 0.5 * (noise(dir * 3.4 + vec2(-t * 0.8, t * 0.6)) - 0.5);
  float breathe = sin(t * 1.25) * 0.007 + sin(t * 0.53) * 0.004;
  float R = uRadius * (1.0 + uAmp * 0.11) + breathe
      + wobble * (0.018 + uAmp * 0.075 + uProcessing * 0.01);
  float d = len - R;

  vec3 col = vec3(0.0);
  float alpha = 0.0;

  if (d < 0.004) {
    vec2 p = uv / R;
    float z = sqrt(max(0.0, 1.0 - dot(p, p)));
    vec3 n = normalize(vec3(p, z + 0.0001));

    // Lens-like warp so the interior reads as volume, not a flat texture.
    vec2 q = p / (0.55 + z * 0.85);
    q = rot(t * 0.08 + uProcessing * t * 0.9) * q;

    float speed = 0.22 + uProcessing * 0.85 + uAmp * 0.55;
    vec2 w1 = vec2(
      fbm(q * 1.7 + vec2(t * speed * 0.6, -t * speed * 0.35)),
      fbm(q * 1.7 + vec2(-t * speed * 0.4, t * speed * 0.5) + 5.2)
    );
    vec2 w2 = vec2(
      fbm(q * 2.3 + w1 * 2.1 + vec2(1.7, 9.2) + t * 0.05),
      fbm(q * 2.3 + w1 * 2.1 + vec2(8.3, 2.8) - t * 0.04)
    );
    float f = fbm(q * 2.0 + w2 * 2.6);
    float g = fbm(q * 3.1 - w1 * 1.4 + 9.1);

    vec3 deep = vec3(0.05, 0.04, 0.30);
    vec3 blue = vec3(0.13, 0.30, 1.00);
    vec3 violet = vec3(0.58, 0.22, 0.98);
    vec3 magenta = vec3(1.00, 0.34, 0.70);
    vec3 teal = vec3(0.18, 0.88, 0.84);

    col = mix(deep, blue, smoothstep(0.22, 0.62, f));
    col = mix(col, violet, smoothstep(0.42, 0.78, g) * 0.85);
    col = mix(col, magenta, smoothstep(0.55, 0.85, f * g * 1.8) * (0.55 + uSpeaking * 0.45));
    col = mix(col, teal, smoothstep(0.62, 0.9, w2.x) * 0.45 * (1.0 - uProcessing * 0.6));

    // Lighting: wrapped diffuse, fresnel rim, tight specular.
    vec3 L = normalize(vec3(-0.45, -0.6, 0.66));
    float diff = 0.5 + 0.5 * max(dot(n, L), 0.0);
    col *= diff;
    float fres = pow(1.0 - z, 2.4);
    col += fres * vec3(0.55, 0.45, 1.0) * (0.8 + uAmp * 0.4);
    vec3 h = normalize(L + vec3(0.0, 0.0, 1.0));
    float spec = pow(max(dot(n, h), 0.0), 40.0);
    col += spec * 0.55;
    // Inner energy follows the voice.
    col += (1.0 - len / R) * uAmp * 0.22 * vec3(0.65, 0.55, 1.0);

    alpha = 1.0 - smoothstep(-0.004, 0.004, d);
    col *= alpha;
  }

  // Controlled outer glow.
  float g0 = exp(-max(d, 0.0) * (13.0 - uAmp * 4.5));
  float glowAmt = g0 * (0.30 + uAmp * 0.45 + uProcessing * 0.1);
  float hue = 0.5 + 0.5 * sin(t * 0.5 + atan(dir.y, dir.x) * 1.0);
  vec3 glowCol = mix(vec3(0.40, 0.30, 1.0), vec3(0.85, 0.36, 1.0), hue);
  float ga = glowAmt * (1.0 - alpha);

  vec3 outCol = col + glowCol * ga;
  float outA = clamp(alpha + ga, 0.0, 1.0);
  fragColor = vec4(outCol, outA);
}
