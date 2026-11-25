import SwiftUI
#if os(iOS)
import AVFoundation
#endif
#if os(iOS)
import UIKit
import Vision
import VisionKit
#endif

/// Paste / scan a student's report code and import it.
struct TeacherImportCard: View {
    @Environment(AppState.self) private var state
    @State private var text = ""
    @State private var feedback: ImportFeedback?
    @State private var showScanner = false

    enum ImportFeedback: Equatable {
        case added(String)
        case updated(String)
        case older(String)
        case invalid
        case empty
        case cameraUnavailable
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Stub of the slip: what it is for.
            HStack(alignment: .top, spacing: 12) {
                GlyphTile(icon: "tray.and.arrow.down.fill", accent: Theme.blue, size: 40)
                VStack(alignment: .leading, spacing: 3) {
                    Text(state.t("קבלת דוח של תלמיד/ה", "Receive a student report"))
                        .font(.fun(17, .bold))
                        .foregroundStyle(Theme.text)
                    Text(state.t("אפשר להדביק את כל ההודעה מוואטסאפ — הקוד יימצא לבד.", "Paste the whole WhatsApp message — the code is found automatically."))
                        .font(.fun(14, .regular))
                        .foregroundStyle(Theme.textSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.cardAlt)

            // Tear line, with the punched notches of a ticket at both ends.
            Perforation()
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity)
                .overlay(alignment: .leading) { notch.offset(x: -9) }
                .overlay(alignment: .trailing) { notch.offset(x: 9) }

            VStack(alignment: .leading, spacing: 14) {
                TextField(state.t("הדביקו כאן את הדוח…", "Paste the report here…"), text: $text, axis: .vertical)
                    .textFieldStyle(.plain)
                    .lineLimit(2...5)
                    .font(.fun(15, .regular))
                    .foregroundStyle(Theme.text)
                    .autocorrectionDisabled()
                    .padding(12)
                    .frame(minHeight: 64, alignment: .topLeading)
                    .background(RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous).fill(Theme.bg.opacity(0.6)))
                    .overlay(RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous).strokeBorder(Theme.lineStrong, style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
                    .onSubmit { importCode(text) }

                BigButton(title: state.t("ייבוא", "Import"), accent: Theme.blue, enabled: !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, icon: "tray.and.arrow.down.fill") {
                    importCode(text)
                }

                HStack(spacing: 10) {
                    smallButton(title: state.t("הדבקה מהלוח", "Paste from clipboard"), icon: "doc.on.clipboard") {
                        let pasted = InsightsKit.clipboardText() ?? ""
                        text = pasted
                        importCode(pasted)
                    }
                    #if os(iOS)
                    if DataScannerViewController.isSupported {
                        smallButton(title: state.t("סריקת QR", "Scan QR"), icon: "qrcode.viewfinder") {
                            // `isAvailable` is only true once camera access was granted, so ask first.
                            switch AVCaptureDevice.authorizationStatus(for: .video) {
                            case .notDetermined:
                                AVCaptureDevice.requestAccess(for: .video) { granted in
                                    DispatchQueue.main.async {
                                        if granted && DataScannerViewController.isAvailable { showScanner = true } else { show(.cameraUnavailable) }
                                    }
                                }
                            default:
                                if DataScannerViewController.isAvailable { showScanner = true } else { show(.cameraUnavailable) }
                            }
                        }
                    }
                    #endif
                }

                if let feedback {
                    feedbackBanner(feedback)
                        .transition(.opacity.combined(with: .offset(y: -6)))
                }
            }
            .padding(16)
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
        .card(padding: 0)
        #if os(iOS)
        .sheet(isPresented: $showScanner) {
            QRScannerSheet { code in
                showScanner = false
                importCode(code)
            }
            .environment(state)
            .environment(\.layoutDirection, state.lang.isRTL ? .rightToLeft : .leftToRight)
        }
        #endif
    }

    /// Half-moon punched out of the slip's edge.
    private var notch: some View {
        Circle()
            .fill(Theme.bg)
            .overlay(Circle().strokeBorder(Theme.line, lineWidth: 1))
            .frame(width: 18, height: 18)
            .accessibilityHidden(true)
    }

    private func smallButton(title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                Text(title)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .font(.fun(15, .semibold))
            .frame(maxWidth: .infinity)
            .frame(height: 46)
            .padding(.horizontal, 6)
        }
        .buttonStyle(PressableStyle(accent: Theme.blue, filled: false))
    }

