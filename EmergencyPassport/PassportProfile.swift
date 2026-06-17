import Foundation
import SwiftData

enum PassportGenotype: String, CaseIterable, Identifiable, Codable {
    case unknown = "Unknown"
    case hbSS = "HbSS"
    case hbSC = "HbSC"
    case hbSBetaZero = "HbS beta-zero thalassemia"
    case hbSBetaPlus = "HbS beta-plus thalassemia"
    case other = "Other"

    var id: String { rawValue }
}

enum CrisisLogStatus: String, CaseIterable, Identifiable, Codable {
    case draft = "Draft"
    case completed = "Completed"

    var id: String { rawValue }
}

enum CrisisBinaryAnswer: String, CaseIterable, Identifiable, Codable {
    case notRecorded = "Not recorded"
    case no = "No"
    case yes = "Yes"

    var id: String { rawValue }
}

enum CrisisHydration: String, CaseIterable, Identifiable, Codable {
    case notRecorded = "Not recorded"
    case low = "Low"
    case okay = "Okay"
    case good = "Good"

    var id: String { rawValue }
}

enum CrisisSleep: String, CaseIterable, Identifiable, Codable {
    case notRecorded = "Not recorded"
    case poor = "Poor"
    case okay = "Okay"
    case good = "Good"

    var id: String { rawValue }
}

enum CrisisStress: String, CaseIterable, Identifiable, Codable {
    case notRecorded = "Not recorded"
    case low = "Low"
    case medium = "Medium"
    case high = "High"

    var id: String { rawValue }
}

enum CrisisMenstruationContext: String, CaseIterable, Identifiable, Codable {
    case notRelevant = "Not relevant"
    case maybeRelated = "May be related"
    case current = "Currently menstruating"

    var id: String { rawValue }
}

enum PainLocation: String, CaseIterable, Identifiable, Codable {
    case head = "Head"
    case chest = "Chest"
    case abdomen = "Abdomen"
    case back = "Back"
    case arms = "Arms"
    case legs = "Legs"
    case handsFeet = "Hands / feet"
    case other = "Other"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .head:
            "brain.head.profile"
        case .chest:
            "lungs.fill"
        case .abdomen:
            "figure.core.training"
        case .back:
            "figure.strengthtraining.traditional"
        case .arms:
            "figure.arms.open"
        case .legs:
            "figure.walk"
        case .handsFeet:
            "hand.raised.fill"
        case .other:
            "mappin.and.ellipse"
        }
    }
}

struct ERPassportSnapshot: Equatable {
    let genotype: String
    let baselineHemoglobin: String
    let baselineOxygenSaturation: String
    let hematologist: String
    let clinicPhone: String
    let caregiver: String
    let caregiverPhone: String
    let allergies: String
    let currentMedications: String
    let transfusionHistory: String
    let historySummary: String
    let preferredHospital: String
    let pharmacy: String
    let usuallyWorks: String
    let adverseReactions: String
}

@Model
final class CrisisLogEntry {
    var id: UUID
    var profileID: UUID
    var painSeverity: Int
    var painLocationsRaw: String
    var startTime: Date
    var suspectedTrigger: String
    var medsTaken: String
    var hydrationRaw: String
    var sleepRaw: String
    var stressRaw: String
    var illnessOrInfection: Bool
    var temperatureColdExposure: Bool
    var menstruationContextRaw: String
    var erVisitRaw: String
    var hospitalizationRaw: String
    var outcome: String
    var doctorNotes: String
    var voiceNoteURLString: String
    var voiceNoteDuration: TimeInterval
    var statusRaw: String
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        profileID: UUID,
        painSeverity: Int = -1,
        painLocations: [PainLocation] = [],
        startTime: Date = .now,
        suspectedTrigger: String = "",
        medsTaken: String = "",
        hydration: CrisisHydration = .notRecorded,
        sleep: CrisisSleep = .notRecorded,
        stress: CrisisStress = .notRecorded,
        illnessOrInfection: Bool = false,
        temperatureColdExposure: Bool = false,
        menstruationContext: CrisisMenstruationContext = .notRelevant,
        erVisit: CrisisBinaryAnswer = .notRecorded,
        hospitalization: CrisisBinaryAnswer = .notRecorded,
        outcome: String = "",
        doctorNotes: String = "",
        voiceNoteURLString: String = "",
        voiceNoteDuration: TimeInterval = 0,
        status: CrisisLogStatus = .draft,
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.profileID = profileID
        self.painSeverity = painSeverity
        self.painLocationsRaw = Self.encode(painLocations)
        self.startTime = startTime
        self.suspectedTrigger = suspectedTrigger
        self.medsTaken = medsTaken
        self.hydrationRaw = hydration.rawValue
        self.sleepRaw = sleep.rawValue
        self.stressRaw = stress.rawValue
        self.illnessOrInfection = illnessOrInfection
        self.temperatureColdExposure = temperatureColdExposure
        self.menstruationContextRaw = menstruationContext.rawValue
        self.erVisitRaw = erVisit.rawValue
        self.hospitalizationRaw = hospitalization.rawValue
        self.outcome = outcome
        self.doctorNotes = doctorNotes
        self.voiceNoteURLString = voiceNoteURLString
        self.voiceNoteDuration = voiceNoteDuration
        self.statusRaw = status.rawValue
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    var status: CrisisLogStatus {
        get { CrisisLogStatus(rawValue: statusRaw) ?? .draft }
        set {
            statusRaw = newValue.rawValue
            markUpdated()
        }
    }

