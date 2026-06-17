import SwiftData
import SwiftUI

@main
struct EmergencyPassportApp: App {
    private let modelContainer: ModelContainer

    init() {
        let schema = Schema([
            PassportProfile.self,
            CrisisLogEntry.self,
            MedicationRoutineItem.self,
            LabAppointmentReminder.self,
            AICareBriefRecord.self,
            AICareChatMessage.self
        ])
        let isUITesting = ProcessInfo.processInfo.arguments.contains("UITEST_IN_MEMORY_STORE")
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: isUITesting)

        do {
            modelContainer = try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            fatalError("Unable to create Emergency Passport model container: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            AppRootView()
                .modelContainer(modelContainer)
                .environment(\.passportShareService, MockPassportShareService())
                .environment(\.passportQRCodeService, PassportQRCodeService())
                .environment(\.passportPDFService, PassportPDFService())
                .environment(\.aiCareBriefService, MockAICareBriefService())
        }
    }
}

extension EnvironmentValues {
    @Entry var passportShareService: any PassportShareService = MockPassportShareService()
    @Entry var passportQRCodeService = PassportQRCodeService()
    @Entry var passportPDFService = PassportPDFService()
    @Entry var aiCareBriefService: any AICareBriefService = MockAICareBriefService()
}
