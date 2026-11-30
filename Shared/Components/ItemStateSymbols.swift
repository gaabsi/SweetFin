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
/// - **même hauteur de corps** pour les trois, ajouts (« + », petit cœur, ondes) autour ;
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

    /// Cœur et signet un peu plus hauts que leur dessin d'origine, largeur inchangée : ils
    /// paraissaient « tassés, larges et pas très hauts » (2026-11-29).
    static let verticalStretch: CGFloat = 1.05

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

/// Cœur creux (pas noté), barré (je n'aime pas), plein (j'aime), deux cœurs (j'adore).
struct RatingSymbol: View {

    let score: EnhancedFinScore?

    /// Compteur de taps « J'adore », tenu par le bouton : le cœur rebondit à chaque hausse.
    /// ⚠️ Pas `onChange(of: score)` : l'état arrive **après** l'affichage (chargement), le cœur
    /// rebondissait à la 1ʳᵉ ouverture de chaque fiche adorée, sans aucun geste (vécu).
    var bounce = 0

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            let height = proxy.size.height * ItemStateSymbols.bodyRatio

            let name = score?.systemImage ?? "heart"
            // Tous les cœurs à la même **largeur** : le barré est carré (la barre dépasse en haut
            // et en bas), à hauteur égale son cœur était ~15 % plus petit.
            let width = height * ItemStateSymbols.aspect(of: "heart.fill")

            let size = CGSize(width: width, height: width / ItemStateSymbols.aspect(of: name) * ItemStateSymbols.verticalStretch)

            Group {
                if score == .loved {
                    LovedHearts()
                } else {
                    Image(systemName: name)
                        .resizable()
                }
            }
            .frame(width: size.width, height: size.height)
            // Animations réduites : valeur figée, aucun rebond.
            .symbolEffect(.bounce, options: .nonRepeating, value: reduceMotion ? 0 : bounce)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

extension RatingSymbol {

    /// Le même cœur en image, pour les menus : un menu iOS n'affiche qu'une image, pas une vue.
    /// ❌ `Label(…, systemImage:)` : « J'aime » et « J'adore » y avaient le même cœur (vécu). Image en gabarit : le menu la teinte comme ses autres symboles.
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

/// « J'adore » : un grand cœur et un petit qui le chevauche en bas à droite, détouré d'un
/// espace ; plein, une couleur (2026-11-29, inspiré d'une icône « cœurs »).
/// ❌ Étoiles, sous toutes leurs formes : mordant le bord (W/X), autour du cœur, découpées
/// dedans (2 ou 3), dans les coins du cadre ; ❌ ondes `(( ))` comme la cloche (« horrible »).
private struct LovedHearts: View {

    /// Cadre de chaque élément, en part du cadre de l'icône (x, y, largeur, hauteur). Tout tient
    /// **dans** le cadre, qui est donc la boîte de l'ensemble : l'icône est centrée comme les
    /// autres. ❌ Étoiles centrées sur le bord : à moitié dehors, ensemble décalé (vécu).
    /// Disposition validée (❌ petit cœur écarté : « trop sorti »).
    private static let big = CGRect(x: 0, y: 0.14, width: 0.74, height: 0.74)
    private static let small = CGRect(x: 0.54, y: 0.54, width: 0.46, height: 0.46)

    /// L'ensemble agrandi pour que le grand cœur paraisse de la taille du cœur « J'aime » :
    /// à 0,74 du cadre, il semblait plus petit. Le cadre reste celui des autres
    /// cœurs pour la mise en page, le dessin déborde un peu (centré).
    static let scale: CGFloat = 1.18

    /// Espace qui détoure le petit cœur, en part de la hauteur de l'icône.
    private static let gap: CGFloat = 0.08

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size

            ZStack(alignment: .topLeading) {
                // Marge **constante** autour du petit cœur : copies décalées tout autour
                // (dilatation). ❌ Petit cœur agrandi : marge épaisse aux lobes, nulle à la pointe.
                // ⚠️ Masque posé **avant** le décalage, dans le repère du grand cœur : posé après,
                // il restait à l'ancienne place et coupait net le bas du cœur (vécu).
                heartImage(Self.big, size: size)
                    .mask {
                        Rectangle()
                            .overlay(alignment: .topLeading) {
                                ForEach(0 ..< 16, id: \.self) { step in
                                    let angle = Double(step) / 16 * 2 * .pi
                                    heartImage(Self.small, size: size)
                                        .offset(
                                            x: (Self.small.minX - Self.big.minX) * size.width + cos(angle) * Self.gap * size.height,
                                            y: (Self.small.minY - Self.big.minY) * size.height + sin(angle) * Self.gap * size.height
                                        )
                                }
                                .blendMode(.destinationOut)
                            }
                            .compositingGroup()
                    }
                    .offset(x: Self.big.minX * size.width, y: Self.big.minY * size.height)

                heart(in: Self.small, size: size)

            }
            .frame(width: size.width, height: size.height, alignment: .topLeading)
        }
        .scaleEffect(Self.scale)
        .accessibilityHidden(true)
    }

    private func heartImage(_ frame: CGRect, size: CGSize) -> some View {
        Image(systemName: "heart.fill")
            .resizable()
            .frame(width: frame.width * size.width, height: frame.height * size.height)
    }

    private func heart(in frame: CGRect, size: CGSize) -> some View {
        heartImage(frame, size: size)
            .offset(x: frame.minX * size.width, y: frame.minY * size.height)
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
            .frame(width: height * BookmarkShape.aspect, height: height * ItemStateSymbols.verticalStretch)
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

    /// Compteur d'activations par tap, tenu par le bouton : la cloche tremble à chaque hausse.
    /// ⚠️ Pas `onChange(of: isOn)` : l'état arrive après l'affichage, la cloche tremblait à la
    /// 1ʳᵉ ouverture de chaque fiche suivie (vécu).
    var wiggle = 0

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            let name = isOn ? "bell.and.waves.left.and.right.fill" : "bell"

            Image(systemName: name)
                .resizable()
                .stateSymbolFrame(name, height: proxy.size.height * ItemStateSymbols.bodyRatio * ItemStateSymbols.bellOpticalScale)
                .symbolEffect(.wiggle, options: .nonRepeating, value: reduceMotion ? 0 : wiggle)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
