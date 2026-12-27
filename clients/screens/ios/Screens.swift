// Shows the screens that `native_screens` describes, with SwiftUI's own controls. It knows nothing about any
// app: which screens there are, what they say and what a press does is all in the Blood code.
//
// An app compiles this as the module NativeScreens. Objective-C uses it through Screens.h.
import SwiftUI
import UIKit

// What `Screens.json` writes.

struct Shown: Decodable, Equatable {
    var tabs: [Tab] = []
    var stack: [Screen] = []
    var sheet: Screen?
}

struct Tab: Decodable, Equatable, Identifiable {
    enum Symbol: String, Decodable { case records, person, more }
    let key, label: String
    let symbol: Symbol
    let isCurrent: Bool
    var id: String { key }

    var image: String {
        switch symbol {
        case .records: return "list.bullet"
        case .person: return "person.crop.circle"
        case .more: return "ellipsis"
        }
    }
}

struct Screen: Decodable, Equatable {
    struct Focus: Decodable, Equatable {
        let key: String
        let turn: Int
    }
    let key, title, notice, empty, submit: String
    let close, action: Press?
    let canGoBack, canRefresh, isLoading, hasChanges: Bool
    let focus: Focus?
    let sections: [Part]
    let question: Question?

    var items: [Item] { sections.flatMap(\.items) }
}

struct Part: Decodable, Equatable, Identifiable {
    let key, footer: String
    let items: [Item]
    var id: String { key }
}

struct Question: Decodable, Equatable {
    let words: String
    let answers: [Press]
}

enum Role: String, Decodable {
    case plain, add, confirm, cancel, destructive

    var button: ButtonRole? {
        switch self {
        case .cancel: return .cancel
        case .destructive: return .destructive
        case .plain, .add, .confirm: return nil
        }
    }
}

struct Press: Decodable, Equatable, Identifiable {
    let key, label: String
    let role: Role
    let isBusy: Bool
    var id: String { key }
}

struct Item: Decodable, Equatable, Identifiable {
    enum Kind: String, Decodable {
        case note, row, button, value, text, lines, number, email, password, `switch`, time, choice
        case longValue = "long_value"
    }
    struct Option: Decodable, Equatable, Identifiable {
        let id: Int64
        let label: String
    }
    /// A view of the app's own, by its name. Its columns keep their names, because the decoder leaves the keys of a dictionary alone.
    struct Native: Decodable, Equatable {
        let name: String
        let values: [String: Held]
    }
    let key, label: String
    let kind: Kind
    let text, hint: String?
    let role: Role?
    let on, isOptional, isBusy: Bool?
    let number: Int64?
    let options: [Option]?
    let view: Native?
    var id: String { key }

    /// Whether the keyboard's Return key leaves it.
    var isOneLine: Bool { [.text, .number, .email, .password].contains(kind) }
}

/// A value of a column, as in the API's JSON.
enum Held: Decodable, Equatable {
    case nothing, text(String), number(Int64), flag(Bool)

    init(from decoder: Decoder) throws {
        let value = try decoder.singleValueContainer()
        if let on = try? value.decode(Bool.self) {
            self = .flag(on)
        } else if let number = try? value.decode(Int64.self) {
            self = .number(number)
        } else if let text = try? value.decode(String.self) {
            self = .text(text)
        } else {
            self = .nothing
        }
    }
}

/// What a view of the app's own gets: the columns that its resource lists for it. A column is nil if it is empty, isn't listed or
/// holds something else.
public struct NativeValues {
    let held: [String: Held]

    public func text(_ column: String) -> String? {
        if case .text(let text)? = held[column] { return text }
        return nil
    }

    /// Also a time, as Unix seconds, and the id of another record. An Int has 64 bits on every iPhone that this runs on.
    public func number(_ column: String) -> Int? {
        if case .number(let number)? = held[column] { return Int(number) }
        return nil
    }

    public func flag(_ column: String) -> Bool? {
        if case .flag(let on)? = held[column] { return on }
        return nil
    }
}

/// The app's own views, by name. An app that has any calls its subclass AppViews in Objective-C, and is found by that.
@MainActor
open class NativeViews: NSObject {
    public required override init() { super.init() }

    open var views: [String: (NativeValues) -> AnyView] { [:] }
}

