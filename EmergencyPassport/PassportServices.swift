import AVFoundation
import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation
import SwiftUI
import UIKit

struct PassportShareLink: Equatable, Identifiable {
    let url: URL
    let expiresAt: Date

    var id: String { url.absoluteString }
}

protocol PassportShareService {
    @MainActor
    func createShareLink(for profile: PassportProfile, expiresIn: TimeInterval) async throws -> PassportShareLink
}

struct MockPassportShareService: PassportShareService {
    var now: () -> Date = { .now }

    func createShareLink(for profile: PassportProfile, expiresIn: TimeInterval = 60 * 60 * 24) async throws -> PassportShareLink {
        let expiration = now().addingTimeInterval(expiresIn)
        var components = URLComponents()
        components.scheme = "https"
        components.host = "mock.redcellsystems.local"
        components.path = "/passports/\(profile.id.uuidString)"
        components.queryItems = [
            URLQueryItem(name: "expires", value: ISO8601DateFormatter().string(from: expiration))
        ]

        guard let url = components.url else {
            throw PassportShareError.invalidMockURL
        }

        return PassportShareLink(url: url, expiresAt: expiration)
    }
}

enum PassportShareError: Error {
    case invalidMockURL
}

struct PassportQRCodeService {
    private let context = CIContext()
    private let filter = CIFilter.qrCodeGenerator()

    func makeQRCodeImage(from text: String) -> UIImage? {
        guard let data = text.data(using: .utf8) else {
            return nil
        }

        filter.message = data
        filter.correctionLevel = "M"

        guard let outputImage = filter.outputImage else {
            return nil
        }

        let scaledImage = outputImage.transformed(by: CGAffineTransform(scaleX: 12, y: 12))
        guard let cgImage = context.createCGImage(scaledImage, from: scaledImage.extent) else {
            return nil
        }

        return UIImage(cgImage: cgImage)
    }
}

struct PassportPDFService {
    @MainActor
    func makePDFData(for profile: PassportProfile) -> Data {
        let pageBounds = CGRect(x: 0, y: 0, width: 612, height: 792)
        let renderer = UIGraphicsPDFRenderer(bounds: pageBounds)
        let snapshot = profile.erSnapshot

        return renderer.pdfData { context in
            context.beginPage()

            let margin: CGFloat = 40
            var y: CGFloat = 44

            draw("Emergency Passport", at: CGPoint(x: margin, y: y), size: 30, weight: .bold)
            y += 38
            draw("Sickle Cell Disease emergency profile", at: CGPoint(x: margin, y: y), size: 14, color: .secondaryLabel)
            y += 34

            drawSectionTitle("Critical", atY: y, margin: margin)
            y += 25
            y = drawRows([
                ("Genotype", snapshot.genotype),
                ("Baseline hemoglobin", snapshot.baselineHemoglobin),
                ("Baseline oxygen saturation", snapshot.baselineOxygenSaturation),
                ("Allergies", snapshot.allergies),
                ("Current medications", snapshot.currentMedications)
            ], y: y, margin: margin)

            y += 16
            drawSectionTitle("Contacts", atY: y, margin: margin)
            y += 25
            y = drawRows([
                ("Hematologist / clinic", snapshot.hematologist),
                ("Clinic phone", snapshot.clinicPhone),
                ("Caregiver", snapshot.caregiver),
                ("Caregiver phone", snapshot.caregiverPhone),
                ("Preferred hospital", snapshot.preferredHospital),
                ("Pharmacy", snapshot.pharmacy)
            ], y: y, margin: margin)

            y += 16
            drawSectionTitle("Care Pattern", atY: y, margin: margin)
            y += 25
            y = drawRows([
                ("History", snapshot.historySummary),
                ("Transfusion history", snapshot.transfusionHistory),
                ("What usually works", snapshot.usuallyWorks),
                ("What has not worked / adverse reactions", snapshot.adverseReactions)
            ], y: y, margin: margin)

            let footer = "Patient-managed record. Not medical advice, diagnosis, prescribing, or triage."
            draw(footer, at: CGPoint(x: margin, y: pageBounds.height - 54), size: 10, color: .secondaryLabel)
        }
    }

    private func drawSectionTitle(_ text: String, atY y: CGFloat, margin: CGFloat) {
        draw(text.uppercased(), at: CGPoint(x: margin, y: y), size: 11, weight: .semibold, color: .systemTeal)
    }

    private func drawRows(_ rows: [(String, String)], y startY: CGFloat, margin: CGFloat) -> CGFloat {
        var y = startY
        for row in rows {
            draw(row.0, at: CGPoint(x: margin, y: y), size: 10, weight: .semibold, color: .secondaryLabel)
            draw(row.1, at: CGPoint(x: margin + 172, y: y), size: 11, color: .label, maxWidth: 352)
            y += 28
        }
        return y
    }

