import ArgumentParser
import DesktopNameCore

struct SetCommand: ParsableCommand, HasGlobalOptions {
    static let configuration = CommandConfiguration(
        commandName: "set",
        abstract: "Set the Desktop label (the current Desktop, or pick displays and --desktop).",
        usage: "dnm set [<display>] <label> [options]\n       dnm set [<display>] --label <text> [options]",
        discussion: """
        A label is one line of 1 to 30 characters. An option you leave out keeps the Desktop's current label's, so new \
        text keeps its look; on a Desktop with no label it takes the default chosen in the app (Settings > Defaults), \
        else the built-in one; dnm check shows the ones in effect. A script that must place a label the same way on every Mac names \
        every option.

        With two words, the first is the display and the second the label: dnm set DP1 "Mail". With one word it is the label \
        for the main display, unless it is the name of a display or an alias (then it is refused: say which you mean). \
        Quote anything with spaces; an alias avoids quoting a display name. --label names the label outright.

        To label several displays at once, add them with --display: dnm set main "Mail" --display DP. They are changed \
        in order; if one fails, the command stops and says which were already changed and how to undo them.
        """)

    @Argument(help: ArgumentHelp("The display, or, when it is the only word, the label.", valueName: "display"),
              completion: .custom { _, _, _ in Completions.displays(includeAliases: true) })
    var first: String?

    @Argument(help: ArgumentHelp("The label: one line, 1 to 30 characters (emoji count as one).", valueName: "label"))
    var second: String?

    @Argument(help: .private)
    var extra: [String] = []

    @Option(name: .customLong("label"), parsing: .singleValue, help: ArgumentHelp("The label, named outright (a label that starts with a dash is written --label=-x). Any word given is then the display.", valueName: "text"))
    var labelFlag: [String] = []

    @OptionGroup var target: DisplayOption
    @OptionGroup var place: DesktopOption

    @Option(name: .long, help: "automatic, plain, halo or frosted. Left out: the Desktop's current style, else the default chosen in the app, else automatic.", completion: .list(["automatic"] + Look.allCases.map(\.rawValue)))
    var style: String?

    @Option(name: .long, help: "automatic, light, dark or #RRGGBB. Left out: as --style; built in: automatic.", completion: .list(["automatic", "light", "dark"]))
    var color: String?

    @Option(name: .long, help: "top-left, top, top-right, left, center, right, bottom-left, bottom or bottom-right. Left out: as --style; built in: bottom-left.", completion: Completions.values(of: Position.self))
    var position: String?

    @Option(name: .long, help: "small, medium or large. Left out: as --style; built in: medium.", completion: Completions.values(of: Size.self))
    var size: String?

    @OptionGroup var global: GlobalOptions

    func run() throws {
        try Self.guarded {
            let options = try OptionRequest.parse(style: style, color: color, position: position, size: size)
            let context = Context()
            let request = try context.setRequest(words: (first.map { [$0] } ?? []) + (second.map { [$0] } ?? []) + extra,
                                                 option: target, labelFlags: labelFlag)
            let text = try LabelText(request.label)
            context.warn(request.targets.notice)
            try DisplayBatch.run(request.targets, undoArguments: context.undoArguments(place)) { display, changed in
                // The line is printed on the Desktop, as soon as the change is made: a failure on the way back
                // follows it, and the display is counted as changed.
                try context.onDesktop(place, of: display) {
                    var result = try context.labeler.setLabel(text, request: options, on: display)
                    changed()
                    result.displayName = place.describe(result.displayName)
                    Output.out(result.confirmation)
                }
            }
            Nudge.showIfDue(context)
        }
    }
}
