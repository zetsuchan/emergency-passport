import SwiftData
import SwiftUI

private enum AppTab: Hashable {
    case passport
    case erMode
    case crisis
    case routine
}

private extension AppTab {
    var title: String {
        switch self {
        case .passport: "Passport"
        case .erMode: "ER Mode"
        case .crisis: "Crisis"
        case .routine: "Routine"
        }
    }

    var systemImage: String {
        switch self {
        case .passport: "person.text.rectangle"
        case .erMode: "cross.case"
        case .crisis: "waveform.path.ecg.rectangle"
        case .routine: "pills"
        }
    }
}

struct AppRootView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \PassportProfile.updatedAt, order: .reverse) private var profiles: [PassportProfile]
    @State private var selectedTab: AppTab = {
        if ProcessInfo.processInfo.arguments.contains("UITEST_OPEN_CRISIS_LOG") {
            return .crisis
        }
        if ProcessInfo.processInfo.arguments.contains("UITEST_OPEN_ROUTINE") {
            return .routine
        }
        return .passport
    }()
    @State private var isAIBriefPresented = ProcessInfo.processInfo.arguments.contains("UITEST_OPEN_AI_BRIEF")

    var body: some View {
        Group {
            if let profile = profiles.first {
                TabView(selection: $selectedTab) {
                    Tab("Passport", systemImage: AppTab.passport.systemImage, value: .passport) {
                        NavigationStack {
                            PassportHomeView(profile: profile) {
                                isAIBriefPresented = true
                            }
                        }
                    }

                    Tab("ER Mode", systemImage: AppTab.erMode.systemImage, value: .erMode) {
                        NavigationStack {
                            ERModeView(profile: profile)
                        }
                    }

                    Tab("Crisis", systemImage: AppTab.crisis.systemImage, value: .crisis) {
                        NavigationStack {
                            CrisisLogHomeView(profile: profile)
                        }
                    }

                    Tab("Routine", systemImage: AppTab.routine.systemImage, value: .routine) {
                        NavigationStack {
                            RoutineTrackerHomeView(profile: profile)
                        }
                    }
                }
                .tint(.teal)
                .tabBarMinimizeBehavior(.onScrollDown)
                .fullScreenCover(isPresented: $isAIBriefPresented) {
                    NavigationStack {
                        AICareBriefHomeView(profile: profile)
                            .toolbar {
                                ToolbarItem(placement: .topBarLeading) {
                                    Button("Done") {
                                        isAIBriefPresented = false
                                    }
                                }
                            }
                    }
                }
            } else {
                NavigationStack {
                    ZStack {
                        MedicalGlassBackground()

                        ProgressView("Preparing passport")
                            .task {
                                createInitialProfileIfNeeded()
                            }
                    }
                }
            }
        }
    }

    private func createInitialProfileIfNeeded() {
        guard profiles.isEmpty else { return }
        modelContext.insert(PassportProfile())
        try? modelContext.save()
    }
}

struct PassportHomeView: View {
    @Environment(\.passportShareService) private var shareService
    @Bindable var profile: PassportProfile
    let openAIBrief: () -> Void
    @State private var generatedShareLink: PassportShareLink?
    @State private var isCreatingShareLink = false
    @State private var shareError: String?
    @State private var feedbackTrigger = 0

    init(profile: PassportProfile, openAIBrief: @escaping () -> Void = {}) {
        self.profile = profile
        self.openAIBrief = openAIBrief
    }

    var body: some View {
        ZStack {
            MedicalGlassBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    homeHeader
                    emergencyAction
                    outputActions
                    profileSummary
                    disclaimer
                }
                .padding(.horizontal, 20)
                .padding(.top, 14)
                .padding(.bottom, 92)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle("Emergency Passport")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    openAIBrief()
                } label: {
                    Label("AI Brief", systemImage: "sparkles")
                }
                .accessibilityIdentifier("Open AI Brief")

                NavigationLink {
                    PassportQRCodeView(profile: profile)
                } label: {
                    Label("QR", systemImage: "qrcode")
                }

