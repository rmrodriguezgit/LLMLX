import Foundation
import Darwin

struct MemoryCleanOptions {
    /// Unload Ollama weights + KV cache (only when no generation is in flight).
    var unloadModel = true
    /// Ask malloc to hand free pages of this process back to the kernel.
    var relieveOwnHeap = true
    /// Force macOS to drop clean file cache / inactive pages by briefly touching anonymous memory.
    var trimCaches = true
    /// Run /usr/sbin/purge with administrator privileges (macOS shows its own password prompt).
    var adminPurge = false
}

struct MemoryCleanReport: Codable {
    var startedAt: Date
    var durationMs: Double
    var availableBeforeBytes: UInt64
    var availableAfterBytes: UInt64
    var freedBytes: Int64
    var steps: [String]
}

/// Local, sudo-free memory cleanup for the Mac. Never pushes the system into swap:
/// cache trimming stops as soon as available RAM nears the breaker threshold or the kernel reports pressure.
enum MemoryCleaner {
    private static let running = Locked<Bool>(false)

    static func clean(_ opt: MemoryCleanOptions, app: AppCoordinator) async -> MemoryCleanReport {
        let t0 = monotonicMs()
        let start = Date()
        let before = MemoryMonitor.readSnapshotRaw()
        var steps: [String] = []

        guard !running.get() else {
            return MemoryCleanReport(startedAt: start, durationMs: 0, availableBeforeBytes: before.availableBytes,
                                     availableAfterBytes: before.availableBytes, freedBytes: 0,
                                     steps: ["Ya hay una limpieza en curso"])
        }
        running.set(true)
        defer { running.set(false) }

        if opt.unloadModel {
            if app.admission.stats.inFlight == 0 {
                let n = app.ollama.loadedModels.count
                if n > 0 {
                    await app.ollama.unloadModels()
                    app.gateway.contextPolicy.forget()
                    steps.append("Modelo descargado de Metal (\(n))")
                } else {
                    steps.append("Sin modelos cargados")
                }
            } else {
                steps.append("Modelo conservado: hay generaciones en curso")
            }
        }

        if opt.relieveOwnHeap {
            let released = malloc_zone_pressure_relief(nil, 0)
            steps.append(String(format: "Heap de LocalLLM devuelto al sistema: %.0f MB", Double(released) / 1_048_576))
        }

        if opt.trimCaches {
            let threshold = app.memory.snapshot.thresholdBytes
            let trimmed = trimCaches(floor: max(threshold, bytes(fromGiB: 1.5)) + bytes(fromGiB: 1))
            steps.append(String(format: "Caché de archivos e inactiva recuperada: %.2f GB", gib(trimmed)))
        }

        if opt.adminPurge {
            steps.append(runAdminPurge())
        }

        // Let the VM settle so the "after" number reflects reality.
        try? await Task.sleep(nanoseconds: 800_000_000)
        let after = MemoryMonitor.readSnapshotRaw()
        let freed = Int64(after.availableBytes) - Int64(before.availableBytes)
        let report = MemoryCleanReport(startedAt: start, durationMs: monotonicMs() - t0,
                                       availableBeforeBytes: before.availableBytes, availableAfterBytes: after.availableBytes,
                                       freedBytes: freed, steps: steps)
        Log.info("memory", String(format: "Cleanup done: %.2f → %.2f GiB available (%+.2f GiB) — %@",
                                  gib(before.availableBytes), gib(after.availableBytes), Double(freed) / 1_073_741_824,
                                  steps.joined(separator: "; ")))
        app.tracker.incident("memory-clean", String(format: "freed=%+.2fGiB", Double(freed) / 1_073_741_824))
        return report
    }

    /// Touches anonymous memory in chunks so the kernel evicts clean file cache and inactive pages, then releases it.
    /// Stops while `available` is still above `floor`, so nothing is ever pushed to swap.
    private static func trimCaches(floor: UInt64) -> UInt64 {
        let chunk = 256 * 1_048_576
        let page = Int(getpagesize())
        var maps: [UnsafeMutableRawPointer] = []
        let startSwapouts = MemoryMonitor.readSnapshotRaw().swapoutsTotal
        let reclaimable: UInt64 = {
            let s = MemoryMonitor.readSnapshotRaw()
            return s.fileBackedBytes + s.inactiveBytes
        }()
        var touched: UInt64 = 0
        defer { for p in maps { munmap(p, chunk) } }

        while touched < reclaimable {
            let s = MemoryMonitor.readSnapshotRaw()
            guard s.availableBytes > floor + UInt64(chunk), s.swapoutsTotal == startSwapouts else { break }
            guard let p = mmap(nil, chunk, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANON, -1, 0), p != MAP_FAILED else { break }
            maps.append(p)
            var off = 0
            while off < chunk { p.storeBytes(of: 1, toByteOffset: off, as: UInt8.self); off += page }
            touched += UInt64(chunk)
        }
        return touched
    }

    /// `purge` needs root: macOS shows its own administrator prompt; the password never goes through LocalLLM.
    private static func runAdminPurge() -> String {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        p.arguments = ["-e", "do shell script \"/usr/sbin/purge\" with administrator privileges"]
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        do {
            try p.run()
            p.waitUntilExit()
            return p.terminationStatus == 0 ? "purge ejecutado (caché de disco vaciada)" : "purge cancelado por el usuario"
        } catch {
            return "purge no disponible: \(error.localizedDescription)"
        }
    }
}
