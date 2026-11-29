//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import SwiftUI

/// SweetFin : icônes des boutons note / watchlist / suivi de la fiche (review 1.2, maquettes
/// Q, R, S, 2026-11-28). Règles :
/// - **même hauteur de corps** pour les trois, ajouts (« + », étoiles, ondes) autour ;
/// - **l'état se lit à la forme**, jamais à la couleur : blanc partout, éteint = contour,
///   allumé = plein. ❌ Tuiles vert / cyan / violet ; ❌ cœur à la couleur de la note
///   (« sans couleur rend sympa ») ;
/// - même épaisseur de trait que les symboles d'Apple (≈ 0,11 × la hauteur) ;
/// - signet en **blanc** (l'app est sombre uniquement) : ❌ `.primary` et `Color.primary` rendaient
///   le signet plein gris dans le bouton en verre (vibrance sur une surface pleine), vécu.
enum ItemStateSymbols {

    /// Hauteur de la forme principale, en part du cadre d'icône du bouton. ❌ 0,82 : « un peu
    /// trop gros » ; 0,70 ≈ la taille des anciens symboles.
    static let bodyRatio: CGFloat = 0.70

    /// Compensation optique de la cloche : à hauteur égale (mesurée : cœur 49 px, signet 51,
    /// cloche 50), son sommet pointu et ses ondes la faisaient paraître plus petite.
    static let bellOpticalScale: CGFloat = 1.10

    /// Étoiles de « J'adore » (maquettes W et X, 2026-11-28), valables partout où le cœur
    /// apparaît (bouton, menu, pastille des affiches) :
    /// - taille ×1,5 : ❌ taille d'origine, invisible à 12 pt sur l'affiche ;
    /// - un espace les détoure du cœur (part de la hauteur du cœur) pour qu'elles puissent
    ///   mordre dessus sans s'y fondre ;
    /// - opacité 75 % : teinte plus douce que le cœur. ❌ Gris : le menu affiche l'image en
    ///   gabarit (une seule couleur), seule la transparence y survit.
    static let sparkleScale: CGFloat = 1.5
    static let sparkleGap: CGFloat = 0.087
    static let sparkleOpacity: Double = 0.75

    /// Largeur / hauteur d'un symbole système : on fixe la hauteur et on laisse la largeur
    /// suivre. ❌ `scaledToFit` dans le cadre carré du bouton : un symbole large (cloche et
    /// ses ondes) y était réduit, plus petit que le cœur (vécu).
    static func aspect(of name: String) -> CGFloat {
        guard let size = UIImage(systemName: name)?.size, size.height > 0 else { return 1 }
        return size.width / size.height
    }
}

extension View {

    /// Symbole système à hauteur fixe, largeur libre (voir `ItemStateSymbols.aspect`).
    func stateSymbolFrame(_ name: String, height: CGFloat) -> some View {
        frame(width: height * ItemStateSymbols.aspect(of: name), height: height)
    }
}

// MARK: - Note

/// Cœur creux (pas noté), barré (je n'aime pas), plein (j'aime), plein étoilé (j'adore).
struct RatingSymbol: View {

    let score: EnhancedFinScore?