@MainActor
final class Model: ObservableObject {
    @Published private(set) var shown = Shown()
    /// These stay while they slide away: the last sheet, and the stack before a screen was opened or closed.
    @Published private(set) var sheet: Screen?
    private var before: [Screen] = []
    /// The first screen of each tab, for when another one is on show.
    private var roots: [String: Screen] = [:]
    /// What is typed in a password field. The Blood code sends only bullets back.
    @Published private(set) var password = ""
    /// Tells the Blood code, which answers with `show` before this returns.
    let use: (String, String) -> Void
    let colours: Colours
    /// Empty in an app without views of its own.
    let views: [String: (NativeValues) -> AnyView]
    private var refreshing: CheckedContinuation<Void, Never>?
    private var last: Data?

    init(colours: Colours, use: @escaping (String, String) -> Void) {
        self.colours = colours
        self.use = use
        let own = NSClassFromString("AppViews") as? NativeViews.Type
        views = own?.init().views ?? [:]
    }

    func show(_ json: Data) {
        refreshing?.resume()
        refreshing = nil
        if json == last { return }
        last = json
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let next: Shown
        do { next = try decoder.decode(Shown.self, from: json) } catch { fatalError("screens.blood and Screens.swift differ: \(error)") }
        if next.stack.map(\.key) != shown.stack.map(\.key) { before = shown.stack }
        if next.tabs.isEmpty { roots = [:] }
        if let tab = next.tabs.first(where: \.isCurrent) { roots[tab.key] = next.stack.first }
        if let sheet = next.sheet, sheet != self.sheet { self.sheet = sheet }
        if !password.isEmpty, (next.stack.last?.items.first { $0.kind == .password }?.text ?? "").isEmpty { password = "" }
        shown = next
    }

    /// Returns once the Blood code shows something again, which is when the server has answered.
    func refresh() async {
        use("refresh", "")
        await withCheckedContinuation { next in
            refreshing?.resume()
            refreshing = next
        }
    }

    func write(password: String, in key: String) {
        self.password = password
        use(key, password)
    }

    /// What a control holds. It asks for this again as soon as it has changed it.
    func item(_ key: String) -> Item? {
        for screen in [shown.sheet, shown.stack.last, sheet] { // the last one while it slides away
            if let item = screen?.items.first(where: { $0.key == key }) { return item }
        }
        return nil
    }

    func screen(_ key: String) -> Screen? {
        shown.stack.first { $0.key == key } ?? before.first { $0.key == key }
    }

    func root(of tab: Tab) -> Screen? { tab.isCurrent ? shown.stack.first : roots[tab.key] }
}

/// The app's own colours. `button` is behind white words.
struct Colours {
    let accent, button: Color
}

struct Root: View {
    @ObservedObject var model: Model

    var body: some View {
        ZStack {
            if model.shown.tabs.isEmpty {
                StackView(model: model, root: model.shown.stack.first, isCurrent: true)
            } else {
                TabView(selection: Binding(get: { model.shown.tabs.first(where: \.isCurrent)?.key ?? "" }, set: { model.use($0, "") })) {
                    ForEach(model.shown.tabs) { tab in
                        StackView(model: model, root: model.root(of: tab), isCurrent: tab.isCurrent)
                            .tabItem { Label(tab.label, systemImage: tab.image) }
                            .tag(tab.key)
                    }
                }
            }
        }
        .sheet(isPresented: Binding(get: { model.shown.sheet != nil }, set: { isShown in
            if !isShown, let close = model.shown.sheet?.close { model.use(close.key, "") }
        })) {
            if let sheet = model.sheet {
                NavigationStack { ScreenView(model: model, screen: sheet, look: .sheet) }
                    .id(sheet.key)
                    .tint(model.colours.accent)
            }
        }
        .tint(model.colours.accent)
    }
}

/// The screens that were opened from one another. The Blood code has the stack, and going back asks it to close the last one.
struct StackView: View {
    @ObservedObject var model: Model
    let root: Screen?
    let isCurrent: Bool

    var body: some View {
        NavigationStack(path: Binding(get: { path }, set: { next in
            for _ in 0..<max(path.count - next.count, 0) { model.use("back", "") }
        })) {
            ZStack {
                if let root { ScreenView(model: model, screen: root, look: .root) }
            }
            .navigationDestination(for: String.self) { PushedView(model: model, key: $0) }
        }
    }

    private var path: [String] { isCurrent ? model.shown.stack.dropFirst().map(\.key) : [] }
}

struct PushedView: View {
    @ObservedObject var model: Model
    let key: String

    var body: some View {
        if let screen = model.screen(key) { ScreenView(model: model, screen: screen, look: .pushed) }
    }
}

struct ScreenView: View {
    enum Look { case root, pushed, sheet }
    let model: Model
    let screen: Screen
    let look: Look
    @FocusState private var focused: String?

