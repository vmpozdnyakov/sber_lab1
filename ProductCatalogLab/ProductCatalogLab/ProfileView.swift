import SwiftUI
import PhotosUI
import UIKit

@MainActor
struct ProfileScreen: View {
    @ObservedObject private var viewModel: AppViewModel
    @State private var draft: ProfileData
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var isResetConfirmationPresented = false
    @State private var photoError: String?

    init(viewModel: AppViewModel) {
        self.viewModel = viewModel
        _draft = State(initialValue: viewModel.profile)
    }

    private var isPhoneInvalid: Bool {
        !draft.phone.isEmpty && !PhoneValidator.isValidRussianPhone(draft.phone)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    avatarSection
                    personalDataSection
                    notesSection
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 24)
                .frame(maxWidth: 620)
                .frame(maxWidth: .infinity)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Профиль")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Выйти", systemImage: "rectangle.portrait.and.arrow.right") {
                        persistDraft()
                        viewModel.logout()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Сбросить регистрацию", systemImage: "trash", role: .destructive) {
                        isResetConfirmationPresented = true
                    }
                    .tint(.red)
                }
            }
            .alert("Сбросить регистрацию?", isPresented: $isResetConfirmationPresented) {
                Button("Сбросить все данные", role: .destructive) {
                    viewModel.resetLocalDataForTesting()
                }
                Button("Отмена", role: .cancel) {}
            } message: {
                Text("Будут удалены логин, пароль, профиль, фото и настройки приложения.")
            }
            .onChange(of: selectedPhoto) { _, item in
                guard let item else { return }
                Task { await loadPhoto(from: item) }
            }
        }
    }

    private var avatarSection: some View {
        VStack(spacing: 14) {
            PhotosPicker(selection: $selectedPhoto, matching: .images) {
                ZStack(alignment: .bottomTrailing) {
                    Group {
                        if let data = draft.avatarData, let image = UIImage(data: data) {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFill()
                        } else {
                            Text(draft.avatarEmoji)
                                .font(.system(size: 76))
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .background(.blue.opacity(0.10))
                        }
                    }
                    .frame(width: 156, height: 156)
                    .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 34, style: .continuous)
                            .stroke(.blue.opacity(0.22), lineWidth: 1)
                    }

                    Image(systemName: "photo.badge.plus")
                        .font(.title3.bold())
                        .foregroundStyle(.white)
                        .padding(11)
                        .background(.blue, in: Circle())
                        .overlay(Circle().stroke(Color(.systemBackground), lineWidth: 3))
                        .offset(x: 7, y: 7)
                }
            }
            .buttonStyle(.plain)

            Text("Нажмите, чтобы выбрать фото из галереи")
                .font(.footnote)
                .foregroundStyle(.secondary)

            if draft.avatarData != nil {
                Button("Удалить фото", role: .destructive) {
                    draft.avatarData = nil
                    persistDraft()
                }
                .font(.footnote.weight(.semibold))
            }

            if let photoError {
                Label(photoError, systemImage: "exclamationmark.triangle.fill")
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .background(.background, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    private var personalDataSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label("Личные данные", systemImage: "person.text.rectangle")
                .font(.headline)

            ProfileTextField(
                title: "Имя",
                icon: "person.fill",
                text: limitedBinding(for: \ProfileData.name),
                contentType: .givenName
            )

            ProfileTextField(
                title: "Фамилия",
                icon: "person.fill",
                text: limitedBinding(for: \ProfileData.surname),
                contentType: .familyName
            )

            VStack(alignment: .leading, spacing: 7) {
                ProfileTextField(
                    title: "Номер телефона",
                    icon: "phone.fill",
                    text: binding(for: \ProfileData.phone),
                    keyboard: .phonePad,
                    contentType: .telephoneNumber,
                    isInvalid: isPhoneInvalid
                )
                if isPhoneInvalid {
                    Text("Введите российский номер, например +7 (999) 123-45-67")
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
        }
        .padding(20)
        .background(.background, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private var notesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Заметки", systemImage: "note.text")
                .font(.headline)

            ZStack(alignment: .topLeading) {
                if draft.notes.isEmpty {
                    Text("Любой текст без ограничения по длине")
                        .foregroundStyle(.tertiary)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 9)
                }
                TextEditor(text: binding(for: \ProfileData.notes))
                    .frame(minHeight: 190)
                    .scrollContentBackground(.hidden)
                    .background(.clear)
            }
            .padding(12)
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(.secondary.opacity(0.18), lineWidth: 1)
            }
        }
        .padding(20)
        .background(.background, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private func binding(for keyPath: WritableKeyPath<ProfileData, String>) -> Binding<String> {
        Binding(
            get: { draft[keyPath: keyPath] },
            set: { value in
                draft[keyPath: keyPath] = value
                persistDraft()
            }
        )
    }

    private func limitedBinding(for keyPath: WritableKeyPath<ProfileData, String>) -> Binding<String> {
        Binding(
            get: { draft[keyPath: keyPath] },
            set: { value in
                draft[keyPath: keyPath] = String(value.prefix(20))
                persistDraft()
            }
        )
    }

    private func persistDraft() {
        viewModel.saveProfile(draft)
    }

    private func loadPhoto(from item: PhotosPickerItem) async {
        do {
            guard let data = try await item.loadTransferable(type: Data.self),
                  let image = UIImage(data: data),
                  let normalized = image.normalizedProfileJPEGData() else {
                photoError = "Не удалось прочитать выбранное изображение"
                return
            }
            draft.avatarData = normalized
            photoError = nil
            persistDraft()
        } catch {
            photoError = "Не удалось загрузить выбранное изображение"
        }
    }
}

private struct ProfileTextField: View {
    let title: String
    let icon: String
    @Binding var text: String
    var keyboard: UIKeyboardType = .default
    var contentType: UITextContentType?
    var isInvalid = false

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(isInvalid ? .red : .blue)
                .frame(width: 22)
            TextField(title, text: $text)
                .keyboardType(keyboard)
                .textContentType(contentType)
                .textInputAutocapitalization(keyboard == .phonePad ? .never : .words)
                .autocorrectionDisabled(keyboard == .phonePad)
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 54)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(isInvalid ? .red : .blue.opacity(0.15), lineWidth: isInvalid ? 1.5 : 1)
        }
    }
}

private extension UIImage {
    func normalizedProfileJPEGData(maxDimension: CGFloat = 1024) -> Data? {
        let longestSide = max(size.width, size.height)
        let scale = min(1, maxDimension / max(longestSide, 1))
        let targetSize = CGSize(width: size.width * scale, height: size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: targetSize)
        let normalized = renderer.image { _ in
            draw(in: CGRect(origin: .zero, size: targetSize))
        }
        return normalized.jpegData(compressionQuality: 0.82)
    }
}

#Preview {
    ProfileScreen(viewModel: AppViewModel())
}
