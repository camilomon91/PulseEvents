import PhotosUI
import MapKit
import SwiftUI
import UIKit

struct EventEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(SessionController.self) private var sessionController
    @Environment(EventController.self) private var eventController
    let editingEvent: EventSummary?

    @State private var title = ""
    @State private var details = ""
    @State private var category = ""
    @State private var location = ""
    @State private var selectedCoordinate: CLLocationCoordinate2D?
    @State private var selectedLocationText: String?
    @State private var isLocationConfirmed = false
    @State private var startDate = Date()
    @State private var endDate = Calendar.current.date(byAdding: .hour, value: 3, to: Date()) ?? Date()
    @State private var doorsOpenDate = Calendar.current.date(byAdding: .hour, value: -1, to: Date()) ?? Date()
    @State private var ticketDrafts: [TicketTypeDraft] = [TicketTypeDraft()]
    @State private var additionalTicketDrafts: [TicketTypeDraft] = []
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var selectedImageData: Data?
    @State private var selectedPreviewImage: UIImage?
    @State private var shouldRemoveExistingImage = false
    @State private var isSaving = false
    @State private var localError: String?
    @StateObject private var locationSearch = LocationSearchViewModel()

    init(editingEvent: EventSummary? = nil) {
        self.editingEvent = editingEvent
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    imageSection
                    detailsSection
                    ticketSection

                    if let localError {
                        Text(localError)
                            .font(AppTheme.caption(13))
                            .foregroundStyle(AppColors.accent)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            }
            .navigationTitle(editingEvent == nil ? "New Event" : "Edit Event")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(editingEvent == nil ? "Create" : "Save") {
                        Task {
                            await save()
                        }
                    }
                    .disabled(isSaveDisabled || isSaving)
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .disabled(isSaving)
                }
            }
            .task(id: selectedPhotoItem) {
                await loadSelectedImage()
            }
            .onAppear {
                if let editingEvent {
                    title = editingEvent.title
                    details = editingEvent.details
                    category = editingEvent.category
                    if let latitude = editingEvent.latitude, let longitude = editingEvent.longitude {
                        selectedCoordinate = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
                        selectedLocationText = editingEvent.locationName
                        isLocationConfirmed = true
                    } else {
                        selectedCoordinate = nil
                        selectedLocationText = nil
                        isLocationConfirmed = false
                    }
                    location = editingEvent.locationName
                    startDate = editingEvent.startDate
                    endDate = editingEvent.endDate
                    doorsOpenDate = editingEvent.doorsOpenDate ?? editingEvent.startDate
                }
            }
            .onChange(of: location) { _, newValue in
                handleLocationTextChange(newValue)
            }
        }
    }

    private var imageSection: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                SectionEyebrow(text: "Event Image")

                if shouldShowExistingRemoteImage, let existingImageURL {
                    EventHeroImageView(
                        imageURL: existingImageURL,
                        storagePath: editingEvent?.heroImageStoragePath,
                        height: 180,
                        cornerRadius: 12
                    )
                } else if let selectedPreviewImage {
                    Image(uiImage: selectedPreviewImage)
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity)
                        .frame(height: 180)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(AppColors.stroke.opacity(0.45), lineWidth: 1)
                        }
                } else {
                    EventHeroImageView(imageURL: nil, storagePath: nil, height: 180, cornerRadius: 12)
                }

                PhotosPicker(selection: $selectedPhotoItem, matching: .images, preferredItemEncoding: .automatic) {
                    Text(selectedPreviewImage == nil && !shouldShowExistingRemoteImage ? "Choose Image" : "Replace Image")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(AppColors.primary)

                if selectedPreviewImage != nil || shouldShowExistingRemoteImage {
                    Button("Remove Image", role: .destructive) {
                        selectedPhotoItem = nil
                        selectedImageData = nil
                        selectedPreviewImage = nil
                        shouldRemoveExistingImage = editingEvent?.heroImageURL != nil
                    }
                    .font(AppTheme.bodyStrong(14))
                    .foregroundStyle(AppColors.accent)
                }
            }
        }
    }

    private var detailsSection: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionEyebrow(text: "Event Details")

                TextField("Title", text: $title)
                    .textFieldStyle(ThemedTextFieldStyle())
                TextField("Category", text: $category)
                    .textFieldStyle(ThemedTextFieldStyle())
                TextField("Location", text: $location)
                    .textFieldStyle(ThemedTextFieldStyle())
                Button {
                    Task { await previewTypedLocation() }
                } label: {
                    HStack {
                        Text(locationSearch.isSearching ? "Searching..." : "Preview on Map")
                    }
                    .frame(maxWidth: .infinity)
                }
                .disabled(location.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || locationSearch.isSearching)
                .buttonStyle(.bordered)
                .tint(AppColors.primary)

                if !locationSearch.suggestions.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Suggestions")
                            .font(AppTheme.caption(12))
                            .foregroundStyle(AppColors.textMuted)

                        ForEach(locationSearch.suggestions.prefix(5)) { suggestion in
                            Button {
                                Task { await selectSuggestion(suggestion) }
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(suggestion.title)
                                        .font(AppTheme.bodyStrong(14))
                                        .foregroundStyle(AppColors.text)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    if !suggestion.subtitle.isEmpty {
                                        Text(suggestion.subtitle)
                                            .font(AppTheme.caption(12))
                                            .foregroundStyle(AppColors.textMuted)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                    }
                                }
                                .padding(.vertical, 6)
                            }
                            .buttonStyle(.plain)

                            if suggestion.id != locationSearch.suggestions.prefix(5).last?.id {
                                Divider().overlay(AppColors.stroke.opacity(0.5))
                            }
                        }
                    }
                }

                if let selectedCoordinate {
                    EventLocationMapView(
                        locationName: selectedLocationText ?? location.trimmingCharacters(in: .whitespacesAndNewlines),
                        latitude: selectedCoordinate.latitude,
                        longitude: selectedCoordinate.longitude
                    )

                    Button {
                        isLocationConfirmed = true
                        localError = nil
                    } label: {
                        Text(isLocationConfirmed ? "Location Confirmed" : "Confirm This Location")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(AppColors.primary)
                }

                TextField("Description", text: $details, axis: .vertical)
                    .lineLimit(3, reservesSpace: true)
                    .textFieldStyle(ThemedTextFieldStyle())

                DatePicker("Start", selection: $startDate, displayedComponents: [.date, .hourAndMinute])
                    .font(AppTheme.body(15))
                DatePicker("End", selection: $endDate, displayedComponents: [.date, .hourAndMinute])
                    .font(AppTheme.body(15))
                DatePicker("Doors Open", selection: $doorsOpenDate, displayedComponents: [.date, .hourAndMinute])
                    .font(AppTheme.body(15))

                if !locationValidationMessage.isEmpty {
                    Text(locationValidationMessage)
                        .font(AppTheme.caption(12))
                        .foregroundStyle(AppColors.accent)
                }
                if !doorsOpenValidationMessage.isEmpty {
                    Text(doorsOpenValidationMessage)
                        .font(AppTheme.caption(12))
                        .foregroundStyle(AppColors.accent)
                }
                if let searchError = locationSearch.errorMessage {
                    Text(searchError)
                        .font(AppTheme.caption(12))
                        .foregroundStyle(AppColors.accent)
                }
            }
        }
    }

    private var ticketSection: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                SectionEyebrow(text: "Tickets")

                if editingEvent == nil {
                    ForEach($ticketDrafts) { $draft in
                        VStack(alignment: .leading, spacing: 8) {
                            TextField("Name", text: $draft.name)
                                .textFieldStyle(ThemedTextFieldStyle())
                            TextField("Price (USD)", text: $draft.priceText)
                                .keyboardType(.decimalPad)
                                .textFieldStyle(ThemedTextFieldStyle())
                            TextField("Capacity", text: $draft.capacityText)
                                .keyboardType(.numberPad)
                                .textFieldStyle(ThemedTextFieldStyle())

                            if ticketDrafts.count > 1 {
                                Button("Remove") {
                                    removeDraft(id: draft.id)
                                }
                                .font(AppTheme.bodyStrong(14))
                                .foregroundStyle(AppColors.accent)
                            }
                        }
                        if draft.id != ticketDrafts.last?.id {
                            Divider().overlay(AppColors.stroke.opacity(0.6))
                        }
                    }

                    Button("Add Ticket Type") {
                        ticketDrafts.append(TicketTypeDraft())
                    }
                    .buttonStyle(.bordered)
                    .tint(AppColors.primary)
                } else {
                    Text("Existing ticket types")
                        .font(AppTheme.caption(12))
                        .foregroundStyle(AppColors.textMuted)

                    if let editingEvent {
                        ForEach(editingEvent.ticketTypes) { type in
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(type.name)
                                        .font(AppTheme.bodyStrong(15))
                                        .foregroundStyle(AppColors.text)
                                    Text("\(type.remaining) / \(type.capacity) remaining")
                                        .font(AppTheme.caption(12))
                                        .foregroundStyle(AppColors.textMuted)
                                }
                                Spacer()
                                Text(priceText(cents: type.priceCents, currency: type.currencyCode))
                                    .font(AppTheme.bodyStrong(15))
                                    .foregroundStyle(AppColors.primary)
                            }
                        }
                    }

                    if !additionalTicketDrafts.isEmpty {
                        Divider().overlay(AppColors.stroke.opacity(0.6))
                        Text("Add new ticket types")
                            .font(AppTheme.caption(12))
                            .foregroundStyle(AppColors.textMuted)

                        ForEach($additionalTicketDrafts) { $draft in
                            VStack(alignment: .leading, spacing: 8) {
                                TextField("Name", text: $draft.name)
                                    .textFieldStyle(ThemedTextFieldStyle())
                                TextField("Price (USD)", text: $draft.priceText)
                                    .keyboardType(.decimalPad)
                                    .textFieldStyle(ThemedTextFieldStyle())
                                TextField("Capacity", text: $draft.capacityText)
                                    .keyboardType(.numberPad)
                                    .textFieldStyle(ThemedTextFieldStyle())

                                Button("Remove New Ticket Type") {
                                    removeAdditionalDraft(id: draft.id)
                                }
                                .font(AppTheme.bodyStrong(14))
                                .foregroundStyle(AppColors.accent)
                            }
                            if draft.id != additionalTicketDrafts.last?.id {
                                Divider().overlay(AppColors.stroke.opacity(0.6))
                            }
                        }
                    }

                    Button("Add New Ticket Type") {
                        additionalTicketDrafts.append(TicketTypeDraft())
                    }
                    .buttonStyle(.bordered)
                    .tint(AppColors.primary)

                    if !additionalTicketsValidationMessage.isEmpty {
                        Text(additionalTicketsValidationMessage)
                            .font(AppTheme.caption(12))
                            .foregroundStyle(AppColors.accent)
                    }
                }
            }
        }
    }

    private var isSaveDisabled: Bool {
        title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
            category.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
            location.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
            !isLocationReady ||
            !doorsOpenValidationMessage.isEmpty ||
            !additionalTicketsValidationMessage.isEmpty ||
            endDate <= startDate
    }

    private var existingImageURL: URL? {
        editingEvent?.heroImageURL
    }

    private var shouldShowExistingRemoteImage: Bool {
        selectedPreviewImage == nil && !shouldRemoveExistingImage && existingImageURL != nil
    }

    private func removeDraft(id: String) {
        ticketDrafts.removeAll { $0.id == id }
    }

    private func removeAdditionalDraft(id: String) {
        additionalTicketDrafts.removeAll { $0.id == id }
    }

    private func save() async {
        guard let sellerId = sessionController.userId else { return }
        isSaving = true
        defer { isSaving = false }
        localError = nil
        if let editingEvent {
            await eventController.updateEvent(
                eventId: editingEvent.id,
                title: title,
                details: details,
                category: category,
                locationName: location,
                latitude: selectedCoordinate?.latitude,
                longitude: selectedCoordinate?.longitude,
                startDate: startDate,
                endDate: endDate,
                doorsOpenDate: doorsOpenDate,
                heroImageData: selectedImageData,
                removeHeroImage: shouldRemoveExistingImage,
                additionalTicketTypes: preparedAdditionalTicketDrafts
            )
            if let errorMessage = eventController.errorMessage {
                localError = errorMessage
                return
            }
            await eventController.loadSellerEvents(forSellerId: sellerId)
            dismiss()
            return
        }

        await eventController.createEvent(
            title: title,
            details: details,
            category: category,
            locationName: location,
            latitude: selectedCoordinate?.latitude,
            longitude: selectedCoordinate?.longitude,
            startDate: startDate,
            endDate: endDate,
            doorsOpenDate: doorsOpenDate,
            sellerId: sellerId,
            ticketTypes: ticketDrafts,
            heroImageData: selectedImageData
        )
        if let errorMessage = eventController.errorMessage {
            localError = errorMessage
            return
        }
        await eventController.loadSellerEvents(forSellerId: sellerId)
        dismiss()
    }

    private func loadSelectedImage() async {
        guard let selectedPhotoItem else { return }
        do {
            guard let rawData = try await selectedPhotoItem.loadTransferable(type: Data.self) else {
                localError = "Unable to read the selected image."
                return
            }
            guard let normalized = normalizedJPEGData(from: rawData),
                  let previewImage = UIImage(data: normalized) else {
                localError = "Unsupported image format."
                return
            }
            selectedImageData = normalized
            selectedPreviewImage = previewImage
            shouldRemoveExistingImage = false
            localError = nil
        } catch {
            localError = error.localizedDescription
        }
    }

    private func normalizedJPEGData(from rawData: Data) -> Data? {
        guard let image = UIImage(data: rawData) else { return nil }

        let maxDimension: CGFloat = 1920
        let originalSize = image.size
        let largestSide = max(originalSize.width, originalSize.height)
        let scale = largestSide > maxDimension ? maxDimension / largestSide : 1
        let targetSize = CGSize(width: originalSize.width * scale, height: originalSize.height * scale)

        let renderer = UIGraphicsImageRenderer(size: targetSize)
        let resized = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
        return resized.jpegData(compressionQuality: 0.82)
    }

    private var isLocationReady: Bool {
        selectedCoordinate != nil && isLocationConfirmed
    }

    private var locationValidationMessage: String {
        if location.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "Location is required."
        }
        if selectedCoordinate == nil {
            return "Choose a suggestion or preview this location on the map."
        }
        if !isLocationConfirmed {
            return "Confirm the map location before saving."
        }
        return ""
    }

    private var doorsOpenValidationMessage: String {
        if doorsOpenDate > startDate {
            return "Doors open time must be earlier than or equal to event start."
        }
        return ""
    }

    private var additionalTicketsValidationMessage: String {
        guard editingEvent != nil else { return "" }
        for draft in additionalTicketDrafts where !isDraftBlank(draft) {
            if draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                draft.priceCents == nil ||
                draft.capacity == nil {
                return "Each new ticket type must include name, price, and capacity."
            }
        }
        return ""
    }

    private var preparedAdditionalTicketDrafts: [TicketTypeDraft] {
        additionalTicketDrafts.filter { !isDraftBlank($0) }
    }

    private func isDraftBlank(_ draft: TicketTypeDraft) -> Bool {
        draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            draft.priceText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            draft.capacityText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func handleLocationTextChange(_ newValue: String) {
        locationSearch.updateQuery(newValue)
        let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed != selectedLocationText {
            selectedCoordinate = nil
            selectedLocationText = nil
            isLocationConfirmed = false
        }
    }

    private func selectSuggestion(_ suggestion: LocationSuggestion) async {
        guard let resolved = await locationSearch.resolveSuggestion(suggestion) else {
            return
        }
        applyResolvedLocation(name: resolved.name, coordinate: resolved.coordinate)
    }

    private func previewTypedLocation() async {
        guard let resolved = await locationSearch.resolveQuery(location) else {
            return
        }
        applyResolvedLocation(name: resolved.name, coordinate: resolved.coordinate)
    }

    private func applyResolvedLocation(name: String, coordinate: CLLocationCoordinate2D) {
        selectedLocationText = name.trimmingCharacters(in: .whitespacesAndNewlines)
        location = selectedLocationText ?? name
        selectedCoordinate = coordinate
        isLocationConfirmed = false
        locationSearch.clearSuggestions()
    }

    private func priceText(cents: Int64, currency: String) -> String {
        CurrencyFormatter.string(cents: cents, currencyCode: currency)
    }
}
