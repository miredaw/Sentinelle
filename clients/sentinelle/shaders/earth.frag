#version 460 core
#include <flutter/runtime_effect.glsl>
precision highp float;

// Order matters: earth_view.dart sets these by index.
uniform vec2 uC;      // centre of the globe, logical px
uniform vec2 uV;      // size of the picture, logical px
uniform float uR;     // radius, logical px
uniform float uPx;    // one device pixel, in globe radii
uniform float uSeed;  // dither
uniform float uDrift; // how far the clouds have moved, 0..1
uniform float uOn;    // 0 night, 1 sunrise
uniform float uL;     // longitude under the camera, radians
uniform float uB;     // latitude under the camera, radians
uniform float uTex;   // fade in once the pictures are loaded
uniform vec3 uS;      // direction of the sun
uniform vec4 uDet;    // detail window: left, top, width, height in map space
uniform float uDetA;  // 0 without a detail picture
uniform sampler2D uDay;
uniform sampler2D uSky;  // r city lights, g night brightness, b clouds
uniform sampler2D uDayD;
uniform sampler2D uSkyD;

out vec4 fragColor;

float h2(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 45758.5453); }

float star(vec2 q) {
  vec2 i = floor(q), f = fract(q) - 0.5;
  float r = h2(i);
  vec2 c = vec2(h2(i + 7.0), h2(i + 13.0)) - 0.5;
  return step(0.955, r) * smoothstep(0.075, 0.0, length(f - c * 0.7)) * fract(r * 91.0);
}

// Where uv falls in the detail window; z is how much of it to use.
vec3 detail(vec2 uv) {
  vec2 q = vec2(fract(uv.x - uDet.x) / uDet.z, (uv.y - uDet.y) / uDet.w);
  float a = smoothstep(0.0, 0.03, q.x) * smoothstep(1.0, 0.97, q.x)
          * smoothstep(0.0, 0.03, q.y) * smoothstep(1.0, 0.97, q.y);
  return vec3(q, a * uDetA);
}

vec3 day(vec2 uv) {
  vec3 q = detail(uv);
  if (q.z > 0.99) return texture(uDayD, q.xy).rgb;
  vec3 far = texture(uDay, vec2(fract(uv.x), uv.y)).rgb;
  return q.z > 0.0 ? mix(far, texture(uDayD, q.xy).rgb, q.z) : far;
}

