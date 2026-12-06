import FamilyControls
import ManagedSettings
import Security
import SwiftUI

@main
struct PrivacyApp: App {
    var body: some Scene {
        WindowGroup { RootView() }
    }
}

private enum PIN {
    static let query: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "AppPrivacy",
        kSecAttrAccount as String: "management-pin"
    ]

    static func read() -> (OSStatus, String?) {
        var request = query
        request[kSecReturnData as String] = true
        request[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        let status = SecItemCopyMatching(request as CFDictionary, &item)
        return (status, (item as? Data).flatMap { String(data: $0, encoding: .utf8) })
    }

    static func remove() -> Bool {
        let status = SecItemDelete(query as CFDictionary)
        return status == errSecSuccess || status == errSecItemNotFound
    }

    static func create(_ value: String) -> Bool {
        var request = query
        request[kSecValueData as String] = Data(value.utf8)
        request[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        return SecItemAdd(request as CFDictionary, nil) == errSecSuccess
    }
}

private struct RootView: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var unlocked = false
    @State private var showingPIN = false
    @State private var calculator = Calculator()
    @State private var digits = ""
    @State private var pendingPIN: String?
    @State private var hasPIN = PIN.read().0 != errSecItemNotFound
    @State private var message = ""
    @State private var settingsError: String?
    @State private var selectedTab = 0

    var body: some View {
        Group {
            if showingPIN {
                keypad.preferredColorScheme(.dark)
            } else if unlocked || !hasPIN {
                managementTabs.preferredColorScheme(.light)
            } else {
                CalculatorView(calculator: $calculator) { showingPIN = true }
                    .preferredColorScheme(.dark)
            }
        }
        .onChange(of: scenePhase) { phase in
            if phase == .background {
                unlocked = false
                resetPINEntry()
                if hasPIN { selectedTab = 0 }
            }
        }
    }

    private var managementTabs: some View {
        TabView(selection: $selectedTab) {
            ManagementView(canLock: hasPIN) {
                unlocked = false
                selectedTab = 0
            }
            .tabItem { Label("应用管理", systemImage: "square.stack.3d.up") }
            .tag(0)

            NavigationStack {
                Form {
                    Section {
                        Toggle(isOn: Binding(get: { hasPIN }, set: setProtection)) {
                            Label("使用六位数字密码保护", systemImage: "lock")
                        }
                    } footer: {
                        Text("开启后，启动时显示计算机。进入应用管理需要输入密码。")
                    }
                    if let settingsError {
                        Text(settingsError).foregroundStyle(.red)
                    }
                }
                .navigationTitle("个人中心")
            }
            .tabItem { Label("个人中心", systemImage: "person.crop.circle") }
            .tag(1)
        }
        .tint(.blue)
    }

    private func setProtection(_ enabled: Bool) {
        settingsError = nil
        if enabled {
            resetPINEntry()
            showingPIN = true
        } else if PIN.remove() {
            resetPINEntry()
            hasPIN = false
            unlocked = false
        } else {
            settingsError = "暂时无法关闭密码保护，请重试。"
        }
    }

    private func resetPINEntry() {
        showingPIN = false
        digits = ""
        pendingPIN = nil
        message = ""
    }

    private var keypad: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: 20) {
                    Button {
                        resetPINEntry()
                    } label: {
                        Label(hasPIN ? "返回计算机" : "返回个人中心", systemImage: "chevron.left")
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .tint(.orange)
                    VStack(alignment: .leading, spacing: 12) {
                        Text("应用管理")
                            .font(.system(.largeTitle, design: .rounded, weight: .bold))
                        Text(hasPIN ? "输入六位密码" : pendingPIN == nil ? "设置六位密码" : "再次输入密码")
                            .foregroundStyle(.secondary)
                        Text(digits.isEmpty ? "○ ○ ○ ○ ○ ○" : String(repeating: "● ", count: digits.count))
                            .font(.title2.monospaced())
                            .accessibilityLabel("已输入 \(digits.count) 位")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(24)
                    .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 24))
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
                        ForEach(["1", "2", "3", "4", "5", "6", "7", "8", "9", "清除", "0", "⌫"], id: \.self) { key in
                            Button {
                                message = ""
                                switch key {
                                case "清除": digits = ""
                                case "⌫": if !digits.isEmpty { digits.removeLast() }
                                default: if digits.count < 6 { digits += key }
                                }
                            } label: {
                                Text(key)
                                    .font(key == "清除" ? .body : .title)
                                    .frame(maxWidth: .infinity, minHeight: 58)
                                    .background(.white.opacity(0.11), in: RoundedRectangle(cornerRadius: 19))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(key == "⌫" ? "删除一位" : key)
                        }
                    }
                    Button(action: submit) {
                        Text("确认")
                            .font(.headline)
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .foregroundStyle(.black)
                            .background(.orange, in: RoundedRectangle(cornerRadius: 18))
                    }
                    .buttonStyle(.plain)
                    .disabled(digits.count != 6)
                    .opacity(digits.count == 6 ? 1 : 0.55)
                    if !message.isEmpty {
                        Text(message).foregroundStyle(.orange)
                    }
                }
                .frame(maxWidth: 420)
                .padding(24)
                .frame(maxWidth: .infinity, minHeight: geometry.size.height)
            }
        }
        .background(Color(red: 0.07, green: 0.08, blue: 0.10).ignoresSafeArea())
    }

    private func submit() {
        let entered = digits
        digits = ""
        let (status, saved) = PIN.read()
        if status == errSecSuccess {
            if saved == entered {
                showingPIN = false
                unlocked = true
            } else {
                resetPINEntry()
            }
        } else if status == errSecItemNotFound {
            guard let pendingPIN else {
                self.pendingPIN = entered
                return
            }
            self.pendingPIN = nil
            guard entered == pendingPIN else {
                message = "两次密码不同，请重新设置"
                return
            }
            guard PIN.create(entered) else {
                message = "密码保存失败，请重试"
                return
            }
            hasPIN = true
            unlocked = false
            selectedTab = 0
            resetPINEntry()
        } else {
            message = "暂时无法读取密码，请重试"
        }
    }
}

