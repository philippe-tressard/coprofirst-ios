// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

extension String {
    /// Le texte coupé à la borne du contrat. Le serveur compte des caractères Unicode, pas des graphèmes : un
    /// émoji composé en fait plusieurs.
    func borne(a limite: Int) -> String {
        guard unicodeScalars.count > limite else { return self }
        var garde = ""
        var compte = 0
        for caractere in self {
            compte += caractere.unicodeScalars.count
            if compte > limite { break }
            garde.append(caractere)
        }
        return garde
    }
}

extension View {
    /// Un champ qui n'accepte pas plus que ce que le serveur prend.
    func borne(_ texte: Binding<String>, a limite: Int) -> some View {
        onChange(of: texte.wrappedValue) { _, saisi in
            let garde = saisi.borne(a: limite)
            if garde != saisi { texte.wrappedValue = garde }
        }
    }
}
