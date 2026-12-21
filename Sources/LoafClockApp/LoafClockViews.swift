import LoafClockCore
import SwiftUI
#if canImport(PhotosUI)
import PhotosUI
#endif
#if canImport(StoreKit)
import StoreKit
#endif
#if canImport(UIKit)
import UIKit
#endif

private enum ActiveSheet: String, Identifiable {
    case settings
    case paywall
    var id: String { rawValue }
}

public struct LoafClockRootView: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var store = BakeStore()
    @State private var selectedTab = 0
    @State private var activeSheet: ActiveSheet?
    @State private var pendingReplayRequest: (recipe: RecipePreset, loafCount: Int, tempC: Double)?

    public init() {}

    public var body: some View {
        TabView(selection: $selectedTab) {
            PlannerView(store: store, onOpenSettings: { activeSheet = .settings }) {
                selectedTab = 1
            }
            .tabItem { Label("Plan", systemImage: "calendar.badge.clock") }
            .tag(0)

            BakeTimelineView(store: store)
                .tabItem { Label("Timeline", systemImage: "timer") }
                .tag(1)

            StarterView(store: store)
                .tabItem { Label("Starter", systemImage: "bubbles.and.sparkles") }
                .tag(2)

            JournalView(store: store) { preset, loafCount, temp in
                let earliest = FermentationEngine.earliestReadyTime(for: preset, ambientTempCelsius: temp)
                let result = store.startBake(
                    recipe: preset,
                    loafCount: loafCount,
                    ambientTempCelsius: temp,
                    targetBakeReady: earliest,
                    allowReplaceActive: false,
                    clampToEarliestIfNeeded: true
                )
                switch result {
                case .started:
                    selectedTab = 1
                case .requiresUpgrade:
                    activeSheet = .paywall
                case .requiresReplacementConfirmation:
                    pendingReplayRequest = (preset, loafCount, temp)
                case .invalidSchedule:
                    break
                }
            }
            .tabItem { Label("Crumb Log", systemImage: "book.closed") }
            .tag(3)
        }
        .tint(.orange)
        .onChange(of: store.showPaywall) { _, shouldShow in
            if shouldShow {
                store.showPaywall = false
                activeSheet = .paywall
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                store.reconcileOnForeground()
            }
        }
        .sheet(item: $activeSheet) { sheet in
            switch sheet {
            case .paywall:
                PaywallView(store: store)
                    .tint(.orange)
            case .settings:
                SettingsView(store: store, onUpgradeTap: {
                    activeSheet = .paywall
                })
                .tint(.orange)
            }
        }
        .alert("Replace Active Bake?", isPresented: Binding(
            get: { pendingReplayRequest != nil },
            set: { if !$0 { pendingReplayRequest = nil } }
        )) {
            Button("Cancel", role: .cancel) { pendingReplayRequest = nil }
            Button("Replace Bake", role: .destructive) {
                guard let req = pendingReplayRequest else { return }
                pendingReplayRequest = nil
                let earliest = FermentationEngine.earliestReadyTime(for: req.recipe, ambientTempCelsius: req.tempC)
                let res = store.startBake(
                    recipe: req.recipe,
                    loafCount: req.loafCount,
                    ambientTempCelsius: req.tempC,
                    targetBakeReady: earliest,
                    allowReplaceActive: true,
                    clampToEarliestIfNeeded: true
                )
                if res == .started {
                    selectedTab = 1
                } else if res == .requiresUpgrade {
                    activeSheet = .paywall
                }
            }
        } message: {
            Text("Starting this bake will replace your current unfinished timeline and scheduled reminders.")
        }
        #if DEBUG
        .onAppear {
            let args = ProcessInfo.processInfo.arguments
            if args.contains("-qaDemoData") {
                store.loadInMemoryDemoStateForQA()
            }
            if let idx = args.firstIndex(of: "-qaTab"), idx + 1 < args.count, let tab = Int(args[idx + 1]) {
                selectedTab = tab
            }
            if args.contains("-qaPaywall") {
                activeSheet = .paywall
            }
        }
        #endif
    }
}

public struct PlannerView: View {
    @Bindable var store: BakeStore
    let onOpenSettings: () -> Void
    let onBakeStarted: () -> Void