private struct AppGroup: Codable, Identifiable {
    let id: UUID
    var name: String
    var selection: FamilyActivitySelection
    var isHidden: Bool

    init(name: String) {
        id = UUID()
        self.name = name
        selection = FamilyActivitySelection()
        isHidden = false
    }
}

private struct ManagementView: View {
    private let store = ManagedSettingsStore(named: .init("app-visibility-groups"))
    private let legacyStore = ManagedSettingsStore(named: .init("app-visibility"))

    @AppStorage("app-visibility.groups.v1") private var savedGroups = Data()
    @State private var groups: [AppGroup] = []
    @State private var loaded = false
    @State private var hasLegacyRestrictions = false
    @State private var editor: AppGroup?
    @State private var error: String?
    @ObservedObject private var authorization = AuthorizationCenter.shared

    let canLock: Bool
    let lock: () -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if groups.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            Image(systemName: "square.stack.3d.up")
                                .font(.system(size: 36, weight: .light))
                                .foregroundStyle(.blue)
                            Text("新建你的第一个分组").font(.title3.bold())
                            Text("选择要一起隐藏或恢复的 App。")
                                .foregroundStyle(.secondary)
                            Button("新建分组", action: addGroup)
                                .buttonStyle(.borderedProminent)
                                .disabled(!loaded)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(24)
                        .background(.white, in: RoundedRectangle(cornerRadius: 24))
                    }
                    ForEach(groups) { group in
                        groupCard(group)
                    }
                    if hasLegacyRestrictions {
                        Button("恢复旧版本隐藏的 App") {
                            legacyStore.application.blockedApplications = nil
                            hasLegacyRestrictions = false
                        }
                        .buttonStyle(.bordered)
                    }
                    if let error {
                        Text(error).font(.footnote).foregroundStyle(.red)
                    }
                }
                .padding(20)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            .background {
                LinearGradient(
                    colors: [Color(red: 0.85, green: 0.94, blue: 0.99),
                             Color(red: 0.96, green: 0.98, blue: 1)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ).ignoresSafeArea()
            }
            .navigationTitle("应用隐藏")
            .toolbar {
                if canLock {
                    ToolbarItem(placement: .navigationBarLeading) {
                        Button(action: lock) {
                            Label("锁定", systemImage: "lock")
                        }
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: addGroup) {
                        Label("新建分组", systemImage: "plus.circle.fill")
                    }
                    .disabled(!loaded)
                }
            }
            .sheet(item: $editor) { group in
                GroupEditor(
                    group: group,
                    canDelete: groups.contains { $0.id == group.id },
                    save: saveGroup,
                    delete: { persist(groups.filter { $0.id != group.id }) }
                )
            }
            .task { await loadGroups() }
            .onChange(of: authorization.authorizationStatus) { status in
                if loaded && status != .approved {
                    clearRevokedSelections()
                }
            }
        }
    }

    private func groupCard(_ group: AppGroup) -> some View {
        let active = group.isHidden && authorization.authorizationStatus == .approved
        return VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 14) {
                Image(systemName: active ? "lock.shield.fill" : "shield")
                    .font(.system(size: 26, weight: .medium))
                    .foregroundStyle(.blue)
                    .frame(width: 54, height: 54)
                    .background(.white, in: RoundedRectangle(cornerRadius: 17))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(group.name).font(.headline)
                    Text("\(group.selection.applicationTokens.count) 个 App")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    editor = group
                } label: {
                    Image(systemName: "slider.horizontal.3")
                        .font(.headline)
                        .frame(width: 44, height: 44)
                        .background(.white.opacity(0.75), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("编辑\(group.name)")
            }
            Divider()
            Toggle(isOn: Binding(get: { active }, set: { setHidden($0, for: group) })) {
                Text(active ? "本组已开启隐藏" : "隐藏本组 App")
                    .font(.subheadline.weight(.medium))
            }
            .tint(.blue)
            .disabled(group.selection.applicationTokens.isEmpty)
        }
        .padding(18)
        .background(
            LinearGradient(colors: [.white.opacity(0.88), Color(red: 0.86, green: 0.93, blue: 1)],
                           startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 24)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 24).strokeBorder(.white.opacity(0.8))
        }
    }

    private func addGroup() {
        var number = groups.count + 1
        while groups.contains(where: { $0.name == "应用分组 \(number)" }) {
            number += 1
        }
        editor = AppGroup(name: "应用分组 \(number)")
    }

    @MainActor
    private func loadGroups() async {
        guard !loaded else { return }
        hasLegacyRestrictions = legacyStore.application.blockedApplications?.isEmpty == false
        if !savedGroups.isEmpty {
            do {
                groups = try JSONDecoder().decode([AppGroup].self, from: savedGroups)
            } catch {
                self.error = "无法读取已保存的应用分组。"
                return
            }
        }
        if groups.contains(where: { !$0.selection.applicationTokens.isEmpty }),
           authorization.authorizationStatus == .notDetermined {
            do {
                try await authorization.requestAuthorization(for: .individual)
            } catch {
                self.error = "请在分组编辑页重新授权屏幕使用时间。"
            }
        }
        if authorization.authorizationStatus == .approved {
            applyRestrictions(groups)
        } else if authorization.authorizationStatus == .denied {
            clearRevokedSelections()
        }
        loaded = true
    }

    private func clearRevokedSelections() {
        guard groups.contains(where: { $0.isHidden || !$0.selection.applicationTokens.isEmpty }) else { return }
        persist(groups.map { group in
            var updated = group
            updated.selection = FamilyActivitySelection()
            updated.isHidden = false
            return updated
        })
        error = "屏幕使用时间授权已失效，请重新选择 App。"
    }

    private func saveGroup(_ group: AppGroup) {
        var updated = group
        if updated.selection.applicationTokens.isEmpty || authorization.authorizationStatus != .approved {
            updated.isHidden = false
        }
        if let index = groups.firstIndex(where: { $0.id == group.id }) {
            var next = groups
            next[index] = updated
            persist(next)
        } else {
            persist(groups + [updated])
        }
    }

    private func setHidden(_ hidden: Bool, for group: AppGroup) {
        guard let index = groups.firstIndex(where: { $0.id == group.id }) else { return }
        guard !hidden || authorization.authorizationStatus == .approved else {
            error = "请打开该分组，重新授权并选择 App。"
            return
        }
        var next = groups
        next[index].isHidden = hidden
        persist(next)
    }

    private func persist(_ next: [AppGroup]) {
        do {
            savedGroups = try JSONEncoder().encode(next)
            groups = next
            applyRestrictions(next)
            error = nil
        } catch {
            self.error = "无法保存应用分组，请重试。"
        }
    }

    private func applyRestrictions(_ groups: [AppGroup]) {
        let apps = Set(groups.filter(\.isHidden).flatMap {
            $0.selection.applicationTokens.map { Application(token: $0) }
        })
        store.application.blockedApplications = apps.isEmpty ? nil : apps
    }
}