    var body: some View {
        ScrollViewReader { scroller in
            content
                .task(id: screen.focus) {
                    guard let focus = screen.focus else { return }
                    // A field can't take the keyboard before its sheet is there.
                    try? await Task.sleep(for: .milliseconds(focus.turn == 0 ? 400 : 50))
                    if Task.isCancelled { return }
                    focused = focus.key
                    if focus.turn > 0 { withAnimation { scroller.scrollTo(focus.key, anchor: .center) } }
                }
        }
        .navigationTitle(screen.title)
        .navigationBarTitleDisplayMode(look == .root ? .large : .inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                if let close = screen.close { PressView(model: model, press: close) }
            }
            ToolbarItem(placement: look == .sheet ? .confirmationAction : .primaryAction) {
                if let action = screen.action { PressView(model: model, press: action) }
            }
        }
        .interactiveDismissDisabled(screen.hasChanges)
        .alert(
            Text(screen.question?.words ?? ""),
            isPresented: Binding(get: { screen.question != nil }, set: { _ in }), // an answer changes it
            presenting: screen.question
        ) { question in
            ForEach(question.answers) { PressView(model: model, press: $0) }
        }
    }

    @ViewBuilder private var content: some View {
        if look == .sheet {
            Form { parts }
                .scrollDismissesKeyboard(.interactively)
                .safeAreaInset(edge: .top, spacing: 0) {
                    if !screen.notice.isEmpty { notice.padding().background(.bar) }
                }
        } else if screen.canRefresh {
            list.refreshable { await model.refresh() }
        } else {
            list
        }
    }

    private var list: some View {
        List {
            if !screen.notice.isEmpty { Section { notice } }
            parts
        }
        .scrollDismissesKeyboard(.interactively)
        .overlay {
            if screen.isLoading {
                ProgressView()
            } else if screen.sections.isEmpty && !screen.empty.isEmpty {
                ContentUnavailableView(screen.empty, systemImage: "tray")
            }
        }
    }

    private var notice: some View {
        Label(screen.notice, systemImage: "exclamationmark.triangle.fill")
            .symbolRenderingMode(.multicolor)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var parts: some View {
        ForEach(screen.sections) { part in
            Section {
                ForEach(part.items) { item in
                    ItemView(model: model, item: item, focused: $focused, next: next(after: item)) { leave(item) }
                }
            } footer: {
                if !part.footer.isEmpty { Text(part.footer) }
            }
        }
    }

    /// The next field to fill in, if there is one.
    private func next(after item: Item) -> String? {
        let fields = screen.items.filter { $0.isOneLine }
        guard let at = fields.firstIndex(where: { $0.key == item.key }), at + 1 < fields.count else { return nil }
        let next = fields[at + 1]
        return (next.text ?? "").isEmpty ? next.key : nil
    }

    private func leave(_ item: Item) {
        if let next = next(after: item) { focused = next } else if !screen.submit.isEmpty { model.use(screen.submit, "") }
    }
}

struct PressView: View {
    let model: Model
    let press: Press

    var body: some View {
        if press.isBusy {
            ProgressView()
        } else if press.role == .add {
            Button(press.label, systemImage: "plus") { model.use(press.key, "") }
        } else {
            Button(press.label, role: press.role.button) { model.use(press.key, "") }
        }
    }
}

struct ItemView: View {
    @ObservedObject var model: Model
    let item: Item
    let focused: FocusState<String?>.Binding
    /// Where the Return key goes. Without it, that key sends the screen.
    let next: String?
    let leave: () -> Void