    var hydration: CrisisHydration {
        get { CrisisHydration(rawValue: hydrationRaw) ?? .notRecorded }
        set {
            hydrationRaw = newValue.rawValue
            markUpdated()
        }
    }

    var sleep: CrisisSleep {
        get { CrisisSleep(rawValue: sleepRaw) ?? .notRecorded }
        set {
            sleepRaw = newValue.rawValue
            markUpdated()
        }
    }

    var stress: CrisisStress {
        get { CrisisStress(rawValue: stressRaw) ?? .notRecorded }
        set {
            stressRaw = newValue.rawValue
            markUpdated()
        }
    }

    var menstruationContext: CrisisMenstruationContext {
        get { CrisisMenstruationContext(rawValue: menstruationContextRaw) ?? .notRelevant }
        set {
            menstruationContextRaw = newValue.rawValue
            markUpdated()
        }
    }

    var erVisit: CrisisBinaryAnswer {
        get { CrisisBinaryAnswer(rawValue: erVisitRaw) ?? .notRecorded }
        set {
            erVisitRaw = newValue.rawValue
            markUpdated()
        }
    }

    var hospitalization: CrisisBinaryAnswer {
        get { CrisisBinaryAnswer(rawValue: hospitalizationRaw) ?? .notRecorded }
        set {
            hospitalizationRaw = newValue.rawValue
            markUpdated()
        }
    }

    var painLocations: [PainLocation] {
        get { Self.decode(painLocationsRaw) }
        set {
            painLocationsRaw = Self.encode(newValue)
            markUpdated()
        }
    }

    var hasVoiceNote: Bool {
        !voiceNoteURLString.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var painSeverityLabel: String {
        painSeverity >= 0 ? "\(painSeverity)/10" : "Not recorded"
    }

    var painLocationSummary: String {
        let locations = painLocations.map(\.rawValue)
        return locations.isEmpty ? "No location recorded" : locations.joined(separator: ", ")
    }

    var triggerSummary: String {
        suspectedTrigger.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "No trigger recorded" : suspectedTrigger
    }

    var isReadyToComplete: Bool {
        painSeverity >= 0 && !painLocations.isEmpty
    }

    var completedCaptureCount: Int {
        [
            painSeverity >= 0,
            !painLocations.isEmpty,
            !suspectedTrigger.isBlank,
            !medsTaken.isBlank,
            hydration != .notRecorded,
            sleep != .notRecorded,
            stress != .notRecorded,
            erVisit != .notRecorded,
            hospitalization != .notRecorded,
            !outcome.isBlank || !doctorNotes.isBlank || hasVoiceNote
        ].filter { $0 }.count
    }

    var totalCaptureCount: Int { 10 }

    var completionFraction: Double {
        Double(completedCaptureCount) / Double(totalCaptureCount)
    }

    func togglePainLocation(_ location: PainLocation) {
        var selected = painLocations
        if selected.contains(location) {
            selected.removeAll { $0 == location }
        } else {
            selected.append(location)
        }
        painLocations = selected
    }

    func markUpdated() {
        updatedAt = .now
    }

    func markCompleted() {
        status = .completed
        markUpdated()
    }

    static func encode(_ locations: [PainLocation]) -> String {
        locations.map(\.rawValue).joined(separator: "|")
    }

    static func decode(_ rawValue: String) -> [PainLocation] {
        rawValue
            .split(separator: "|")
            .compactMap { PainLocation(rawValue: String($0)) }
    }
}

@Model
final class MedicationRoutineItem {
    static let adherenceNudge = "You have missed several reminders. Consider discussing adherence strategies with your care team."