private struct GroupEditor: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var authorization = AuthorizationCenter.shared
    @State private var group: AppGroup
    @State private var pickerOpen = false
    @State private var requesting = false
    @State private var confirmDeletion = false
    @State private var error: String?

    private let canDelete: Bool
    private let save: (AppGroup) -> Void
    private let delete: () -> Void

    init(group: AppGroup, canDelete: Bool, save: @escaping (AppGroup) -> Void, delete: @escaping () -> Void) {
        _group = State(initialValue: group)
        self.canDelete = canDelete
        self.save = save
        self.delete = delete
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("分组名称") {
                    TextField("输入名称", text: $group.name)
                }
                Section {
                    Button(action: openPicker) {
                        HStack {
                            Label("选择 App", systemImage: "plus.circle.fill")
                            Spacer()
                            Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
                        }
                    }
                    .disabled(requesting)
                } footer: {
                    Text("在系统列表中展开类别，逐个勾选要隐藏的 App。")
                }
                Section("已选 App · \(group.selection.applicationTokens.count)") {
                    if group.selection.applicationTokens.isEmpty {
                        Text("还没有选择 App").foregroundStyle(.secondary)
                    }
                    ForEach(Array(group.selection.applicationTokens), id: \.self) { token in
                        Label(token)
                            .labelStyle(.titleAndIcon)
                    }
                }
                if let error {
                    Text(error).foregroundStyle(.red)
                }
                if canDelete {
                    Button("删除分组", role: .destructive) {
                        confirmDeletion = true
                    }
                }
            }
            .navigationTitle(canDelete ? "编辑分组" : "新建分组")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") {
                        group.name = group.name.trimmingCharacters(in: .whitespacesAndNewlines)
                        save(group)
                        dismiss()
                    }
                    .disabled(group.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || requesting)
                }
            }
            .familyActivityPicker(isPresented: $pickerOpen, selection: $group.selection)
            .confirmationDialog("删除这个分组？", isPresented: $confirmDeletion, titleVisibility: .visible) {
                Button("删除分组", role: .destructive) {
                    delete()
                    dismiss()
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("其他开启隐藏的分组仍会保留各自的限制。")
            }
        }
    }

    private func openPicker() {
        requesting = true
        Task { @MainActor in
            defer { requesting = false }
            do {
                if authorization.authorizationStatus != .approved {
                    try await authorization.requestAuthorization(for: .individual)
                    group.selection = FamilyActivitySelection()
                    group.isHidden = false
                }
                guard authorization.authorizationStatus == .approved else {
                    error = "请允许屏幕使用时间权限。"
                    return
                }
                error = nil
                pickerOpen = true
            } catch {
                self.error = "无法获得屏幕使用时间授权：\(error.localizedDescription)"
            }
        }
    }
}

