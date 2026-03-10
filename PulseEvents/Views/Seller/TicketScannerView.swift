import SwiftUI

struct TicketScannerView: View {
    @Environment(SessionController.self) private var sessionController
    @Environment(TicketController.self) private var ticketController
    @State private var manualCode = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    GlassCard {
                        VStack(alignment: .leading, spacing: 10) {
                            SectionEyebrow(text: "Door Control")

                            Text("Scan Tickets")
                                .font(AppTheme.condensedHeadline(34))
                                .foregroundStyle(AppColors.text)
                            Text("Use the camera to validate QR codes at venue entry.")
                                .font(AppTheme.body(15))
                                .foregroundStyle(AppColors.textMuted)
                        }
                    }

                    QRCodeScannerView { code in
                        Task {
                            guard let sellerId = sessionController.userId else { return }
                            await ticketController.validateAndDisableTicket(withCode: code, sellerId: sellerId)
                        }
                    }
                    .frame(height: 320)
                    .clipShape(RoundedRectangle(cornerRadius: AppTheme.cornerRadius, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: AppTheme.cornerRadius, style: .continuous)
                            .stroke(AppColors.stroke, lineWidth: 1)
                    }

                    GlassCard {
                        VStack(spacing: 10) {
                            TextField("Manual code", text: $manualCode)
                                .textFieldStyle(ThemedTextFieldStyle())
                                .textInputAutocapitalization(.characters)

                            Button("Validate Code") {
                                Task {
                                    guard let sellerId = sessionController.userId else { return }
                                    await ticketController.validateAndDisableTicket(
                                        withCode: manualCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased(),
                                        sellerId: sellerId
                                    )
                                    manualCode = ""
                                }
                            }
                            .buttonStyle(.bordered)
                            .tint(AppColors.primary)
                        }
                    }

                    if let message = ticketController.scannerMessage {
                        Text(message)
                            .font(AppTheme.caption(13))
                            .foregroundStyle(AppColors.primary)
                    } else if let error = ticketController.errorMessage {
                        Text(error)
                            .font(AppTheme.caption(13))
                            .foregroundStyle(AppColors.accent)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            }
            .navigationTitle("Scanner")
        }
    }
}
