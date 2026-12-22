// Away: turns on Claude remote control for this Mac (so the Claude phone app can reach it),
// then locks the Mac and turns the screen off when you leave.
//   Away --check        print status and exit (no window, nothing changes)
//   Away --on / --off   same as the switch at the top of the window, using the saved settings
//   Away --snap out.png save a picture of the window and exit (for testing the UI)
//   Away --blackout     open with the screen blacked out (for testing; shake the mouse to end it)
import SwiftUI

let label = "local.away.remote"
let domain = "gui/\(getuid())"
let plistPath = NSHomeDirectory() + "/Library/LaunchAgents/\(label).plist"
let logPath = NSHomeDirectory() + "/Library/Logs/away-remote.log"

@discardableResult
func run(_ tool: String, _ args: String...) -> (code: Int32, out: String) {
    let p = Process(), pipe = Pipe()
    p.executableURL = URL(fileURLWithPath: tool)
    p.arguments = args
    p.standardOutput = pipe
    p.standardError = pipe
    do { try p.run() } catch { return (-1, "\(error)") }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    return (p.terminationStatus, String(decoding: data, as: UTF8.self))
}

/// The login job that keeps `claude remote-control` running. It lives in launchd, not in this app,
/// so it stays on after Away quits and comes back after a restart.
enum Remote {
    static var isRunning: Bool { run("/bin/launchctl", "print", "\(domain)/\(label)").out.contains("state = running") }
    static var isInstalled: Bool { FileManager.default.fileExists(atPath: plistPath) }

    static var lastLogLine: String {
        let lines = (try? String(contentsOfFile: logPath, encoding: .utf8))?.split(separator: "\n") ?? []
        var line = lines.last.map(String.init) ?? "no output yet"
        if line.hasPrefix("["), let stamp = line.range(of: "] ") { line = String(line[stamp.upperBound...]) }  // drop the timestamp
        return String(line.prefix(160))
    }

    static func start(folder: String, mode: String) {
        stop()
        // a new account has no LaunchAgents folder yet
        try? FileManager.default.createDirectory(atPath: (plistPath as NSString).deletingLastPathComponent, withIntermediateDirectories: true)
        try? "".write(toFile: logPath, atomically: true, encoding: .utf8)
        let job: [String: Any] = [
            "Label": label,
            // launchd's login shell does not have ~/.local/bin, where claude lives, on its path
            "ProgramArguments": ["/bin/zsh", "-lc", "PATH=$HOME/.local/bin:$PATH exec claude remote-control --permission-mode \(mode)"],
            "WorkingDirectory": folder,
            "RunAtLoad": true,
            "KeepAlive": true,
            "StandardOutPath": logPath,
            "StandardErrorPath": logPath,
        ]
        (job as NSDictionary).write(toFile: plistPath, atomically: true)
        // launchd can refuse a job it is still shutting down, so try a few times
        for _ in 0..<5 where run("/bin/launchctl", "bootstrap", domain, plistPath).code != 0 { sleep(1) }
    }

    static func stop() {
        run("/bin/launchctl", "bootout", "\(domain)/\(label)")
        try? FileManager.default.removeItem(atPath: plistPath)
    }
}

var onPower: Bool { run("/usr/bin/pmset", "-g", "batt").out.contains("AC Power") }

/// Locks the screen. macOS has no public call for this; this is the one the Lock Screen menu item uses.
// shortcut: private API, may vanish in a future macOS. `Away --check` and the window both report it.
@discardableResult
func lockScreen(checkOnly: Bool = false) -> Bool {
    guard let lib = dlopen("/System/Library/PrivateFrameworks/login.framework/Versions/Current/login", RTLD_LAZY),
          let sym = dlsym(lib, "SACLockScreenImmediate") else { return false }
    if !checkOnly { _ = unsafeBitCast(sym, to: (@convention(c) () -> Int32).self)() }
    return true
}
let canLock = lockScreen(checkOnly: true)