                NavigationLink {
                    PassportEditorView(profile: profile)
                } label: {
                    Label("Edit", systemImage: "pencil")
                }
                .accessibilityIdentifier("Edit Passport")
            }
        }
        .sheet(item: $generatedShareLink) { shareLink in
            ShareLinkResultView(shareLink: shareLink)
        }
        .alert("Share link unavailable", isPresented: Binding(
            get: { shareError != nil },
            set: { if !$0 { shareError = nil } }
        )) {
            Button("OK", role: .cancel) { shareError = nil }
        } message: {
            Text(shareError ?? "")
        }
        .sensoryFeedback(.selection, trigger: feedbackTrigger)
    }

    private var homeHeader: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Free emergency profile", systemImage: "checkmark.seal.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.teal)
                        .symbolRenderingMode(.hierarchical)

                    Text("Critical context")
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)

                    Text("Critical sickle cell context, ready before the ER asks.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 16)

                CompletionDial(value: profile.completionFraction, label: "\(Int(profile.completionFraction * 100))%")
                    .accessibilityLabel("Passport completion")
                    .accessibilityValue(profile.completionSummary)
            }

            GlassEffectContainer(spacing: 10) {
                ViewThatFits {
                    HStack(spacing: 10) {
                        metricChips
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        metricChips
                    }
                }
            }
        }
        .padding(22)
        .background {
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .fill(.ultraThinMaterial)
                .shadow(color: .teal.opacity(0.14), radius: 28, y: 16)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .stroke(.white.opacity(0.28), lineWidth: 1)
        }
        .glassEffect(.regular.tint(.teal.opacity(0.14)), in: .rect(cornerRadius: 34))
    }

    @ViewBuilder
    private var metricChips: some View {
        PassportMetricChip(title: "Genotype", value: profile.erSnapshot.genotype, systemImage: "drop.fill")
            .glassEffect(.regular.tint(.teal.opacity(0.12)), in: .capsule)
        PassportMetricChip(title: "Hemoglobin", value: profile.erSnapshot.baselineHemoglobin, systemImage: "waveform.path.ecg")
            .glassEffect(.regular.tint(.cyan.opacity(0.12)), in: .capsule)
        PassportMetricChip(title: "SpO2", value: profile.erSnapshot.baselineOxygenSaturation, systemImage: "lungs.fill")
            .glassEffect(.regular.tint(.mint.opacity(0.12)), in: .capsule)
    }

    private var emergencyAction: some View {
        NavigationLink {
            ERModeView(profile: profile)
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "cross.case.fill")
                    .font(.title2.weight(.bold))
                    .symbolRenderingMode(.hierarchical)
                    .frame(width: 48, height: 48)
                    .glassEffect(.regular.tint(.red.opacity(0.28)).interactive(), in: .circle)

                VStack(alignment: .leading, spacing: 4) {
                    Text("ER Mode")
                        .font(.title3.weight(.bold))
                    Text("Open the minimum critical data view.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Image(systemName: "chevron.forward")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 74)
            .contentShape(.rect)
            .glassEffect(.regular.tint(.red.opacity(0.16)).interactive(), in: .rect(cornerRadius: 28))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("Open ER Mode")
    }

    private var outputActions: some View {
        GlassEffectContainer(spacing: 14) {
            VStack(spacing: 14) {
                HStack(spacing: 14) {
                    NavigationLink {
                        PassportQRCodeView(profile: profile)
                    } label: {
                        GlassActionLabel(
                            title: "QR Code",
                            subtitle: "Scan in seconds",
                            systemImage: "qrcode",
                            tint: .teal
                        )
                    }
                    .buttonStyle(.plain)

                    Button {
                        Task { await createShareLink() }
                    } label: {
                        GlassActionLabel(
                            title: isCreatingShareLink ? "Creating" : "Share Link",
                            subtitle: "Mocked expiration",
                            systemImage: "link",
                            tint: .cyan
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(isCreatingShareLink)
                }

                HStack(spacing: 14) {
                    NavigationLink {
                        PassportPDFPreviewView(profile: profile)
                    } label: {
                        GlassActionLabel(
                            title: "PDF",
                            subtitle: "One page",
                            systemImage: "doc.richtext",
                            tint: .indigo
                        )
                    }
                    .buttonStyle(.plain)

                    NavigationLink {
                        PassportEditorView(profile: profile)
                    } label: {
                        GlassActionLabel(
                            title: "Edit",
                            subtitle: "Update profile",
                            systemImage: "person.text.rectangle",
                            tint: .mint
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .animation(.bouncy(duration: 0.45), value: isCreatingShareLink)
        .accessibilityElement(children: .contain)
    }

    private var profileSummary: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "Critical Data", systemImage: "staroflife.fill")
            CriticalDataRow(label: "Genotype", value: profile.erSnapshot.genotype)
            CriticalDataRow(label: "Baseline hemoglobin", value: profile.erSnapshot.baselineHemoglobin)
            CriticalDataRow(label: "Baseline oxygen saturation", value: profile.erSnapshot.baselineOxygenSaturation)
            CriticalDataRow(label: "Allergies", value: profile.erSnapshot.allergies)
            CriticalDataRow(label: "What usually works", value: profile.erSnapshot.usuallyWorks)
        }
        .padding(18)
        .background(.regularMaterial, in: .rect(cornerRadius: 26))
        .overlay {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(.white.opacity(0.18), lineWidth: 1)
        }
    }

    private var disclaimer: some View {
        Text("Free patient-managed record. Not medical advice, diagnosis, prescribing, or triage.")
            .font(.footnote)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 4)
    }

    private func createShareLink() async {
        feedbackTrigger += 1
        isCreatingShareLink = true
        defer { isCreatingShareLink = false }

        do {
            generatedShareLink = try await shareService.createShareLink(for: profile, expiresIn: 60 * 60 * 24)
            feedbackTrigger += 1
        } catch {
            shareError = "The mocked share service could not create a link. Try again after editing the passport."
        }
    }
}

struct PassportEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Bindable var profile: PassportProfile

    var body: some View {
        Form {
            Section("Clinical Basics") {
                Picker("Genotype", selection: $profile.genotype) {
                    ForEach(PassportGenotype.allCases) { genotype in
                        Text(genotype.rawValue).tag(genotype)
                    }
                }
                TextField("Baseline hemoglobin", text: $profile.baselineHemoglobin)
                    .keyboardType(.decimalPad)
                    .accessibilityIdentifier("Baseline hemoglobin")
                TextField("Baseline oxygen saturation, if known", text: $profile.baselineOxygenSaturation)
                    .keyboardType(.numberPad)
            }

            Section("Care Team") {
                TextField("Hematologist", text: $profile.hematologistName)
                TextField("Clinic", text: $profile.clinicName)
                TextField("Clinic phone", text: $profile.clinicPhone)
                    .keyboardType(.phonePad)
                TextField("Preferred hospital", text: $profile.preferredHospitalName)
                TextField("Hospital address", text: $profile.preferredHospitalAddress, axis: .vertical)
                TextField("Pharmacy", text: $profile.pharmacyName)
                TextField("Pharmacy phone", text: $profile.pharmacyPhone)
                    .keyboardType(.phonePad)
            }

            Section("Caregiver") {
                TextField("Caregiver name", text: $profile.caregiverName)
                    .accessibilityIdentifier("Caregiver name")
                TextField("Relationship", text: $profile.caregiverRelationship)
                TextField("Caregiver phone", text: $profile.caregiverPhone)
                    .keyboardType(.phonePad)
            }

            Section("Medical Details") {
                TextField("Current medications", text: $profile.currentMedications, axis: .vertical)
                    .lineLimit(3...6)
                TextField("Allergies", text: $profile.allergies, axis: .vertical)
                    .lineLimit(2...5)
                TextField("Transfusion history", text: $profile.transfusionHistory, axis: .vertical)
                    .lineLimit(2...5)
            }

            Section("History") {
                Toggle("Acute chest syndrome", isOn: $profile.hasAcuteChestSyndrome)
                Toggle("Stroke", isOn: $profile.hasStroke)
                Toggle("Priapism", isOn: $profile.hasPriapism)
                Toggle("Kidney disease", isOn: $profile.hasKidneyDisease)
                Toggle("Splenic issues", isOn: $profile.hasSplenicIssues)
            }

            Section("Documents") {
                TextField("Pain plan upload", text: $profile.painPlanDocumentName)
                TextField("Insurance card", text: $profile.insuranceCardName)
            }

            Section("Personal Care Pattern") {
                TextField("What usually works for me", text: $profile.usuallyWorks, axis: .vertical)
                    .lineLimit(3...8)
                    .accessibilityIdentifier("What usually works for me")
                TextField("What has not worked / adverse reactions", text: $profile.adverseReactions, axis: .vertical)
                    .lineLimit(3...8)
            }
        }
        .navigationTitle("Edit Passport")
        .navigationBarTitleDisplayMode(.inline)
        .scrollContentBackground(.hidden)
        .background {
            MedicalGlassBackground()
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Done", systemImage: "checkmark") {
                    profile.markUpdated()
                    try? modelContext.save()
                    dismiss()
                }
                .buttonStyle(.glassProminent)
            }
        }
        .tint(.teal)
    }
}

struct ERModeView: View {
    @Bindable var profile: PassportProfile

    var body: some View {
        let snapshot = profile.erSnapshot

        ZStack {
            MedicalGlassBackground(emergencyTint: true)

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Emergency view", systemImage: "staroflife.fill")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(.red)
                            .symbolRenderingMode(.hierarchical)

                        Text("ER Mode")
                            .font(.system(.largeTitle, design: .rounded, weight: .bold))

                        Text("Minimum critical SCD context for emergency care.")
                            .font(.headline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.top, 6)

                    ERPriorityPanel(snapshot: snapshot)

                    EmergencyGlassSection(title: "Clinical History", systemImage: "list.clipboard.fill") {
                        EmergencyFact(label: "History", value: snapshot.historySummary)
                        EmergencyFact(label: "Transfusion history", value: snapshot.transfusionHistory)
                    }

                    EmergencyGlassSection(title: "Care Team", systemImage: "phone.fill") {
                        EmergencyFact(label: "Hematologist / clinic", value: snapshot.hematologist)
                        EmergencyFact(label: "Clinic phone", value: snapshot.clinicPhone)
                        EmergencyFact(label: "Caregiver", value: snapshot.caregiver)
                        EmergencyFact(label: "Caregiver phone", value: snapshot.caregiverPhone)
                        EmergencyFact(label: "Preferred hospital", value: snapshot.preferredHospital)
                        EmergencyFact(label: "Pharmacy", value: snapshot.pharmacy)
                    }

                    EmergencyGlassSection(title: "Personal Care Pattern", systemImage: "heart.text.square.fill") {
                        EmergencyFact(label: "What usually works", value: snapshot.usuallyWorks)
                        EmergencyFact(label: "What has not worked / adverse reactions", value: snapshot.adverseReactions)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 14)
                .padding(.bottom, 92)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle("ER Mode")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct CrisisLogHomeView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \CrisisLogEntry.updatedAt, order: .reverse) private var allLogs: [CrisisLogEntry]
    @Bindable var profile: PassportProfile
    @State private var activeEntry: CrisisLogEntry?
    @State private var feedbackTrigger = 0

    private var logs: [CrisisLogEntry] {
        allLogs.filter { $0.profileID == profile.id }
    }

    private var activeDraft: CrisisLogEntry? {
        logs.first { $0.status == .draft }
    }

    private var completedLogs: [CrisisLogEntry] {
        logs.filter { $0.status == .completed }
    }

    var body: some View {
        ZStack {
            MedicalGlassBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    crisisHeader
                    startCard
                    recentSection
                    Text("Patient-managed symptom log. Not emergency triage or medical advice.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 4)
                }
                .padding(.horizontal, 20)
                .padding(.top, 14)
                .padding(.bottom, 92)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle("Crisis Log")
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(item: $activeEntry) { entry in
            NavigationStack {
                CrisisLogCaptureView(entry: entry)
            }
        }
        .task {
            if ProcessInfo.processInfo.arguments.contains("UITEST_OPEN_CRISIS_CAPTURE"), activeEntry == nil {
                activeEntry = activeDraft ?? createDraftLog()
            }
        }
        .sensoryFeedback(.selection, trigger: feedbackTrigger)
    }

    private var crisisHeader: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label("Under 60 seconds", systemImage: "timer")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.teal)
                .symbolRenderingMode(.hierarchical)

            Text("Log pain without paperwork")
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .fixedSize(horizontal: false, vertical: true)

            Text("Big taps for severity, location, likely triggers, meds, and a note for the next doctor visit.")
                .font(.body)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 12) {
                CrisisStatPill(title: "Draft", value: activeDraft == nil ? "None" : "Open", systemImage: "square.and.pencil")
                CrisisStatPill(title: "Saved", value: "\(completedLogs.count)", systemImage: "checkmark.seal.fill")
            }
        }
        .padding(22)
        .background(.ultraThinMaterial, in: .rect(cornerRadius: 34))
        .overlay {
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .stroke(.white.opacity(0.26), lineWidth: 1)
        }
        .glassEffect(.regular.tint(.teal.opacity(0.12)), in: .rect(cornerRadius: 34))
    }

    private var startCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Button {
                feedbackTrigger += 1
                activeEntry = activeDraft ?? createDraftLog()
            } label: {
                HStack(spacing: 16) {
                    Image(systemName: "bolt.heart.fill")
                        .font(.title2.weight(.bold))
                        .symbolRenderingMode(.hierarchical)
                        .frame(width: 54, height: 54)
                        .glassEffect(.regular.tint(.red.opacity(0.24)).interactive(), in: .circle)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(activeDraft == nil ? "Log pain now" : "Resume crisis log")
                            .font(.title3.weight(.bold))
                        Text(activeDraft == nil ? "Start with pain and location." : "Continue the unfinished note.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Image(systemName: "chevron.forward")
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .padding(16)
                .frame(maxWidth: .infinity, minHeight: 84)
                .contentShape(.rect)
                .glassEffect(.regular.tint(.red.opacity(0.14)).interactive(), in: .rect(cornerRadius: 30))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("Log pain now")

            if let activeDraft {
                CrisisLogSummaryCard(entry: activeDraft, badge: "Finish later saved") {
                    self.activeEntry = activeDraft
                }
            }
        }
    }

    @ViewBuilder
    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Recent Logs", systemImage: "clock.arrow.circlepath")

            if completedLogs.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("No completed logs yet")
                        .font(.headline.weight(.semibold))
                    Text("The first saved log will appear here for pattern review.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.regularMaterial, in: .rect(cornerRadius: 26))
            } else {
                ForEach(completedLogs.prefix(5)) { entry in
                    CrisisLogSummaryCard(entry: entry, badge: "Saved") {
                        activeEntry = entry
                    }
                }
            }
        }
    }

    private func createDraftLog() -> CrisisLogEntry {
        let entry = CrisisLogEntry(profileID: profile.id)
        modelContext.insert(entry)
        try? modelContext.save()
        return entry
    }
}