private struct Calculator {
    enum Operation: String {
        case add = "+", subtract = "−", multiply = "×", divide = "÷"

        func apply(_ lhs: Decimal, _ rhs: Decimal) -> Decimal {
            switch self {
            case .add: return lhs + rhs
            case .subtract: return lhs - rhs
            case .multiply: return lhs * rhs
            case .divide: return rhs == 0 ? .nan : lhs / rhs
            }
        }
    }

    private(set) var display = "0"
    private(set) var pending: Operation?
    private var accumulator: Decimal = 0
    private var startsNewEntry = false
    private var lastCalculation: (operation: Operation, operand: Decimal)?
    private static let locale = Locale(identifier: "en_US_POSIX")

    private var current: Decimal {
        Decimal(string: display, locale: Self.locale) ?? .nan
    }

    mutating func press(_ key: String) {
        if key == "AC" {
            self = Calculator()
        } else if let operation = Operation(rawValue: key) {
            select(operation)
        } else if key == "=" {
            equals()
        } else if ["±", "%", "⌫"].contains(key) {
            edit(key)
        } else {
            enter(key)
        }
    }

    private mutating func enter(_ key: String) {
        if display == "错误" { self = Calculator() }
        if startsNewEntry {
            display = "0"
            startsNewEntry = false
        }
        lastCalculation = nil
        if key == "." {
            if !display.contains(".") { display += "." }
        } else if display == "0" || display == "-0" {
            display = display.hasPrefix("-") ? "-" + key : key
        } else if display.filter(\.isNumber).count < 14 {
            display += key
        }
    }