/// Makes every screen show black, and switches the monitor's light off where it can, while the Mac
/// keeps drawing the screen underneath, so Claude can still see and click.
/// A normal screen-off is no good for that: any input, a mouse bump or Claude's own clicks, wakes
/// the screen, and a Mac set to keep its display on never turns it off again. Ends when Away quits.
enum Blackout {
    private static var watchers: [Any] = []
    private static var keepBlack: Timer?
    private static var shake = (distance: 0.0, last: 0.0)
    static var isOn: Bool { keepBlack != nil }

    static func on() {
        guard !isOn else { return }
        apply()
        backlight("off")
        // Night Shift and display tools rewrite the screen colours now and then, which would undo it
        keepBlack = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { _ in apply() }
        let kinds: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .mouseMoved, .keyDown]
        watchers = [
            NSEvent.addGlobalMonitorForEvents(matching: kinds) { _ = wakes($0) } as Any,
            // swallow the waking click so it doesn't press a button in Away that nobody could see
            NSEvent.addLocalMonitorForEvents(matching: kinds) { wakes($0) && $0.type != .mouseMoved ? nil : $0 } as Any,
        ]
    }

    static func off() {
        keepBlack?.invalidate()
        keepBlack = nil
        watchers.forEach(NSEvent.removeMonitor)
        watchers = []
        backlight("on")
        CGDisplayRestoreColorSyncSettings()
    }

    /// Switches the monitor's own light through BetterDisplay, when that app is running.
    /// Without it the screen is still black from the colour change, only faintly lit.
    // shortcut: if Away is force-quit while dark the light stays off; run this command with "on" to fix.
    private static func backlight(_ state: String) {
        let id = "pro.betterdisplay.BetterDisplay"
        guard let tool = NSRunningApplication.runningApplications(withBundleIdentifier: id).first?.executableURL else { return }
        run(tool.path, "set", "-hardwareBacklight=\(state)")
    }

    /// Brings the screen back for a real click, key press or mouse shake. Returns whether it did.
    private static func wakes(_ event: NSEvent) -> Bool {
        // input sent by a program (Claude clicking) carries that program's id; real hardware carries 0
        guard event.cgEvent?.getIntegerValueField(.eventSourceUnixProcessID) == 0 else { return false }
        if event.type == .mouseMoved {
            // a desk bump moves the pointer a little; only a deliberate shake should count
            if event.timestamp - shake.last > 1 { shake.distance = 0 }
            shake = (shake.distance + abs(event.deltaX) + abs(event.deltaY), event.timestamp)
            guard shake.distance > 600 else { return false }
        }
        off()
        return true
    }

    private static func apply() {
        var ids = [CGDirectDisplayID](repeating: 0, count: 16)
        var count: UInt32 = 0
        CGGetActiveDisplayList(16, &ids, &count)
        for id in ids.prefix(Int(count)) { CGSetDisplayTransferByFormula(id, 0, 0, 1, 0, 0, 1, 0, 0, 1) }
    }
}

/// The blue of the icon tile, the one Sift, Sill and Tuck share. It reaches its deep end early so white text stays readable.
let tileBlue = LinearGradient(stops: [.init(color: Color(red: 0.337, green: 0.725, blue: 1), location: 0),
                                      .init(color: Color(red: 0.082, green: 0.376, blue: 0.863), location: 0.7)],
                              startPoint: .top, endPoint: .bottom)
let deepBlue = Color(red: 0.04, green: 0.16, blue: 0.40)

