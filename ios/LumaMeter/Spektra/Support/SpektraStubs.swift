import Foundation
#if os(iOS)
import os
#endif

// Minimal runtime memory helper matching SpektraCam's RenderMemoryBudget expectation.
nonisolated enum ImageMemoryAllowance {
    static var available: UInt64 {
        #if os(iOS) && !targetEnvironment(simulator)
        let procAvail = UInt64(os_proc_available_memory())
        if procAvail > 0 { return procAvail }
        #endif
        return max(512 * 1024 * 1024, ProcessInfo.processInfo.physicalMemory / 4)
    }
}
