//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import SwiftUI

/// SweetFin : constantes de design **communes à tous les thèmes** (espacements, mouvements,
/// tailles). Ce qui change d'un thème à l'autre (couleurs, affiches) vit dans ``ThemeTokens``.
///
/// Traduit les règles UI du projet (Apple *Designing Fluid Interfaces*) en valeurs nommées :
/// écrire `Design.Motion.standard`, c'est appliquer la règle sans y repenser.
///
/// ⚠️ **Migration progressive** (choix du 2026-11-22) : le code SweetFin passe aux constantes
/// écran par écran, quand on le retouche. Le code repris de Swiftfin garde ses valeurs tant
/// qu'on n'y travaille pas — sinon le ressenti changerait sur iPhone et TV sans décision.
enum Design {

    /// Échelle d'espacements : marges et écarts internes. Préférer un cran de l'échelle à une
    /// valeur sur mesure ; un écart qui n'y entre pas mérite d'être questionné.
    enum Spacing {
        static let xxs: CGFloat = 2
        static let xs: CGFloat = 4
        static let s: CGFloat = 8
        static let m: CGFloat = 12
        static let l: CGFloat = 16
        static let xl: CGFloat = 24

        /// Marge au bord de l'écran ou de la fenêtre (selon l'appareil).
        static var edge: CGFloat { EdgeInsets.edgePadding }
    }

    /// Mouvements. Ressorts **sans rebond** par défaut : un simple changement d'état ne doit
    /// pas dépasser sa cible. Animations réduites : passer par ``adaptive(_:reduceMotion:)``.
    enum Motion {

        /// Changement d'état, glissement d'une sélection.
        static let standard: Animation = .smooth(duration: 0.3)

        /// Retour léger : survol, apparition d'un petit contrôle.
        static let quick: Animation = .smooth(duration: 0.15)

        /// Disparition : ½ de l'entrée (fermer plus vite qu'on n'ouvre), on a fini avec l'élément,
        /// il s'efface vite. ❌ 0,24 (−20 %) : trop proche de l'entrée.
        static let exit: Animation = .smooth(duration: 0.15)

        /// Seule place du rebond : la suite d'un geste lancé (balayage, glisser-lâcher).
        static let momentum: Animation = .spring(duration: 0.4, bounce: 0.2)

        /// Appui sur un bouton : réponse immédiate, dès l'enfoncement.
        static let press: Animation = .smooth(duration: 0.12)
        static let pressedScale: CGFloat = 0.97

        /// Rien si les animations sont réduites : un déplacement est précisément ce que ce
        /// réglage demande d'éviter.
        ///
        /// Parametres :
        /// - animation (Animation) : l'animation voulue
        /// - reduceMotion (Bool) : `\.accessibilityReduceMotion`
        ///
        /// Output :
        /// - (Animation?) : l'animation, ou `nil`
        static func adaptive(_ animation: Animation, reduceMotion: Bool) -> Animation? {
            reduceMotion ? nil : animation
        }

        /// Fondu court qui remplace le mouvement quand les animations sont réduites : Apple
        /// demande d'ôter le déplacement, pas l'apparition (❌ tout surgissait d'un coup).
        static let reducedFade: Animation = .easeOut(duration: 0.15)

        /// Apparition / disparition d'un même élément (commandes du lecteur, panneau, écran de
        /// pause) : entrée `standard`, sortie `exit`, deux fois plus rapide. SwiftUI
        /// lit l'animation avec le **nouvel** état : `isShown` vrai = on est en train d'ouvrir.
        /// Animations réduites : fondu court (ces éléments apparaissent en opacité).
        /// ❌ `.bouncy` d'upstream : rebond sur un simple changement d'état.
        ///
        /// Parametres :
        /// - isShown (Bool) : l'état visé
        /// - reduceMotion (Bool) : `\.accessibilityReduceMotion`
        ///
        /// Output :
        /// - (Animation?) : l'animation, ou le fondu court si les animations sont réduites
        static func presence(_ isShown: Bool, reduceMotion: Bool) -> Animation? {
            reduceMotion ? reducedFade : (isShown ? standard : exit)
        }
    }

    /// Couleurs communes à tous les thèmes. Règle (2026-11-27) : **l'accent du thème = ce sur
    /// quoi on agit** (Lire, onglet actif, cases cochées) ; **le neutre = ce qui décrit un
    /// état** (progression, vu, téléchargé). Une seule couleur par rôle : ❌ barre violette sur
    /// les affiches et grise dans « Continuer de regarder », coche blanche et barre grise.
    enum Palette {
        /// État : barres de progression, coche « vu ». `#D1D1D6`, ❌ blanc pur jugé trop vif.
        static let state = Color(red: 209 / 255, green: 209 / 255, blue: 214 / 255)
        /// Ce qui se pose sur `state` (le V de la coche) : contraste ~15:1.
        static let onState: Color = .black

        /// Ligne discrète sous une vignette (Continuer de regarder, nom de saison, sorties du
        /// Calendrier) : blanc à 75 %, un cran plus lisible que le gris système (2026-11-30).
        /// ❌ `.secondary` : trop effacé sur le fond sombre.
        static let secondaryLabel = Color.white.opacity(0.75)

        /// **Exception à la règle, sur la seule pastille de note des affiches** (2026-11-28) :
        /// la note est un jugement sur une échelle, le feu tricolore se lit d'un coup d'œil, là
        /// où le détail du cœur (1 ou 2 cœurs) se lit mal à 12 pt. La forme change toujours
        /// aussi (barré / plein / deux cœurs) : la couleur ne porte jamais seule
        /// l'information. Nulle part ailleurs (fiche, menu : sans couleur). Rouge / orange /
        /// vert non négociables.
        static let ratingDisliked = Color(red: 229 / 255, green: 9 / 255, blue: 20 / 255)
        static let ratingLiked = Color(red: 240 / 255, green: 160 / 255, blue: 0)
        static let ratingLoved = Color(red: 0, green: 160 / 255, blue: 80 / 255)
    }

    enum Size {
        /// Cible minimale d'un élément cliquable (Apple).
        static let minTarget: CGFloat = 44
    }
}