    var id: UUID
    var profileID: UUID
    var name: String
    var patientInstructions: String
    var isHydroxyurea: Bool
    var medicationReminderEnabled: Bool
    var medicationReminderTime: Date
    var refillReminderEnabled: Bool
    var refillDate: Date
    var sideEffectNotes: String
    var missedDoseDatesRaw: String
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        profileID: UUID,
        name: String = "",
        patientInstructions: String = "",
        isHydroxyurea: Bool = false,
        medicationReminderEnabled: Bool = false,
        medicationReminderTime: Date = .now,
        refillReminderEnabled: Bool = false,
        refillDate: Date = Calendar.current.date(byAdding: .day, value: 30, to: .now) ?? .now,
        sideEffectNotes: String = "",
        missedDoseDates: [Date] = [],
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.profileID = profileID
        self.name = name
        self.patientInstructions = patientInstructions
        self.isHydroxyurea = isHydroxyurea
        self.medicationReminderEnabled = medicationReminderEnabled
        self.medicationReminderTime = medicationReminderTime
        self.refillReminderEnabled = refillReminderEnabled
        self.refillDate = refillDate
        self.sideEffectNotes = sideEffectNotes
        self.missedDoseDatesRaw = Self.encode(missedDoseDates)
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    var displayName: String {
        name.isBlank ? "Medication" : name
    }

    var reminderSummary: String {
        medicationReminderEnabled
            ? "Reminder \(medicationReminderTime.formatted(date: .omitted, time: .shortened))"
            : "Reminder off"
    }

    var refillSummary: String {
        refillReminderEnabled
            ? "Refill \(refillDate.formatted(date: .abbreviated, time: .omitted))"
            : "Refill reminder off"
    }

    var sideEffectSummary: String {
        sideEffectNotes.isBlank ? "No side effects noted" : sideEffectNotes
    }

    var missedDoseDates: [Date] {
        get { Self.decode(missedDoseDatesRaw) }
        set {
            missedDoseDatesRaw = Self.encode(newValue)
            markUpdated()
        }
    }

    var missedDoseCount: Int {
        missedDoseDates.count
    }

    var missedDoseSummary: String {
        switch missedDoseCount {
        case 0:
            "No missed doses logged"
        case 1:
            "1 missed reminder"
        default:
            "\(missedDoseCount) missed reminders"
        }
    }

    var adherenceNudge: String? {
        missedDoseCount >= 3 ? Self.adherenceNudge : nil
    }

    func recordMissedDose(on date: Date = .now) {
        missedDoseDates = ([date] + missedDoseDates).sorted(by: >)
    }

    func clearMissedDoseHistory() {
        missedDoseDates = []
    }

    func markUpdated() {
        updatedAt = .now
    }

    static func encode(_ dates: [Date]) -> String {
        dates
            .map { String($0.timeIntervalSince1970) }
            .joined(separator: "|")
    }

    static func decode(_ rawValue: String) -> [Date] {
        rawValue
            .split(separator: "|")
            .compactMap { TimeInterval($0).map(Date.init(timeIntervalSince1970:)) }
            .sorted(by: >)
    }
}

@Model
final class LabAppointmentReminder {
    var id: UUID
    var profileID: UUID
    var appointmentDate: Date
    var location: String
    var notes: String
    var reminderEnabled: Bool
    var isCompleted: Bool
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        profileID: UUID,
        appointmentDate: Date = Calendar.current.date(byAdding: .day, value: 30, to: .now) ?? .now,
        location: String = "",
        notes: String = "",
        reminderEnabled: Bool = true,
        isCompleted: Bool = false,
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.profileID = profileID
        self.appointmentDate = appointmentDate
        self.location = location
        self.notes = notes
        self.reminderEnabled = reminderEnabled
        self.isCompleted = isCompleted
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    var displayLocation: String {
        location.isBlank ? "Lab appointment" : location
    }

    var dateSummary: String {
        appointmentDate.formatted(date: .abbreviated, time: .shortened)
    }

    var reminderSummary: String {
        reminderEnabled ? "Reminder on" : "Reminder off"
    }

    var statusSummary: String {
        isCompleted ? "Completed" : "Upcoming"
    }

    func markUpdated() {
        updatedAt = .now
    }
}

enum AICareBriefKind: String, CaseIterable, Identifiable, Codable {
    case erBrief = "ER brief"
    case clinicVisitSummary = "Clinic visit summary"
    case medicationSummary = "Medication summary"
    case schoolWorkLetter = "School / work letter"
    case hematologistQuestions = "Questions for hematologist"
    case labExplanation = "Plain-English lab explanation"
    case caregiverHandoff = "Caregiver handoff"

    var id: String { rawValue }

