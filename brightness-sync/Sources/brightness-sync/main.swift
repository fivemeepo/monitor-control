import BrightnessSyncCore
import Foundation

setvbuf(stdout, nil, _IOLBF, 0)

let usage = """
usage: brightness-sync <command>
  run              follow the built-in display (what the LaunchAgent runs)
  pause [hours]    stop following; default until 06:00 tomorrow
  resume           follow again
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
    let ext = DDC(path: config.m1ddcPath, uuid: config.displayUUID).get()
    print("external: \(ext.map(String.init) ?? "unreadable")")
    print("config:   \(Config.defaultURL.path)")

default:
    print(usage)
    exit(args.isEmpty || args.first == "help" || args.first == "-h" ? 0 : 2)
}
