import SwiftUI

struct PostPollView: View {
    @EnvironmentObject private var coordinator: AuthCoordinator
    let post: FeedPost
    let poll: FeedPoll
    @State private var expanded = false

    var body: some View {
        Label("Sondaggio", systemImage: "chart.bar")
        if expanded {
            PollBallot(post: post, poll: poll).id(coordinator.feedGeneration)
        } else {
            ForEach(poll.options.sorted { $0.position < $1.position }) { option in
                Text(option.body)
            }
            Button("Apri sondaggio") { expanded = true }
                .buttonStyle(.borderless)
                .frame(minHeight: 44)
        }
    }
}

private struct PollBallot: View {
    @EnvironmentObject private var coordinator: AuthCoordinator
    @Environment(\.scenePhase) private var scenePhase
    let post: FeedPost
    let poll: FeedPoll
    @State private var status: PollStatus?
    @State private var readError = false
    @State private var voteMessage: String?
    @State private var request = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if scenePhase == .active {
                if let status {
                    ForEach(poll.options.sorted { $0.position < $1.position }) { option in
                        if status.canVote {
                            Button(option.body) { Task { await vote(option.id) } }
                                .buttonStyle(.borderless)
                                .frame(minHeight: 44)
                                .disabled(coordinator.votingPollIds.contains(post.id))
                        } else {
                            HStack {
                                Text(option.body)
                                Spacer()
                                Text("\(status.percentage(for: option.id))%")
                                if status.selected == option.id {
                                    Image(systemName: "checkmark.circle.fill")
                                        .accessibilityLabel("La tua scelta")
                                }
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                    if status.closed { Text("Sondaggio chiuso").font(.footnote) }
                    if status.selected != nil { Text("Hai votato").font(.footnote) }
                    Button("Aggiorna sondaggio") { reload() }
                        .buttonStyle(.borderless)
                        .disabled(coordinator.votingPollIds.contains(post.id))
                } else if readError {
                    Text("Sondaggio non disponibile.")
                    Button("Rileggi sondaggio") { reload() }.buttonStyle(.borderless)
                } else {
                    ProgressView("Caricamento sondaggio…")
                }
                if let voteMessage { Text(voteMessage).font(.footnote) }
            }
        }
        .task(id: request) {
            guard scenePhase == .active else { return }
            do {
                status = try await coordinator.pollStatus(post: post)
            } catch {
                guard !Task.isCancelled else { return }
                readError = true
            }
        }
        .onChange(of: scenePhase) { _, _ in reload() }
    }

    private func vote(_ id: String) async {
        voteMessage = nil
        do {
            try await coordinator.voteInPoll(post: post, optionId: id)
        } catch is CancellationError {
            return
        } catch let error as APIError where error.mayHaveCommitted {
            voteMessage = "Esito incerto. Verifica la tua scelta prima di riprovare."
        } catch {
            voteMessage = "Non riesco a registrare il voto."
        }
        reload()
    }

    private func reload() {
        status = nil
        readError = false
        request += 1
    }
}
