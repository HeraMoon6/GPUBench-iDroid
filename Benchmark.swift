import Foundation
import Metal

struct BenchResult: Identifiable {
    let id = UUID()
    let name: String
    let value: Double
    let unit: String
}

enum BenchError: LocalizedError {
    case noMetal
    case missingFunction(String)
    case allocationFailed

    var errorDescription: String? {
        switch self {
        case .noMetal: return "Metal is not available on this device."
        case .missingFunction(let name): return "Shader function '\(name)' not found."
        case .allocationFailed: return "Could not allocate GPU resources."
        }
    }
}

final class GPUBenchmark {
    let device: MTLDevice
    private let queue: MTLCommandQueue
    private let library: MTLLibrary

    init() throws {
        guard let device = MTLCreateSystemDefaultDevice(),
              let queue = device.makeCommandQueue(),
              let library = device.makeDefaultLibrary() else {
            throw BenchError.noMetal
        }
        self.device = device
        self.queue = queue
        self.library = library
    }

    private func pipeline(_ name: String) throws -> MTLComputePipelineState {
        guard let fn = library.makeFunction(name: name) else {
            throw BenchError.missingFunction(name)
        }
        return try device.makeComputePipelineState(function: fn)
    }

    /// Runs one warm-up pass plus `runs` timed passes and returns the best GPU time
    /// in seconds, along with the number of threads actually dispatched.
    private func time(_ pso: MTLComputePipelineState,
                      threads: Int,
                      runs: Int,
                      bind: (MTLComputeCommandEncoder) -> Void) throws -> (seconds: Double, threads: Int) {
        let groupSize = min(256, pso.maxTotalThreadsPerThreadgroup)
        let groups = threads / groupSize
        var best = Double.greatestFiniteMagnitude

        for run in 0...runs {
            guard let cb = queue.makeCommandBuffer(),
                  let enc = cb.makeComputeCommandEncoder() else {
                throw BenchError.allocationFailed
            }
            enc.setComputePipelineState(pso)
            bind(enc)
            enc.dispatchThreadgroups(MTLSize(width: groups, height: 1, depth: 1),
                                     threadsPerThreadgroup: MTLSize(width: groupSize, height: 1, depth: 1))
            enc.endEncoding()

            let cpuStart = CFAbsoluteTimeGetCurrent()
            cb.commit()
            cb.waitUntilCompleted()
            let cpuElapsed = CFAbsoluteTimeGetCurrent() - cpuStart
            if let error = cb.error { throw error }

            var t = cb.gpuEndTime - cb.gpuStartTime
            if t <= 0 { t = cpuElapsed }
            if run > 0 { best = min(best, t) }   // run 0 is warm-up
        }
        return (best, groups * groupSize)
    }

    func runAll(progress: (String) -> Void,
                onResult: (BenchResult) -> Void) throws -> Int {
        let computeThreads = 1 << 20
        let iterations: UInt32 = 512
        let flopsPerThread = Double(iterations) * 32

        guard let computeOut = device.makeBuffer(length: computeThreads * MemoryLayout<SIMD4<Float>>.stride,
                                                 options: .storageModePrivate) else {
            throw BenchError.allocationFailed
        }

        // 1. FP32 compute
        progress("Running FP32 compute test…")
        let fp32 = try pipeline("fma_fp32")
        let r32 = try time(fp32, threads: computeThreads, runs: 5) { enc in
            var iters = iterations
            enc.setBuffer(computeOut, offset: 0, index: 0)
            enc.setBytes(&iters, length: MemoryLayout<UInt32>.size, index: 1)
        }
        let fp32Gflops = Double(r32.threads) * flopsPerThread / r32.seconds / 1e9
        onResult(BenchResult(name: "FP32 compute", value: fp32Gflops, unit: "GFLOPS"))

        // 2. FP16 compute
        progress("Running FP16 compute test…")
        let fp16 = try pipeline("fma_fp16")
        let r16 = try time(fp16, threads: computeThreads, runs: 5) { enc in
            var iters = iterations
            enc.setBuffer(computeOut, offset: 0, index: 0)
            enc.setBytes(&iters, length: MemoryLayout<UInt32>.size, index: 1)
        }
        let fp16Gflops = Double(r16.threads) * flopsPerThread / r16.seconds / 1e9
        onResult(BenchResult(name: "FP16 compute", value: fp16Gflops, unit: "GFLOPS"))

        // 3. Memory bandwidth (64 MB read + 64 MB write per pass)
        progress("Running memory bandwidth test…")
        let copyCount = 4 * 1024 * 1024
        let copyBytes = copyCount * MemoryLayout<SIMD4<Float>>.stride
        guard let src = device.makeBuffer(length: copyBytes, options: .storageModePrivate),
              let dst = device.makeBuffer(length: copyBytes, options: .storageModePrivate) else {
            throw BenchError.allocationFailed
        }
        let copy = try pipeline("copy_bw")
        let rbw = try time(copy, threads: copyCount, runs: 8) { enc in
            enc.setBuffer(src, offset: 0, index: 0)
            enc.setBuffer(dst, offset: 0, index: 1)
        }
        let bytesMoved = Double(rbw.threads) * 32   // 16 read + 16 written
        let bandwidth = bytesMoved / rbw.seconds / 1e9
        onResult(BenchResult(name: "Memory bandwidth", value: bandwidth, unit: "GB/s"))

        // Overall score: scaled geometric mean of the three results.
        return Int((pow(fp32Gflops * fp16Gflops * bandwidth, 1.0 / 3.0) * 10).rounded())
    }
}
