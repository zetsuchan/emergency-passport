import Testing
import UIKit
@testable import EmergencyPassport

@Suite("Emergency Passport")
struct PassportProfileTests {
    @Test("Completion counts critical fields")
    func completionCountsCriticalFields() {
        let profile = PassportProfile()
        #expect(profile.completedCriticalFieldsCount == 0)

        profile.genotype = .hbSS
        profile.baselineHemoglobin = "8.1"
        profile.hematologistName = "Dr. Lee"
        profile.clinicPhone = "555-0101"
        profile.caregiverName = "Avery"
        profile.caregiverPhone = "555-0102"
        profile.allergies = "Morphine"
        profile.currentMedications = "Hydroxyurea"
        profile.preferredHospitalName = "City Medical Center"
        profile.usuallyWorks = "Existing pain plan"
        profile.adverseReactions = "Morphine itching"

        #expect(profile.completedCriticalFieldsCount == profile.totalCriticalFieldsCount)
        #expect(profile.completionFraction == 1.0)
    }

    @Test("ER snapshot formats missing and present values")
    func erSnapshotFormatsValues() {
        let profile = PassportProfile(
            genotype: .hbSC,
            baselineHemoglobin: "9.4",
            baselineOxygenSaturation: "98",
            hematologistName: "Dr. Singh",
            clinicName: "SCD Clinic",
            clinicPhone: "555-0123",
            hasStroke: true
        )

        let snapshot = profile.erSnapshot

        #expect(snapshot.genotype == "HbSC")
        #expect(snapshot.baselineHemoglobin == "9.4 g/dL")
        #expect(snapshot.baselineOxygenSaturation == "98%")
        #expect(snapshot.hematologist == "Dr. Singh, SCD Clinic")
        #expect(snapshot.historySummary == "Stroke")
        #expect(snapshot.allergies == "Not recorded")
    }

    @Test("Mock share links expire at requested interval")
    @MainActor
    func mockShareLinkExpiration() async throws {
        let fixedDate = Date(timeIntervalSince1970: 1_800_000_000)
        let profile = PassportProfile(id: UUID(uuidString: "11111111-1111-1111-1111-111111111111")!)
        let service = MockPassportShareService(now: { fixedDate })

        let link = try await service.createShareLink(for: profile, expiresIn: 600)

        #expect(link.url.absoluteString.contains("mock.redcellsystems.local/passports/11111111-1111-1111-1111-111111111111"))
        #expect(link.expiresAt == fixedDate.addingTimeInterval(600))
    }

    @Test("QR service produces an image")
    func qrServiceProducesImage() throws {
        let image = try #require(PassportQRCodeService().makeQRCodeImage(from: "Emergency Passport"))

        #expect(image.size.width > 0)
        #expect(image.size.height > 0)
    }

    @Test("PDF service produces non-empty one-page data")
    @MainActor
    func pdfServiceProducesData() {
        let profile = PassportProfile(
            genotype: .hbSS,
            baselineHemoglobin: "8.2",
            allergies: "Morphine"
        )

        let data = PassportPDFService().makePDFData(for: profile)

        #expect(data.count > 1_000)
        #expect(String(data: data.prefix(4), encoding: .ascii) == "%PDF")
    }

    @Test("Crisis log tracks required pain capture")
    func crisisLogTracksRequiredPainCapture() {
        let profileID = UUID(uuidString: "22222222-2222-2222-2222-222222222222")!
        let entry = CrisisLogEntry(profileID: profileID)

        #expect(entry.status == .draft)
        #expect(entry.painSeverityLabel == "Not recorded")
        #expect(entry.painLocationSummary == "No location recorded")
        #expect(entry.isReadyToComplete == false)

        entry.painSeverity = 8
        entry.togglePainLocation(.back)
        entry.suspectedTrigger = "Cold"
        entry.hydration = .low

        #expect(entry.painSeverityLabel == "8/10")
        #expect(entry.painLocationSummary == "Back")
        #expect(entry.triggerSummary == "Cold")
        #expect(entry.isReadyToComplete)
        #expect(entry.completedCaptureCount == 4)
    }