    var body: some View {
        GeometryReader { proxy in
            let height = proxy.size.height * ItemStateSymbols.bodyRatio

            let name = score?.systemImage ?? "heart"

            Image(systemName: name)
                .resizable()
                .stateSymbolFrame(name, height: height)
                .mask {
                    // Le cœur évidé sous les étoiles (+ l'espace qui les détoure).
                    Rectangle()
                        .overlay {
                            if score == .loved {
                                LovedSparkles(heartHeight: height, isCutout: true)
                                    .blendMode(.destinationOut)
                            }
                        }
                        .compositingGroup()
                }
                .overlay {
                    if score == .loved {
                        LovedSparkles(heartHeight: height, isCutout: false)
                            .opacity(ItemStateSymbols.sparkleOpacity)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

extension RatingSymbol {

    /// Le même cœur en image, pour les menus : un menu iOS n'affiche qu'une image, pas une vue.
    /// ❌ `Label(…, systemImage:)` : « J'aime » et « J'adore » y avaient le même cœur, sans
    /// étoiles (vécu). Image en gabarit : le menu la teinte comme ses autres symboles.
    ///
    /// Parametres :
    /// - score (EnhancedFinScore) : la note à dessiner
    ///
    /// Output :
    /// - (Image) : le cœur de la note, prêt pour un menu
    @MainActor
    static func menuImage(for score: EnhancedFinScore) -> Image {
        let renderer = ImageRenderer(content: RatingSymbol(score: score).frame(width: 26, height: 26))
        // Résolution des écrans les plus denses (❌ `UIScreen.main`, obsolète).
        renderer.scale = 3
        guard let image = renderer.uiImage else { return Image(systemName: score.systemImage) }
        return Image(uiImage: image.withRenderingMode(.alwaysTemplate))
    }
}

/// Trois étoiles « + » qui mordent sur le bord du cœur (« J'adore »). ❌ Couleur : la forme
/// suffit. Réglages communs dans `ItemStateSymbols` (`sparkle…`).
private struct LovedSparkles: View {

    let heartHeight: CGFloat

    /// `true` : les étoiles grossies de l'espace qui les détoure, opaques, pour évider le cœur.
    let isCutout: Bool

    /// Position du centre (part de la largeur / hauteur du cœur, origine en haut à gauche) et
    /// taille d'origine (part de la hauteur du cœur), avant `sparkleScale`.
    private static let sparkles: [(x: CGFloat, y: CGFloat, size: CGFloat)] = [
        (0.10, 0.10, 0.30), (0.90, 0.12, 0.26), (0.97, 0.66, 0.22),
    ]

    var body: some View {
        GeometryReader { proxy in
            ForEach(Self.sparkles.indices, id: \.self) { index in
                let sparkle = Self.sparkles[index]
                let side = heartHeight * sparkle.size * ItemStateSymbols.sparkleScale

                Group {
                    if isCutout {
                        SparkleShape()
                            .fill(Color.black)
                            .overlay {
                                SparkleShape().stroke(
                                    Color.black,
                                    style: StrokeStyle(lineWidth: 2 * heartHeight * ItemStateSymbols.sparkleGap, lineJoin: .round)
                                )
                            }
                    } else {
                        SparkleShape()
                    }
                }
                .frame(width: side, height: side)
                .position(x: proxy.size.width * sparkle.x, y: proxy.size.height * sparkle.y)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Étoile à quatre branches aux flancs incurvés (maquette X), dessinée pour pouvoir la
/// détourer d'un espace régulier. ❌ Symbole `sparkle` agrandi : espace inégal.
private struct SparkleShape: Shape {

    func path(in rect: CGRect) -> Path {
        let (cx, cy) = (rect.midX, rect.midY)
        let r = min(rect.width, rect.height) / 2
        let k = r * 0.14

        var path = Path()
        path.move(to: CGPoint(x: cx, y: cy - r))
        path.addCurve(to: CGPoint(x: cx + r, y: cy), control1: CGPoint(x: cx + k, y: cy - k), control2: CGPoint(x: cx + k, y: cy - k))
        path.addCurve(to: CGPoint(x: cx, y: cy + r), control1: CGPoint(x: cx + k, y: cy + k), control2: CGPoint(x: cx + k, y: cy + k))
        path.addCurve(to: CGPoint(x: cx - r, y: cy), control1: CGPoint(x: cx - k, y: cy + k), control2: CGPoint(x: cx - k, y: cy + k))
        path.addCurve(to: CGPoint(x: cx, y: cy - r), control1: CGPoint(x: cx - k, y: cy - k), control2: CGPoint(x: cx - k, y: cy - k))
        path.closeSubpath()
        return path
    }
}

// MARK: - Watchlist

/// Signet dessiné : ❌ `bookmark` d'Apple, trop étroit et au trait plus fin (7 px contre 8-9 px
/// pour le cœur et la cloche). Éteint : contour, coin haut-droit ouvert avec un « + » au même
/// trait ; allumé : plein.
struct WatchlistSymbol: View {

    let isOn: Bool

    var body: some View {
        GeometryReader { proxy in
            let height = proxy.size.height * ItemStateSymbols.bodyRatio
            let line = height * 0.112

            ZStack {
                if isOn {
                    BookmarkShape(isOpen: false)
                        .fill(Color.white)
                        .overlay { BookmarkShape(isOpen: false).stroke(Color.white, style: StrokeStyle(lineWidth: line, lineJoin: .round)) }
                        .transition(.opacity.combined(with: .scale(scale: 0.85)))
                } else {
                    ZStack {
                        BookmarkShape(isOpen: true)
                            .stroke(Color.white, style: StrokeStyle(lineWidth: line, lineCap: .round, lineJoin: .round))
                        PlusMark()
                            .stroke(Color.white, style: StrokeStyle(lineWidth: line, lineCap: .round))
                    }
                    .transition(.opacity)
                }
            }
            .frame(width: height * BookmarkShape.aspect, height: height)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

/// Le signet (proportions de la maquette R : 31 × 38, encoche de 9, coins de 6).
private struct BookmarkShape: Shape {

    static let aspect: CGFloat = 31 / 38

    /// Contour ouvert en haut à droite, pour y loger le « + ».
    let isOpen: Bool

    func path(in rect: CGRect) -> Path {
        let unit = rect.height / 38
        let notch = 9 * unit, radius = 6 * unit, gap = 15 * unit
        let (x0, x1, y0, y1) = (rect.minX, rect.maxX, rect.minY, rect.maxY)

        var path = Path()
        if isOpen {
            path.move(to: CGPoint(x: x1, y: y0 + gap))
        } else {
            path.move(to: CGPoint(x: x1, y: y0 + radius))
        }
        path.addLine(to: CGPoint(x: x1, y: y1))
        path.addLine(to: CGPoint(x: rect.midX, y: y1 - notch))
        path.addLine(to: CGPoint(x: x0, y: y1))
        path.addLine(to: CGPoint(x: x0, y: y0 + radius))
        path.addArc(center: CGPoint(x: x0 + radius, y: y0 + radius), radius: radius,
                    startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
        if isOpen {
            path.addLine(to: CGPoint(x: x1 - gap, y: y0))
        } else {
            path.addLine(to: CGPoint(x: x1 - radius, y: y0))
            path.addArc(center: CGPoint(x: x1 - radius, y: y0 + radius), radius: radius,
                        startAngle: .degrees(270), endAngle: .degrees(0), clockwise: false)
            path.closeSubpath()
        }
        return path
    }
}

/// Le « + » du signet éteint, centré juste au-delà du coin ouvert.
private struct PlusMark: Shape {

    func path(in rect: CGRect) -> Path {
        let unit = rect.height / 38
        let center = CGPoint(x: rect.maxX + unit, y: rect.minY - unit)
        let arm = 6 * unit

        var path = Path()
        path.move(to: CGPoint(x: center.x - arm, y: center.y))
        path.addLine(to: CGPoint(x: center.x + arm, y: center.y))
        path.move(to: CGPoint(x: center.x, y: center.y - arm))
        path.addLine(to: CGPoint(x: center.x, y: center.y + arm))
        return path
    }
}

// MARK: - Suivi

/// Cloche creuse sans ondes (éteinte), pleine avec ses ondes (allumée), qui tremble une fois
/// à l'activation (sauf animations réduites).
struct FollowSymbol: View {

    let isOn: Bool

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion

    /// Change seulement à l'activation : la désactivation ne fait pas trembler.
    @State
    private var wiggle = 0

    var body: some View {
        GeometryReader { proxy in
            let name = isOn ? "bell.and.waves.left.and.right.fill" : "bell"

            Image(systemName: name)
                .resizable()
                .stateSymbolFrame(name, height: proxy.size.height * ItemStateSymbols.bodyRatio * ItemStateSymbols.bellOpticalScale)
                .symbolEffect(.wiggle, options: .nonRepeating, value: wiggle)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onChange(of: isOn) { _, isOn in
            if isOn, !reduceMotion { wiggle += 1 }
        }
    }
}
