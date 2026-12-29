#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 foreground;
};
layout(binding = 1) uniform sampler2D source;

void main() {
    vec4 pixel = texture(source, qt_TexCoord0);
    float high = max(pixel.r, max(pixel.g, pixel.b));
    float low = min(pixel.r, min(pixel.g, pixel.b));
    // Measure unpremultiplied chroma so dark cool-neutral theme inks
    // (such as Breeze #232629 and Adwaita #2e3436) tint cleanly to the
    // foreground while saturated status badges keep their color.
    float chroma = (high - low) / max(pixel.a, 0.00001);
    float keepColor = smoothstep(0.08, 0.22, chroma);
    fragColor = mix(foreground * pixel.a, pixel, keepColor) * qt_Opacity;
}