struct CrisisLogCaptureView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Bindable var entry: CrisisLogEntry
    @State private var recorder = CrisisVoiceNoteRecorder()
    @State private var feedbackTrigger = 0
    @State private var successTrigger = 0

    private var stateAnimation: Animation? {
        reduceMotion ? nil : .bouncy(duration: 0.42, extraBounce: 0.14)
    }

    var body: some View {
        ZStack {
            MedicalGlassBackground(emergencyTint: entry.painSeverity >= 8)

            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    captureHeader
                    PainSeverityPicker(entry: entry, feedbackTrigger: $feedbackTrigger)
                    BodyMapPicker(entry: entry, feedbackTrigger: $feedbackTrigger)
                    fastContext
                    CrisisVoiceNotePanel(entry: entry, recorder: recorder)
                    outcomeSection
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 118)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle("Crisis Log")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("Finish Later", systemImage: "clock.badge.checkmark") {
                    finishLater()
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            bottomActions
        }
        .animation(stateAnimation, value: entry.painSeverity)
        .animation(stateAnimation, value: entry.painLocationsRaw)
        .sensoryFeedback(.selection, trigger: feedbackTrigger)
        .sensoryFeedback(.success, trigger: successTrigger)
    }

    private var captureHeader: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(entry.status == .draft ? "Pain episode" : "Saved episode")
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    Text(entry.startTime.formatted(date: .abbreviated, time: .shortened))
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                CompletionDial(value: entry.completionFraction, label: "\(Int(entry.completionFraction * 100))%")
                    .accessibilityLabel("Crisis log completion")
                    .accessibilityValue("\(entry.completedCaptureCount) of \(entry.totalCaptureCount) fields")
            }

            DatePicker("Started", selection: $entry.startTime, displayedComponents: [.date, .hourAndMinute])
                .datePickerStyle(.compact)
                .tint(.teal)
        }
        .padding(20)
        .background(.ultraThinMaterial, in: .rect(cornerRadius: 32))
        .overlay {
            RoundedRectangle(cornerRadius: 32, style: .continuous)
                .stroke(.white.opacity(0.24), lineWidth: 1)
        }
        .glassEffect(.regular.tint(.teal.opacity(0.10)), in: .rect(cornerRadius: 32))
    }

    private var fastContext: some View {
        VStack(alignment: .leading, spacing: 16) {
            SectionHeader(title: "Fast Context", systemImage: "slider.horizontal.3")

            QuickChoiceGroup(
                title: "Suspected trigger",
                systemImage: "bolt.trianglebadge.exclamationmark.fill",
                options: ["Unknown", "Cold", "Stress", "Low sleep", "Dehydration", "Illness", "Menstruation"],
                selectedValue: entry.suspectedTrigger,
                tint: .orange
            ) { value in
                entry.suspectedTrigger = value
                entry.markUpdated()
                feedbackTrigger += 1
            }

            QuickChoiceGroup(
                title: "Meds taken",
                systemImage: "pills.fill",
                options: ["None yet", "Home pain plan", "NSAID", "Acetaminophen", "Opioid"],
                selectedValue: entry.medsTaken,
                tint: .teal
            ) { value in
                entry.medsTaken = value
                entry.markUpdated()
                feedbackTrigger += 1
            }

            TextField("Add medication details", text: $entry.medsTaken, axis: .vertical)
                .lineLimit(2...4)
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("Meds taken")

            CrisisThreeColumnContext(entry: entry, feedbackTrigger: $feedbackTrigger)

            VStack(spacing: 10) {
                CrisisToggleRow(
                    title: "Illness / infection",
                    systemImage: "thermometer.medium",
                    isOn: $entry.illnessOrInfection,
                    tint: .red
                )

                CrisisToggleRow(
                    title: "Temperature / cold exposure",
                    systemImage: "snowflake",
                    isOn: $entry.temperatureColdExposure,
                    tint: .cyan
                )
            }

            QuickChoiceGroup(
                title: "Menstruation",
                systemImage: "calendar.badge.clock",
                options: CrisisMenstruationContext.allCases.map(\.rawValue),
                selectedValue: entry.menstruationContextRaw,
                tint: .pink
            ) { value in
                entry.menstruationContextRaw = value
                entry.markUpdated()
                feedbackTrigger += 1
            }
        }
        .padding(18)
        .background(.regularMaterial, in: .rect(cornerRadius: 28))
        .overlay {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(.white.opacity(0.18), lineWidth: 1)
        }
    }

    private var outcomeSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            SectionHeader(title: "Outcome", systemImage: "checklist.checked")

            HStack(spacing: 12) {
                CrisisBinaryPicker(title: "ER visit", selection: $entry.erVisitRaw, feedbackTrigger: $feedbackTrigger)
                CrisisBinaryPicker(title: "Hospitalized", selection: $entry.hospitalizationRaw, feedbackTrigger: $feedbackTrigger)
            }

            TextField("Outcome", text: $entry.outcome, axis: .vertical)
                .lineLimit(2...5)
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("Outcome")

            TextField("Notes for doctor", text: $entry.doctorNotes, axis: .vertical)
                .lineLimit(3...8)
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("Notes for doctor")
        }
        .padding(18)
        .background(.regularMaterial, in: .rect(cornerRadius: 28))
        .overlay {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(.white.opacity(0.18), lineWidth: 1)
        }
    }

    private var bottomActions: some View {
        GlassEffectContainer(spacing: 12) {
            HStack(spacing: 12) {
                Button {
                    finishLater()
                } label: {
                    Label("Finish Later", systemImage: "clock.badge.checkmark")
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .glassEffect(.regular.tint(.teal.opacity(0.10)).interactive(), in: .capsule)
                }
                .buttonStyle(.plain)

                Button {
                    saveCompleted()
                } label: {
                    Label("Save Log", systemImage: "checkmark")
                        .frame(maxWidth: .infinity, minHeight: 54)
                }
                .buttonStyle(.glassProminent)
                .accessibilityIdentifier("Save Crisis Log")
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(.ultraThinMaterial)
        }
    }

    private func finishLater() {
        recorder.stopRecording(for: entry)
        entry.status = .draft
        entry.markUpdated()
        try? modelContext.save()
        dismiss()
    }

    private func saveCompleted() {
        recorder.stopRecording(for: entry)
        entry.markCompleted()
        try? modelContext.save()
        successTrigger += 1
        dismiss()
    }
}

struct RoutineTrackerHomeView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \MedicationRoutineItem.updatedAt, order: .reverse) private var allMedications: [MedicationRoutineItem]
    @Query(sort: \LabAppointmentReminder.appointmentDate, order: .forward) private var allLabAppointments: [LabAppointmentReminder]
    @Bindable var profile: PassportProfile
    @State private var editingMedication: MedicationRoutineItem?
    @State private var editingLabAppointment: LabAppointmentReminder?
    @State private var feedbackTrigger = 0

    private var medications: [MedicationRoutineItem] {
        allMedications.filter { $0.profileID == profile.id }
    }

    private var hydroxyurea: MedicationRoutineItem? {
        medications.first { $0.isHydroxyurea || $0.name.localizedCaseInsensitiveContains("hydroxyurea") }
    }

    private var additionalMedications: [MedicationRoutineItem] {
        guard let hydroxyurea else { return medications }
        return medications.filter { $0.id != hydroxyurea.id }
    }

    private var labAppointments: [LabAppointmentReminder] {
        allLabAppointments.filter { $0.profileID == profile.id }
    }

    private var upcomingLabAppointments: [LabAppointmentReminder] {
        labAppointments.filter { !$0.isCompleted }
    }

    private var medicationsWithNudge: [MedicationRoutineItem] {
        medications.filter { $0.adherenceNudge != nil }
    }

    var body: some View {
        ZStack {
            MedicalGlassBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    routineHeader
                    adherenceNudge
                    hydroxyureaPanel
                    medicationSection
                    labSection
                    routineDisclaimer
                }
                .padding(.horizontal, 20)
                .padding(.top, 14)
                .padding(.bottom, 92)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle("Routine")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editingMedication) { medication in
            NavigationStack {
                MedicationRoutineEditorView(medication: medication)
            }
        }
        .sheet(item: $editingLabAppointment) { appointment in
            NavigationStack {
                LabAppointmentEditorView(appointment: appointment)
            }
        }
        .sensoryFeedback(.selection, trigger: feedbackTrigger)
    }

    private var routineHeader: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label("No dosing advice", systemImage: "checkmark.shield.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.teal)
                .symbolRenderingMode(.hierarchical)

            Text("Medication + routine tracker")
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .fixedSize(horizontal: false, vertical: true)

            Text("Track reminders, refills, labs, side effects, and missed-dose history from your own care plan.")
                .font(.body)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 12) {
                CrisisStatPill(title: "Meds", value: "\(medications.count)", systemImage: "pills.fill")
                CrisisStatPill(title: "Labs", value: "\(upcomingLabAppointments.count)", systemImage: "cross.vial.fill")
            }
        }
        .padding(22)
        .background(.ultraThinMaterial, in: .rect(cornerRadius: 34))
        .overlay {
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .stroke(.white.opacity(0.26), lineWidth: 1)
        }
        .glassEffect(.regular.tint(.mint.opacity(0.11)), in: .rect(cornerRadius: 34))
    }

    @ViewBuilder
    private var adherenceNudge: some View {
        if !medicationsWithNudge.isEmpty {
            Label(MedicationRoutineItem.adherenceNudge, systemImage: "person.crop.circle.badge.exclamationmark")
                .font(.headline.weight(.semibold))
                .foregroundStyle(.orange)
                .fixedSize(horizontal: false, vertical: true)
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.regularMaterial, in: .rect(cornerRadius: 26))
                .overlay {
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .stroke(.orange.opacity(0.24), lineWidth: 1)
                }
        }
    }

    private var hydroxyureaPanel: some View {
        VStack(alignment: .leading, spacing: 16) {
            SectionHeader(title: "Hydroxyurea", systemImage: "capsule.fill")

            if let hydroxyurea {
                MedicationRoutineCard(medication: hydroxyurea, featured: true) {
                    editingMedication = hydroxyurea
                } markMissed: {
                    hydroxyurea.recordMissedDose()
                    try? modelContext.save()
                    feedbackTrigger += 1
                }
            } else {
                Button {
                    let medication = createHydroxyureaReminder()
                    feedbackTrigger += 1
                    editingMedication = medication
                } label: {
                    HStack(spacing: 16) {
                        Image(systemName: "capsule.fill")
                            .font(.title2.weight(.bold))
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(.mint)
                            .frame(width: 54, height: 54)
                            .glassEffect(.regular.tint(.mint.opacity(0.24)).interactive(), in: .circle)

                        VStack(alignment: .leading, spacing: 4) {
                            Text("Add hydroxyurea reminder")
                                .font(.title3.weight(.bold))
                            Text("User-entered reminder only. No dosing recommendations.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        Spacer()

                        Image(systemName: "chevron.forward")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, minHeight: 84)
                    .contentShape(.rect)
                    .glassEffect(.regular.tint(.mint.opacity(0.14)).interactive(), in: .rect(cornerRadius: 30))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("Add hydroxyurea reminder")
            }
        }
    }

    private var medicationSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                SectionHeader(title: "Medication List", systemImage: "list.bullet.clipboard.fill")
                Spacer()
                Button("Add", systemImage: "plus") {
                    let medication = createMedication()
                    feedbackTrigger += 1
                    editingMedication = medication
                }
                .buttonStyle(.glassProminent)
                .accessibilityIdentifier("Add Medication")
            }

            if additionalMedications.isEmpty {
                EmptyRoutineState(
                    title: hydroxyurea == nil ? "No medications yet" : "No additional medications yet",
                    subtitle: "Add names and reminders from your existing care plan.",
                    systemImage: "pills"
                )
            } else {
                ForEach(additionalMedications) { medication in
                    MedicationRoutineCard(medication: medication, featured: false) {
                        editingMedication = medication
                    } markMissed: {
                        medication.recordMissedDose()
                        try? modelContext.save()
                        feedbackTrigger += 1
                    }
                }
            }
        }
    }

    private var labSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                SectionHeader(title: "Lab Appointments", systemImage: "cross.vial.fill")
                Spacer()
                Button("Add", systemImage: "plus") {
                    let appointment = createLabAppointment()
                    feedbackTrigger += 1
                    editingLabAppointment = appointment
                }
                .buttonStyle(.glassProminent)
                .accessibilityIdentifier("Add Lab Appointment")
            }

            if labAppointments.isEmpty {
                EmptyRoutineState(
                    title: "No labs scheduled",
                    subtitle: "Add the next lab date and reminder notes.",
                    systemImage: "calendar.badge.plus"
                )
            } else {
                ForEach(labAppointments.prefix(4)) { appointment in
                    LabAppointmentCard(appointment: appointment) {
                        editingLabAppointment = appointment
                    }
                }
            }
        }
    }

    private var routineDisclaimer: some View {
        Text("Reminder-only tracker. Medication names, timing, refills, and labs are patient-entered. This app does not diagnose, prescribe, triage, or recommend dose changes.")
            .font(.footnote)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 4)
    }

    private func createHydroxyureaReminder() -> MedicationRoutineItem {
        let medication = MedicationRoutineItem(
            profileID: profile.id,
            name: "Hydroxyurea",
            patientInstructions: "As prescribed by my care team",
            isHydroxyurea: true,
            medicationReminderEnabled: true,
            refillReminderEnabled: true
        )
        modelContext.insert(medication)
        try? modelContext.save()
        return medication
    }

    private func createMedication() -> MedicationRoutineItem {
        let medication = MedicationRoutineItem(profileID: profile.id)
        modelContext.insert(medication)
        try? modelContext.save()
        return medication
    }

    private func createLabAppointment() -> LabAppointmentReminder {
        let appointment = LabAppointmentReminder(profileID: profile.id)
        modelContext.insert(appointment)
        try? modelContext.save()
        return appointment
    }
}

