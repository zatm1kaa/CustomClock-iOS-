import PhotosUI
import SwiftUI
import UIKit
import WidgetKit

struct ContentView: View {
    @State private var settings = ClockSettings.load()
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var previewImage: UIImage?
    @State private var cachedOriginalImage: UIImage?
    @State private var isProcessingPhoto = false
    @State private var statusBanner: String?
    @State private var showFineTuning = false
    @State private var recropTask: Task<Void, Never>?
    @State private var isUploadingToCatbox = false
    @State private var uploadedWallpaperURL: String?
    @State private var uploadError: String?
    @State private var showFreeAppleIDDisclosure = false
    @State private var previewKind = 0

    private let cardBackground = Color(white: 0.10)
    private let cardBorder = Color.white.opacity(0.08)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    previewSection
                    backgroundSection
                    clockStyleSection
                    dashboardSection
                    fineTuningSection
                    freeAppleIDSection
                    applySection
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .background(Color(red: 0.04, green: 0.04, blue: 0.05).ignoresSafeArea())
            .navigationTitle("CarbonClock")
            .navigationBarTitleDisplayMode(.inline)
        }
        .onAppear {
            loadInitialImages()
        }
        .onChange(of: selectedPhotoItem) { _, newItem in
            guard let newItem else { return }
            Task {
                await importWallpaperPhoto(from: newItem)
            }
        }
        .onChange(of: settings.selectedPosition) { _, newPos in
            previewImage = AppGroupResolver.loadCroppedImage(for: newPos)
            settings.save()
        }
        .onChange(of: settings.iconLayoutMode) { _, _ in
            scheduleRecrop()
        }
        .onChange(of: settings.offsetX) { _, _ in
            scheduleRecrop()
        }
        .onChange(of: settings.offsetY) { _, _ in
            scheduleRecrop()
        }
        .onChange(of: settings.cropScale) { _, _ in
            scheduleRecrop()
        }
    }

    // MARK: - Sections

    private var previewSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Предпросмотр виджета")
                    .font(.headline)
                Spacer()
                Text(settings.selectedPosition.title)
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color.white.opacity(0.10), in: Capsule())
            }

            Picker("Тип виджета", selection: $previewKind) {
                Text("Часы").tag(0)
                Text("Дашборд").tag(1)
            }
            .pickerStyle(.segmented)

            TimelineView(.periodic(from: .now, by: 1)) { context in
                if previewKind == 0 {
                    OverlappingClockView(
                        date: context.date,
                        settings: settings,
                        backgroundImage: previewImage,
                        includeBackground: true
                    )
                } else {
                    let previewCity = settings.weatherCity.trimmingCharacters(in: .whitespacesAndNewlines)
                    let sampleWeather = WeatherSnapshot(
                        temperatureC: 4,
                        apparentTempC: 2,
                        weatherCode: 2,
                        isDay: true,
                        cityName: previewCity.isEmpty ? "Киев" : previewCity,
                        fetchedAt: context.date
                    )
                    DashboardClockView(
                        date: context.date,
                        settings: settings,
                        weather: sampleWeather,
                        barMode: settings.dashboardBarMode,
                        batteryPercent: liveBatteryPercent,
                        backgroundImage: previewImage,
                        includeBackground: true
                    )
                }
            }
            .aspectRatio(338.0 / 158.0, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(Color.white.opacity(0.12), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.45), radius: 14, x: 0, y: 6)
        }
    }

    private var backgroundSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Фон и расположение")
                .font(.headline)

            Picker("Режим фона", selection: $settings.backgroundMode) {
                ForEach(ClockSettings.BackgroundMode.allCases) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)

            if settings.backgroundMode == .wallpaper {
                PhotosPicker(selection: $selectedPhotoItem, matching: .images, photoLibrary: .shared()) {
                    HStack(spacing: 10) {
                        if isProcessingPhoto {
                            ProgressView()
                                .tint(.white)
                        } else {
                            Image(systemName: "photo.on.rectangle.angled")
                                .font(.body.weight(.semibold))
                        }
                        Text(previewImage == nil ? "Выбрать скриншот обоев" : "Заменить скриншот обоев")
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(14)
                    .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)

                Text("Сделай скриншот пустой страницы рабочего стола (удерживай экран в режиме тряски и пролистай на пустую страницу вправо) и выбери его здесь.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                VStack(alignment: .leading, spacing: 6) {
                    Text("Позиция виджета на экране")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Picker("Позиция", selection: $settings.selectedPosition) {
                        ForEach(ClockSettings.WidgetPosition.allCases) { pos in
                            Text(pos.title).tag(pos)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Размер иконок на рабочем столе")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Picker("Размер иконок", selection: $settings.iconLayoutMode) {
                        ForEach(ClockSettings.IconLayoutMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                }
            }
        }
        .padding(16)
        .background(cardBackground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(cardBorder, lineWidth: 1)
        )
    }

    private var clockStyleSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Стиль часов")
                .font(.headline)

            sliderRow(
                title: "Прозрачность цифр",
                valueText: "\(Int((settings.opacity * 100).rounded()))%",
                value: $settings.opacity,
                range: 0.55...1.0,
                step: 0.01
            )

            sliderRow(
                title: "Нахлёст цифр",
                valueText: "\(Int((settings.overlap * 100).rounded()))%",
                value: $settings.overlap,
                range: 0.02...0.24,
                step: 0.005
            )

            sliderRow(
                title: "Размер цифр",
                valueText: "\(Int((settings.fontScale * 100).rounded()))%",
                value: $settings.fontScale,
                range: 0.75...1.18,
                step: 0.01
            )

            Toggle("24-часовой формат", isOn: $settings.use24Hour)
                .font(.subheadline)
                .tint(.white)
        }
        .padding(16)
        .background(cardBackground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(cardBorder, lineWidth: 1)
        )
    }

    private var dashboardSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Настройки Дашборда")
                .font(.headline)

            VStack(alignment: .leading, spacing: 6) {
                Text("Город для погоды (Open-Meteo)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                TextField("Например: Киев, Варшава, Берлин", text: $settings.weatherCity)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .padding(12)
                    .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Нижняя полоса")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Picker("Нижняя полоса", selection: $settings.dashboardBarMode) {
                    ForEach(ClockSettings.DashboardBarMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
            }
        }
        .padding(16)
        .background(cardBackground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(cardBorder, lineWidth: 1)
        )
    }

    private var fineTuningSection: some View {
        DisclosureGroup(isExpanded: $showFineTuning) {
            VStack(alignment: .leading, spacing: 14) {
                Text("Если фон в виджете чуть сместился относительно обоев на 5–15 px, подправь вырезку здесь.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.top, 6)

                sliderRow(
                    title: "Смещение по вертикали (Y)",
                    valueText: "\(Int(settings.offsetY.rounded())) px",
                    value: $settings.offsetY,
                    range: -140...140,
                    step: 1
                )

                sliderRow(
                    title: "Смещение по горизонтали (X)",
                    valueText: "\(Int(settings.offsetX.rounded())) px",
                    value: $settings.offsetX,
                    range: -60...60,
                    step: 1
                )

                sliderRow(
                    title: "Масштаб вырезки",
                    valueText: "\(Int((settings.cropScale * 100).rounded()))%",
                    value: $settings.cropScale,
                    range: 0.90...1.10,
                    step: 0.005
                )

                Button("Сбросить подгонку") {
                    settings.offsetX = 0
                    settings.offsetY = 0
                    settings.cropScale = 1.0
                }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
            }
        } label: {
            Text("Точная подгонка фона")
                .font(.headline)
                .foregroundStyle(.primary)
        }
        .tint(.white)
        .padding(16)
        .background(cardBackground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(cardBorder, lineWidth: 1)
        )
    }

    @ViewBuilder
    private var freeAppleIDSection: some View {
        if AppGroupResolver.isAppGroupAvailable {
            DisclosureGroup(isExpanded: $showFreeAppleIDDisclosure) {
                freeAppleIDContent
                    .padding(.top, 8)
            } label: {
                Text("Для бесплатного Apple ID (Sideloadly / SideStore)")
                    .font(.headline)
                    .foregroundStyle(.primary)
            }
            .tint(.white)
            .padding(16)
            .background(cardBackground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(cardBorder, lineWidth: 1)
            )
        } else {
            VStack(alignment: .leading, spacing: 12) {
                Text("Для бесплатного Apple ID (Sideloadly / SideStore)")
                    .font(.headline)
                freeAppleIDContent
            }
            .padding(16)
            .background(cardBackground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(Color.orange.opacity(0.35), lineWidth: 1)
            )
        }
    }

    private var freeAppleIDContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("На бесплатном Apple ID iOS отключает общий App Group, поэтому виджет не видит файлы приложения напрямую. Загрузи готовую вырезку в 1 тап на catbox.moe, зажми виджет → «Изменить виджет» → вставь ссылку в «Ссылка на фон (URL)».")
                .font(.caption)
                .foregroundStyle(.secondary)

            Button {
                Task {
                    await uploadCurrentCropToCatbox()
                }
            } label: {
                HStack(spacing: 10) {
                    if isUploadingToCatbox {
                        ProgressView()
                            .tint(.white)
                    } else {
                        Image(systemName: "icloud.and.arrow.up")
                            .font(.body.weight(.semibold))
                    }
                    Text(isUploadingToCatbox ? "Загрузка на catbox.moe..." : "Получить ссылку на вырезку (catbox.moe)")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                }
                .padding(14)
                .background(
                    Color.white.opacity((previewImage == nil || isUploadingToCatbox) ? 0.04 : 0.12),
                    in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                )
            }
            .buttonStyle(.plain)
            .disabled(previewImage == nil || isUploadingToCatbox)

            if let uploadedWallpaperURL {
                VStack(alignment: .leading, spacing: 8) {
                    Text(uploadedWallpaperURL)
                        .font(.caption.monospaced())
                        .foregroundStyle(.white)
                        .textSelection(.enabled)
                        .lineLimit(2)

                    Button {
                        UIPasteboard.general.string = uploadedWallpaperURL
                        let generator = UINotificationFeedbackGenerator()
                        generator.notificationOccurred(.success)
                        showConfirmation("Ссылка скопирована")
                    } label: {
                        Label("Скопировать", systemImage: "doc.on.doc")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Color.white.opacity(0.14), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            if let uploadError {
                Text(uploadError)
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            Text(
                "Текущие значения для «Изменить виджет»: Прозрачность: \(Int((settings.opacity * 100).rounded()))% • Нахлёст: \(Int((settings.overlap * 100).rounded()))% • Размер: \(Int((settings.fontScale * 100).rounded()))%"
            )
            .font(.caption2)
            .foregroundStyle(.secondary)
        }
    }

    private var applySection: some View {
        VStack(spacing: 10) {
            Button {
                applyChangesToWidget()
            } label: {
                HStack {
                    Image(systemName: "checkmark.circle.fill")
                    Text("Применить к виджету")
                        .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 15)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .foregroundStyle(.black)
            }
            .buttonStyle(.plain)

            if let statusBanner {
                Text(statusBanner)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.green)
                    .transition(.opacity)
            }

            HStack(spacing: 6) {
                Circle()
                    .fill(AppGroupResolver.isAppGroupAvailable ? Color.green : Color.orange)
                    .frame(width: 8, height: 8)
                Text(
                    AppGroupResolver.isAppGroupAvailable
                    ? "App Group активен (\(AppGroupResolver.resolvedGroupID ?? ""))"
                    : "App Group отключён (бесплатный Apple ID) — используй ссылку на фон выше"
                )
                .font(.caption2)
                .foregroundStyle(.secondary)
            }
            .padding(.top, 2)
        }
    }

    private func sliderRow(
        title: String,
        valueText: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        step: Double
    ) -> some View {
        VStack(spacing: 4) {
            HStack {
                Text(title)
                    .font(.subheadline)
                Spacer()
                Text(valueText)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Slider(value: value, in: range, step: step)
                .tint(.white)
        }
    }

    // MARK: - Actions

    private var liveBatteryPercent: Int? {
        let level = UIDevice.current.batteryLevel
        return level >= 0 ? Int((level * 100).rounded()) : 85
    }

    private func loadInitialImages() {
        UIDevice.current.isBatteryMonitoringEnabled = true
        previewImage = AppGroupResolver.loadCroppedImage(for: settings.selectedPosition)
        cachedOriginalImage = AppGroupResolver.loadOriginalWallpaper()
    }

    private func importWallpaperPhoto(from item: PhotosPickerItem) async {
        await MainActor.run {
            isProcessingPhoto = true
        }
        defer {
            Task { @MainActor in
                isProcessingPhoto = false
            }
        }

        guard let data = try? await item.loadTransferable(type: Data.self),
              let rawImage = UIImage(data: data) else {
            return
        }

        let upright = WallpaperCropper.normalizedUpImage(rawImage)
        var updatedSettings = settings
        updatedSettings.wallpaperVersion += 1

        let success = WallpaperCropper.saveAndCropAllPositions(from: upright, settings: updatedSettings)
        let newPreview = AppGroupResolver.loadCroppedImage(for: updatedSettings.selectedPosition)

        await MainActor.run {
            cachedOriginalImage = upright
            settings = updatedSettings
            settings.save()
            previewImage = newPreview
            WidgetCenter.shared.reloadAllTimelines()
            showConfirmation(success ? "Обои вырезаны и применены к виджету" : "Не удалось сохранить обои")
        }
    }

    private func scheduleRecrop() {
        recropTask?.cancel()
        recropTask = Task {
            try? await Task.sleep(nanoseconds: 120_000_000)
            guard !Task.isCancelled else { return }

            let source = cachedOriginalImage ?? AppGroupResolver.loadOriginalWallpaper()
            guard let source else { return }

            let snapshot = settings
            WallpaperCropper.recropAllPositions(from: source, settings: snapshot)
            let updatedPreview = AppGroupResolver.loadCroppedImage(for: snapshot.selectedPosition)

            await MainActor.run {
                cachedOriginalImage = source
                previewImage = updatedPreview
            }
        }
    }

    private func applyChangesToWidget() {
        recropTask?.cancel()

        if let source = cachedOriginalImage ?? AppGroupResolver.loadOriginalWallpaper() {
            cachedOriginalImage = source
            WallpaperCropper.recropAllPositions(from: source, settings: settings)
            previewImage = AppGroupResolver.loadCroppedImage(for: settings.selectedPosition)
        }

        settings.wallpaperVersion += 1
        settings.save()
        WidgetCenter.shared.reloadAllTimelines()

        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
        showConfirmation("Виджет обновлён")
    }

    private func uploadCurrentCropToCatbox() async {
        guard let currentCrop = previewImage else { return }
        await MainActor.run {
            isUploadingToCatbox = true
            uploadError = nil
        }

        do {
            let url = try await RemoteWallpaperFetcher.uploadToCatbox(image: currentCrop)
            await MainActor.run {
                uploadedWallpaperURL = url
                UIPasteboard.general.string = url
                isUploadingToCatbox = false
                let generator = UINotificationFeedbackGenerator()
                generator.notificationOccurred(.success)
                showConfirmation("Ссылка скопирована! Вставь её в «Изменить виджет»")
            }
        } catch {
            await MainActor.run {
                isUploadingToCatbox = false
                uploadError = error.localizedDescription
            }
        }
    }

    private func showConfirmation(_ message: String) {
        withAnimation {
            statusBanner = message
        }
        Task {
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            await MainActor.run {
                withAnimation {
                    if statusBanner == message {
                        statusBanner = nil
                    }
                }
            }
        }
    }
}
