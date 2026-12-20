#include <metal_stdlib>
using namespace metal;

// FP32 throughput: 4 independent float4 FMA chains per thread.
// FLOPs per thread = iterations * 4 chains * 4 lanes * 2 (mul+add) = 32 * iterations
kernel void fma_fp32(device float4 *out        [[buffer(0)]],
                     constant uint &iterations [[buffer(1)]],
                     uint gid                  [[thread_position_in_grid]])
{
    float4 b  = float4(0.9999f) + float4(float(gid & 7u) * 1e-7f);
    float4 c  = float4(1e-4f);
    float4 x0 = float4(float(gid) * 1e-6f);
    float4 x1 = x0 + 0.1f;
    float4 x2 = x0 + 0.2f;
    float4 x3 = x0 + 0.3f;
    for (uint i = 0; i < iterations; i++) {
        x0 = fma(x0, b, c);
        x1 = fma(x1, b, c);
        x2 = fma(x2, b, c);
        x3 = fma(x3, b, c);
    }
    out[gid] = x0 + x1 + x2 + x3;
}

// FP16 throughput: same structure with half precision.
kernel void fma_fp16(device half4 *out         [[buffer(0)]],
                     constant uint &iterations [[buffer(1)]],
                     uint gid                  [[thread_position_in_grid]])
{
    half4 b  = half4(0.999h);
    half4 c  = half4(0.001h);
    half4 x0 = half4(half(float(gid & 1023u) * 1e-3f));
    half4 x1 = x0 + 0.1h;
    half4 x2 = x0 + 0.2h;
    half4 x3 = x0 + 0.3h;
    for (uint i = 0; i < iterations; i++) {
        x0 = fma(x0, b, c);
        x1 = fma(x1, b, c);
        x2 = fma(x2, b, c);
        x3 = fma(x3, b, c);
    }
    out[gid] = x0 + x1 + x2 + x3;
}

// Memory bandwidth: straight copy, 16 bytes read + 16 bytes written per thread.
kernel void copy_bw(device const float4 *src [[buffer(0)]],
                    device float4 *dst       [[buffer(1)]],
                    uint gid                 [[thread_position_in_grid]])
{
    dst[gid] = src[gid];
}