    @State private var selectedPresetIndex: Int = 0
    @State private var flourGrams: Double = 500
    @State private var hydrationPercent: Double = 72
    @State private var coldProofHours: Double = 12
    @State private var ambientTempC: Double = 22.0
    @State private var loafCount: Int = 1
    @State private var targetReady: Date = FermentationEngine.earliestReadyTime(
        for: RecipePreset.defaults[0],
        ambientTempCelsius: 22.0
    ).addingTimeInterval(30 * 60)
    @State private var showReplaceAlert = false

    private var activeRecipe: RecipePreset {
        let base = RecipePreset.defaults[selectedPresetIndex]
        return RecipePreset(
            name: base.name,
            style: base.style,
            flourGrams: flourGrams,
            hydrationPercent: hydrationPercent,
            starterPercent: base.starterPercent,
            saltPercent: base.saltPercent,
            coldProofHours: coldProofHours
        )
    }

    private var earliestReady: Date {
        FermentationEngine.earliestReadyTime(for: activeRecipe, ambientTempCelsius: ambientTempC)
    }

    public var body: some View {
        NavigationStack {
            Form {
                if let warning = store.persistenceWarning {
                    Section {
                        Label(warning, systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }

                Section {
                    Picker("Style", selection: $selectedPresetIndex) {
                        ForEach(RecipePreset.defaults.indices, id: \.self) { i in
                            Text(RecipePreset.defaults[i].name).tag(i)
                        }
                    }
                    .onChange(of: selectedPresetIndex) { _, newIdx in
                        let p = RecipePreset.defaults[newIdx]
                        flourGrams = p.flourGrams
                        hydrationPercent = p.hydrationPercent
                        coldProofHours = p.coldProofHours
                        bumpTargetReadyIfNeeded()
                    }

                    Stepper("Loaves: \(loafCount)", value: $loafCount, in: 1...4)

                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("Hydration")
                            Spacer()
                            Text("\(Int(hydrationPercent))%")
                                .monospacedDigit()
                                .fontWeight(.semibold)
                                .foregroundStyle(.orange)
                        }
                        Slider(value: $hydrationPercent, in: 60...100, step: 1)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("Cold Proof")
                            Spacer()
                            Text("\(Int(coldProofHours)) h")
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                        Slider(value: $coldProofHours, in: 4...24, step: 1)
                            .onChange(of: coldProofHours) { _, _ in bumpTargetReadyIfNeeded() }
                    }

                    Picker("Units", selection: Binding(
                        get: { store.unitSystem },
                        set: { store.setUnitSystem($0) }
                    )) {
                        ForEach(UnitSystem.allCases, id: \.self) { u in
                            Text(u.rawValue).tag(u)
                        }
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Text("Recipe & Flour Style")
                } footer: {
                    if activeRecipe.style == .glutenFree {
                        Text("Use a dedicated gluten-free starter and certified gluten-free flour blend to avoid cross-contact.")
                    } else if store.unitSystem == .usCups {
                        Text("US cups are approximate volume conversions. Switch to grams (g) for highest consistency.")
                    }
                }

                Section("Kitchen Temp & Target Ready Time") {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("Room Temp")
                            Spacer()
                            Text(FermentationEngine.formatTemperature(ambientTempC, in: store.tempUnit))
                                .monospacedDigit()
                                .fontWeight(.semibold)
                                .foregroundStyle(.orange)
                        }
                        Slider(value: $ambientTempC, in: 16...30, step: 0.5)
                            .onChange(of: ambientTempC) { _, _ in bumpTargetReadyIfNeeded() }
                    }
                    Picker("Temp Unit", selection: Binding(
                        get: { store.tempUnit },
                        set: { store.setTempUnit($0) }
                    )) {
                        ForEach(TemperatureUnit.allCases, id: \.self) { u in
                            Text(u.rawValue).tag(u)
                        }
                    }
                    .pickerStyle(.segmented)

                    DatePicker("Bread Ready By", selection: $targetReady, in: earliestReady...)

                    let bulkMins = FermentationEngine.estimatedBulkMinutes(
                        ambientTempCelsius: ambientTempC,
                        style: activeRecipe.style,
                        starterPercent: activeRecipe.starterPercent
                    )
                    LabeledContent("Estimated Bulk Ferment", value: "\(bulkMins / 60)h \(bulkMins % 60)m")
                    LabeledContent("Earliest Ready (Start Now)", value: formattedShortDateTime(earliestReady))
                }

                Section("Scaled Ingredients") {
                    ForEach(BakerMath.ingredients(for: activeRecipe, loafCount: loafCount)) { item in
                        HStack {
                            Text(item.name)
                            Spacer()
                            Text(item.formatted(in: store.unitSystem))
                                .fontWeight(.semibold)
                                .monospacedDigit()
                        }
                    }
                }

                Section {
                    Button {
                        attemptStartBake(allowReplace: false)
                    } label: {
                        Text("Build Live Timeline")
                            .frame(maxWidth: .infinity)
                            .font(.headline)
                    }
                    .buttonStyle(.borderedProminent)
                } footer: {
                    if store.effectiveTier == .free {
                        let remaining = EntitlementPolicy.remainingFreeBakes(tier: store.effectiveTier, usedBakesCount: store.usedFreeBakesCount)
                        Text("Free bakes remaining: \(remaining)/\(EntitlementPolicy.freeBakeLimit) · Starter Coach & JSON Export stay free forever.")
                    }
                }
            }
            .navigationTitle("LoafClock")
            .toolbar {
                #if os(iOS)
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: onOpenSettings) {
                        Image(systemName: "gearshape")
                    }
                }
                #else
                ToolbarItem(placement: .automatic) {
                    Button(action: onOpenSettings) {
                        Image(systemName: "gearshape")
                    }
                }
                #endif
            }
            .alert("Replace Active Bake?", isPresented: $showReplaceAlert) {
                Button("Cancel", role: .cancel) {}
                Button("Replace Bake", role: .destructive) {
                    attemptStartBake(allowReplace: true)
                }
            } message: {
                Text("You already have an active sourdough timeline. Replacing it will cancel its pending reminders.")
            }
        }
    }

    private func bumpTargetReadyIfNeeded() {
        let minReady = earliestReady
        if targetReady < minReady {
            targetReady = minReady
        }
    }

    private func attemptStartBake(allowReplace: Bool) {
        let result = store.startBake(
            recipe: activeRecipe,
            loafCount: loafCount,
            ambientTempCelsius: ambientTempC,
            targetBakeReady: targetReady,
            allowReplaceActive: allowReplace,
            clampToEarliestIfNeeded: true
        )
        switch result {
        case .started:
            onBakeStarted()
        case .requiresReplacementConfirmation:
            showReplaceAlert = true
        case .requiresUpgrade, .invalidSchedule:
            break
        }
    }
}