    @Test("Crisis log toggles locations and completion status")
    func crisisLogTogglesLocationsAndCompletionStatus() {
        let entry = CrisisLogEntry(profileID: UUID())

        entry.togglePainLocation(.chest)
        entry.togglePainLocation(.legs)
        #expect(entry.painLocations == [.chest, .legs])

        entry.togglePainLocation(.chest)
        #expect(entry.painLocations == [.legs])

        entry.markCompleted()
        #expect(entry.status == .completed)
    }

    @Test("Medication routine tracks missed reminders without dosing advice")
    func medicationRoutineTracksMissedRemindersWithoutDosingAdvice() {
        let medication = MedicationRoutineItem(
            profileID: UUID(),
            name: "Hydroxyurea",
            isHydroxyurea: true,
            medicationReminderEnabled: true,
            missedDoseDates: [
                Date(timeIntervalSince1970: 1_800_000_000),
                Date(timeIntervalSince1970: 1_800_086_400)
            ]
        )

        #expect(medication.displayName == "Hydroxyurea")
        #expect(medication.missedDoseCount == 2)
        #expect(medication.adherenceNudge == nil)

        medication.recordMissedDose(on: Date(timeIntervalSince1970: 1_800_172_800))

        #expect(medication.missedDoseCount == 3)
        #expect(medication.missedDoseSummary == "3 missed reminders")
        #expect(medication.adherenceNudge == MedicationRoutineItem.adherenceNudge)
        #expect(MedicationRoutineItem.adherenceNudge.range(of: "change your dose", options: .caseInsensitive) == nil)
    }

    @Test("Lab appointment reminder summarizes status")
    func labAppointmentReminderSummarizesStatus() {
        let appointment = LabAppointmentReminder(
            profileID: UUID(),
            appointmentDate: Date(timeIntervalSince1970: 1_800_000_000),
            location: "SCD clinic lab",
            reminderEnabled: true
        )

        #expect(appointment.displayLocation == "SCD clinic lab")
        #expect(appointment.reminderSummary == "Reminder on")
        #expect(appointment.statusSummary == "Upcoming")

        appointment.isCompleted = true

        #expect(appointment.statusSummary == "Completed")
    }

    @Test("AI brief generator stays within bounded scope")
    @MainActor
    func aiBriefGeneratorStaysWithinBoundedScope() {
        let profile = PassportProfile(
            genotype: .hbSS,
            baselineHemoglobin: "8.2",
            allergies: "Morphine causes itching",
            usuallyWorks: "Pain plan in chart"
        )
        let crisis = CrisisLogEntry(profileID: profile.id, painSeverity: 8, painLocations: [.back], suspectedTrigger: "Cold", status: .completed)
        let medication = MedicationRoutineItem(profileID: profile.id, name: "Hydroxyurea", missedDoseDates: [
            Date(timeIntervalSince1970: 1_800_000_000),
            Date(timeIntervalSince1970: 1_800_086_400),
            Date(timeIntervalSince1970: 1_800_172_800)
        ])
        let context = AICareBriefContext(
            profile: profile,
            crisisLogs: [crisis],
            medications: [medication],
            labAppointments: [LabAppointmentReminder(profileID: profile.id)]
        )
        let service = MockAICareBriefService()

        let erBrief = service.generate(kind: .erBrief, context: context)
        let medicationSummary = service.generate(kind: .medicationSummary, context: context)
        let triageResponse = service.respond(to: "Should I go to the ER or change my dose?", context: context)

        #expect(erBrief.contains("Here is what the ER should know"))
        #expect(erBrief.contains("does not diagnose"))
        #expect(medicationSummary.contains(MedicationRoutineItem.adherenceNudge))
        #expect(triageResponse.contains("I can't decide whether you need emergency care"))
        #expect(triageResponse.contains("recommend dose changes"))
    }
}
