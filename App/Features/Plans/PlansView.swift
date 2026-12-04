import NewToTownCore
import SwiftUI

/// Only active plans join the avatar row; the owner's avatar always opens the composer.
struct PlansView: View {
    @Environment(\.brandTheme) private var theme
    @Environment(\.scenePhase) private var scenePhase
    @ScaledMetric(relativeTo: .body) private var avatarSize: CGFloat = 80
    @ScaledMetric(relativeTo: .body) private var itemWidth: CGFloat = 120
    @ScaledMetric(relativeTo: .body) private var bubbleSpace: CGFloat = 52
    @State private var model: PlansModel
    @State private var showsEditor = false
    @State private var selectedPlan: Plan?
    let accountID: UUID
    let messaging: any MessagingService
    let isSelected: Bool
    let reportingService: (any ProfileReportingService)?
    let reportedProfileIDs: Set<UUID>
    let onReportSubmitted: (UUID) -> Void

    init(service: any PlansService, accountID: UUID, messaging: any MessagingService,
        isSelected: Bool, reportingService: (any ProfileReportingService)?, reportedProfileIDs: Set<UUID>,
        onReportSubmitted: @escaping (UUID) -> Void) {
        _model = State(initialValue: PlansModel(service: service))
        self.accountID = accountID; self.messaging = messaging; self.isSelected = isSelected
        self.reportingService = reportingService; self.reportedProfileIDs = reportedProfileIDs
        self.onReportSubmitted = onReportSubmitted
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TimelineView(.periodic(from: .now, by: 15)) { context in
                let own = model.activeOwn(at: context.date)
                let plans = model.activePlans(at: context.date).filter { !reportedProfileIDs.contains($0.authorID) }
                let headroom = own != nil || !plans.isEmpty ? bubbleSpace : 0
                ScrollView(.horizontal) {
                    LazyHStack(alignment: .bottom, spacing: 12) {
                        Button {
                            model.beginEditing(); showsEditor = true
                        } label: {
                            PlanAvatar(name: "Your plan", photoURL: model.ownPhotoURL,
                                bodyText: own?.body, isOwner: true,
                                avatarSize: avatarSize, itemWidth: itemWidth, bubbleSpace: headroom)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(own.map { "Your plan: \($0.body)" } ?? "Add a plan")
                        .accessibilityHint("Opens your plan editor. Plans expire after 24 hours.")
                        .accessibilityIdentifier("plans.edit")
                        .disabled(!model.hasLoaded || model.isBusy)
                        ForEach(plans) { plan in
                            Button {
                                selectedPlan = plan
                            } label: {
                                PlanAvatar(name: plan.firstName, photoURL: plan.photoURL, bodyText: plan.body,
                                    avatarSize: avatarSize, itemWidth: itemWidth, bubbleSpace: headroom)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(plan.firstName)’s plan: \(plan.body)")
                            .accessibilityHint("Read this plan and start a conversation")
                            .accessibilityIdentifier("plans.peer.\(plan.id.uuidString)")
                        }
                    }
                    .padding(.top, 8).padding(.bottom, 4)
                }
                .scrollIndicators(.hidden)
                // Keep the first avatar aligned with Messages, while the viewport
                // extends through its 28-point page gutters to the screen edges.
                .contentMargins(.horizontal, max(0, 28 - (itemWidth - avatarSize) / 2), for: .scrollContent)
                .padding(.horizontal, -28)
                .accessibilityIdentifier("plans.collection")
            }
            if let error = model.errorMessage {
                Text(error).font(.caption).foregroundStyle(.red)
                Button("Retry plans") { Task { await model.load() } }
            }
        }
        .task(id: isSelected) {
            model.excludeProfiles(reportedProfileIDs)
            if isSelected { await model.load() } else { model.reset() }
        }
        .onChange(of: reportedProfileIDs) { _, ids in
            model.excludeProfiles(ids)
            if let selectedPlan, ids.contains(selectedPlan.authorID) { self.selectedPlan = nil }
            Task { await model.load() }
        }
        .onChange(of: scenePhase) { _, phase in
            if isSelected && phase == .active { Task { await model.load() } }
            if phase == .background { selectedPlan = nil; model.suspend() }
        }
        .onDisappear { model.reset() }
        .sheet(isPresented: $showsEditor) { editor }
        .sheet(item: $selectedPlan) { plan in planDetail(plan) }
    }

    private var editor: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text(theme.copy.plansPrompt).font(.system(.title, design: .serif))
                    TextField(theme.copy.plansPlaceholder, text: $model.draft, axis: .vertical)
                        .lineLimit(2...5).textFieldStyle(BrandTextFieldStyle())
                        .accessibilityIdentifier("plans.body")
                    Text("\(model.draft.unicodeScalars.count)/120").font(.caption).foregroundStyle(theme.secondaryInk)
                    Text(theme.copy.plansAudience).font(.footnote)
                    Button("Share plan") { Task { if await model.save() { showsEditor = false } } }
                        .buttonStyle(BrandActionButtonStyle())
                        .disabled(model.isBusy || !PlanText.isValid(PlanText.normalized(model.draft)))
                        .accessibilityIdentifier("plans.save")
                    if model.activeOwn() != nil {
                        Button("Remove plan", role: .destructive) {
                            Task { if await model.remove() { showsEditor = false } }
                        }.disabled(model.isBusy)
                    }
                    if let error = model.errorMessage { Text(error).foregroundStyle(.red) }
                }.padding(28)
            }
            .brandedBackground().foregroundStyle(theme.ink)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showsEditor = false }.disabled(model.isBusy) } }
            .interactiveDismissDisabled(model.isBusy)
        }
    }

    /// A small bubble can truncate long plans; the sheet exposes the complete text.
    private func planDetail(_ plan: Plan) -> some View {
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 15)) { context in
                let active = (MessageText.date(plan.expiresAt) ?? .distantPast) > context.date
                    && !reportedProfileIDs.contains(plan.authorID)
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        Text("\(plan.firstName)’s plan").font(.system(.title, design: .serif))
                        if active {
                            Text(plan.body).font(.title3)
                            Text("Expires \((MessageText.date(plan.expiresAt) ?? .now).formatted(date: .abbreviated, time: .shortened))")
                                .font(.footnote).foregroundStyle(theme.secondaryInk)
                            NavigationLink("Message \(plan.firstName)") {
                                ChatView(accountID: accountID, target: .peer(plan.authorID),
                                    messagingService: messaging, reportingService: reportingService,
                                    reportedProfileIDs: reportedProfileIDs, onReportSubmitted: onReportSubmitted)
                            }
                            .buttonStyle(BrandActionButtonStyle())
                            .accessibilityIdentifier("plans.message")
                        } else {
                            Text("This plan has expired.").foregroundStyle(theme.secondaryInk)
                        }
                    }.padding(28)
                }
            }
            .brandedBackground().foregroundStyle(theme.ink)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { selectedPlan = nil } } }
        }
    }
}