struct MedicationRoutineEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Bindable var medication: MedicationRoutineItem

    var body: some View {
        Form {
            Section("Medication") {
                TextField("Medication name", text: $medication.name)
                    .accessibilityIdentifier("Medication name")
                TextField("How I track it", text: $medication.patientInstructions, axis: .vertical)
                    .lineLimit(2...5)
                Toggle("Hydroxyurea", isOn: $medication.isHydroxyurea)
            }

            Section("Medication Reminder") {
                Toggle("Reminder", isOn: $medication.medicationReminderEnabled)
                if medication.medicationReminderEnabled {
                    DatePicker("Time", selection: $medication.medicationReminderTime, displayedComponents: .hourAndMinute)
                }
            }

            Section("Refill Reminder") {
                Toggle("Refill reminder", isOn: $medication.refillReminderEnabled)
                if medication.refillReminderEnabled {
                    DatePicker("Refill date", selection: $medication.refillDate, displayedComponents: .date)
                }
            }

            Section("Side Effects") {
                TextField("Side effect notes", text: $medication.sideEffectNotes, axis: .vertical)
                    .lineLimit(3...8)
                    .accessibilityIdentifier("Side effect notes")
            }

            Section("Missed-dose History") {
                Button("Mark missed reminder", systemImage: "exclamationmark.circle") {
                    medication.recordMissedDose()
                }

                if medication.missedDoseDates.isEmpty {
                    Text("No missed reminders logged")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(medication.missedDoseDates, id: \.timeIntervalSince1970) { date in
                        Label(date.formatted(date: .abbreviated, time: .shortened), systemImage: "clock.badge.exclamationmark")
                    }

                    Button("Clear history", role: .destructive) {
                        medication.clearMissedDoseHistory()
                    }
                }
            }

            Section("Safety") {
                Text("This app stores reminders and notes only. It does not recommend medication doses or dose changes.")
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle(medication.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .scrollContentBackground(.hidden)
        .background {
            MedicalGlassBackground()
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Done", systemImage: "checkmark") {
                    medication.markUpdated()
                    try? modelContext.save()
                    dismiss()
                }
                .buttonStyle(.glassProminent)
            }
        }
        .tint(.teal)
    }
}

struct LabAppointmentEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Bindable var appointment: LabAppointmentReminder

    var body: some View {
        Form {
            Section("Appointment") {
                DatePicker("Date and time", selection: $appointment.appointmentDate, displayedComponents: [.date, .hourAndMinute])
                TextField("Lab / clinic", text: $appointment.location)
                    .accessibilityIdentifier("Lab clinic")
                TextField("Notes", text: $appointment.notes, axis: .vertical)
                    .lineLimit(2...6)
            }

            Section("Reminder") {
                Toggle("Reminder", isOn: $appointment.reminderEnabled)
                Toggle("Completed", isOn: $appointment.isCompleted)
            }
        }
        .navigationTitle("Lab Reminder")
        .navigationBarTitleDisplayMode(.inline)
        .scrollContentBackground(.hidden)
        .background {
            MedicalGlassBackground()
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Done", systemImage: "checkmark") {
                    appointment.markUpdated()
                    try? modelContext.save()
                    dismiss()
                }
                .buttonStyle(.glassProminent)
            }
        }
        .tint(.teal)
    }
}

