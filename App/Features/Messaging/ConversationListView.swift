import NewToTownCore
import SwiftUI

struct ConversationListView: View {
    @Environment(\.brandTheme) private var theme
    let accountID: UUID
    let service: any MessagingService
    let plansService: (any PlansService)?
    let isSelected: Bool
    let reportingService: (any ProfileReportingService)?
    let reportedProfileIDs: Set<UUID>
    let onReportSubmitted: (UUID) -> Void
    @State private var plansRevision = 0
    @State private var model: ConversationListModel
    @Environment(\.scenePhase) private var scenePhase

    init(
        accountID: UUID, service: any MessagingService, plansService: (any PlansService)? = nil, isSelected: Bool,
        reportingService: (any ProfileReportingService)?, reportedProfileIDs: Set<UUID>,
        onReportSubmitted: @escaping (UUID) -> Void
    ) {
        self.accountID = accountID
        self.service = service
        self.plansService = plansService
        self.isSelected = isSelected
        self.reportingService = reportingService
        self.reportedProfileIDs = reportedProfileIDs
        self.onReportSubmitted = onReportSubmitted
        _model = State(initialValue: ConversationListModel(service: service))
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 12) {
                    if let plansService {
                        PlansView(service: plansService, accountID: accountID, messaging: service,
                            isSelected: isSelected, reportingService: reportingService,
                            reportedProfileIDs: reportedProfileIDs, onReportSubmitted: onReportSubmitted)
                            .id(plansRevision)
                    }
                }
                if plansService != nil { Divider() }
                if model.hasLoaded && model.conversations.isEmpty {
                    Text("No messages yet.")
                        .foregroundStyle(theme.secondaryInk)
                        .accessibilityIdentifier("messages.empty")
                }
                ForEach(model.conversations) { conversation in
                    NavigationLink {
                        ChatView(
                            accountID: accountID, target: .conversation(conversation.id),
                            messagingService: service, reportingService: reportingService,
                            reportedProfileIDs: reportedProfileIDs, onReportSubmitted: onReportSubmitted)
                    } label: {
                        HStack(spacing: 16) {
                            MessagePhoto(url: conversation.participant.photoURL)
                            VStack(alignment: .leading, spacing: 6) {
                                Text(conversation.participant.firstName).font(.headline)
                                Text(conversation.lastMessage?.body ?? "Say hello.")
                                    .font(.callout).foregroundStyle(theme.secondaryInk).lineLimit(2)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right").font(.caption)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                    }
                    .accessibilityIdentifier("messages.conversation.\(conversation.id.uuidString)")
                    Divider()
                }
                if model.nextCursor != nil {
                    Button("Load more conversations") { Task { await model.load(older: true) } }
                        .disabled(model.isLoading)
                }
                if model.isLoading { ProgressView() }
                if let error = model.errorMessage {
                    Text(error).font(.callout).foregroundStyle(.red)
                    Button("Try again") { Task { await model.load() } }
                }
            }
            .padding(28).frame(maxWidth: 520, alignment: .leading).frame(maxWidth: .infinity)
        }
        .brandedBackground().foregroundStyle(theme.ink)
        .scrollBounceBehavior(.always, axes: .vertical)
        .refreshable { await model.load(); plansRevision += 1 }
        .task(id: isSelected) {
            model.excludeProfiles(reportedProfileIDs)
            if isSelected { await model.load() }
        }
        .onChange(of: reportedProfileIDs) { _, ids in
            model.excludeProfiles(ids)
            Task { await model.load() }
        }
        .onChange(of: scenePhase) { _, phase in
            if isSelected && phase == .active { Task { await model.load() } }
        }
        .onDisappear { model.reset() }
        .privacySensitive()
    }
}
