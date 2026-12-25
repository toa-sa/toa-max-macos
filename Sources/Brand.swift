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

    /// Latin text and standalone numbers use Montserrat (identity rule).
    static func latin(_ size: CGFloat, _ weight: Weight = .regular) -> Font {
        ToaFont.montserrat(size, weight.cairo)
    }

    static let display = ToaFont.cairo(30, .bold)
    static let h1 = ToaFont.cairo(25, .bold)
    static let h2 = ToaFont.cairo(19, .bold)
    static let h3 = ToaFont.cairo(15, .semibold)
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

extension ButtonStyle where Self == ToaButtonStyle {
    static var toaMain: ToaButtonStyle { .toa(.main) }
    static func toaMain(small: Bool) -> ToaButtonStyle { .toa(.main, small: small) }
    static var toaGreen: ToaButtonStyle { .toa(.primary) }
    static func toaGreen(small: Bool) -> ToaButtonStyle { .toa(.primary, small: small) }
    static var toaSecondary: ToaButtonStyle { .toa(.secondary) }
    static func toaSecondary(small: Bool) -> ToaButtonStyle { .toa(.secondary, small: small) }
}