    private mutating func edit(_ key: String) {
        guard display != "错误" else { return }
        switch key {
        case "±":
            if startsNewEntry && pending != nil {
                display = "-0"
            } else if display.hasPrefix("-") {
                display.removeFirst()
            } else {
                display = "-" + display
            }
        case "%":
            var value = current / 100
            if let pending, !startsNewEntry, pending == .add || pending == .subtract {
                value *= accumulator
            }
            show(value)
        case "⌫":
            guard !startsNewEntry else { return }
            display.removeLast()
            if display.isEmpty || display == "-" { display = "0" }
        default:
            return
        }
        startsNewEntry = false
        lastCalculation = nil
    }

    private mutating func select(_ operation: Operation) {
        guard display != "错误" else { return }
        if let pending, !startsNewEntry {
            show(pending.apply(accumulator, current))
        }
        guard display != "错误" else { return }
        accumulator = current
        pending = operation
        startsNewEntry = true
        lastCalculation = nil
    }

    private mutating func equals() {
        guard display != "错误" else { return }
        if let pending {
            let operand = startsNewEntry ? accumulator : current
            show(pending.apply(accumulator, operand))
            lastCalculation = (pending, operand)
            self.pending = nil
        } else if let lastCalculation {
            show(lastCalculation.operation.apply(current, lastCalculation.operand))
        }
        startsNewEntry = true
    }

    private mutating func show(_ value: Decimal) {
        if value.isNaN {
            self = Calculator()
            display = "错误"
        } else {
            display = NSDecimalNumber(decimal: value).stringValue
        }
    }
}

private struct CalculatorView: View {
    @Binding var calculator: Calculator
    let openManagement: () -> Void

    private let keys = [
        "AC", "⌫", "%", "÷",
        "7", "8", "9", "×",
        "4", "5", "6", "−",
        "1", "2", "3", "+",
        "±", "0", ".", "="
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .trailing, spacing: 18) {
                HStack {
                    Text("计算机").font(.title2.weight(.semibold))
                    Spacer()
                    Button(action: openManagement) {
                        Label("应用管理", systemImage: "lock")
                            .font(.subheadline.weight(.medium))
                            .padding(.horizontal, 12)
                            .frame(minHeight: 44)
                            .background(.white.opacity(0.08), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                Text(calculator.display)
                    .font(.system(size: 52, weight: .light, design: .monospaced))
                    .lineLimit(1)
                    .minimumScaleFactor(0.35)
                    .frame(maxWidth: .infinity, minHeight: 108, alignment: .bottomTrailing)
                    .padding(20)
                    .background(Color(red: 0.12, green: 0.15, blue: 0.19), in: RoundedRectangle(cornerRadius: 22))
                    .accessibilityLabel("结果")
                    .accessibilityValue(calculator.display)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) {
                    ForEach(keys, id: \.self) { key in
                        let action = Calculator.Operation(rawValue: key) != nil || key == "="
                        let selected = calculator.pending?.rawValue == key
                        Button {
                            calculator.press(key)
                        } label: {
                            Text(key)
                                .font(.system(.title2, design: .rounded, weight: .medium))
                                .frame(maxWidth: .infinity, minHeight: 55)
                                .foregroundStyle(action ? Color.black : .white)
                                .background(
                                    action ? (selected ? Color.yellow : .orange) : .white.opacity(0.12),
                                    in: RoundedRectangle(cornerRadius: 16)
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(key == "⌫" ? "退格" : key == "AC" ? "清空" : key)
                    }
                }
            }
            .padding(20)
            .frame(maxWidth: 500)
            .frame(maxWidth: .infinity)
        }
        .background(Color(red: 0.07, green: 0.08, blue: 0.10).ignoresSafeArea())
    }
}