    var prompt: String {
        switch self {
        case .erBrief:
            "Here is what the ER should know."
        case .clinicVisitSummary:
            "Summarize crisis history since the last appointment."
        case .medicationSummary:
            "Summarize adherence and missed-dose pattern."
        case .schoolWorkLetter:
            "Draft a school or work letter."
        case .hematologistQuestions:
            "Draft questions for the hematologist."
        case .labExplanation:
            "Explain lab context in plain English."
        case .caregiverHandoff:
            "Draft a caregiver handoff summary."
        }
    }
}

enum AIChatRole: String, CaseIterable, Identifiable, Codable {
    case user = "User"
    case assistant = "Assistant"

    var id: String { rawValue }
}

@Model
final class AICareBriefRecord {
    var id: UUID
    var profileID: UUID
    var kindRaw: String
    var title: String
    var content: String
    var sourceNote: String
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        profileID: UUID,
        kind: AICareBriefKind,
        title: String = "",
        content: String = "",
        sourceNote: String = "",
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.profileID = profileID
        self.kindRaw = kind.rawValue
        self.title = title.isBlank ? kind.rawValue : title
        self.content = content
        self.sourceNote = sourceNote
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    var kind: AICareBriefKind {
        get { AICareBriefKind(rawValue: kindRaw) ?? .erBrief }
        set {
            kindRaw = newValue.rawValue
            title = newValue.rawValue
            markUpdated()
        }
    }

    var preview: String {
        content.isBlank ? "No draft yet" : content
    }

    func markUpdated() {
        updatedAt = .now
    }
}

@Model
final class AICareChatMessage {
    var id: UUID
    var profileID: UUID
    var roleRaw: String
    var text: String
    var createdAt: Date

    init(
        id: UUID = UUID(),
        profileID: UUID,
        role: AIChatRole,
        text: String,
        createdAt: Date = .now
    ) {
        self.id = id
        self.profileID = profileID
        self.roleRaw = role.rawValue
        self.text = text
        self.createdAt = createdAt
    }

    var role: AIChatRole {
        AIChatRole(rawValue: roleRaw) ?? .assistant
    }
}

@Model
final class PassportProfile {
    var id: UUID
    var genotypeRaw: String
    var baselineHemoglobin: String
    var baselineOxygenSaturation: String
    var hematologistName: String
    var clinicName: String
    var clinicPhone: String
    var caregiverName: String
    var caregiverRelationship: String
    var caregiverPhone: String
    var currentMedications: String
    var allergies: String
    var transfusionHistory: String
    var hasAcuteChestSyndrome: Bool
    var hasStroke: Bool
    var hasPriapism: Bool
    var hasKidneyDisease: Bool
    var hasSplenicIssues: Bool
    var painPlanDocumentName: String
    var preferredHospitalName: String
    var preferredHospitalAddress: String
    var insuranceCardName: String
    var pharmacyName: String
    var pharmacyPhone: String
    var usuallyWorks: String
    var adverseReactions: String
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        genotype: PassportGenotype = .unknown,
        baselineHemoglobin: String = "",
        baselineOxygenSaturation: String = "",
        hematologistName: String = "",
        clinicName: String = "",
        clinicPhone: String = "",
        caregiverName: String = "",
        caregiverRelationship: String = "",
        caregiverPhone: String = "",
        currentMedications: String = "",
        allergies: String = "",
        transfusionHistory: String = "",
        hasAcuteChestSyndrome: Bool = false,
        hasStroke: Bool = false,
        hasPriapism: Bool = false,
        hasKidneyDisease: Bool = false,
        hasSplenicIssues: Bool = false,
        painPlanDocumentName: String = "",
        preferredHospitalName: String = "",
        preferredHospitalAddress: String = "",
        insuranceCardName: String = "",
        pharmacyName: String = "",
        pharmacyPhone: String = "",
        usuallyWorks: String = "",
        adverseReactions: String = "",
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.genotypeRaw = genotype.rawValue
        self.baselineHemoglobin = baselineHemoglobin
        self.baselineOxygenSaturation = baselineOxygenSaturation
        self.hematologistName = hematologistName
        self.clinicName = clinicName
        self.clinicPhone = clinicPhone
        self.caregiverName = caregiverName
        self.caregiverRelationship = caregiverRelationship
        self.caregiverPhone = caregiverPhone
        self.currentMedications = currentMedications
        self.allergies = allergies
        self.transfusionHistory = transfusionHistory
        self.hasAcuteChestSyndrome = hasAcuteChestSyndrome
        self.hasStroke = hasStroke
        self.hasPriapism = hasPriapism
        self.hasKidneyDisease = hasKidneyDisease
        self.hasSplenicIssues = hasSplenicIssues
        self.painPlanDocumentName = painPlanDocumentName
        self.preferredHospitalName = preferredHospitalName
        self.preferredHospitalAddress = preferredHospitalAddress
        self.insuranceCardName = insuranceCardName
        self.pharmacyName = pharmacyName
        self.pharmacyPhone = pharmacyPhone
        self.usuallyWorks = usuallyWorks
        self.adverseReactions = adverseReactions
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    var genotype: PassportGenotype {
        get { PassportGenotype(rawValue: genotypeRaw) ?? .unknown }
        set {
            genotypeRaw = newValue.rawValue
            markUpdated()
        }
    }