    private func draw(
        _ text: String,
        at point: CGPoint,
        size: CGFloat,
        weight: UIFont.Weight = .regular,
        color: UIColor = .label,
        maxWidth: CGFloat = 520
    ) {
        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.lineBreakMode = .byTruncatingTail
        paragraphStyle.maximumLineHeight = size * 1.25

        let attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: size, weight: weight),
            .foregroundColor: color,
            .paragraphStyle: paragraphStyle
        ]

        NSString(string: text).draw(
            with: CGRect(x: point.x, y: point.y, width: maxWidth, height: size * 2.5),
            options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine],
            attributes: attributes,
            context: nil
        )
    }
}

@MainActor
@Observable
final class CrisisVoiceNoteRecorder {
    private(set) var isRecording = false
    private(set) var elapsedTime: TimeInterval = 0
    var errorMessage: String?

    private var recorder: AVAudioRecorder?
    private var timerTask: Task<Void, Never>?

    func startRecording(for entry: CrisisLogEntry) async {
        guard !isRecording else { return }

        let hasPermission = await requestMicrophonePermission()
        guard hasPermission else {
            errorMessage = "Microphone access is needed to record a crisis voice note."
            return
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .spokenAudio, options: [.defaultToSpeaker])
            try session.setActive(true)

            let url = voiceNoteURL(for: entry)
            let settings: [String: Any] = [
                AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                AVSampleRateKey: 44_100,
                AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
            ]

            let recorder = try AVAudioRecorder(url: url, settings: settings)
            recorder.isMeteringEnabled = true
            recorder.record()

            self.recorder = recorder
            elapsedTime = 0
            errorMessage = nil
            isRecording = true
            entry.voiceNoteURLString = url.absoluteString
            entry.voiceNoteDuration = 0
            entry.markUpdated()

            timerTask?.cancel()
            timerTask = Task { @MainActor [weak self, weak entry] in
                while !Task.isCancelled {
                    try? await Task.sleep(for: .milliseconds(250))
                    guard let self, self.isRecording else { return }
                    let currentTime = self.recorder?.currentTime ?? 0
                    self.elapsedTime = currentTime
                    entry?.voiceNoteDuration = currentTime
                    entry?.markUpdated()
                }
            }
        } catch {
            errorMessage = "Voice note recording could not start."
            stopRecording(for: entry)
        }
    }

    func stopRecording(for entry: CrisisLogEntry) {
        guard isRecording else { return }

        recorder?.stop()
        entry.voiceNoteDuration = max(entry.voiceNoteDuration, recorder?.currentTime ?? elapsedTime)
        entry.markUpdated()
        recorder = nil
        timerTask?.cancel()
        timerTask = nil
        isRecording = false
        try? AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])
    }

    func deleteRecording(for entry: CrisisLogEntry) {
        stopRecording(for: entry)

        if let url = URL(string: entry.voiceNoteURLString), url.isFileURL {
            try? FileManager.default.removeItem(at: url)
        }

        entry.voiceNoteURLString = ""
        entry.voiceNoteDuration = 0
        elapsedTime = 0
        entry.markUpdated()
    }

    private func requestMicrophonePermission() async -> Bool {
        await withCheckedContinuation { continuation in
            AVAudioApplication.requestRecordPermission { granted in
                continuation.resume(returning: granted)
            }
        }
    }

    private func voiceNoteURL(for entry: CrisisLogEntry) -> URL {
        FileManager.default.temporaryDirectory
            .appending(path: "Crisis-Voice-Note-\(entry.id.uuidString).m4a")
    }
}

struct AICareBriefContext {
    let profile: PassportProfile
    let crisisLogs: [CrisisLogEntry]
    let medications: [MedicationRoutineItem]
    let labAppointments: [LabAppointmentReminder]
}

protocol AICareBriefService {
    @MainActor
    func generate(kind: AICareBriefKind, context: AICareBriefContext) -> String

    @MainActor
    func respond(to message: String, context: AICareBriefContext) -> String
}

struct MockAICareBriefService: AICareBriefService {
    private let guardrail = "Boundary: this draft summarizes, organizes, explains, or drafts only. It does not diagnose, prescribe, recommend dose changes, or decide whether emergency care is needed."

    func generate(kind: AICareBriefKind, context: AICareBriefContext) -> String {
        switch kind {
        case .erBrief:
            erBrief(context)
        case .clinicVisitSummary:
            clinicVisitSummary(context)
        case .medicationSummary:
            medicationSummary(context)
        case .schoolWorkLetter:
            schoolWorkLetter(context)
        case .hematologistQuestions:
            hematologistQuestions(context)
        case .labExplanation:
            labExplanation(context)
        case .caregiverHandoff:
            caregiverHandoff(context)
        }
    }