public struct BakeTimelineView: View {
    @Bindable var store: BakeStore
    @State private var showCrumbSheet = false
    @State private var rating = 4
    @State private var crumbTag = "Balanced"
    @State private var notes = ""
    @State private var isLoadingPhoto = false
    @State private var isSavingJournal = false
    @State private var showCancelConfirm = false
    #if canImport(PhotosUI)
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var selectedPhotoData: Data?
    #endif

    public var body: some View {
        NavigationStack {
            Group {
                if let session = store.activeSession {
                    List {
                        if !store.notificationsAuthorized {
                            Section {
                                if store.notificationsDenied {
                                    #if canImport(UIKit) && os(iOS)
                                    Button {
                                        if let url = URL(string: UIApplication.openSettingsURLString) {
                                            UIApplication.shared.open(url)
                                        }
                                    } label: {
                                        Label("Notifications Off — Open iOS Settings for Fold & Oven Alerts", systemImage: "bell.slash.fill")
                                            .font(.subheadline.weight(.medium))
                                    }
                                    #endif
                                } else {
                                    Button {
                                        store.requestNotificationPermission()
                                    } label: {
                                        Label("Enable Alerts for Fold & Bake-Ready Reminders", systemImage: "bell.badge")
                                            .font(.subheadline.weight(.medium))
                                    }
                                }
                            }
                        }

                        if let current = session.currentStep {
                            Section {
                                TimelineView(.periodic(from: .now, by: 1.0)) { context in
                                    let now = context.date
                                    let status = current.status(at: now)
                                    VStack(alignment: .leading, spacing: 12) {
                                        Text(current.title)
                                            .font(.title3.bold())
                                        Text(current.detail)
                                            .font(.subheadline)
                                            .foregroundStyle(.secondary)

                                        HStack(alignment: .firstTextBaseline) {
                                            switch status {
                                            case .scheduled:
                                                let secs = max(0, Int(current.scheduledStart.timeIntervalSince(now)))
                                                VStack(alignment: .leading, spacing: 2) {
                                                    Text("STARTS IN")
                                                        .font(.caption2.bold())
                                                        .foregroundStyle(.secondary)
                                                    Text(formatCountdown(secs))
                                                        .font(.system(size: 32, weight: .bold, design: .rounded))
                                                        .monospacedDigit()
                                                        .foregroundStyle(.secondary)
                                                }
                                            case .active:
                                                let secs = max(0, Int(current.scheduledEnd.timeIntervalSince(now)))
                                                Text(formatCountdown(secs))
                                                    .font(.system(size: 34, weight: .bold, design: .rounded))
                                                    .monospacedDigit()
                                                    .foregroundStyle(.orange)
                                            case .overdue:
                                                let secs = max(0, Int(now.timeIntervalSince(current.scheduledEnd)))
                                                VStack(alignment: .leading, spacing: 2) {
                                                    Text("OVERDUE BY")
                                                        .font(.caption2.bold())
                                                        .foregroundStyle(.red)
                                                    Text("+\(formatCountdown(secs))")
                                                        .font(.system(size: 30, weight: .bold, design: .rounded))
                                                        .monospacedDigit()
                                                        .foregroundStyle(.red)
                                                }
                                            case .completed:
                                                Text("Done")
                                                    .font(.title2.bold())
                                                    .foregroundStyle(.green)
                                            }

                                            Spacer()
                                            VStack(alignment: .trailing, spacing: 2) {
                                                Text(status == .scheduled
                                                     ? "Starts \(formattedShortDateTime(current.scheduledStart))"
                                                     : "Ends \(formattedShortDateTime(current.scheduledEnd))")
                                                    .font(.caption)
                                                    .foregroundStyle(.secondary)
                                                if session.totalShiftMinutes != 0 {
                                                    let sign = session.totalShiftMinutes > 0 ? "+" : ""
                                                    Text("Shifted \(sign)\(session.totalShiftMinutes)m")
                                                        .font(.caption.weight(.semibold))
                                                        .foregroundStyle(.orange)
                                                }
                                            }
                                        }

                                        HStack(spacing: 12) {
                                            Button {
                                                store.shiftActiveBake(byMinutes: 15)
                                            } label: {
                                                Text("+15m Later")
                                                    .font(.headline)
                                                    .frame(maxWidth: .infinity)
                                                    .padding(.vertical, 10)
                                            }
                                            .buttonStyle(.bordered)

                                            Button {
                                                store.completeCurrentStep(expectedStepID: current.id)
                                            } label: {
                                                Text("Done Now")
                                                    .font(.headline)
                                                    .frame(maxWidth: .infinity)
                                                    .padding(.vertical, 10)
                                            }
                                            .buttonStyle(.borderedProminent)
                                        }
                                    }
                                    .padding(.vertical, 6)
                                }
                            } header: {
                                Text(store.liveActivitiesEnabled ? "Current Step · Synced to Dynamic Island" : "Current Step")
                            } footer: {
                                if current.durationMinutes > 480 {
                                    Text("iOS limits Live Activities to ~8 hours. Local notifications will still wake you when \(current.title) finishes.")
                                }
                            }
                        } else {
                            Section("Bake Complete") {
                                if store.hasLoggedJournal(for: session.id) {
                                    Label("Saved to Crumb Log", systemImage: "checkmark.circle.fill")
                                        .foregroundStyle(.green)
                                } else {
                                    Button("Log Crumb Photo & Notes") {
                                        showCrumbSheet = true
                                    }
                                    .buttonStyle(.borderedProminent)
                                }
                            }
                        }

                        Section {
                            ForEach(session.steps) { step in
                                HStack {
                                    Image(systemName: step.isCompleted ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(step.isCompleted ? .green : .secondary)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(step.title)
                                            .font(.subheadline.weight(.semibold))
                                            .strikethrough(step.isCompleted)
                                        Text("\(step.durationMinutes) min")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Text(formattedShortDateTime(step.scheduledStart))
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                            }
                        } header: {
                            Text("Full Dynamic Timeline · Ready \(formattedShortDateTime(session.estimatedReadyTime))")
                        }

                        Section {
                            Button("Cancel Active Bake", role: .destructive) {
                                showCancelConfirm = true
                            }
                        }
                    }
                } else {
                    ContentUnavailableView(
                        "No Active Bake",
                        systemImage: "timer",
                        description: Text("Set your kitchen temp & target bread time in Plan to build a live timeline.")
                    )
                }
            }
            .navigationTitle("Timeline")
            .alert("Cancel Active Bake?", isPresented: $showCancelConfirm) {
                Button("Keep Baking", role: .cancel) {}
                Button("Cancel Bake", role: .destructive) {
                    store.cancelActiveBake()
                }
            } message: {
                Text("This clears your current timeline and scheduled reminders.")
            }
            .sheet(isPresented: $showCrumbSheet) {
                NavigationStack {
                    Form {
                        Stepper("Crumb Rating: \(rating) / 5", value: $rating, in: 1...5)
                        Picker("Crumb Structure", selection: $crumbTag) {
                            ForEach(["Open & Airy", "Balanced", "Under-proofed", "Over-proofed", "Dense"], id: \.self) { t in
                                Text(t).tag(t)
                            }
                        }
                        #if canImport(PhotosUI)
                        PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                            if isLoadingPhoto {
                                Label("Loading Photo...", systemImage: "hourglass")
                            } else {
                                Label(selectedPhotoData == nil ? "Attach Crumb Photo (Optional)" : "Photo Attached ✓", systemImage: "photo")
                            }
                        }
                        .task(id: selectedPhotoItem) {
                            guard let item = selectedPhotoItem else {
                                selectedPhotoData = nil
                                isLoadingPhoto = false
                                return
                            }
                            isLoadingPhoto = true
                            defer { isLoadingPhoto = false }
                            let loaded = try? await item.loadTransferable(type: Data.self)
                            if !Task.isCancelled {
                                selectedPhotoData = loaded
                            }
                        }
                        #endif
                        TextField("Notes (oven spring, crust, tweaks)", text: $notes, axis: .vertical)
                    }
                    .navigationTitle("Log This Loaf")
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancel") { showCrumbSheet = false }
                        }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Save") {
                                Task {
                                    isSavingJournal = true
                                    defer { isSavingJournal = false }
                                    #if canImport(PhotosUI)
                                    let ok = await store.saveCrumbJournal(rating: rating, crumbTag: crumbTag, notes: notes, photoData: selectedPhotoData)
                                    if ok {
                                        selectedPhotoData = nil
                                        selectedPhotoItem = nil
                                        notes = ""
                                        showCrumbSheet = false
                                    }
                                    #else
                                    let ok = await store.saveCrumbJournal(rating: rating, crumbTag: crumbTag, notes: notes)
                                    if ok {
                                        notes = ""
                                        showCrumbSheet = false
                                    }
                                    #endif
                                }
                            }
                            .disabled(isLoadingPhoto || isSavingJournal)
                        }
                    }
                }
                .tint(.orange)
            }
        }
    }

    private func formatCountdown(_ seconds: Int) -> String {
        let h = seconds / 3600
        let m = (seconds % 3600) / 60
        let s = seconds % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        return String(format: "%02d:%02d", m, s)
    }
}

