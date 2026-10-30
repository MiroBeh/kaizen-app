import SwiftUI

/// What a display-only design system costs once screens start taking input: a
/// numeric field, a row whose tick writes a record, and — for the picker — a
/// field holding text that is never stored.
///
/// This system had no inputs at all before the logging screen: every component
/// in it was a readout, because every screen was. A row that *commits* is the
/// thing that made it grow, and it is still the only component here that writes
/// anything.

// MARK: - A plain monospaced numeric field

/// One field, with one job: the keyboard and the typing rule.
///
/// The logging screen fills it from the set it lines up with last time; the
/// plan holds no weight and no rep count to put there.
struct HUDNumberField<Focus: Hashable>: View {
    enum Kind {
        case reps, weight

        var label: LocalizedStringResource {
            switch self {
            case .reps: "REPS"
            case .weight: "KG"
            }
        }

        var keyboard: UIKeyboardType {
            // `decimalPad` has no return key, which is why committing a set can
            // never be a keystroke — see the dismissal rules on the screen.
            switch self {
            case .reps: .numberPad
            case .weight: .decimalPad
            }
        }

        func sanitized(_ typed: String) -> String {
            switch self {
            case .reps: SetRepsInput.sanitized(typed)
            case .weight: SetWeightInput.sanitized(typed)
            }
        }
    }

    let kind: Kind
    @Binding var text: String
    /// Overrides the field's own caption, for a number that is typed like reps
    /// but is not reps — a set count, say.
    var label: LocalizedStringResource?
    var size: CGFloat = 26
    var focus: FocusState<Focus?>.Binding
    let equals: Focus

    private var isFocused: Bool { focus.wrappedValue == equals }

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(caption).hudRowLabel(9, color: isFocused ? HUD.accent : HUD.secondary)
            ZStack(alignment: .leading) {
                if text.isEmpty {
                    Text(verbatim: "—")
                        .font(.hudDisplay(size))
                        .foregroundStyle(HUD.placeholder)
                }
                TextField("", text: $text)
                    .textFieldStyle(.plain)
                    .font(.hudDisplay(size))
                    .foregroundStyle(HUD.accent)
                    .tint(HUD.accent)
                    .keyboardType(kind.keyboard)
                    .textSelection(.disabled)
                    .focused(focus, equals: equals)
                    .onChange(of: text) { _, typed in
                        let clean = kind.sanitized(typed)
                        if clean != text { text = clean }
                    }
            }
            .frame(minHeight: size + 6)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .hudSurface(
            fill: HUD.panelRaised,
            stroke: isFocused ? HUD.accent : HUD.border,
            brackets: false,
            radius: HUD.controlRadius
        )
        // The whole field is the hit target: a 44pt field you have to hit the
        // digits of is not a field you can hit mid-set.
        .contentShape(.rect)
        .onTapGesture { focus.wrappedValue = equals }
        .accessibilityLabel(accessibilityLabel)
    }

    private var caption: LocalizedStringResource { label ?? kind.label }

    private var accessibilityLabel: Text { Text(caption) }
}

// MARK: - The tick

/// The control on a written row. Filled, because a written Set Entry is the
/// only thing on the logging screen that is a fact.
///
/// Tapping it un-ticks, which is a real delete of a real Set Entry. A draft row
/// carries no tick at all: there is nothing to un-tick, and a draft is discarded
/// by not ticking it.
struct HUDTick: View {
    var size: CGFloat = 30
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(HUD.accent)
                // Fixed, like the box it sits in: a glyph that grew with
                // Dynamic Type would spill out of 30pt.
                Image(systemName: "checkmark")
                    .font(.system(size: size * 0.45, weight: .bold))
                    .foregroundStyle(HUD.background)
            }
            .frame(width: size, height: size)
            // The box people see is 30pt; the box people hit is 44pt.
            .frame(width: HUD.tapTarget, height: HUD.tapTarget)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Logged, tap to undo")
    }
}

// MARK: - A row that commits

/// The full-width tick that sits **directly under** the fields it writes.
///
/// Under rather than beside, so the fields and the commit are one block: what
/// scrolls the fields into view scrolls the commit with it, and the thumb that
/// just typed 77.5 is already on top of it. It is also the biggest tap target on
/// the screen, which is the point at 140bpm.
struct HUDCommitRow: View {
    /// What is about to be written, in the words the written row will use.
    let preview: String
    /// `false` while there is nothing to write.
    let isReady: Bool
    /// Shown when this row holds a set already: the tick saves rather than adds.
    var isCorrection = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Text(verbatim: "✓").font(.hudDisplay(18))
                Text(isCorrection ? "SAVE SET" : "SET DONE")
                    .font(.hudLabel(12, weight: .semibold))
                    .tracking(1.2)
                Spacer(minLength: 0)
                // The screen says what it is about to write, next to the thing
                // that writes it.
                Text(preview).font(.hudDisplay(16))
            }
            .foregroundStyle(isReady ? HUD.background : HUD.tertiary)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 50)
            .background(
                isReady ? HUD.accent : HUD.panelRaised,
                in: RoundedRectangle(cornerRadius: HUD.controlRadius)
            )
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(!isReady)
        .accessibilityLabel(isCorrection ? "Save this set, \(preview)" : "Log this set, \(preview)")
    }
}

