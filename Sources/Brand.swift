import SwiftUI
import AppKit

// MARK: - Theme layer
// Colours come from ToaColor.swift.
// Type: Cairo for Arabic.

enum TOAFont {
    enum Weight: String {
        case regular, medium, semibold, bold

        var cairo: Font.Weight {
            switch self {
            case .regular: return .regular
            case .medium: return .medium
            case .semibold: return .semibold
            case .bold: return .bold
            }
        }

        var plex: ToaFont.PlexWeight {
            switch self {
            case .regular: return .regular
            case .medium: return .medium
            case .semibold: return .semiBold
            case .bold: return .bold
            }
        }
    }

    @discardableResult
    static func register() -> Bool { ToaFonts.register() }

    /// Controls and headings: Cairo.
    static func font(_ size: CGFloat, _ weight: Weight = .regular) -> Font {
        ToaFont.cairo(size, weight.cairo)
    }

    /// Product reading text and descriptions: IBM Plex Sans Arabic.
    static func body(_ size: CGFloat, _ weight: Weight = .regular) -> Font {
        ToaFont.plex(size, weight.plex)
    }

    /// Latin text and standalone numbers use Montserrat (identity rule).
    static func latin(_ size: CGFloat, _ weight: Weight = .regular) -> Font {
        ToaFont.montserrat(size, weight.cairo)
    }

    static func num(_ size: CGFloat, _ weight: Weight = .medium) -> Font { latin(size, weight) }

    static let display = ToaFont.cairo(30, .bold)
    static let h1 = ToaFont.cairo(25, .bold)
    static let h2 = ToaFont.cairo(19, .bold)
    static let h3 = ToaFont.cairo(15, .semibold)
    static let body = ToaFont.plex(14)
    static let bodyLarge = ToaFont.plex(15)
    static let small = ToaFont.plex(12.5)
    static let caption = ToaFont.plex(12.5)
    static let label = ToaFont.cairo(12.5, .semibold)
}

extension ToaColor {
    /// Heading colour: UI green on light, light gold on dark.
    static let brandHeading = adaptive(light: brandUiGreen, dark: Gold.s200)
}

/// The official DataTrace tile: one continuous pattern behind the page.
struct DataTraceTile: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        if let img = TOAArt.image(scheme == .dark ? "TOADataTraceDark" : "TOADataTraceLight") {
            Image(nsImage: img)
                .resizable(resizingMode: .tile)
                .opacity(scheme == .dark ? 0.3 : 0.6)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

enum TOALocale {
    /// Arabic names, Latin digits everywhere (identity rule).
    static let arabicLatin = Locale(identifier: "ar_SA@numbers=latn")
}

enum TOAArt {
    static func image(_ name: String) -> NSImage? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "png") else { return nil }
        return NSImage(contentsOf: url)
    }
    static var symbolGold: NSImage? { image("TOASymbolGold") }
    static var digitalGreen: NSImage? { image("TOADigital-Green") }
    static var digitalGold: NSImage? { image("TOADigital-Gold") }
    static var digitalCompactGreen: NSImage? { image("TOADigital-Compact-Green") }
    static var digitalCompactGold: NSImage? { image("TOADigital-Compact-Gold") }
    static var digitalWhite: NSImage? { image("TOADigital-White") }
    static var digitalCompactWhite: NSImage? { image("TOADigital-Compact-White") }
    static var symbolWhite: NSImage? { image("TOASymbolWhite") }
    static var appIcon: NSImage? { image("TOAAppIcon") }
}

/// TOA Digital lockup — the official file for the current background.
struct TOADigitalLogo: View {
    var height: CGFloat = 40
    var compact = false
    var onGreen = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Group {
            let img: NSImage? = {
                if scheme == .dark {
                    return compact ? TOAArt.digitalCompactWhite : TOAArt.digitalWhite
                }
                if onGreen {
                    return compact ? TOAArt.digitalCompactGold : TOAArt.digitalGold
                }
                return compact ? TOAArt.digitalCompactGreen : TOAArt.digitalGreen
            }()
            if let img {
                Image(nsImage: img)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
            } else {
                TOASymbol(size: height)
            }
        }
        .frame(height: height)
        .accessibilityLabel("TOA Digital")
    }
}

/// The app symbol — used as supplied, never redrawn or recoloured.
struct TOASymbol: View {
    var size: CGFloat
    var white = false
    var body: some View {
        Group {
            if let img = white ? TOAArt.symbolWhite : TOAArt.symbolGold {
                Image(nsImage: img).resizable().interpolation(.high).aspectRatio(contentMode: .fit)
            } else {
                Image(systemName: "circle.hexagongrid.fill")
                    .resizable().aspectRatio(contentMode: .fit)
                    .foregroundStyle(ToaColor.brandGold)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// macOS 27 glass surface. Liquid Glass when the SDK/OS supports it,
/// otherwise the same shape with the approved material.
struct GlassCard: ViewModifier {
    var radius: CGFloat = 18
    var tint: Color? = nil
    var interactive = false
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            let glass: Glass = tint.map { .regular.tint($0) } ?? .regular
            content
                .background(ToaCharcoal.surface.opacity(0.62), in: .rect(cornerRadius: radius))
                .glassEffect(interactive ? glass.interactive() : glass, in: .rect(cornerRadius: radius))
                .overlay {
                    RoundedRectangle(cornerRadius: radius)
                        .strokeBorder(ToaCharcoal.border, lineWidth: 1)
                }
                .shadow(color: scheme == .dark ? .black.opacity(0.25) : .black.opacity(0.05),
                        radius: 10, y: 4)
        } else {
            content
                .background(.regularMaterial, in: .rect(cornerRadius: radius))
                .overlay {
                    RoundedRectangle(cornerRadius: radius)
                        .strokeBorder(ToaCharcoal.border, lineWidth: 1)
                }
                .shadow(color: .black.opacity(0.06), radius: 10, y: 4)
        }
    }
}

extension View {
    func glassCard(radius: CGFloat = 18, tint: Color? = nil, interactive: Bool = false) -> some View {
        modifier(GlassCard(radius: radius, tint: tint, interactive: interactive))
    }
}

/// TOA selected state: gold text on UI green.
struct TOASelectPill: View {
    let title: String
    var icon: String? = nil
    let isOn: Bool
    var action: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let icon {
                    Image(systemName: icon).font(.system(size: 10, weight: .semibold))
                }
                Text(title).font(TOAFont.font(11, isOn ? .semibold : .medium))
                    .lineLimit(1)
            }
            .foregroundStyle(isOn ? ToaColor.Gold.s200 : ToaCharcoal.textSecondary)
            .padding(.horizontal, 9)
            .frame(minHeight: 28)
            .background(
                Capsule().fill(isOn ? (scheme == .dark ? ToaColor.Green.s800 : ToaColor.brandUiGreen)
                                     : ToaCharcoal.surface.opacity(0.55))
            )
            .overlay {
                Capsule().strokeBorder(isOn ? .clear : ToaCharcoal.border, lineWidth: 1)
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

extension ButtonStyle where Self == ToaButtonStyle {
    static var toaMain: ToaButtonStyle { .toa(.main) }
    static func toaMain(small: Bool) -> ToaButtonStyle { .toa(.main, small: small) }
    static var toaGreen: ToaButtonStyle { .toa(.primary) }
    static func toaGreen(small: Bool) -> ToaButtonStyle { .toa(.primary, small: small) }
    static var toaSecondary: ToaButtonStyle { .toa(.secondary) }
    static func toaSecondary(small: Bool) -> ToaButtonStyle { .toa(.secondary, small: small) }
}