struct AICareBriefHomeView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.aiCareBriefService) private var aiCareBriefService
    @Query(sort: \CrisisLogEntry.startTime, order: .reverse) private var allCrisisLogs: [CrisisLogEntry]
    @Query(sort: \MedicationRoutineItem.updatedAt, order: .reverse) private var allMedications: [MedicationRoutineItem]
    @Query(sort: \LabAppointmentReminder.appointmentDate, order: .forward) private var allLabAppointments: [LabAppointmentReminder]
    @Query(sort: \AICareBriefRecord.updatedAt, order: .reverse) private var allBriefs: [AICareBriefRecord]
    @Query(sort: \AICareChatMessage.createdAt, order: .forward) private var allMessages: [AICareChatMessage]
    @Bindable var profile: PassportProfile
    @State private var activeBrief: AICareBriefRecord?
    @State private var chatText = ""
    @State private var feedbackTrigger = 0

    private var crisisLogs: [CrisisLogEntry] {
        allCrisisLogs.filter { $0.profileID == profile.id }
    }

    private var medications: [MedicationRoutineItem] {
        allMedications.filter { $0.profileID == profile.id }
    }

    private var labAppointments: [LabAppointmentReminder] {
        allLabAppointments.filter { $0.profileID == profile.id }
    }

    private var briefs: [AICareBriefRecord] {
        allBriefs.filter { $0.profileID == profile.id }
    }

    private var messages: [AICareChatMessage] {
        allMessages.filter { $0.profileID == profile.id }
    }

    private var context: AICareBriefContext {
        AICareBriefContext(
            profile: profile,
            crisisLogs: crisisLogs,
            medications: medications,
            labAppointments: labAppointments
        )
    }

    var body: some View {
        ZStack {
            MedicalGlassBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    aiHeader
                    boundaryPanel
                    briefGeneratorSection
                    recentDraftsSection
                    chatSection
                }
                .padding(.horizontal, 20)
                .padding(.top, 14)
                .padding(.bottom, 92)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle("AI Brief")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $activeBrief) { brief in
            NavigationStack {
                AICareBriefDetailView(brief: brief)
            }
        }
        .sensoryFeedback(.selection, trigger: feedbackTrigger)
    }

    private var aiHeader: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label("Bounded AI", systemImage: "sparkles")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.teal)
                .symbolRenderingMode(.hierarchical)

            Text("Care brief drafts")
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .fixedSize(horizontal: false, vertical: true)

            Text("Generate ER, clinic, medication, school/work, lab, and caregiver drafts from your saved records.")
                .font(.body)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 12) {
                CrisisStatPill(title: "Briefs", value: "\(briefs.count)", systemImage: "doc.text.fill")
                CrisisStatPill(title: "Sources", value: "\(crisisLogs.count + medications.count + labAppointments.count)", systemImage: "tray.full.fill")
            }
        }
        .padding(22)
        .background(.ultraThinMaterial, in: .rect(cornerRadius: 34))
        .overlay {
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .stroke(.white.opacity(0.26), lineWidth: 1)
        }
        .glassEffect(.regular.tint(.cyan.opacity(0.12)), in: .rect(cornerRadius: 34))
    }

    private var boundaryPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Allowed: summarize, organize, explain, draft", systemImage: "checkmark.seal.fill")
                .font(.headline.weight(.semibold))
                .foregroundStyle(.teal)
                .symbolRenderingMode(.hierarchical)

            Label("Not allowed: diagnose, prescribe, recommend dose changes, or decide whether to go to the ER", systemImage: "xmark.shield.fill")
                .font(.headline.weight(.semibold))
                .foregroundStyle(.red)
                .symbolRenderingMode(.hierarchical)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: .rect(cornerRadius: 26))
        .overlay {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(.white.opacity(0.18), lineWidth: 1)
        }
    }

    private var briefGeneratorSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "Generate", systemImage: "wand.and.stars")

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 154), spacing: 12)], spacing: 12) {
                ForEach(AICareBriefKind.allCases) { kind in
                    AIBriefActionCard(kind: kind) {
                        generateBrief(kind)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var recentDraftsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "Recent Drafts", systemImage: "doc.text.magnifyingglass")

            if briefs.isEmpty {
                EmptyRoutineState(
                    title: "No AI drafts yet",
                    subtitle: "Generate a bounded care brief from your saved data.",
                    systemImage: "sparkles"
                )
            } else {
                ForEach(briefs.prefix(3)) { brief in
                    AIBriefDraftCard(brief: brief) {
                        activeBrief = brief
                    }
                }
            }
        }
    }

    private var chatSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "Chat", systemImage: "message.fill")

            VStack(alignment: .leading, spacing: 12) {
                if messages.isEmpty {
                    AIChatBubble(
                        role: .assistant,
                        text: "Ask me to draft an ER brief, summarize crisis history, explain lab context, or prepare questions. I stay inside summarize, organize, explain, and draft."
                    )
                } else {
                    ForEach(messages.suffix(6)) { message in
                        AIChatBubble(role: message.role, text: message.text)
                    }
                }

                HStack(alignment: .bottom, spacing: 10) {
                    TextField("Ask for a bounded draft", text: $chatText, axis: .vertical)
                        .lineLimit(1...4)
                        .textFieldStyle(.roundedBorder)
                        .accessibilityIdentifier("AI chat input")

                    Button("Send", systemImage: "arrow.up") {
                        sendChatMessage()
                    }
                    .buttonStyle(.glassProminent)
                    .disabled(chatText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityIdentifier("Send AI chat")
                }
            }
            .padding(18)
            .background(.regularMaterial, in: .rect(cornerRadius: 28))
            .overlay {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .stroke(.white.opacity(0.18), lineWidth: 1)
            }
        }
    }

    private func generateBrief(_ kind: AICareBriefKind) {
        let content = aiCareBriefService.generate(kind: kind, context: context)
        let brief = AICareBriefRecord(
            profileID: profile.id,
            kind: kind,
            content: content,
            sourceNote: "Generated from passport, crisis log, routine tracker, and lab reminder data saved on this device."
        )

        modelContext.insert(brief)
        try? modelContext.save()
        feedbackTrigger += 1
        activeBrief = brief
    }

    private func sendChatMessage() {
        let trimmed = chatText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let userMessage = AICareChatMessage(profileID: profile.id, role: .user, text: trimmed)
        let assistantMessage = AICareChatMessage(
            profileID: profile.id,
            role: .assistant,
            text: aiCareBriefService.respond(to: trimmed, context: context)
        )

        modelContext.insert(userMessage)
        modelContext.insert(assistantMessage)
        try? modelContext.save()
        chatText = ""
        feedbackTrigger += 1
    }
}

struct AICareBriefDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var brief: AICareBriefRecord

    var body: some View {
        ZStack {
            MedicalGlassBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Label(brief.kind.prompt, systemImage: brief.kind.systemImage)
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(brief.kind.tint)
                        .symbolRenderingMode(.hierarchical)

                    Text(brief.title)
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                        .fixedSize(horizontal: false, vertical: true)

                    Text(brief.content)
                        .font(.body)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(18)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(.regularMaterial, in: .rect(cornerRadius: 26))
                        .accessibilityIdentifier("AI brief content")

                    Text(brief.sourceNote)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(20)
                .padding(.bottom, 40)
            }
        }
        .navigationTitle("AI Draft")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Done") {
                    dismiss()
                }
            }
        }
    }
}

struct PassportQRCodeView: View {
    @Environment(\.passportShareService) private var shareService
    @Environment(\.passportQRCodeService) private var qrCodeService
    @Bindable var profile: PassportProfile
    @State private var shareLink: PassportShareLink?
    @State private var qrImage: UIImage?
    @State private var errorMessage: String?

    var body: some View {
        ZStack {
            MedicalGlassBackground()

            VStack(spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Emergency QR")
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    Text("A local QR payload with the mocked expiring share link.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Group {
                    if let qrImage {
                        Image(uiImage: qrImage)
                            .interpolation(.none)
                            .resizable()
                            .scaledToFit()
                            .padding(30)
                            .background(.white, in: .rect(cornerRadius: 34))
                            .shadow(color: .teal.opacity(0.12), radius: 24, y: 14)
                            .accessibilityLabel("QR code for Emergency Passport")
                    } else {
                        ProgressView("Creating QR code")
                            .frame(maxWidth: .infinity, minHeight: 300)
                    }
                }
                .padding(12)
                .glassEffect(.regular.tint(.teal.opacity(0.12)), in: .rect(cornerRadius: 40))

                if let shareLink {
                    Text("Mock share link expires \(shareLink.expiresAt.formatted(date: .abbreviated, time: .shortened)).")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                if let errorMessage {
                    Text(errorMessage)
                        .font(.callout)
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                Spacer()
            }
            .padding(20)
        }
        .navigationTitle("QR Code")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await createQRCode()
        }
    }

    private func createQRCode() async {
        do {
            let link = try await shareService.createShareLink(for: profile, expiresIn: 60 * 60 * 24)
            shareLink = link
            qrImage = qrCodeService.makeQRCodeImage(from: profile.qrPayloadJSON(expiringURL: link.url))
        } catch {
            errorMessage = "Unable to create the mocked share link."
            qrImage = qrCodeService.makeQRCodeImage(from: profile.qrPayloadJSON())
        }
    }
}

struct PassportPDFPreviewView: View {
    @Environment(\.passportPDFService) private var pdfService
    @Bindable var profile: PassportProfile
    @State private var pdfURL: URL?

    var body: some View {
        ZStack {
            MedicalGlassBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("One-page PDF")
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))

                    PDFPagePreview(profile: profile)

                    if let pdfURL {
                        ShareLink(item: pdfURL) {
                            Label("Share PDF", systemImage: "square.and.arrow.up")
                                .frame(maxWidth: .infinity, minHeight: 56)
                        }
                        .buttonStyle(.glassProminent)
                    } else {
                        Button("Generate PDF", systemImage: "doc.badge.plus") {
                            pdfURL = makeTemporaryPDFURL()
                        }
                        .buttonStyle(.glassProminent)
                    }
                }
                .padding(20)
                .padding(.bottom, 92)
            }
        }
        .navigationTitle("PDF")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if pdfURL == nil {
                pdfURL = makeTemporaryPDFURL()
            }
        }
    }

    private func makeTemporaryPDFURL() -> URL? {
        let data = pdfService.makePDFData(for: profile)
        let url = FileManager.default.temporaryDirectory
            .appending(path: "Emergency-Passport-\(profile.id.uuidString).pdf")

        do {
            try data.write(to: url, options: [.atomic])
            return url
        } catch {
            return nil
        }
    }
}

struct ShareLinkResultView: View {
    let shareLink: PassportShareLink
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 18) {
                Label("Mock share link", systemImage: "link.circle.fill")
                    .font(.title.weight(.bold))
                Text(shareLink.url.absoluteString)
                    .font(.callout.monospaced())
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Expires \(shareLink.expiresAt.formatted(date: .abbreviated, time: .shortened)). Backend sharing will replace this mocked URL later.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                ShareLink(item: shareLink.url)
                    .buttonStyle(.glassProminent)
                Spacer()
            }
            .padding(24)
            .navigationTitle("Share Link")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

private struct MedicalGlassBackground: View {
    @Environment(\.colorScheme) private var colorScheme
    var emergencyTint = false