    var completedCriticalFieldsCount: Int {
        criticalFieldValues.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.count
    }

    var totalCriticalFieldsCount: Int {
        criticalFieldValues.count
    }

    var completionFraction: Double {
        guard totalCriticalFieldsCount > 0 else { return 0 }
        return Double(completedCriticalFieldsCount) / Double(totalCriticalFieldsCount)
    }

    var completionSummary: String {
        "\(completedCriticalFieldsCount) of \(totalCriticalFieldsCount) critical fields"
    }

    var historySummary: String {
        var items: [String] = []
        if hasAcuteChestSyndrome { items.append("Acute chest syndrome") }
        if hasStroke { items.append("Stroke") }
        if hasPriapism { items.append("Priapism") }
        if hasKidneyDisease { items.append("Kidney disease") }
        if hasSplenicIssues { items.append("Splenic issues") }
        return items.isEmpty ? "No history recorded" : items.joined(separator: ", ")
    }

    var erSnapshot: ERPassportSnapshot {
        ERPassportSnapshot(
            genotype: display(genotypeRaw),
            baselineHemoglobin: display(baselineHemoglobin, suffix: baselineHemoglobin.isEmpty ? "" : " g/dL"),
            baselineOxygenSaturation: display(baselineOxygenSaturation, suffix: baselineOxygenSaturation.isEmpty ? "" : "%"),
            hematologist: display([hematologistName, clinicName].filter { !$0.isBlank }.joined(separator: ", ")),
            clinicPhone: display(clinicPhone),
            caregiver: display([caregiverName, caregiverRelationship].filter { !$0.isBlank }.joined(separator: ", ")),
            caregiverPhone: display(caregiverPhone),
            allergies: display(allergies),
            currentMedications: display(currentMedications),
            transfusionHistory: display(transfusionHistory),
            historySummary: historySummary,
            preferredHospital: display([preferredHospitalName, preferredHospitalAddress].filter { !$0.isBlank }.joined(separator: ", ")),
            pharmacy: display([pharmacyName, pharmacyPhone].filter { !$0.isBlank }.joined(separator: ", ")),
            usuallyWorks: display(usuallyWorks),
            adverseReactions: display(adverseReactions)
        )
    }

    func markUpdated() {
        updatedAt = .now
    }

    func qrPayloadJSON(expiringURL: URL? = nil) -> String {
        let snapshot = erSnapshot
        let payload: [String: String] = [
            "type": "red-cell-systems.emergency-passport",
            "profile_id": id.uuidString,
            "share_url": expiringURL?.absoluteString ?? "",
            "genotype": snapshot.genotype,
            "baseline_hemoglobin": snapshot.baselineHemoglobin,
            "baseline_oxygen_saturation": snapshot.baselineOxygenSaturation,
            "hematologist": snapshot.hematologist,
            "clinic_phone": snapshot.clinicPhone,
            "caregiver": snapshot.caregiver,
            "caregiver_phone": snapshot.caregiverPhone,
            "allergies": snapshot.allergies,
            "current_medications": snapshot.currentMedications,
            "history": snapshot.historySummary,
            "usually_works": snapshot.usuallyWorks,
            "adverse_reactions": snapshot.adverseReactions
        ]

        guard
            let data = try? JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys]),
            let json = String(data: data, encoding: .utf8)
        else {
            return payload.description
        }

        return json
    }

    private var criticalFieldValues: [String] {
        [
            genotype == .unknown ? "" : genotypeRaw,
            baselineHemoglobin,
            hematologistName,
            clinicPhone,
            caregiverName,
            caregiverPhone,
            allergies,
            currentMedications,
            preferredHospitalName,
            usuallyWorks,
            adverseReactions
        ]
    }

    private func display(_ value: String, suffix: String = "") -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Not recorded" : "\(trimmed)\(suffix)"
    }
}

private extension String {
    var isBlank: Bool {
        trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}
