import SwiftUI
import UIKit
import Metal

@main
struct GPUBenchApp: App {
    var body: some Scene {
        WindowGroup { ContentView() }
    }
}

final class BenchViewModel: ObservableObject {
    @Published var results: [BenchResult] = []
    @Published var status = "Tap Run to start"
    @Published var isRunning = false
    @Published var score: Int?
    @Published var errorMessage: String?

    let gpuName = MTLCreateSystemDefaultDevice()?.name ?? "Unavailable"

    func run() {
        guard !isRunning else { return }
        isRunning = true
        results = []
        score = nil
        errorMessage = nil
        UIApplication.shared.isIdleTimerDisabled = true

        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let bench = try GPUBenchmark()
                let finalScore = try bench.runAll(
                    progress: { msg in DispatchQueue.main.async { self.status = msg } },
                    onResult: { r in DispatchQueue.main.async { self.results.append(r) } }
                )
                DispatchQueue.main.async {
                    self.score = finalScore
                    self.status = "Done"
                    self.finish()
                }
            } catch {
                DispatchQueue.main.async {
                    self.errorMessage = error.localizedDescription
                    self.status = "Failed"
                    self.finish()
                }
            }
        }
    }

    private func finish() {
        isRunning = false
        UIApplication.shared.isIdleTimerDisabled = false
    }
}

struct ContentView: View {
    @StateObject private var vm = BenchViewModel()

    var body: some View {
        NavigationView {
            List {
                Section("Device") {
                    row("GPU", vm.gpuName)
                    row("Status", vm.status)
                }

                if let score = vm.score {
                    Section("Score") {
                        HStack {
                            Spacer()
                            Text("\(score)")
                                .font(.system(size: 56, weight: .bold, design: .rounded))
                                .monospacedDigit()
                            Spacer()
                        }
                        .padding(.vertical, 8)
                    }
                }

                if !vm.results.isEmpty {
                    Section("Results") {
                        ForEach(vm.results) { r in
                            row(r.name, String(format: "%.1f %@", r.value, r.unit))
                        }
                    }
                }

                if let err = vm.errorMessage {
                    Section("Error") {
                        Text(err).foregroundColor(.red)
                    }
                }
            }
            .navigationTitle("GPU Bench")
            .safeAreaInset(edge: .bottom) {
                Button(action: vm.run) {
                    HStack {
                        if vm.isRunning { ProgressView().padding(.trailing, 6) }
                        Text(vm.isRunning ? "Running…" : "Run Benchmark")
                            .frame(maxWidth: .infinity)
                    }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(vm.isRunning)
                .padding()
                .background(.bar)
            }
        }
        .navigationViewStyle(.stack)
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
            Spacer()
            Text(value).foregroundColor(.secondary).monospacedDigit()
        }
    }
}
