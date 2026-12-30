// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import OpenAPIRuntime

/// Le corps de POST /uploads/avatar (#893) : une partie `file`, un JPEG sous un nom NEUTRE — le serveur
/// garde le radical du nom reçu dans l'adresse de la photo, et lit le type à son extension.
public enum CorpsPhoto {
    public static func avatar(jpeg: Data) -> Operations.PostUploadsAvatar.Input.Body {
        let partie = Components.Schemas.BodyPostUploadsAvatar.FilePayload(body: HTTPBody(jpeg))
        return .multipartForm([.file(.init(payload: partie, filename: "photo.jpg"))])
    }
}