    var body: some View {
        switch item.kind {
        case .note:
            Text(item.label).foregroundStyle(Color.secondary).listRowBackground(Color.clear).listRowInsets(EdgeInsets())
        case .row: row
        case .button: press
        case .value:
            if let view = item.view, let make = model.views[view.name] {
                VStack(alignment: .leading, spacing: 8) {
                    Text(item.label)
                    make(NativeValues(held: view.values))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                LabeledContent(item.label) { Text(item.text ?? "").textSelection(.enabled) }
            }
        case .longValue:
            VStack(alignment: .leading, spacing: 4) {
                Text(item.label)
                Text(item.text ?? "").foregroundStyle(Color.secondary).textSelection(.enabled)
            }
        case .text, .number, .email, .password:
            LabeledContent(item.label) {
                field
                    .multilineTextAlignment(.trailing)
                    .focused(focused, equals: item.key)
                    .submitLabel(next == nil ? .done : .next)
                    .onSubmit(leave)
                    .accessibilityLabel(item.label)
            }
            .contentShape(Rectangle())
            .onTapGesture { focused.wrappedValue = item.key } // the field is only a part of its row
        case .lines:
            VStack(alignment: .leading) {
                Text(item.label)
                TextField(item.hint ?? "", text: text, axis: .vertical)
                    .lineLimit(4...12)
                    .focused(focused, equals: item.key)
                    .accessibilityLabel(item.label)
            }
            .contentShape(Rectangle())
            .onTapGesture { focused.wrappedValue = item.key }
        case .switch:
            Toggle(item.label, isOn: Binding(get: { model.item(item.key)?.on ?? false }, set: { model.use(item.key, $0 ? "1" : "0") }))
        case .time: time
        case .choice: choice
        }
    }

    @ViewBuilder private var field: some View {
        switch item.kind {
        case .password:
            SecureField(item.hint ?? "", text: Binding(get: { model.password }, set: { model.write(password: $0, in: item.key) }))
                .textContentType(.password)
        case .email:
            TextField(item.hint ?? "", text: text)
                .textContentType(.username)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        case .number:
            TextField(item.hint ?? "", text: text).keyboardType(.numbersAndPunctuation) // the plain one has no minus sign
        default:
            TextField(item.hint ?? "", text: text)
        }
    }

    private var text: Binding<String> {
        Binding(get: { model.item(item.key)?.text ?? "" }, set: { model.use(item.key, $0) })
    }

    @ViewBuilder private var press: some View {
        let isBusy = item.isBusy == true
        if item.role == .confirm {
            Button { model.use(item.key, "") } label: {
                ZStack {
                    Text(item.label).fontWeight(.semibold).foregroundStyle(Color.white).opacity(isBusy ? 0 : 1)
                    if isBusy { ProgressView().tint(.white) }
                }
                .frame(maxWidth: .infinity)
            }
            .disabled(isBusy)
            .listRowBackground(model.colours.button)
        } else {
            Button(role: item.role?.button) { model.use(item.key, "") } label: {
                HStack {
                    Text(item.label)
                    if isBusy {
                        Spacer()
                        ProgressView()
                    }
                }
            }
            .disabled(isBusy)
        }
    }

    private var row: some View {
        Button { model.use(item.key, "") } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.label).foregroundStyle(Color.primary)
                    if let about = item.text, !about.isEmpty {
                        Text(about).font(.subheadline).foregroundStyle(Color.secondary)
                    }
                }
                Spacer()
                Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(Color.secondary)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
    }

    @ViewBuilder private var time: some View {
        if item.number == nil {
            Button { choose(Date()) } label: {
                LabeledContent(item.label) { Text(item.isOptional == true ? "Add date" : "Choose") }
            }
            .foregroundStyle(Color.primary)
        } else {
            DatePicker(item.label, selection: Binding(
                get: { Date(timeIntervalSince1970: TimeInterval(model.item(item.key)?.number ?? 0)) },
                set: { choose($0) }
            ))
            if item.isOptional == true { Button("Remove date", role: .destructive) { model.use(item.key, "") } }
        }
    }

    /// The minutes are what people choose, so the seconds go.
    private func choose(_ date: Date) {
        model.use(item.key, String(Int64((date.timeIntervalSince1970 / 60).rounded(.down)) * 60))
    }

    @ViewBuilder private var choice: some View {
        if (item.options ?? []).count > 8 { picker.pickerStyle(.navigationLink) } else { picker }
    }

    private var picker: some View {
        Picker(item.label, selection: Binding<Int64?>(
            get: { model.item(item.key)?.number },
            set: { model.use(item.key, $0.map { String($0) } ?? "") }
        )) {
            if item.isOptional == true || item.number == nil {
                Text(item.isOptional == true ? "None" : "Choose").tag(Int64?.none)
            }
            ForEach(item.options ?? []) { Text($0.label).tag(Int64?.some($0.id)) }
        }
    }
}

/// What the Objective-C side uses. Screens.h describes it.
@MainActor
@objc(NativeScreens)
public final class NativeScreens: NSObject {
    @objc public let controller: UIViewController
    private let model: Model

    @objc(initWithUse:)
    public convenience init(use: @escaping (String, String) -> Void) {
        self.init(accent: .systemBlue, button: .systemBlue, use: use)
    }

    @objc(initWithAccent:button:use:)
    public init(accent: UIColor, button: UIColor, use: @escaping (String, String) -> Void) {
        let model = Model(colours: Colours(accent: Color(uiColor: accent), button: Color(uiColor: button)), use: use)
        self.model = model
        controller = UIHostingController(rootView: Root(model: model))
        super.init()
    }

    @objc(show:)
    public func show(_ json: Data) { model.show(json) }
}