    func respond(to message: String, context: AICareBriefContext) -> String {
        let lowercased = message.lowercased()

        if lowercased.contains("should i go") || lowercased.contains("go to the er") || lowercased.contains("emergency room") || lowercased.contains("change") && lowercased.contains("dose") || lowercased.contains("diagnose") {
            return """
            I can't decide whether you need emergency care, diagnose symptoms, prescribe, or recommend dose changes.

            I can help organize what you've recorded into a note for your care team or ER staff. If you are unsure what to do now, use your existing care plan or contact your care team/emergency services.
            """
        }

        if lowercased.contains("er") {
            return erBrief(context)
        }
        if lowercased.contains("clinic") || lowercased.contains("appointment") || lowercased.contains("crisis") {
            return clinicVisitSummary(context)
        }
        if lowercased.contains("med") || lowercased.contains("dose") || lowercased.contains("adherence") || lowercased.contains("missed") {
            return medicationSummary(context)
        }
        if lowercased.contains("school") || lowercased.contains("work") || lowercased.contains("letter") {
            return schoolWorkLetter(context)
        }
        if lowercased.contains("question") || lowercased.contains("hematologist") {
            return hematologistQuestions(context)
        }
        if lowercased.contains("lab") || lowercased.contains("hemoglobin") {
            return labExplanation(context)
        }
        if lowercased.contains("caregiver") || lowercased.contains("handoff") {
            return caregiverHandoff(context)
        }

        return """
        I can help turn your saved passport, crisis log, medication routine, and lab reminders into one of these bounded drafts:

        - ER brief
        - Clinic visit summary
        - Medication summary
        - School/work letter
        - Questions for hematologist
        - Plain-English lab explanation
        - Caregiver handoff

        \(guardrail)
        """
    }

    private func erBrief(_ context: AICareBriefContext) -> String {
        let snapshot = context.profile.erSnapshot

        return """
        ER brief: Here is what the ER should know.

        Critical SCD context
        - Genotype: \(snapshot.genotype)
        - Baseline hemoglobin: \(snapshot.baselineHemoglobin)
        - Baseline oxygen saturation: \(snapshot.baselineOxygenSaturation)
        - Allergies: \(snapshot.allergies)
        - Current medications: \(snapshot.currentMedications)
        - History: \(snapshot.historySummary)

        Care team and contacts
        - Hematologist / clinic: \(snapshot.hematologist)
        - Clinic phone: \(snapshot.clinicPhone)
        - Caregiver: \(snapshot.caregiver)
        - Caregiver phone: \(snapshot.caregiverPhone)
        - Preferred hospital: \(snapshot.preferredHospital)

        Personal care pattern
        - What usually works: \(snapshot.usuallyWorks)
        - What has not worked / adverse reactions: \(snapshot.adverseReactions)

        Recent crisis context
        \(recentCrisisBullets(context.crisisLogs))

        \(guardrail)
        """
    }

    private func clinicVisitSummary(_ context: AICareBriefContext) -> String {
        let completed = context.crisisLogs.filter { $0.status == .completed }
        let severe = completed.filter { $0.painSeverity >= 7 }

        return """
        Clinic visit summary: crisis history since last appointment.

        Pattern overview
        - Completed crisis logs: \(completed.count)
        - Episodes logged as 7/10 or higher: \(severe.count)
        - Common pain locations: \(commonValues(completed.flatMap(\.painLocations).map(\.rawValue)))
        - Suspected triggers recorded: \(commonValues(completed.map(\.triggerSummary)))

        Recent episodes
        \(recentCrisisBullets(completed))

        Notes to review with care team
        - Whether current pain plan documentation is complete.
        - Whether recent triggers or missed reminders suggest adherence support strategies.
        - Whether side-effect notes or lab timing should be reviewed.

        \(guardrail)
        """
    }

    private func medicationSummary(_ context: AICareBriefContext) -> String {
        let missedCount = context.medications.reduce(0) { $0 + $1.missedDoseCount }
        let medications = context.medications.isEmpty
            ? "- No medication routines recorded"
            : context.medications.map { medication in
                "- \(medication.displayName): \(medication.reminderSummary), \(medication.refillSummary), \(medication.missedDoseSummary). Side effects: \(medication.sideEffectSummary)"
            }.joined(separator: "\n")

        let nudge = missedCount >= 3
            ? "\n\nAdherence note\n\(MedicationRoutineItem.adherenceNudge)"
            : ""

        return """
        Medication summary: adherence and missed-dose pattern.

        Medication routines
        \(medications)

        Total missed reminders logged: \(missedCount)\(nudge)

        \(guardrail)
        """
    }