    var body: some View {
        ZStack {
            LinearGradient(
                colors: backgroundColors,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Canvas { context, size in
                for index in 0..<7 {
                    var path = Path()
                    let y = size.height * (0.12 + CGFloat(index) * 0.13)
                    let offset = index.isMultiple(of: 2) ? size.width * 0.10 : -size.width * 0.12

                    path.move(to: CGPoint(x: -40, y: y))
                    path.addCurve(
                        to: CGPoint(x: size.width + 40, y: y + CGFloat(index % 3 - 1) * 34),
                        control1: CGPoint(x: size.width * 0.24 + offset, y: y - 64),
                        control2: CGPoint(x: size.width * 0.72 - offset, y: y + 72)
                    )

                    let color = emergencyTint ? Color.red.opacity(0.11) : Color.teal.opacity(0.11)
                    context.stroke(path, with: .color(color), lineWidth: index == 0 ? 2.2 : 1.1)
                }
            }
            .blendMode(colorScheme == .dark ? .screen : .multiply)

            VStack(spacing: 0) {
                Rectangle()
                    .fill((emergencyTint ? Color.red : Color.teal).opacity(colorScheme == .dark ? 0.18 : 0.10))
                    .frame(height: 132)
                    .blur(radius: 44)
                    .offset(y: -72)

                Spacer()

                Rectangle()
                    .fill(Color.cyan.opacity(colorScheme == .dark ? 0.12 : 0.08))
                    .frame(height: 180)
                    .blur(radius: 58)
                    .offset(y: 88)
            }
        }
        .ignoresSafeArea()
    }

    private var backgroundColors: [Color] {
        if colorScheme == .dark {
            return emergencyTint
                ? [
                    Color(red: 0.13, green: 0.02, blue: 0.03),
                    Color(red: 0.03, green: 0.07, blue: 0.08),
                    Color(red: 0.02, green: 0.03, blue: 0.04)
                ]
                : [
                    Color(red: 0.02, green: 0.08, blue: 0.08),
                    Color(red: 0.03, green: 0.05, blue: 0.07),
                    Color(red: 0.01, green: 0.02, blue: 0.03)
                ]
        }

        return emergencyTint
            ? [
                Color(red: 1.00, green: 0.96, blue: 0.95),
                Color(red: 0.94, green: 0.98, blue: 0.97),
                Color(red: 0.97, green: 0.98, blue: 1.00)
            ]
            : [
                Color(red: 0.95, green: 0.99, blue: 0.98),
                Color(red: 0.97, green: 0.99, blue: 1.00),
                Color(red: 0.93, green: 0.97, blue: 0.96)
            ]
    }
}

private struct CompletionDial: View {
    let value: Double
    let label: String

    var body: some View {
        ZStack {
            Circle()
                .stroke(.teal.opacity(0.16), lineWidth: 9)
            Circle()
                .trim(from: 0, to: value)
                .stroke(
                    AngularGradient(
                        colors: [.teal, .cyan, .mint, .teal],
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: 9, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.bouncy(duration: 0.7), value: value)

            Text(label)
                .font(.caption.weight(.bold))
                .monospacedDigit()
        }
        .frame(width: 66, height: 66)
        .padding(7)
        .glassEffect(.regular.tint(.teal.opacity(0.10)), in: .circle)
    }
}

private struct PassportMetricChip: View {
    let title: String
    let value: String
    let systemImage: String

    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: systemImage)
                .font(.caption.weight(.bold))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(.teal)

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.caption.weight(.bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .accessibilityElement(children: .combine)
    }
}

private struct GlassActionLabel: View {
    let title: String
    let subtitle: String
    let systemImage: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: systemImage)
                .font(.title3.weight(.semibold))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(tint)
                .frame(width: 38, height: 38)
                .glassEffect(.regular.tint(tint.opacity(0.18)), in: .circle)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline.weight(.semibold))
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(15)
        .frame(maxWidth: .infinity, minHeight: 116, alignment: .leading)
        .contentShape(.rect)
        .glassEffect(.regular.tint(tint.opacity(0.10)).interactive(), in: .rect(cornerRadius: 26))
    }
}

private struct CrisisStatPill: View {
    let title: String
    let value: String
    let systemImage: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: systemImage)
                .font(.caption.weight(.bold))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(.teal)

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.caption.weight(.bold))
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular.tint(.teal.opacity(0.10)), in: .capsule)
        .accessibilityElement(children: .combine)
    }
}

private struct CrisisLogSummaryCard: View {
    @Bindable var entry: CrisisLogEntry
    let badge: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    Label(badge, systemImage: entry.status == .draft ? "square.and.pencil" : "checkmark.seal.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(entry.status == .draft ? .orange : .teal)
                    Spacer()
                    Text(entry.startTime.formatted(date: .abbreviated, time: .shortened))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) {
                        CrisisMiniFact(title: "Pain", value: entry.painSeverityLabel, systemImage: "waveform.path.ecg")
                        CrisisMiniFact(title: "Location", value: entry.painLocationSummary, systemImage: "figure.stand")
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        CrisisMiniFact(title: "Pain", value: entry.painSeverityLabel, systemImage: "waveform.path.ecg")
                        CrisisMiniFact(title: "Location", value: entry.painLocationSummary, systemImage: "figure.stand")
                    }
                }

                Text(entry.triggerSummary)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
            .background(.regularMaterial, in: .rect(cornerRadius: 26))
            .overlay {
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .stroke(.white.opacity(0.18), lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}

private struct CrisisMiniFact: View {
    let title: String
    let value: String
    let systemImage: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: systemImage)
                .font(.caption.weight(.bold))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(.teal)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.caption.weight(.bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct PainSeverityPicker: View {
    @Bindable var entry: CrisisLogEntry
    @Binding var feedbackTrigger: Int

    private let columns = [
        GridItem(.adaptive(minimum: 58), spacing: 10)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                SectionHeader(title: "Pain Severity", systemImage: "waveform.path.ecg")
                Spacer()
                Text(entry.painSeverityLabel)
                    .font(.headline.monospacedDigit().weight(.bold))
                    .foregroundStyle(entry.painSeverity >= 8 ? .red : .teal)
            }

            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(0...10, id: \.self) { value in
                    PainSeverityButton(
                        value: value,
                        isSelected: entry.painSeverity == value
                    ) {
                        entry.painSeverity = value
                        entry.markUpdated()
                        feedbackTrigger += 1
                    }
                }
            }
        }
        .padding(18)
        .background(.regularMaterial, in: .rect(cornerRadius: 28))
        .overlay {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(.white.opacity(0.18), lineWidth: 1)
        }
    }
}

private struct PainSeverityButton: View {
    let value: Int
    let isSelected: Bool
    let action: () -> Void

    private var tint: Color {
        switch value {
        case 0...3:
            .teal
        case 4...6:
            .orange
        default:
            .red
        }
    }

    var body: some View {
        Button(action: action) {
            Text("\(value)")
                .font(.title3.monospacedDigit().weight(.bold))
                .frame(maxWidth: .infinity, minHeight: 58)
                .background {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(isSelected ? tint.opacity(0.20) : Color.clear)
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(isSelected ? tint.opacity(0.58) : .white.opacity(0.18), lineWidth: isSelected ? 2 : 1)
                }
                .glassEffect(.regular.tint(tint.opacity(isSelected ? 0.20 : 0.08)).interactive(), in: .rect(cornerRadius: 18))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Pain severity \(value)")
        .accessibilityValue(isSelected ? "Selected" : "Not selected")
    }
}

private struct BodyMapPicker: View {
    @Bindable var entry: CrisisLogEntry
    @Binding var feedbackTrigger: Int

    private let chipColumns = [
        GridItem(.adaptive(minimum: 132), spacing: 10)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SectionHeader(title: "Pain Location", systemImage: "figure.stand")

            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 18) {
                    CrisisBodyMapFigure(entry: entry, feedbackTrigger: $feedbackTrigger)
                    locationGrid
                }

                VStack(spacing: 16) {
                    CrisisBodyMapFigure(entry: entry, feedbackTrigger: $feedbackTrigger)
                    locationGrid
                }
            }
        }
        .padding(18)
        .background(.regularMaterial, in: .rect(cornerRadius: 28))
        .overlay {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(.white.opacity(0.18), lineWidth: 1)
        }
    }

    private var locationGrid: some View {
        LazyVGrid(columns: chipColumns, alignment: .leading, spacing: 10) {
            ForEach(PainLocation.allCases) { location in
                BodyMapChip(
                    location: location,
                    isSelected: entry.painLocations.contains(location)
                ) {
                    entry.togglePainLocation(location)
                    feedbackTrigger += 1
                }
            }
        }
        .frame(maxWidth: .infinity)
    }
}

private struct CrisisBodyMapFigure: View {
    @Bindable var entry: CrisisLogEntry
    @Binding var feedbackTrigger: Int

    var body: some View {
        ZStack {
            VStack(spacing: 4) {
                Circle()
                    .fill(.teal.opacity(0.13))
                    .frame(width: 42, height: 42)
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(.teal.opacity(0.13))
                    .frame(width: 74, height: 112)
                HStack(spacing: 16) {
                    Capsule()
                        .fill(.teal.opacity(0.13))
                        .frame(width: 24, height: 92)
                    Capsule()
                        .fill(.teal.opacity(0.13))
                        .frame(width: 24, height: 92)
                }
            }
            .accessibilityHidden(true)

            Capsule()
                .fill(.teal.opacity(0.10))
                .frame(width: 22, height: 104)
                .rotationEffect(.degrees(-24))
                .offset(x: -58, y: -8)
                .accessibilityHidden(true)

            Capsule()
                .fill(.teal.opacity(0.10))
                .frame(width: 22, height: 104)
                .rotationEffect(.degrees(24))
                .offset(x: 58, y: -8)
                .accessibilityHidden(true)

            ForEach(PainLocation.allCases) { location in
                BodyMapPoint(
                    location: location,
                    isSelected: entry.painLocations.contains(location)
                ) {
                    entry.togglePainLocation(location)
                    feedbackTrigger += 1
                }
                .offset(offset(for: location))
            }
        }
        .frame(width: 208, height: 292)
        .background(.ultraThinMaterial, in: .rect(cornerRadius: 34))
        .overlay {
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .stroke(.white.opacity(0.20), lineWidth: 1)
        }
        .accessibilityElement(children: .contain)
    }

    private func offset(for location: PainLocation) -> CGSize {
        switch location {
        case .head:
            CGSize(width: 0, height: -106)
        case .chest:
            CGSize(width: 0, height: -42)
        case .abdomen:
            CGSize(width: 0, height: 18)
        case .back:
            CGSize(width: 44, height: -6)
        case .arms:
            CGSize(width: -66, height: -10)
        case .legs:
            CGSize(width: 0, height: 100)
        case .handsFeet:
            CGSize(width: -54, height: 94)
        case .other:
            CGSize(width: 66, height: 94)
        }
    }
}