private struct PlanAvatar: View {
    @Environment(\.brandTheme) private var theme
    let name: String
    let photoURL: URL?
    let bodyText: String?
    var isOwner = false
    let avatarSize: CGFloat
    let itemWidth: CGFloat
    let bubbleSpace: CGFloat

    var body: some View {
        VStack(spacing: 8) {
            ZStack(alignment: .bottom) {
                avatar
                if let bodyText {
                    Text(bodyText)
                        .font(.caption).multilineTextAlignment(.center).lineLimit(3)
                        .padding(.horizontal, 10).padding(.vertical, 9)
                        .frame(width: itemWidth - 6)
                        .background(theme.inputSurface, in: RoundedRectangle(cornerRadius: 18))
                        .overlay(alignment: .bottomLeading) {
                            PlanSpeechTail().fill(theme.inputSurface)
                                .frame(width: 16, height: 10).offset(x: 22, y: 8)
                        }
                        .shadow(color: theme.ink.opacity(0.09), radius: 5, y: 2)
                        .offset(y: -avatarSize * 0.73)
                }
            }
            .frame(width: itemWidth, height: avatarSize + bubbleSpace, alignment: .bottom)
            Text(name).font(.caption).lineLimit(1).frame(width: itemWidth)
                .foregroundStyle(isOwner ? theme.secondaryInk : theme.ink)
        }
        .foregroundStyle(theme.ink)
        .accessibilityElement(children: .ignore)
    }

    private var avatar: some View {
        Group {
            if let photoURL {
                RemoteProfilePhoto(url: photoURL, isAvatar: true)
            } else {
                Image(systemName: "person.fill").resizable().scaledToFit().padding(18)
                    .foregroundStyle(theme.secondaryInk)
            }
        }
        .frame(width: avatarSize, height: avatarSize)
        .background(theme.sage.opacity(0.24))
        .clipShape(Circle())
        .overlay { Circle().strokeBorder(theme.sage.opacity(0.4), lineWidth: 1) }
        .overlay(alignment: .bottomTrailing) {
            if isOwner && bodyText == nil {
                Image(systemName: "plus").font(.caption.weight(.bold))
                    .foregroundStyle(theme.background).padding(5)
                    .background(theme.primary, in: Circle())
                    .overlay { Circle().stroke(theme.background, lineWidth: 2) }
            }
        }
    }
}

private struct PlanSpeechTail: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: .zero)
            path.addQuadCurve(to: CGPoint(x: rect.width * 0.3, y: rect.height),
                control: CGPoint(x: 0, y: rect.height))
            path.addLine(to: CGPoint(x: rect.width, y: 0))
            path.closeSubpath()
        }
    }
}