/// The Mac as it will be left: screen lit or dark, locked or not, and the small light that says it is still on.
struct MiniMac: View {
    let on: Bool, lock: Bool, dark: Bool
    var body: some View {
        VStack(spacing: 2) {
            RoundedRectangle(cornerRadius: 5)
                .fill(dark ? Color(white: 0.05) : Color(red: 0.80, green: 0.90, blue: 1))
                .overlay {
                    Image(systemName: "lock.fill").font(.system(size: 15, weight: .medium))
                        .foregroundStyle(dark ? Color(white: 0.55) : deepBlue)
                        .opacity(lock ? 1 : 0)
                }
                .overlay { RoundedRectangle(cornerRadius: 5).strokeBorder(.white, lineWidth: 2.5) }
                .frame(width: 80, height: 54)
            Capsule().fill(.white).frame(width: 104, height: 8)
                .overlay(alignment: .trailing) {
                    // a dark slot, so the light reads against the white base
                    Capsule().fill(deepBlue).frame(width: 16, height: 6)
                        .overlay { Circle().fill(on ? Color(red: 0.25, green: 0.92, blue: 0.48) : Color(white: 0.5)).frame(width: 4, height: 4) }
                        .padding(.trailing, 8)
                }
        }
        .animation(.easeOut(duration: 0.2), value: dark)
        .animation(.easeOut(duration: 0.2), value: lock)
        .accessibilityHidden(true)
    }
}

struct ContentView: View {
    @AppStorage("folder") private var folder = NSHomeDirectory()
    @AppStorage("mode") private var mode = "default"
    @AppStorage("lock") private var lock = true
    @AppStorage("screenOff") private var screenOff = true
    @State private var running = Remote.isRunning
    @State private var powered = onPower
    @State private var busy = false
    @State private var problem = ""

    private var status: (title: String, detail: String) {
        if busy { return ("Turning on…", "This takes a few seconds") }
        if running && !powered { return ("On, but running on battery", "The Mac will go to sleep. Plug it in.") }
        if running { return ("Your phone can reach this Mac", "Claude remote control is on") }
        if !problem.isEmpty { return ("Couldn't turn on", problem) }
        return ("Off", "Turn on to reach this Mac from your phone")
    }

    private var leaveNote: String {
        switch (lock, screenOff) {
        case (true, true): "Locks the Mac and turns the screen off"
        case (true, false): "Locks the Mac"
        case (false, true): "Darkens the screen. The Mac stays unlocked so Claude can use it."
        case (false, false): "Both switches are off, so there is nothing to do"
        }
    }

    // the switch shows what launchd reports, which this view only polls, so it cannot bind to plain state
    private var isOn: Binding<Bool> {
        Binding { running || busy } set: { $0 ? activate(thenLeave: false) : toggle() }
    }

