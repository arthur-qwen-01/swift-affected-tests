import AffectedTestsCLI
import Foundation

let arguments = Array(CommandLine.arguments.dropFirst())
let status = Command.run(arguments, console: Console())
exit(status)