private struct BodyMapPoint: View {
    let location: PainLocation
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: location.systemImage)
                .font(.caption.weight(.bold))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(isSelected ? .white : .teal)
                .frame(width: 42, height: 42)
                .background {
                    Circle()
                        .fill(isSelected ? Color.red.opacity(0.78) : Color.white.opacity(0.34))
                }
                .glassEffect(.regular.tint((isSelected ? Color.red : Color.teal).opacity(0.18)).interactive(), in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(location.rawValue)
        .accessibilityIdentifier("Body Map \(location.rawValue)")
        .accessibilityValue(isSelected ? "Selected" : "Not selected")
    }
}

private struct BodyMapChip: View {
    let location: PainLocation
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(location.rawValue, systemImage: location.systemImage)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.78)
                .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
                .padding(.horizontal, 12)
                .foregroundStyle(isSelected ? .white : .primary)
                .background {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(isSelected ? Color.red.opacity(0.76) : Color.clear)
                }
                .glassEffect(.regular.tint((isSelected ? Color.red : Color.teal).opacity(0.12)).interactive(), in: .rect(cornerRadius: 18))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("Pain Location \(location.rawValue)")
        .accessibilityValue(isSelected ? "Selected" : "Not selected")
    }
}

private struct QuickChoiceGroup: View {
    let title: String
    let systemImage: String
    let options: [String]
    let selectedValue: String
    let tint: Color
    let onSelect: (String) -> Void

    private let columns = [
        GridItem(.adaptive(minimum: 118), spacing: 10)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: systemImage)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            LazyVGrid(columns: columns, alignment: .leading, spacing: 10) {
                ForEach(options, id: \.self) { option in
                    QuickChoiceButton(
                        title: option,
                        isSelected: selectedValue == option,
                        tint: tint
                    ) {
                        onSelect(option)
                    }
                }
            }
        }
    }
}

private struct QuickChoiceButton: View {
    let title: String
    let isSelected: Bool
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.72)
                .frame(maxWidth: .infinity, minHeight: 50)
                .padding(.horizontal, 10)
                .foregroundStyle(isSelected ? .white : .primary)
                .background {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(isSelected ? tint.opacity(0.82) : Color.clear)
                }
                .glassEffect(.regular.tint(tint.opacity(isSelected ? 0.20 : 0.08)).interactive(), in: .rect(cornerRadius: 18))
        }
        .buttonStyle(.plain)
        .accessibilityValue(isSelected ? "Selected" : "Not selected")
    }
}

private struct CrisisThreeColumnContext: View {
    @Bindable var entry: CrisisLogEntry
    @Binding var feedbackTrigger: Int

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 10) {
                contextGroups
            }

            VStack(alignment: .leading, spacing: 12) {
                contextGroups
            }
        }
    }

    @ViewBuilder
    private var contextGroups: some View {
        CrisisCompactChoiceGroup(
            title: "Hydration",
            options: [CrisisHydration.low.rawValue, CrisisHydration.okay.rawValue, CrisisHydration.good.rawValue],
            selectedValue: entry.hydrationRaw,
            tint: .cyan
        ) { value in
            entry.hydrationRaw = value
            entry.markUpdated()
            feedbackTrigger += 1
        }

        CrisisCompactChoiceGroup(
            title: "Sleep",
            options: [CrisisSleep.poor.rawValue, CrisisSleep.okay.rawValue, CrisisSleep.good.rawValue],
            selectedValue: entry.sleepRaw,
            tint: .indigo
        ) { value in
            entry.sleepRaw = value
            entry.markUpdated()
            feedbackTrigger += 1
        }

        CrisisCompactChoiceGroup(
            title: "Stress",
            options: [CrisisStress.low.rawValue, CrisisStress.medium.rawValue, CrisisStress.high.rawValue],
            selectedValue: entry.stressRaw,
            tint: .orange
        ) { value in
            entry.stressRaw = value
            entry.markUpdated()
            feedbackTrigger += 1
        }
    }
}

private struct CrisisCompactChoiceGroup: View {
    let title: String
    let options: [String]
    let selectedValue: String
    let tint: Color
    let onSelect: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)

            VStack(spacing: 8) {
                ForEach(options, id: \.self) { option in
                    QuickChoiceButton(
                        title: option,
                        isSelected: selectedValue == option,
                        tint: tint
                    ) {
                        onSelect(option)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct CrisisToggleRow: View {
    let title: String
    let systemImage: String
    @Binding var isOn: Bool
    let tint: Color

    var body: some View {
        Toggle(isOn: $isOn) {
            Label(title, systemImage: systemImage)
                .font(.headline.weight(.semibold))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(tint)
        }
        .toggleStyle(.switch)
        .padding(14)
        .background(.ultraThinMaterial, in: .rect(cornerRadius: 20))
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(.white.opacity(0.16), lineWidth: 1)
        }
    }
}

private struct CrisisBinaryPicker: View {
    let title: String
    @Binding var selection: String
    @Binding var feedbackTrigger: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            HStack(spacing: 8) {
                ForEach([CrisisBinaryAnswer.no, .yes]) { answer in
                    QuickChoiceButton(
                        title: answer.rawValue,
                        isSelected: selection == answer.rawValue,
                        tint: answer == .yes ? .red : .teal
                    ) {
                        selection = answer.rawValue
                        feedbackTrigger += 1
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct CrisisVoiceNotePanel: View {
    @Bindable var entry: CrisisLogEntry
    let recorder: CrisisVoiceNoteRecorder

    private var duration: TimeInterval {
        recorder.isRecording ? recorder.elapsedTime : entry.voiceNoteDuration
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                SectionHeader(title: "Voice Note", systemImage: "waveform")
                Spacer()
                Text(formattedDuration(duration))
                    .font(.callout.monospacedDigit().weight(.bold))
                    .foregroundStyle(recorder.isRecording ? .red : .secondary)
            }

            Button {
                if recorder.isRecording {
                    recorder.stopRecording(for: entry)
                } else {
                    Task {
                        await recorder.startRecording(for: entry)
                    }
                }
            } label: {
                Label(recorder.isRecording ? "Stop Recording" : "Record Voice Note", systemImage: recorder.isRecording ? "stop.fill" : "mic.fill")
                    .font(.headline.weight(.bold))
                    .frame(maxWidth: .infinity, minHeight: 58)
            }
            .buttonStyle(.glassProminent)
            .tint(recorder.isRecording ? .red : .teal)
            .accessibilityIdentifier("Record Voice Note")

            if entry.hasVoiceNote && !recorder.isRecording {
                Button("Delete Voice Note", systemImage: "trash") {
                    recorder.deleteRecording(for: entry)
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.red)
            }

            if let errorMessage = recorder.errorMessage {
                Text(errorMessage)
                    .font(.callout)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(18)
        .background(.regularMaterial, in: .rect(cornerRadius: 28))
        .overlay {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(.white.opacity(0.18), lineWidth: 1)
        }
    }

    private func formattedDuration(_ duration: TimeInterval) -> String {
        let seconds = max(0, Int(duration.rounded()))
        return "\(seconds / 60):\(String(format: "%02d", seconds % 60))"
    }
}

private struct AIBriefActionCard: View {
    let kind: AICareBriefKind
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                Image(systemName: kind.systemImage)
                    .font(.title3.weight(.semibold))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(kind.tint)
                    .frame(width: 40, height: 40)
                    .glassEffect(.regular.tint(kind.tint.opacity(0.18)), in: .circle)

                VStack(alignment: .leading, spacing: 4) {
                    Text(kind.rawValue)
                        .font(.headline.weight(.bold))
                        .lineLimit(2)
                        .minimumScaleFactor(0.82)
                    Text(kind.prompt)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(3)
                }
            }
            .padding(15)
            .frame(maxWidth: .infinity, minHeight: 148, alignment: .leading)
            .contentShape(.rect)
            .glassEffect(.regular.tint(kind.tint.opacity(0.10)).interactive(), in: .rect(cornerRadius: 26))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("Generate \(kind.rawValue)")
    }
}

private struct AIBriefDraftCard: View {
    @Bindable var brief: AICareBriefRecord
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Label(brief.title, systemImage: brief.kind.systemImage)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(brief.kind.tint)
                        .symbolRenderingMode(.hierarchical)
                    Spacer()
                    Text(brief.updatedAt.formatted(date: .abbreviated, time: .shortened))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Text(brief.preview)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(4)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.regularMaterial, in: .rect(cornerRadius: 26))
            .overlay {
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .stroke(.white.opacity(0.18), lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}

private struct AIChatBubble: View {
    let role: AIChatRole
    let text: String

    var body: some View {
        HStack {
            if role == .user {
                Spacer(minLength: 32)
            }

            Text(text)
                .font(.subheadline)
                .foregroundStyle(role == .user ? .white : .primary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(13)
                .background(role == .user ? Color.teal : Color.white.opacity(0.32), in: .rect(cornerRadius: 18))
                .overlay {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(.white.opacity(role == .user ? 0 : 0.18), lineWidth: 1)
                }

            if role == .assistant {
                Spacer(minLength: 32)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(role == .assistant ? "AI assistant message" : "AI user message")
    }
}

private struct MedicationRoutineCard: View {
    @Bindable var medication: MedicationRoutineItem
    let featured: Bool
    let editAction: () -> Void
    let markMissed: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 5) {
                    Label(medication.displayName, systemImage: medication.isHydroxyurea ? "capsule.fill" : "pills.fill")
                        .font(featured ? .title3.weight(.bold) : .headline.weight(.bold))
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(medication.isHydroxyurea ? .mint : .teal)

                    if !medication.patientInstructions.isBlank {
                        Text(medication.patientInstructions)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                Spacer()

                if medication.isHydroxyurea {
                    Text("HU")
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(.mint.opacity(0.14), in: .capsule)
                        .foregroundStyle(.mint)
                }
            }

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    RoutineFactPill(title: "Med", value: medication.reminderSummary, systemImage: "bell.fill", tint: .teal)
                    RoutineFactPill(title: "Refill", value: medication.refillSummary, systemImage: "shippingbox.fill", tint: .orange)
                    RoutineFactPill(title: "Missed", value: medication.missedDoseSummary, systemImage: "clock.badge.exclamationmark", tint: .red)
                }

                VStack(alignment: .leading, spacing: 10) {
                    RoutineFactPill(title: "Med", value: medication.reminderSummary, systemImage: "bell.fill", tint: .teal)
                    RoutineFactPill(title: "Refill", value: medication.refillSummary, systemImage: "shippingbox.fill", tint: .orange)
                    RoutineFactPill(title: "Missed", value: medication.missedDoseSummary, systemImage: "clock.badge.exclamationmark", tint: .red)
                }
            }

            if !medication.sideEffectNotes.isBlank {
                Label(medication.sideEffectSummary, systemImage: "heart.text.square.fill")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let adherenceNudge = medication.adherenceNudge {
                Label(adherenceNudge, systemImage: "person.crop.circle.badge.exclamationmark")
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 12) {
                Button {
                    markMissed()
                } label: {
                    Label("Mark Missed", systemImage: "exclamationmark.circle")
                        .frame(maxWidth: .infinity, minHeight: 48)
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("Mark \(medication.displayName) Missed")

                Button {
                    editAction()
                } label: {
                    Label("Edit", systemImage: "pencil")
                        .frame(maxWidth: .infinity, minHeight: 48)
                }
                .buttonStyle(.glassProminent)
                .accessibilityIdentifier("Edit \(medication.displayName)")
            }
        }
        .padding(18)
        .background(.regularMaterial, in: .rect(cornerRadius: featured ? 30 : 26))
        .overlay {
            RoundedRectangle(cornerRadius: featured ? 30 : 26, style: .continuous)
                .stroke((featured ? Color.mint : Color.white).opacity(featured ? 0.26 : 0.18), lineWidth: 1)
        }
        .glassEffect(.regular.tint((featured ? Color.mint : Color.teal).opacity(featured ? 0.12 : 0.08)), in: .rect(cornerRadius: featured ? 30 : 26))
    }
}

private struct LabAppointmentCard: View {
    @Bindable var appointment: LabAppointmentReminder
    let editAction: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 5) {
                    Label(appointment.displayLocation, systemImage: "cross.vial.fill")
                        .font(.headline.weight(.bold))
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(.teal)

                    Text(appointment.dateSummary)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Text(appointment.statusSummary)
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background((appointment.isCompleted ? Color.secondary : Color.teal).opacity(0.14), in: .capsule)
                    .foregroundStyle(appointment.isCompleted ? Color.secondary : Color.teal)
            }

            if !appointment.notes.isBlank {
                Text(appointment.notes)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 10) {
                RoutineFactPill(title: "Reminder", value: appointment.reminderSummary, systemImage: "bell.fill", tint: .teal)

                Button {
                    editAction()
                } label: {
                    Label("Edit", systemImage: "pencil")
                        .frame(maxWidth: .infinity, minHeight: 48)
                }
                .buttonStyle(.glassProminent)
            }
        }
        .padding(18)
        .background(.regularMaterial, in: .rect(cornerRadius: 26))
        .overlay {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(.white.opacity(0.18), lineWidth: 1)
        }
    }
}

private struct RoutineFactPill: View {
    let title: String
    let value: String
    let systemImage: String
    let tint: Color

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: systemImage)
                .font(.caption.weight(.bold))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(tint)

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.caption.weight(.bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular.tint(tint.opacity(0.09)), in: .capsule)
        .accessibilityElement(children: .combine)
    }
}

private struct EmptyRoutineState: View {
    let title: String
    let subtitle: String
    let systemImage: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: systemImage)
                .font(.headline.weight(.semibold))
                .symbolRenderingMode(.hierarchical)
            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: .rect(cornerRadius: 26))
        .overlay {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(.white.opacity(0.18), lineWidth: 1)
        }
    }
}