vec3 skyMap(vec2 uv) {
  vec3 q = detail(uv);
  if (q.z > 0.99) return texture(uSkyD, q.xy).rgb;
  vec3 far = texture(uSky, vec2(fract(uv.x), uv.y)).rgb;
  return q.z > 0.0 ? mix(far, texture(uSkyD, q.xy).rgb, q.z) : far;
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 p = vec2(frag.x - uC.x, uC.y - frag.y) / uR;
  float d2 = dot(p, p), d = sqrt(d2);
  vec3 L = normalize(uS);
  float e = max(d - 1.0, 0.0);

  vec3 col = vec3(0.72, 0.86, 0.90) * star(frag / (uV.y / 62.0)) * 0.8
           * smoothstep(0.0, 0.10, e) * (1.0 - 0.5 * uOn);
  float side = mix(0.30, 1.0, smoothstep(-0.35, 0.75, dot(vec3(p / max(d, 1e-4), 0.0), L)));
  col += vec3(0.10, 0.62, 0.58) * exp(-e * 48.0) * side * 0.72
       + vec3(0.05, 0.30, 0.32) * exp(-e * 11.0) * side * 0.26;

  float ds = length(p - normalize(L.xy) * 1.004);
  float up = uOn * smoothstep(0.12, -0.18, L.z);
  vec3 flare = vec3(1.0, 0.83, 0.58) * (0.0016 / (ds * ds + 0.00035) + exp(-ds * 9.0) * 0.40
             + exp(-abs(d - 1.0) * 110.0) * exp(-ds * 2.6) * 1.5) * up;

  if (d < 1.0 + uPx) {
    float z = sqrt(max(1.0 - d2, 0.0));
    float cb = cos(uB), sb = sin(uB), ca = cos(uL), sa = sin(uL);
    float y1 = p.y * cb + z * sb, z1 = -p.y * sb + z * cb;
    vec3 v = vec3(p.x * ca + z1 * sa, y1, -p.x * sa + z1 * ca);
    vec2 uv = vec2(atan(v.x, v.z) / 6.28318531 + 0.5, 0.5 - asin(clamp(v.y, -1.0, 1.0)) / 3.14159265);

    vec3 dc = day(uv);
    vec3 pk = skyMap(uv);
    vec2 cu = uv + vec2(uDrift, 0.0);
    float cl = smoothstep(0.16, 0.95, skyMap(cu).b);
    float csh = smoothstep(0.16, 0.95, skyMap(cu + vec2(-L.x, L.y) * 0.0016).b);

    vec3 N = vec3(p, z);
    float mu = dot(N, L);
    float water = smoothstep(0.02, 0.13, dc.b - dc.r) * smoothstep(0.55, 0.25, dc.r);
    vec3 lin = dc * dc;
    float lm = dot(lin, vec3(0.3, 0.6, 0.1));
    lin = mix(vec3(lm), lin, 1.12);
    lin = mix(lin * vec3(1.12, 1.10, 0.95) * 1.55,
              lin * vec3(0.40, 1.10, 0.80) * 0.95 + vec3(0.0, 0.008, 0.009), water);

    float df = smoothstep(-0.06, 0.10, mu) * (0.12 + 1.02 * max(mu, 0.0));
    vec3 warm = mix(vec3(1.0), vec3(1.28, 0.80, 0.50), exp(-(mu / 0.11) * (mu / 0.11)) * 0.85);
    vec3 lit = lin * (1.0 - 0.50 * csh * (1.0 - cl)) * df * 1.45 * warm;
    lit = mix(lit, vec3(0.74, 0.82, 0.84) * df * 0.92 * warm, cl * 0.80);
    vec3 H = normalize(L + vec3(0.0, 0.0, 1.0));
    lit += vec3(1.0, 0.82, 0.60) * pow(max(dot(N, H), 0.0), 190.0) * water * (1.0 - cl) * 0.22
         * smoothstep(-0.02, 0.2, mu);

    float city = pk.r;
    vec3 night = mix(vec3(dot(lin, vec3(0.33))), lin, 0.45) * vec3(0.040, 0.088, 0.100)
               + vec3(0.0, 0.0065, 0.009) * water + pk.g * pk.g * vec3(0.05, 0.13, 0.14);
    night += vec3(1.0, 0.56, 0.20) * city * 1.05 + vec3(1.0, 0.74, 0.40) * city * city * city * 0.85;
    night = mix(night, night * 0.42 + vec3(0.012, 0.023, 0.026), cl * 0.60);

    vec3 g = lit + night * smoothstep(0.16, -0.10, mu);
    g += vec3(0.10, 0.60, 0.57) * pow(1.0 - z, 3.2) * side
       + vec3(0.06, 0.26, 0.27) * pow(1.0 - z, 1.4) * side * 0.20;
    float a = smoothstep(1.0 + uPx * 0.8, 1.0 - uPx * 0.8, d);
    col = mix(col, g * uTex, a);
    flare *= mix(1.0, 0.62, a);
  }

  col = (col + flare) * 1.12;
  col = (col * (2.51 * col + 0.03)) / (col * (2.43 * col + 0.59) + 0.14);
  col = pow(clamp(col, 0.0, 1.0), vec3(1.0 / 2.05));
  col += (h2(frag + uSeed) - 0.5) / 200.0;
  fragColor = vec4(clamp(col, 0.0, 1.0), 1.0);
}