public struct StarterView: View {
    @Bindable var store: BakeStore
    @State private var currentDay = 1
    @State private var riseMultiplier = 1.5
    @State private var smellTag = "Mild / Yogurt"
    @State private var note = ""
    @State private var isLoadingPhoto = false
    @State private var isSavingLog = false
    #if canImport(PhotosUI)
    @State private var starterPhotoItem: PhotosPickerItem?
    @State private var starterPhotoData: Data?
    #endif

    public var body: some View {
        NavigationStack {
            List {
                Section("14-Day Starter Coach (Free Forever)") {
                    Stepper("Day \(currentDay) of 14", value: $currentDay, in: 1...14)
                    let guide = StarterGuide.stage(forDay: currentDay)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("\(guide.dayRange): \(guide.title)")
                            .font(.headline)
                        Text("Feed Ratio: \(guide.ratio)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.orange)
                        Text("Look for: \(guide.expectedLook)")
                            .font(.subheadline)
                        Text("Tip: \(guide.tip)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }

                if store.starterLogs.count >= 2 {
                    let ordered = store.starterLogs.sorted { $0.date > $1.date }
                    Section("Previous vs Latest Rise") {
                        HStack(spacing: 16) {
                            starterCompareCard(title: "Previous", log: ordered[1])
                            starterCompareCard(title: "Latest", log: ordered[0])
                        }
                    }
                }

                Section("Log Today's Rise (No Fake AI)") {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("Rise Height")
                            Spacer()
                            Text(String(format: "%.1fx", riseMultiplier))
                                .monospacedDigit()
                                .fontWeight(.semibold)
                                .foregroundStyle(.orange)
                        }
                        Slider(value: $riseMultiplier, in: 1.0...3.0, step: 0.1)
                    }
                    Picker("Smell", selection: $smellTag) {
                        ForEach(["Mild / Floury", "Mild / Yogurt", "Tangy / Fruity", "Sharp / Acetone", "Off / Moldy"], id: \.self) { s in
                            Text(s).tag(s)
                        }
                    }
                    #if canImport(PhotosUI)
                    PhotosPicker(selection: $starterPhotoItem, matching: .images) {
                        if isLoadingPhoto {
                            Label("Loading Jar Photo...", systemImage: "hourglass")
                        } else {
                            Label(starterPhotoData == nil ? "Attach Jar Photo (Optional)" : "Jar Photo Ready ✓", systemImage: "photo")
                        }
                    }
                    .task(id: starterPhotoItem) {
                        guard let item = starterPhotoItem else {
                            starterPhotoData = nil
                            isLoadingPhoto = false
                            return
                        }
                        isLoadingPhoto = true
                        defer { isLoadingPhoto = false }
                        let loaded = try? await item.loadTransferable(type: Data.self)
                        if !Task.isCancelled {
                            starterPhotoData = loaded
                        }
                    }
                    #endif
                    TextField("Notes (optional)", text: $note)
                    Button(isSavingLog ? "Saving..." : "Save Feed Log") {
                        Task {
                            isSavingLog = true
                            defer { isSavingLog = false }
                            #if canImport(PhotosUI)
                            let ok = await store.logStarterDay(day: currentDay, riseMultiplier: riseMultiplier, smellTag: smellTag, note: note, photoData: starterPhotoData)
                            if ok {
                                starterPhotoData = nil
                                starterPhotoItem = nil
                                note = ""
                            }
                            #else
                            let ok = await store.logStarterDay(day: currentDay, riseMultiplier: riseMultiplier, smellTag: smellTag, note: note)
                            if ok { note = "" }
                            #endif
                        }
                    }
                    .disabled(isLoadingPhoto || isSavingLog)
                }

                Section("Quick Troubleshoot Cards") {
                    ForEach(StarterGuide.troubleshootCards) { card in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(card.symptom).font(.subheadline.bold())
                            Text(card.diagnosis).font(.caption).foregroundStyle(.orange)
                            Text(card.action).font(.caption).foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
            .navigationTitle("Starter")
        }
    }

    @ViewBuilder
    private func starterCompareCard(title: String, log: StarterDayLog) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(title) · Day \(log.dayNumber)").font(.caption.bold()).foregroundStyle(.secondary)
            Text(String(format: "%.1fx rise", log.riseMultiplier)).font(.headline).foregroundStyle(.orange)
            Text(log.smellTag).font(.caption2).foregroundStyle(.secondary)
            #if canImport(UIKit) && canImport(ImageIO)
            if let ui = PhotoStorage.loadThumbnail(for: log.photoFilename, maxPixelSize: 320) {
                Image(uiImage: ui)
                    .resizable()
                    .scaledToFill()
                    .frame(height: 76)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            #endif
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10))
    }
}

public struct JournalView: View {
    @Bindable var store: BakeStore
    let onBakeAgain: (RecipePreset, Int, Double) -> Void

    public var body: some View {
        NavigationStack {
            Group {
                if store.journalEntries.isEmpty {
                    ContentUnavailableView(
                        "No Loaves Logged Yet",
                        systemImage: "book.closed",
                        description: Text("Finish a bake to save room temp, hydration, and crumb photo for 1-tap replay.")
                    )
                } else {
                    List(store.journalEntries) { entry in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 12) {
                                #if canImport(UIKit) && canImport(ImageIO)
                                if let ui = PhotoStorage.loadThumbnail(for: entry.photoFilename, maxPixelSize: 160) {
                                    Image(uiImage: ui)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: 64, height: 64)
                                        .clipShape(RoundedRectangle(cornerRadius: 10))
                                }
                                #endif
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(entry.recipe.name).font(.headline)
                                        Spacer()
                                        Text("\(entry.crumbRating)★ · \(entry.crumbTag)")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(.orange)
                                    }
                                    let tempStr = FermentationEngine.formatTemperature(entry.ambientTempCelsius, in: store.tempUnit)
                                    let bulkPrefix = entry.isBulkEstimated ? "Est. Bulk" : "Bulk"
                                    Text("\(entry.loafCount)x · \(tempStr) · \(Int(entry.recipe.hydrationPercent))% hydr. · \(bulkPrefix) \(entry.actualBulkMinutes / 60)h \(entry.actualBulkMinutes % 60)m")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            if !entry.notes.isEmpty {
                                Text(entry.notes).font(.subheadline)
                            }
                            Button("Bake Again") {
                                onBakeAgain(entry.recipe, entry.loafCount, entry.ambientTempCelsius)
                            }
                            .buttonStyle(.bordered)
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
            .navigationTitle("Crumb Log")
        }
    }
}

public struct SettingsView: View {
    @Bindable var store: BakeStore
    let onUpgradeTap: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var showManageSubscriptions = false
    @State private var showResetConfirm = false

    public var body: some View {
        NavigationStack {
            List {
                if store.isWriteBlockedByCorruptLoad {
                    Section("Data Recovery Needed") {
                        Text(store.persistenceWarning ?? "Previous data file could not be read.")
                            .font(.caption)
                            .foregroundStyle(.orange)
                        Button("Start Fresh (Keep Corrupt Backup)", role: .destructive) {
                            showResetConfirm = true
                        }
                    }
                }

                Section("Subscription") {
                    LabeledContent("Current Plan", value: planDisplayName)
                    if store.effectiveTier == .free {
                        Button("Upgrade to LoafClock Pro") {
                            onUpgradeTap()
                        }
                    }
                    Button("Restore Purchases") {
                        Task { _ = await store.storeKit.restorePurchases() }
                    }
                    .disabled(store.storeKit.isTransactionInFlight)
                    #if canImport(StoreKit) && os(iOS)
                    Button("Manage Apple Subscription") {
                        showManageSubscriptions = true
                    }
                    #endif
                    if let msg = store.storeKit.statusMessage {
                        Text(msg).font(.caption).foregroundStyle(.secondary)
                    }
                }

                Section("Data Ownership (Free Forever)") {
                    if let json = store.exportAllJSON() {
                        ShareLink(item: json, subject: Text("LoafClock Backup Metadata (JSON)")) {
                            Label("Export Bake & Starter Logs (JSON)", systemImage: "square.and.arrow.up")
                        }
                    } else {
                        Text("Unable to serialize backup JSON right now.")
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                    Text("Stored on your device with no LoafClock cloud servers. JSON export covers recipes, timelines, and log text; photos stay in your device backup.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("Legal") {
                    Link("Privacy Policy", destination: EntitlementPolicy.privacyPolicyURL)
                    Link("Terms of Use (Apple EULA)", destination: EntitlementPolicy.standardEULAURL)
                }
            }
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .alert("Start Fresh?", isPresented: $showResetConfirm) {
                Button("Cancel", role: .cancel) {}
                Button("Reset & Resume Saving", role: .destructive) {
                    store.resetAfterCorruptBackup()
                }
            } message: {
                Text("Your corrupted file remains saved on disk as \(store.quarantinedBackupFilename ?? "backup").")
            }
            #if canImport(StoreKit) && os(iOS)
            .manageSubscriptionsSheet(isPresented: $showManageSubscriptions)
            #endif
        }
    }

    private var planDisplayName: String {
        switch store.effectiveTier {
        case .free: return "Free"
        case .proAnnual: return "Pro (Annual)"
        case .proLifetime: return "Pro (Lifetime)"
        }
    }
}

public struct PaywallView: View {
    @Bindable var store: BakeStore
    @Environment(\.dismiss) private var dismiss

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    Image(systemName: "flame.circle.fill")
                        .font(.system(size: 56))
                        .foregroundStyle(.orange)
                    Text("Unlock Unlimited Dynamic Bakes")
                        .font(.title2.bold())
                        .multilineTextAlignment(.center)

                    let remaining = EntitlementPolicy.remainingFreeBakes(tier: store.effectiveTier, usedBakesCount: store.usedFreeBakesCount)
                    Text(remaining == 0
                         ? "You've used your \(EntitlementPolicy.freeBakeLimit) free bakes. Starter Coach & JSON Export stay free forever."
                         : "You have \(remaining) of \(EntitlementPolicy.freeBakeLimit) free bakes left. Upgrade anytime for unlimited timelines.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)

                    if store.storeKit.isCatalogLoading && store.storeKit.annualDisplayPrice == nil && store.storeKit.lifetimeDisplayPrice == nil {
                        ProgressView("Loading App Store plans...")
                            .padding(.vertical, 24)
                    } else if store.storeKit.annualDisplayPrice == nil && store.storeKit.lifetimeDisplayPrice == nil {
                        VStack(spacing: 10) {
                            Text(store.storeKit.statusMessage ?? "App Store plans are temporarily unavailable.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                            Button("Retry Loading Plans") {
                                Task { await store.storeKit.loadProducts() }
                            }
                            .buttonStyle(.borderedProminent)
                        }
                        .padding()
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                    } else {
                        VStack(alignment: .leading, spacing: 8) {
                            if let annualPrice = store.storeKit.annualDisplayPrice {
                                if let trial = store.storeKit.freeTrialDurationText {
                                    Label("Today: Free (\(trial) intro trial)", systemImage: "checkmark.circle.fill")
                                    Label("After trial: \(annualPrice)/year — auto-renews unless canceled", systemImage: "calendar")
                                } else {
                                    Label("LoafClock Pro Annual: \(annualPrice)/year", systemImage: "calendar")
                                }
                            }
                            if let lifetimePrice = store.storeKit.lifetimeDisplayPrice {
                                Label("LoafClock Pro Lifetime: \(lifetimePrice) one-time purchase", systemImage: "lock.open.fill")
                            }
                        }
                        .font(.footnote)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))

                        if let annualPrice = store.storeKit.annualDisplayPrice {
                            Button {
                                Task {
                                    if await store.storeKit.purchaseAnnual() {
                                        dismiss()
                                    }
                                }
                            } label: {
                                let cta = store.storeKit.freeTrialDurationText.map { "Start \($0) Free Trial · \(annualPrice)/year" }
                                    ?? "Subscribe · \(annualPrice)/year"
                                Text(cta)
                                    .font(.headline)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 6)
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(store.storeKit.isTransactionInFlight)
                        }

                        if let lifetimePrice = store.storeKit.lifetimeDisplayPrice {
                            Button {
                                Task {
                                    if await store.storeKit.purchaseLifetime() {
                                        dismiss()
                                    }
                                }
                            } label: {
                                Text("Buy Lifetime Once · \(lifetimePrice)")
                                    .font(.subheadline.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                            .disabled(store.storeKit.isTransactionInFlight)
                        }
                    }

                    if store.storeKit.hasActiveAnnualSubscription {
                        Text("Note: Purchasing Lifetime does not automatically cancel an active Apple subscription. Manage or cancel it in Apple Settings.")
                            .font(.caption2)
                            .foregroundStyle(.orange)
                            .multilineTextAlignment(.center)
                    }

                    if let msg = store.storeKit.statusMessage,
                       (store.storeKit.annualDisplayPrice != nil || store.storeKit.lifetimeDisplayPrice != nil) {
                        Text(msg)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }

                    Button("Restore Purchases") {
                        Task {
                            if await store.storeKit.restorePurchases() {
                                dismiss()
                            }
                        }
                    }
                    .font(.footnote)
                    .disabled(store.storeKit.isTransactionInFlight)

                    Text("Payment is charged to your Apple Account at confirmation of purchase (or after any eligible free trial). Annual subscriptions automatically renew unless canceled at least 24 hours before the end of the current period in Apple Account Settings.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.top, 4)

                    HStack(spacing: 18) {
                        Link("Terms of Use (EULA)", destination: EntitlementPolicy.standardEULAURL)
                        Link("Privacy Policy", destination: EntitlementPolicy.privacyPolicyURL)
                    }
                    .font(.caption)
                    .padding(.bottom, 12)
                }
                .padding(24)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Not Now") { dismiss() }
                }
            }
            .task {
                await store.storeKit.reconcileOnForeground()
            }
        }
    }
}

private func formattedShortDateTime(_ date: Date) -> String {
    let cal = Calendar.current
    let timePart = date.formatted(date: .omitted, time: .shortened)
    if cal.isDateInToday(date) {
        return "Today \(timePart)"
    } else if cal.isDateInTomorrow(date) {
        return "Tomorrow \(timePart)"
    } else {
        let dayPart = date.formatted(.dateTime.month(.abbreviated).day())
        return "\(dayPart) \(timePart)"
    }
}
