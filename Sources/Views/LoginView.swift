import CoreImage
import CoreImage.CIFilterBuiltins
import SwiftUI

struct LoginView: View {
    @EnvironmentObject var vm: AppViewModel
    @EnvironmentObject var theme: ThemeManager
    @Environment(\.colorScheme) var scheme

    @State private var username: String = ""
    @State private var password: String = ""
    @State private var showPassword: Bool = false
    @State private var captchaCode: String = ""
    @State private var highContrast: Bool = true

    @State private var session: CaptchaSession?
    @State private var processedCaptcha: UIImage?
    @State private var isLoading: Bool = false
    @State private var errorText: String?
    @State private var showAppearance: Bool = false

    private static let ciContext = CIContext()

    var body: some View {
        StyledBackdrop {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack {
                        Spacer()
                        Button {
                            showAppearance = true
                        } label: {
                            Image(systemName: "paintpalette.fill")
                                .font(.system(size: 18, weight: .medium))
                                .foregroundColor(theme.accent(for: scheme))
                                .padding(10)
                                .background(Circle().fill(.ultraThinMaterial))
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(theme.accent(for: scheme).opacity(0.18))
                                .frame(width: 54, height: 54)
                            Image(systemName: "graduationcap.fill")
                                .font(.system(size: 24))
                                .foregroundColor(theme.accent(for: scheme))
                        }

                        Text("eCUMpus")
                            .font(.system(size: 32, weight: .semibold))
                        Text("Клиент электронного кампуса СКФУ. Сессия сохраняется локально в Keychain на 14 дней.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    StyledCard(padding: 18) {
                        VStack(spacing: 14) {
                            TextField("Логин", text: $username)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .padding(13)
                                .background(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(Color.primary.opacity(0.06))
                                )

                            HStack {
                                if showPassword {
                                    TextField("Пароль", text: $password)
                                        .textInputAutocapitalization(.never)
                                        .autocorrectionDisabled()
                                } else {
                                    SecureField("Пароль", text: $password)
                                }
                                Button {
                                    showPassword.toggle()
                                } label: {
                                    Image(systemName: showPassword ? "eye.slash" : "eye")
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(13)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(Color.primary.opacity(0.06))
                            )

                            // Окно капчи
                            ZStack {
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(Color.white)
                                    .frame(height: 86)

                                if let img = highContrast ? (processedCaptcha ?? session?.captchaImage) : session?.captchaImage {
                                    Image(uiImage: img)
                                        .resizable()
                                        .scaledToFit()
                                        .padding(6)
                                        .frame(height: 86)
                                } else if isLoading {
                                    ProgressView()
                                        .tint(.gray)
                                } else {
                                    Text("Не удалось загрузить капчу")
                                        .font(.subheadline)
                                        .foregroundColor(.gray)
                                }
                            }

                            HStack {
                                Button {
                                    highContrast.toggle()
                                } label: {
                                    Label(highContrast ? "Оригинал" : "Контраст", systemImage: "circle.lefthalf.filled")
                                        .font(.subheadline.weight(.medium))
                                }
                                Spacer()
                                Button {
                                    Task { await reloadCaptcha() }
                                } label: {
                                    Label("Обновить", systemImage: "arrow.clockwise")
                                        .font(.subheadline.weight(.medium))
                                }
                                .disabled(isLoading)
                            }
                            .tint(theme.accent(for: scheme))

                            TextField("Ответ на пример", text: $captchaCode)
                                .keyboardType(.numberPad)
                                .padding(13)
                                .background(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(Color.primary.opacity(0.06))
                                )

                            if let errorText {
                                Text(errorText)
                                    .font(.footnote)
                                    .foregroundColor(theme.dangerColor(for: scheme))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }

                            Button {
                                Task { await submitLogin() }
                            } label: {
                                HStack {
                                    if isLoading {
                                        ProgressView()
                                            .tint(.white)
                                    } else {
                                        Text("Войти")
                                            .font(.headline)
                                    }
                                }
                                .frame(maxWidth: .infinity)
                                .frame(height: 50)
                                .background(
                                    Capsule()
                                        .fill(canSubmit ? theme.accent(for: scheme) : Color.gray.opacity(0.35))
                                )
                                .foregroundColor(
                                    canSubmit && theme.palette == .amoledMono && scheme == .dark ? .black : .white
                                )
                            }
                            .disabled(!canSubmit)
                            .padding(.top, 4)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .sheet(isPresented: $showAppearance) {
            AppearanceSheetView()
        }
        .task {
            if username.isEmpty {
                username = vm.savedLogin
            }
            await reloadCaptcha()
        }
    }

    private var canSubmit: Bool {
        !isLoading
            && session != nil
            && !username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !password.isEmpty
            && !captchaCode.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func reloadCaptcha() async {
        isLoading = true
        errorText = nil
        do {
            let loaded = try await vm.client.fetchLoginForm()
            session = loaded
            processedCaptcha = applyHighContrast(loaded.captchaImage)
            captchaCode = ""
        } catch {
            session = nil
            processedCaptcha = nil
            errorText = error.localizedDescription
        }
        isLoading = false
    }

    private func submitLogin() async {
        guard let current = session else { return }
        isLoading = true
        errorText = nil
        let outcome = await vm.client.login(
            username: username,
            password: password,
            captchaCode: captchaCode,
            verificationToken: current.verificationToken
        )
        switch outcome {
        case .success:
            vm.onLoginSuccess()
        case .error(let msg):
            errorText = msg
            await reloadCaptcha()
        }
        isLoading = false
    }

    private func applyHighContrast(_ image: UIImage) -> UIImage? {
        guard let ciImg = CIImage(image: image) else { return nil }
        let filter = CIFilter.colorControls()
        filter.inputImage = ciImg
        filter.saturation = 0.0
        filter.contrast = 2.6
        guard let output = filter.outputImage,
              let cg = Self.ciContext.createCGImage(output, from: output.extent) else {
            return nil
        }
        return UIImage(cgImage: cg)
    }
}