// MARK: - A chip that states a fact about the set

/// A small inline toggle stating one fact about what is being entered — the
/// exercise picker's muscle group. Not used on the logging screen: its two
/// fields are the whole of the input there.
struct HUDFactChip: View {
    let label: String
    let isOn: Bool
    var accessibilityName: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.hudLabel(10, weight: .semibold))
                .foregroundStyle(isOn ? HUD.background : HUD.secondary)
                .padding(.horizontal, 8)
                .frame(minHeight: 30)
                .background(isOn ? HUD.secondary : .clear, in: RoundedRectangle(cornerRadius: 7))
                .overlay {
                    RoundedRectangle(cornerRadius: 7)
                        .strokeBorder(isOn ? .clear : HUD.border, lineWidth: 1)
                }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityName ?? label)
        .accessibilityAddTraits(isOn ? [.isSelected] : [])
    }
}

// MARK: - A small outlined action

/// `+ SET 4`. The exception path: the plan already laid out the rows it asked
/// for, so this is a fourth set on an exercise prescribed three — one tap, and
/// never a row waiting to be filled.
struct HUDSmallAction: View {
    let label: LocalizedStringResource
    var glyph: String = "+"
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(glyph).font(.hudDisplay(13))
                Text(label).font(.hudLabel(9)).tracking(0.8)
            }
            .foregroundStyle(HUD.secondary)
            .lineLimit(1)
            .padding(.horizontal, 10)
            .frame(minHeight: HUD.tapTarget)
            .hudSurface(fill: .clear, stroke: HUD.border, brackets: false, radius: 8)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - A search field

/// The picker's query field, and the only text input in the app.
///
/// Every other field here is a number that gets stored. What is typed into this
/// one filters a list and is then thrown away: there is no value the app could
/// put here on the user's behalf.
///
/// Typing is capitalised because the list it filters is, so what you type and
/// what you are reading are the same shape.
struct HUDSearchField: View {
    @Binding var text: String
    let placeholder: LocalizedStringResource
    var focus: FocusState<Bool>.Binding

    private var isFocused: Bool { focus.wrappedValue }

    var body: some View {
        HStack(spacing: 10) {
            HUDMagnifier(active: isFocused || !text.isEmpty)
                .frame(width: 15, height: 15)

            ZStack(alignment: .leading) {
                if text.isEmpty {
                    Text(placeholder)
                        .font(.hudLabel(10))
                        .tracking(1.4)
                        .foregroundStyle(HUD.tertiary)
                }
                TextField("", text: $text)
                    .textFieldStyle(.plain)
                    .font(.hudDisplay(16))
                    .foregroundStyle(HUD.accent)
                    .tint(HUD.accent)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .focused(focus)
            }

            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Text(verbatim: "✕")
                        .font(.hudLabel(11))
                        .foregroundStyle(HUD.secondary)
                        .frame(width: 34, height: 34)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear the search")
            }
        }
        .padding(.horizontal, 12)
        .frame(minHeight: 48)
        .hudSurface(
            fill: HUD.panelRaised,
            stroke: isFocused ? HUD.accent : HUD.border,
            brackets: false,
            radius: HUD.controlRadius
        )
        // The whole field is the hit target, the way a number field is.
        .contentShape(.rect)
        .onTapGesture { focus.wrappedValue = true }
        .accessibilityLabel(Text(placeholder))
    }
}

/// The one glyph the search field needs, drawn in the same line-art idiom as the
/// tab bar's rather than pulled from a symbol set the rest of the app does not
/// use.
private struct HUDMagnifier: View {
    var active: Bool

    var body: some View {
        Canvas { context, size in
            let unit = size.width / 24
            let colour: Color = active ? HUD.accent : HUD.secondary
            let lens = Path(ellipseIn: CGRect(
                x: 2 * unit, y: 2 * unit, width: 14 * unit, height: 14 * unit
            ))
            context.stroke(lens, with: .color(colour), lineWidth: 2 * unit)

            var handle = Path()
            handle.move(to: CGPoint(x: 15.5 * unit, y: 15.5 * unit))
            handle.addLine(to: CGPoint(x: 21 * unit, y: 21 * unit))
            context.stroke(
                handle,
                with: .color(colour),
                style: StrokeStyle(lineWidth: 2 * unit, lineCap: .round)
            )
        }
    }
}
