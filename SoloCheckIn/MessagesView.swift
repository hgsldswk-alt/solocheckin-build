import MessageUI
import SwiftUI

struct MessageComposer: UIViewControllerRepresentable {
    let recipients: [String]
    let body: String
    let done: () -> Void

    static var available: Bool { MFMessageComposeViewController.canSendText() }

    func makeCoordinator() -> Coordinator { Coordinator(done: done) }

    func makeUIViewController(context: Context) -> MFMessageComposeViewController {
        let controller = MFMessageComposeViewController()
        controller.recipients = recipients
        controller.body = body
        controller.messageComposeDelegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: MFMessageComposeViewController, context: Context) {}

    final class Coordinator: NSObject, MFMessageComposeViewControllerDelegate {
        let done: () -> Void
        init(done: @escaping () -> Void) { self.done = done }
        func messageComposeViewController(_ controller: MFMessageComposeViewController, didFinishWith result: MessageComposeResult) {
            done()
        }
    }
}

struct PendingMessage: Identifiable {
    let id = UUID()
    let recipients: [String]
    let body: String
}

extension View {
    func messageSheet(_ pending: Binding<PendingMessage?>) -> some View {
        sheet(item: pending) { message in
            if MessageComposer.available {
                MessageComposer(recipients: message.recipients, body: message.body) { pending.wrappedValue = nil }
                    .ignoresSafeArea()
            } else {
                ShareFallback(text: message.body)
            }
        }
    }
}

private struct ShareFallback: View {
    let text: String
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(L.t("sms.unavailable")).font(.headline)
            Text(text).padding(12).frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 12).fill(Palette.sky))
                .accessibilityIdentifier("sms.fallbackText")
            ShareLink(item: text) { Label(L.t("sms.shareInstead"), systemImage: "square.and.arrow.up") }
                .accessibilityIdentifier("sms.shareInstead")
        }
        .padding(20)
        .presentationDetents([.medium])
    }
}

struct MessagesView: View {
    @EnvironmentObject var model: AppModel
    @State private var settings = MessageSettings()
    @State private var loaded = false
    @State private var pending: PendingMessage?

    var body: some View {
        Screen(title: L.t("sms.title"), subtitle: L.t("sms.subtitle")) {
            VStack(alignment: .leading, spacing: 8) {
                Text(L.t("sms.recipients")).font(.headline)
                TextField(L.t("sms.recipientsHint"), text: $settings.recipients, axis: .vertical)
                    .keyboardType(.phonePad).textFieldStyle(.roundedBorder)
                    .accessibilityIdentifier("sms.recipients")
                Footnote(text: L.t("sms.recipientsNote"))
                Toggle(L.t("sms.afterCheckIn"), isOn: $settings.afterCheckIn)
                    .accessibilityIdentifier("sms.afterCheckIn")
            }.modifier(Surface())
            templates(title: L.t("sms.okTitle"), tone: .mint, list: Binding(
                get: { settings.oks }, set: { settings.okTemplates = $0 }),
                selected: $settings.okIndex, kind: "ok")
            templates(title: L.t("sms.helpTitle"), tone: .sun, list: Binding(
                get: { settings.helps }, set: { settings.helpTemplates = $0 }),
                selected: $settings.helpIndex, kind: "help")
            Footnote(text: L.t("sms.variables"))
        }
        .messageSheet($pending)
        .onAppear {
            guard !loaded else { return }
            settings = model.data.messages
            loaded = true
        }
        .onChange(of: settings) { _, value in
            guard loaded else { return }
            Task { await model.change { $0.messages = value } }
        }
    }

    private func templates(title: String, tone: Tone, list: Binding<[String]>, selected: Binding<Int>, kind: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(title).font(.headline)
                Spacer()
                if list.wrappedValue.count < MessageSettings.maxTemplates {
                    Button { list.wrappedValue.append("") } label: { Image(systemName: "plus.circle.fill").font(.title3) }
                        .accessibilityLabel(L.t("sms.add")).accessibilityIdentifier("sms.\(kind).add")
                }
            }
            ForEach(list.wrappedValue.indices, id: \.self) { index in
                HStack(alignment: .top, spacing: 8) {
                    Button { selected.wrappedValue = index } label: {
                        Image(systemName: selected.wrappedValue == index ? "largecircle.fill.circle" : "circle")
                            .font(.title3).foregroundStyle(Palette.action)
                    }
                    .buttonStyle(.plain).frame(minWidth: 32, minHeight: 32)
                    .accessibilityLabel(L.t("sms.useThis")).accessibilityIdentifier("sms.\(kind).pick.\(index)")
                    TextField("", text: Binding(
                        get: { list.wrappedValue.indices.contains(index) ? list.wrappedValue[index] : "" },
                        set: { if list.wrappedValue.indices.contains(index) { list.wrappedValue[index] = String($0.prefix(MessageSettings.maxLength)) } }),
                              axis: .vertical)
                        .lineLimit(2...5).textFieldStyle(.roundedBorder)
                        .accessibilityIdentifier("sms.\(kind).text.\(index)")
                    if list.wrappedValue.count > 1 {
                        Button {
                            list.wrappedValue.remove(at: index)
                            selected.wrappedValue = min(selected.wrappedValue, list.wrappedValue.count - 1)
                        } label: { Image(systemName: "minus.circle").foregroundStyle(Palette.muted) }
                            .buttonStyle(.plain).frame(minWidth: 32, minHeight: 32)
                            .accessibilityLabel(L.t("sms.remove"))
                    }
                }
            }
            PrimaryButton(title: L.t("sms.sendNow"), symbol: "message", id: "sms.\(kind).send", primary: false, tone: tone) {
                let text = list.wrappedValue.indices.contains(selected.wrappedValue) ? list.wrappedValue[selected.wrappedValue] : ""
                pending = PendingMessage(recipients: settings.numbers,
                                         body: MessageSettings.fill(text, name: model.data.nickname, time: model.now))
            }
        }.modifier(Surface())
    }
}