    private var banner: some View {
        HStack(spacing: 16) {
            MiniMac(on: running, lock: lock, dark: screenOff)
            VStack(alignment: .leading, spacing: 3) {
                Text(status.title).font(.title3.weight(.semibold))
                Text(status.detail).font(.callout)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            Toggle("Remote control", isOn: isOn).labelsHidden().toggleStyle(.switch).controlSize(.small)
                .tint(deepBlue).disabled(busy)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 20).padding(.top, 10).padding(.bottom, 22)
        .background {
            // blue sky while the Mac can be reached, lights out when it cannot
            Rectangle().fill(running || busy ? AnyShapeStyle(tileBlue) : AnyShapeStyle(Color(red: 0.11, green: 0.11, blue: 0.14)))
                .ignoresSafeArea()
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            banner
            Form {
                Section("Sessions from my phone") {
                    LabeledContent("Start in") {
                        Text((folder as NSString).abbreviatingWithTildeInPath)
                            .lineLimit(1).truncationMode(.middle).foregroundStyle(.secondary)
                        Button("Choose…", action: chooseFolder)
                    }
                    Picker("When Claude needs permission", selection: $mode) {
                        Text("Ask me on my phone").tag("default")
                        Text("Allow file edits, ask for the rest").tag("acceptEdits")
                        Text("Let Claude decide (auto)").tag("auto")
                    }
                }
                Section {
                    Toggle("Lock the Mac", isOn: $lock)
                    Toggle("Turn the screen off", isOn: $screenOff)
                } header: {
                    Text("When I leave")
                } footer: {
                    if !canLock {
                        Text("Locking is not available on this version of macOS.").foregroundStyle(.red)
                    } else if screenOff && !lock {
                        Text("Shake the mouse or click to bring the screen back. Keep Away open.")
                            .foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .formStyle(.grouped)
            .scrollIndicators(.never)
            .disabled(busy)

            VStack(spacing: 6) {
                Button { activate(thenLeave: true) } label: { Text("Leave now").frame(maxWidth: .infinity) }
                    .buttonStyle(.borderedProminent).controlSize(.large)
                    .keyboardShortcut(.defaultAction)
                    .disabled(busy || (!lock && !screenOff))
                Text(leaveNote).font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding([.horizontal, .bottom], 20)
        }
        .frame(width: 460)
        .fixedSize()
        .task {
            while !Task.isCancelled {
                // launchctl and pmset each take a moment, so ask them off the main thread
                let now = await Task.detached { (running: Remote.isRunning, powered: onPower, line: Remote.isInstalled ? Remote.lastLogLine : "") }.value
                if !busy { running = now.running; powered = now.powered; problem = now.running ? "" : now.line }
                try? await Task.sleep(for: .seconds(2))
            }
        }
        // a new folder or permission setting only takes effect when remote control restarts
        .onChange(of: folder) { if running { activate(thenLeave: false, restart: true) } }
        .onChange(of: mode) { if running { activate(thenLeave: false, restart: true) } }
    }

    private func toggle() {
        guard running else { return activate(thenLeave: false) }
        Remote.stop()
        running = false
        problem = ""
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.directoryURL = URL(fileURLWithPath: folder)
        if panel.runModal() == .OK, let url = panel.url { folder = url.path }
    }

    /// Makes sure remote control is on with the current settings, then optionally locks and darkens.
    private func activate(thenLeave: Bool, restart: Bool = false) {
        let (folder, mode, lock, screenOff) = (folder, mode, lock, screenOff)
        let needsStart = restart || !running
        busy = needsStart
        Task.detached {
            if needsStart {
                Remote.start(folder: folder, mode: mode)
                // a job that fails exits at once and launchd waits 10s to retry, so 5s tells them apart
                try? await Task.sleep(for: .seconds(5))
            }
            let ok = Remote.isRunning
            let line = ok ? "" : Remote.lastLogLine
            await MainActor.run { busy = false; running = ok; problem = line }
            guard ok, thenLeave else { return }
            if lock {
                lockScreen()
                if screenOff { run("/usr/bin/pmset", "displaysleepnow") }
            } else if screenOff {
                await MainActor.run { Blackout.on() }
            }
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
    func applicationWillTerminate(_ notification: Notification) { if Blackout.isOn { Blackout.off() } }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if CommandLine.arguments.contains("--blackout") { Blackout.on() }
        guard let i = CommandLine.arguments.firstIndex(of: "--snap"), i + 1 < CommandLine.arguments.count else { return }
        let path = CommandLine.arguments[i + 1]
        Task {
            try? await Task.sleep(for: .seconds(2))
            guard let window = NSApp.windows.first(where: { $0.isVisible }) else { exit(1) }
            NSApp.activate()
            try? await Task.sleep(for: .seconds(1))  // let the window redraw as the active one
            run("/usr/sbin/screencapture", "-o", "-l\(window.windowNumber)", path)
            exit(0)
        }
    }
}

struct AwayApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    var body: some Scene {
        Window("Away", id: "main") { ContentView() }.windowResizability(.contentSize).windowStyle(.hiddenTitleBar)
    }
}

@main
enum Main {
    static func main() {
        let args = CommandLine.arguments, saved = UserDefaults.standard
        if args.contains("--off") { Remote.stop() }
        if args.contains("--on") {
            Remote.start(folder: saved.string(forKey: "folder") ?? NSHomeDirectory(), mode: saved.string(forKey: "mode") ?? "default")
            sleep(5)
        }
        guard args.contains("--check") || args.contains("--on") || args.contains("--off") else { return AwayApp.main() }
        let checks = [("remote control running", Remote.isRunning), ("on power", onPower), ("lock available", canLock)]
        for (name, ok) in checks { print(ok ? "ok:  " : "FAIL:", name) }
        if !Remote.isRunning && Remote.isInstalled { print("last log line:", Remote.lastLogLine) }
        exit(checks.allSatisfy(\.1) ? 0 : 1)
    }
}
