import BrightnessSyncCore
import Foundation

setvbuf(stdout, nil, _IOLBF, 0)

let usage = """
usage: brightness-sync <command>
  run              follow the built-in display (what the LaunchAgent runs)
  pause [hours]    stop following; default until 06:00 tomorrow
  resume           follow again
  set <0-100>      set the external display once (pair with pause for a fixed preset)
  status           show state
"""

let args = Array(CommandLine.arguments.dropFirst())
switch args.first {
case "run":
    let daemon = Daemon(config: Config.load())
    daemon.start()
    RunLoop.main.run()

case "pause":
    let until: Date
    if args.count > 1 {
        guard let hours = Double(args[1]), hours > 0 else {
            FileHandle.standardError.write(Data("hours must be a positive number\n".utf8)); exit(2)
        }
        until = Date().addingTimeInterval(hours * 3600)
    } else {
        until = nextMorning(after: Date())
    }
    do { try PauseFile.write(until, to: Config.pauseURL) } catch {
        FileHandle.standardError.write(Data("cannot write pause file: \(error)\n".utf8)); exit(1)
    }
    print("paused until \(until.formatted(date: .abbreviated, time: .shortened))")

case "resume":
    PauseFile.clear(Config.pauseURL)
    print("resumed: following the built-in display")

case "status":
    let config = Config.load()
    let curve = CalibrationCurve(points: config.points)
    if PauseFile.isPaused(Config.pauseURL), let until = PauseFile.read(Config.pauseURL) {
        print("state:    paused until \(until.formatted(date: .abbreviated, time: .shortened))")
    } else {
        print("state:    following")
    }
    if let b = BuiltinDisplay.brightness() {
        print(String(format: "built-in: %.3f → target %d", b, curve.external(for: b)))
    } else {
        print("built-in: unavailable (lid closed?)")
    }
    if let ddc = DDC.find(path: config.m1ddcPath, names: config.displayNames) {
        print("external: \(ddc.display.name) (\(ddc.display.uuid)) = \(ddc.get().map(String.init) ?? "unreadable")")
    } else {
        print("external: none of \(config.displayNames) connected")
    }
    print("config:   \(Config.defaultURL.path)")

case "set":
    guard args.count == 2, let value = Int(args[1]), (0...100).contains(value) else {
        FileHandle.standardError.write(Data("usage: brightness-sync set <0-100>\n".utf8)); exit(2)
    }
    let config = Config.load()
    guard let ddc = DDC.find(path: config.m1ddcPath, names: config.displayNames) else {
        FileHandle.standardError.write(Data("no external display matching \(config.displayNames) connected (see: m1ddc display list)\n".utf8)); exit(1)
    }
    guard ddc.set(value, attempts: 3) else {
        FileHandle.standardError.write(Data("could not set \(ddc.display.name)\n".utf8)); exit(1)
    }
    print("\(ddc.display.name) set to \(value)")

default:
    print(usage)
    exit(args.isEmpty || args.first == "help" || args.first == "-h" ? 0 : 2)
}