    private func importCode(_ raw: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { show(.empty); return }
        guard let decoded = StudentReport.decode(trimmed) else {
            Feedback.wrong()
            show(.invalid)
            return
        }
        let existing = state.reports.first { $0.studentId == decoded.studentId }
        state.importReport(code: trimmed)
        Feedback.pop()
        text = ""
        if let existing {
            show(existing.date > decoded.date ? .older(decoded.name) : .updated(decoded.name))
        } else {
            show(.added(decoded.name))
        }
    }

    private func show(_ f: ImportFeedback) {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) { feedback = f }
    }

    private func feedbackBanner(_ f: ImportFeedback) -> some View {
        let (icon, message, accent): (String, String, Accent) = {
            switch f {
            case .added(let name):
                return ("checkmark.seal.fill", state.t("\(name) נוסף/ה לקבוצה.", "\(name) joined the group."), Theme.green)
            case .updated(let name):
                return ("checkmark.circle.fill", state.t("הדוח של \(name) עודכן.", "\(name)'s report was updated."), Theme.green)
            case .older(let name):
                return ("clock.arrow.circlepath", state.t("כבר יש לך דוח חדש יותר של \(name), השארנו אותו.", "You already have a newer report from \(name) — kept that one."), Theme.yellow)
            case .invalid:
                return ("questionmark.circle", state.t("לא מצאתי כאן קוד דוח. בקשו מהתלמיד/ה לשלוח שוב מ״התקדמות ← שיתוף עם המורה״.",
                                      "I couldn't find a report code here. Ask the student to send it again from Progress → Share with teacher."), Theme.red)
            case .empty:
                return ("doc.on.clipboard", state.t("הלוח ריק — העתיקו קודם את ההודעה של התלמיד/ה.", "The clipboard is empty — copy the student's message first."), Theme.orange)
            case .cameraUnavailable:
                return ("camera", state.t("אין גישה למצלמה. אפשר לאשר אותה בהגדרות המכשיר.", "The camera isn't available. You can allow it in the device Settings."), Theme.orange)
            }
        }()
        return HStack(alignment: .top, spacing: 10) {
            IconGlyph(icon, size: 17, weight: .semibold)
                .foregroundStyle(accent.ink)
                .padding(.top, 1)
            Text(message)
                .font(.fun(15, .medium))
                .foregroundStyle(accent.ink)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button {
                withAnimation { feedback = nil }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .heavy))
                    .foregroundStyle(accent.ink)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.vertical, -12)
            .padding(.trailing, -8)
            .accessibilityLabel(state.t("סגירה", "Dismiss"))
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous).fill(accent.soft))
    }
}

// MARK: - QR scanner (iOS only)

#if os(iOS)
/// Camera sheet that scans a report QR code with VisionKit.
private struct QRScannerSheet: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    var onCode: (String) -> Void

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                QRDataScanner(onCode: onCode)
                    .ignoresSafeArea()
                Text(state.t("כוונו את המצלמה לקוד ה-QR שעל המסך של התלמיד/ה", "Point the camera at the QR code on the student's screen"))
                    .font(.fun(15, .bold))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous).fill(Color.black.opacity(0.6)))
                    .padding(24)
            }
            .navigationTitle(state.t("סריקת QR", "Scan QR"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(state.t("ביטול", "Cancel")) { dismiss() }
                }
            }
        }
    }
}

/// `DataScannerViewController` limited to QR codes; reports the first payload that contains a report code.
private struct QRDataScanner: UIViewControllerRepresentable {
    var onCode: (String) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let vc = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.qr])],
            qualityLevel: .accurate,
            recognizesMultipleItems: false,
            isHighFrameRateTrackingEnabled: false,
            isHighlightingEnabled: true)
        vc.delegate = context.coordinator
        return vc
    }

    func updateUIViewController(_ vc: DataScannerViewController, context: Context) {
        context.coordinator.onCode = onCode
        if !vc.isScanning {
            try? vc.startScanning()
        }
    }

    static func dismantleUIViewController(_ vc: DataScannerViewController, coordinator: Coordinator) {
        vc.stopScanning()
    }

    func makeCoordinator() -> Coordinator { Coordinator(onCode: onCode) }

    @MainActor
    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        var onCode: (String) -> Void
        private var delivered = false

        init(onCode: @escaping (String) -> Void) { self.onCode = onCode }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            handle(addedItems)
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didTapOn item: RecognizedItem) {
            handle([item])
        }

        private func handle(_ items: [RecognizedItem]) {
            guard !delivered else { return }
            for item in items {
                if case .barcode(let barcode) = item, let payload = barcode.payloadStringValue, payload.contains(StudentReport.prefix) {
                    delivered = true
                    onCode(payload)
                    return
                }
            }
        }
    }
}
#endif
