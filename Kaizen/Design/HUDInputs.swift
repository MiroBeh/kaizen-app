import SwiftUI

/// The three things the logging screen costs a display-only design system: a
/// numeric field, a ghost state on it, and a row whose tick writes a record.
///
/// `HUDStepperRow` is the only input this system had, and it is an `Int` stepper
/// for the Plan screen — a row that *commits* has no precedent here, which is
/// why it is a separate component rather than a mode of that one.

// MARK: - A plain monospaced numeric field

/// One field, with one job: the keyboard, the typing rule, and — when it is
/// empty and something was prescribed — the Ghost.
///
/// The Ghost is `HUD.dim` and the field is **genuinely empty** underneath it, so
/// typing replaces rather than edits, and a number nobody typed never looks like
/// one they did.
struct HUDNumberField<Focus: Hashable>: View {
    enum Kind {
        case reps, weight

        var label: String {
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
    var label: String?
    /// The Prescription's number for this field, shown dim while the field is
    /// empty. Only ever the Prescription — never Last Time.
    var ghost: String?
    /// Set when the user has said `BW`: the prescribed load is still on screen
    /// but it is no longer what will be written.
    var overridden = false
    var size: CGFloat = 26
    var focus: FocusState<Focus?>.Binding
    let equals: Focus

    private var isFocused: Bool { focus.wrappedValue == equals }
    private var showsGhost: Bool { text.isEmpty && ghost != nil && !overridden }

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 4) {
                Text(caption).hudRowLabel(9, color: isFocused ? HUD.accent : HUD.secondary)
                if showsGhost {
                    Text("PLAN")
                        .font(.hudLabel(8))
                        .foregroundStyle(HUD.dim)
                }
            }
            ZStack(alignment: .leading) {
                if text.isEmpty {
                    Text(placeholder)
                        .font(.hudDisplay(size))
                        .foregroundStyle(overridden ? HUD.secondary : HUD.dim)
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

    private var caption: String { label ?? kind.label }

    private var placeholder: String {
        if overridden { return "BW" }
        return ghost ?? "—"
    }

    private var accessibilityLabel: String {
        guard let ghost, text.isEmpty, !overridden else { return caption }
        return "\(caption), \(ghost) from the plan"
    }
}

// MARK: - The tick

/// The control that writes a set, in the three states a row can be in.
///
/// `done` is filled, because a written Set Entry is the only thing on the
/// logging screen that is a fact. `ready` is hollow with a dim glyph: there is
/// something to write, typed or ghosted. `blocked` is hollow and empty — no reps
/// anywhere, so there is no set to write, and the control says so by holding
/// nothing rather than by going grey-on-grey.
struct HUDTick: View {
    enum Mode {
        case done, ready, blocked
    }

    let mode: Mode
    var size: CGFloat = 30
    /// Marked when the set it wrote holds a number nobody typed.
    var ghosted = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(mode == .done ? (ghosted ? HUD.secondary : HUD.accent) : .clear)
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(stroke, lineWidth: mode == .done ? 0 : 1)
                if mode != .blocked {
                    Text("✓")
                        .font(.hudDisplay(size * 0.45))
                        .foregroundStyle(mode == .done ? HUD.background : HUD.dim)
                }
            }
            .frame(width: size, height: size)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(mode == .blocked)
        .accessibilityLabel(mode == .done ? "Logged, tap to undo" : "Log this set")
    }

    private var stroke: Color {
        switch mode {
        case .done: .clear
        case .ready: HUD.secondary
        case .blocked: HUD.border
        }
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
                Text("✓").font(.hudDisplay(18))
                Text(isCorrection ? "SAVE SET" : "SET DONE")
                    .font(.hudLabel(12, weight: .semibold))
                    .tracking(1.2)
                Spacer(minLength: 0)
                // The screen says what it is about to write, next to the thing
                // that writes it.
                Text(preview).font(.hudDisplay(16))
            }
            .foregroundStyle(isReady ? HUD.background : HUD.dim)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity)
            .frame(height: 50)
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

/// `BW`. Small, inline, and only offered when the Ghost carries a weight — with
/// a prescribed load in the field, an empty field resolves to *that*, so this is
/// the only way to say "no load today".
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
                .frame(height: 30)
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
    let label: String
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
            .frame(height: 32)
            .hudSurface(fill: .clear, stroke: HUD.border, brackets: false, radius: 8)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
