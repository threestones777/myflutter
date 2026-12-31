#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform sampler2D uBackdrop;
out vec4 fragColor;

void main() {
    vec2 p = FlutterFragCoord().xy;
    // 胶囊两端共用半高半径，沿同一条中轴向上下和两端折射。
    float radius = min(uSize.x, uSize.y) * 0.5;
    vec2 normal = p - clamp(p, vec2(radius), uSize - vec2(radius));
    float edge = smoothstep(0.45 * radius, radius, length(normal));
    vec2 uv = (p - normal * (0.30 * edge * edge)) / uSize;
#ifdef IMPELLER_TARGET_OPENGLES
    uv.y = 1.0 - uv.y;
#endif
    fragColor = texture(uBackdrop, uv);
}
