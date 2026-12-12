import SwiftUI

struct SettingsView: View {
    @ObservedObject var s: Settings
    var onBim: () -> Void
    @Environment(\.dismiss) private var dismiss

    private func row(_ title: String, _ value: Binding<Double>, _ range: ClosedRange<Double>) -> some View {
        VStack(alignment: .leading) {
            Text("\(title): \(value.wrappedValue, specifier: "%.3f")")
            Slider(value: value, in: range)
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Lente") {
                    row("k1 (barril)", $s.k1, -0.5...1.0)
                    row("k2 (bordes)", $s.k2, -0.5...1.0)
                    row("Separación de ojos", $s.shift, -0.25...0.25)
                    row("Zoom", $s.zoom, 0.5...1.5)
                }
                Section("Video") {
                    Toggle("El video ya viene lado a lado", isOn: $s.sideBySide)
                }
                Section("Red") {
                    TextField("IP del PC", text: $s.pcIP)
                        .keyboardType(.numbersAndPunctuation)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                }
                Section("Extras") {
                    Button("BIM BIM BAM BAM") { dismiss(); onBim() }
                        .font(.headline)
                }
                Section {
                    Button("Restablecer lente", role: .destructive) { s.reset() }
                }
            }
            .navigationTitle("Ajustes")
            .toolbar { Button("Listo") { dismiss() } }
        }
    }
}
