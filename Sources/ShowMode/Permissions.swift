import AppKit
import StoatworksPermissions

/// Asks for the permissions the guards that are on need: when Show Mode starts, when one of those
/// guards is turned on, and, for PowerPoint, when PowerPoint opens (macOS only answers for an app
/// that is running). Each once per run, and never while a show is on: a prompt could land on an
/// output. Main thread only.
///
/// The asking is the fleet's shared code (Sources/StoatworksPermissions, a verbatim copy). It asks
/// from a thread of its own, and waits for as long as it takes for an app that is not running, so
/// it is only handed PowerPoint once PowerPoint answers. Otherwise it would ask mid-show.
enum Permissions {
    /// Set by the app delegate; shows a note that goes away by itself.
    static var notify: (String) -> Void = { _ in }

    private static var asked = Set<Guard>()

    /// Whether to ask on behalf of `g` now.
    private static func due(_ g: Guard) -> Bool {
        !ShowController.shared.engaged && Settings.shared.isOn(g) && !asked.contains(g)
    }

    static func check() {
        if due(.cursorFence) {
            asked.insert(.cursorFence)
            ask(SWP_ACCESSIBILITY, "Without it, the cursor can slip onto a show screen for a moment before it is pulled back.")
        }
        if due(.timeMachine), !fullDiskAccess {
            asked.insert(.timeMachine)
            notify("Time Machine cannot be paused yet: give Show Mode Full Disk Access (Setup menu)")
        }
        checkPowerPoint()
    }

    /// `tries`: a PowerPoint still opening does not answer yet.
    static func checkPowerPoint(tries: Int = 20) {
        guard due(.displayLayout), PowerPoint.running else { return }
        DispatchQueue.global().async {
            let status = Int(swp_status(Int32(SWP_AUTOMATION), PowerPoint.bundleID))
            DispatchQueue.main.async {
                guard due(.displayLayout) else { return }
                if status == SWP_STATUS_UNKNOWN {
                    guard tries > 1 else { return }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { checkPowerPoint(tries: tries - 1) }
                    return
                }
                asked.insert(.displayLayout)
                guard status != SWP_STATUS_GRANTED else { return }
                ask(SWP_AUTOMATION, "Without it, Show Mode cannot move the slides back to the show screen when PowerPoint rearranges the screens.",
                    target: PowerPoint.bundleID, name: "Microsoft PowerPoint")
            }
        }
    }

    /// Full Disk Access has no API to ask with or read. The system's own permission database is
    /// world-readable but for that switch, so being refused it is the answer.
    private static var fullDiskAccess: Bool {
        let fd = open("/Library/Application Support/com.apple.TCC/TCC.db", O_RDONLY)
        if fd >= 0 { close(fd) }
        return fd >= 0 || errno != EPERM
    }

    private static func ask(_ kind: Int, _ why: String, target: String? = nil, name: String? = nil) {
        // The shared code copies the strings before it returns.
        let (why, target, name) = (strdup(why), target.flatMap { strdup($0) }, name.flatMap { strdup($0) })
        defer { free(why); free(target); free(name) }
        var request = swp_request(kind: Int32(kind), why: why, target: target, target_name: name)
        swp_check_at_launch(&request, 1)
    }
}