private extension AICareBriefKind {
    var systemImage: String {
        switch self {
        case .erBrief:
            "cross.case.fill"
        case .clinicVisitSummary:
            "calendar.badge.clock"
        case .medicationSummary:
            "pills.fill"
        case .schoolWorkLetter:
            "doc.text.fill"
        case .hematologistQuestions:
            "questionmark.bubble.fill"
        case .labExplanation:
            "cross.vial.fill"
        case .caregiverHandoff:
            "person.2.fill"
        }
    }

    var tint: Color {
        switch self {
        case .erBrief:
            .red
        case .clinicVisitSummary:
            .teal
        case .medicationSummary:
            .mint
        case .schoolWorkLetter:
            .indigo
        case .hematologistQuestions:
            .orange
        case .labExplanation:
            .cyan
        case .caregiverHandoff:
            .pink
        }
    }
}

private struct OutputActionLabel: View {
    let title: String
    let systemImage: String

    var body: some View {
        Label(title, systemImage: systemImage)
            .font(.headline)
            .frame(maxWidth: .infinity, minHeight: 72)
            .contentShape(.rect)
    }
}

private struct SectionHeader: View {
    let title: String
    let systemImage: String

    var body: some View {
        Label(title, systemImage: systemImage)
            .font(.headline.weight(.semibold))
            .foregroundStyle(.teal)
    }
}

private struct CriticalDataRow: View {
    let label: String
    let value: String

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline) {
                Text(label)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 16)
                Text(value)
                    .font(.body.weight(.medium))
                    .multilineTextAlignment(.trailing)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(label)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.body.weight(.medium))
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct ERPriorityPanel: View {
    let snapshot: ERPassportSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Critical at a glance", systemImage: "cross.case.fill")
                .font(.headline.weight(.bold))
                .foregroundStyle(.red)
                .symbolRenderingMode(.hierarchical)

            EmergencyFact(label: "Genotype", value: snapshot.genotype, isPriority: true)
            EmergencyFact(label: "Baseline hemoglobin", value: snapshot.baselineHemoglobin, isPriority: true)
            EmergencyFact(label: "Baseline oxygen saturation", value: snapshot.baselineOxygenSaturation, isPriority: true)
            EmergencyFact(label: "Allergies", value: snapshot.allergies, isPriority: true)
            EmergencyFact(label: "Current medications", value: snapshot.currentMedications, isPriority: true)
        }
        .padding(20)
        .background(.regularMaterial, in: .rect(cornerRadius: 30))
        .overlay {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .stroke(.red.opacity(0.24), lineWidth: 1)
        }
        .glassEffect(.regular.tint(.red.opacity(0.12)), in: .rect(cornerRadius: 30))
    }
}

private struct EmergencyGlassSection<Content: View>: View {
    let title: String
    let systemImage: String
    private let content: Content

    init(title: String, systemImage: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.systemImage = systemImage
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: title, systemImage: systemImage)
            content
        }
        .padding(18)
        .background(.regularMaterial, in: .rect(cornerRadius: 26))
        .overlay {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(.white.opacity(0.18), lineWidth: 1)
        }
    }
}

private struct EmergencyFact: View {
    let label: String
    let value: String
    var isPriority = false

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label)
                .font(isPriority ? .headline.weight(.semibold) : .subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(value)
                .font(isPriority ? .title3.weight(.bold) : .body.weight(.medium))
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

private struct PDFPagePreview: View {
    @Bindable var profile: PassportProfile

    var body: some View {
        let snapshot = profile.erSnapshot

        VStack(alignment: .leading, spacing: 14) {
            Text("Emergency Passport")
                .font(.title.weight(.bold))
            Text("Sickle Cell Disease emergency profile")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Divider()

            CriticalDataRow(label: "Genotype", value: snapshot.genotype)
            CriticalDataRow(label: "Baseline hemoglobin", value: snapshot.baselineHemoglobin)
            CriticalDataRow(label: "Baseline SpO2", value: snapshot.baselineOxygenSaturation)
            CriticalDataRow(label: "Allergies", value: snapshot.allergies)
            CriticalDataRow(label: "Medications", value: snapshot.currentMedications)
            CriticalDataRow(label: "Clinic", value: snapshot.hematologist)
            CriticalDataRow(label: "Caregiver", value: snapshot.caregiver)
            CriticalDataRow(label: "Usually works", value: snapshot.usuallyWorks)
            CriticalDataRow(label: "Avoid / adverse", value: snapshot.adverseReactions)
        }
        .padding(24)
        .background(.white, in: .rect(cornerRadius: 20))
        .foregroundStyle(.black)
        .shadow(color: .black.opacity(0.08), radius: 18, y: 8)
    }
}

private extension String {
    var isBlank: Bool {
        trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

#Preview {
    let profile = PassportProfile(
        genotype: .hbSS,
        baselineHemoglobin: "8.2",
        baselineOxygenSaturation: "97",
        hematologistName: "Dr. Morgan Lee",
        clinicName: "Red Cell Clinic",
        clinicPhone: "(555) 010-2211",
        caregiverName: "Avery",
        caregiverRelationship: "Parent",
        caregiverPhone: "(555) 010-4400",
        currentMedications: "Hydroxyurea, folic acid",
        allergies: "Morphine causes severe itching",
        hasAcuteChestSyndrome: true,
        preferredHospitalName: "City Medical Center",
        pharmacyName: "Main Street Pharmacy",
        usuallyWorks: "IV fluids, ketorolac, hydromorphone plan in chart",
        adverseReactions: "Avoid morphine when possible"
    )

    NavigationStack {
        PassportHomeView(profile: profile)
    }
}
