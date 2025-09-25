import SwiftUI

// ======================= AUTH (Sign Up / Login) =================
struct AuthView: View {
    @AppStorage("auth.loggedIn") private var loggedIn = false
    @AppStorage("auth.email") private var storedEmail = ""
    @AppStorage("auth.password") private var storedPassword = "" // demo only — use Keychain in prod

    @State private var mode: Mode = .login
    @State private var email = ""
    @State private var password = ""
    @State private var confirm = ""
    @State private var error: String?

    enum Mode { case login, signup }

    var body: some View {
        NavigationView {
            ZStack {
                AppTheme.gradient.ignoresSafeArea()
                VStack(spacing: 16) {
                    Spacer(minLength: 20)

                    Text(mode == .login ? "Welcome back" : "Create your account")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundColor(.white)

                    VStack(spacing: 12) {
                        TextField("Email", text: $email)
                            .textInputAutocapitalization(.never)
                            .keyboardType(.emailAddress)
                            .autocorrectionDisabled()
                            .padding()
                            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))

                        SecureField("Password", text: $password)
                            .textContentType(.password)
                            .padding()
                            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))

                        if mode == .signup {
                            SecureField("Confirm password", text: $confirm)
                                .textContentType(.password)
                                .padding()
                                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                        }
                    }

                    if let e = error {
                        Text(e).font(.footnote).foregroundColor(.red.opacity(0.9))
                    }

                    Button { submit() } label: {
                        Text(mode == .login ? "Log In" : "Sign Up")
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.white.opacity(0.9), in: RoundedRectangle(cornerRadius: 12))
                            .foregroundColor(.black)
                            .font(.headline)
                    }

                    Button {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                            mode = (mode == .login) ? .signup : .login
                            error = nil; confirm = ""
                        }
                    } label: {
                        Text(mode == .login ? "Need an account? Sign up" : "Have an account? Log in")
                            .foregroundColor(.white.opacity(0.9))
                            .padding(.top, 4)
                    }

                    Spacer()
                }
                .padding()
                .navigationBarHidden(true)
            }
        }
        .onAppear { email = storedEmail }
    }

    private func submit() {
        error = nil
        guard email.contains("@"), email.contains(".") else { error = "Enter a valid email."; return }
        guard password.count >= 6 else { error = "Password must be at least 6 characters."; return }
        switch mode {
        case .signup:
            guard password == confirm else { error = "Passwords do not match."; return }
            storedEmail = email
            storedPassword = password
            loggedIn = true
        case .login:
            guard storedEmail == email, storedPassword == password else {
                error = "Email or password incorrect."
                return
            }
            loggedIn = true
        }
    }
}