    private func schoolWorkLetter(_ context: AICareBriefContext) -> String {
        """
        School/work letter draft.

        To whom it may concern,

        I am sharing this note to document that I live with Sickle Cell Disease and may periodically experience pain crises or medical appointments that affect attendance, schedule flexibility, or physical activity. During these episodes, I may need time to follow my care plan, contact my care team, attend appointments, or recover.

        Recent self-tracked context:
        - Crisis logs recorded: \(context.crisisLogs.filter { $0.status == .completed }.count)
        - Lab reminders on file: \(context.labAppointments.filter { !$0.isCompleted }.count)
        - Medication routines tracked: \(context.medications.count)

        Please consider reasonable flexibility for health-related needs. This letter is a patient-managed draft and can be reviewed or replaced by documentation from my care team.

        \(guardrail)
        """
    }

    private func hematologistQuestions(_ context: AICareBriefContext) -> String {
        """
        Questions for hematologist.

        - Can we review my recent crisis log pattern and whether my pain plan documentation is current?
        - Are there crisis triggers in my notes that I should track more consistently?
        - Are my medication reminder and missed-dose notes useful for discussing adherence strategies?
        - Are any side-effect notes important to review?
        - Are there labs I should understand better based on my baseline hemoglobin or recent appointment plan?
        - Is my ER brief missing anything you would want emergency clinicians to know?

        Context available in the app:
        - Crisis logs: \(context.crisisLogs.filter { $0.status == .completed }.count)
        - Medication routines: \(context.medications.count)
        - Lab reminders: \(context.labAppointments.count)

        \(guardrail)
        """
    }

    private func labExplanation(_ context: AICareBriefContext) -> String {
        let snapshot = context.profile.erSnapshot
        let labs = context.labAppointments.isEmpty
            ? "- No lab appointments recorded yet."
            : context.labAppointments.map { "- \($0.displayLocation): \($0.dateSummary), \($0.statusSummary.lowercased()), \($0.reminderSummary.lowercased())." }.joined(separator: "\n")

        return """
        Plain-English lab explanation.

        Recorded baseline context
        - Baseline hemoglobin: \(snapshot.baselineHemoglobin)
        - Baseline oxygen saturation: \(snapshot.baselineOxygenSaturation)

        Lab appointments
        \(labs)

        Plain-English framing
        Hemoglobin and oxygen saturation are context values your care team may compare against current measurements. This app can help you keep the baseline and appointment notes organized, but it cannot interpret whether a value is dangerous or decide what care is needed.

        \(guardrail)
        """
    }

    private func caregiverHandoff(_ context: AICareBriefContext) -> String {
        let snapshot = context.profile.erSnapshot

        return """
        Caregiver handoff summary.

        Key contacts
        - Hematologist / clinic: \(snapshot.hematologist)
        - Clinic phone: \(snapshot.clinicPhone)
        - Preferred hospital: \(snapshot.preferredHospital)
        - Pharmacy: \(snapshot.pharmacy)

        What to know
        - Genotype: \(snapshot.genotype)
        - Allergies: \(snapshot.allergies)
        - Current medications: \(snapshot.currentMedications)
        - What usually works: \(snapshot.usuallyWorks)
        - What has not worked / adverse reactions: \(snapshot.adverseReactions)

        Recent tracking
        - Crisis logs: \(context.crisisLogs.filter { $0.status == .completed }.count)
        - Medication routines: \(context.medications.count)
        - Upcoming lab reminders: \(context.labAppointments.filter { !$0.isCompleted }.count)

        \(guardrail)
        """
    }

    private func recentCrisisBullets(_ logs: [CrisisLogEntry]) -> String {
        let completed = logs
            .filter { $0.status == .completed }
            .sorted { $0.startTime > $1.startTime }
            .prefix(3)

        guard !completed.isEmpty else {
            return "- No completed crisis logs recorded."
        }

        return completed.map { log in
            "- \(log.startTime.formatted(date: .abbreviated, time: .shortened)): pain \(log.painSeverityLabel), location \(log.painLocationSummary), trigger \(log.triggerSummary), ER visit \(log.erVisit.rawValue.lowercased()), hospitalized \(log.hospitalization.rawValue.lowercased())."
        }.joined(separator: "\n")
    }

    private func commonValues(_ values: [String]) -> String {
        let usefulValues = values.filter { !$0.isBlank && $0 != "No trigger recorded" }
        guard !usefulValues.isEmpty else { return "Not enough data yet" }

        let groupedValues = Dictionary(grouping: usefulValues) { value in
            value
        }
        let countedValues: [(key: String, value: Int)] = groupedValues.map { key, values in
            (key: key, value: values.count)
        }
        let counts = countedValues
            .sorted { lhs, rhs in
                lhs.value == rhs.value ? lhs.key < rhs.key : lhs.value > rhs.value
            }
            .prefix(3)

        return counts.map { "\($0.key) (\($0.value))" }.joined(separator: ", ")
    }
}

private extension String {
    var isBlank: Bool {
        trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}
