import CoreImage.CIFilterBuiltins
import Foundation
import UIKit
import GlassCore

/// The name of a payment method kind. Provider names stay as they are in every language.
func methodTitle(_ kind: PayMethod.Kind) -> String {
    switch kind {
    case .paypal: "PayPal"
    case .sepa: tr("Bank transfer")
    case .revolut: "Revolut"
    case .wise: "Wise"
    case .link: tr("Payment link")
    case .manual: tr("Other")
    }
}

/// The symbol of a payment method kind.
func methodIcon(_ kind: PayMethod.Kind) -> String {
    switch kind {
    case .paypal: "p.circle"
    case .sepa: "building.columns"
    case .revolut: "r.circle"
    case .wise: "w.circle"
    case .link: "link"
    case .manual: "banknote"
    }
}

/// True when the link of this kind fills in the amount. Only PayPal.Me documents an amount in its link,
/// for every other kind the amount is copied for the payer to paste.
func prefillsAmount(_ kind: PayMethod.Kind) -> Bool {
    kind == .paypal
}

/// The text with line breaks replaced by spaces and without surrounding spaces.
func singleLine(_ text: String) -> String {
    text.components(separatedBy: .newlines).joined(separator: " ").trimmingCharacters(in: .whitespaces)
}

/// A username for PayPal.Me, Revolut or Wise: letters, digits, dots, dashes and underscores, at most 64.
/// Accepts a leading "@" and a pasted profile link like "https://paypal.me/anna/20EUR" or
/// "wise.com/pay/me/anna", and keeps only the name after the host. Nil when nothing valid is left.
func handle(_ value: String) -> String? {
    var text = value.trimmingCharacters(in: .whitespacesAndNewlines)
    if let query = text.firstIndex(where: { $0 == "?" || $0 == "#" }) {
        text = String(text[..<query])
    }
    let parts = text.split(separator: "/").map(String.init)
    let hosts = parts.map { part -> String in
        let lower = part.lowercased()
        return lower.hasPrefix("www.") ? String(lower.dropFirst(4)) : lower
    }
    if let index = hosts.firstIndex(where: { $0 == "paypal.me" || $0 == "revolut.me" }) {
        text = index + 1 < parts.count ? parts[index + 1] : ""
    } else if let index = hosts.firstIndex(of: "wise.com") {
        text = index + 3 < parts.count && hosts[index + 1] == "pay" && hosts[index + 2] == "me" ? parts[index + 3] : ""
    } else {
        text = parts.last ?? ""
    }
    if text.hasPrefix("@") {
        text.removeFirst()
    }
    guard (1...64).contains(text.count), text.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "." || $0 == "-" || $0 == "_") }) else { return nil }
    return text
}

/// An IBAN or BIC without spaces in capital letters.
func compactCode(_ value: String) -> String {
    value.filter { !$0.isWhitespace }.uppercased()
}

/// True for an IBAN with a country code, check digits, 15 to 34 letters and digits and a valid mod 97 checksum.
/// Spaces and lower case are allowed.
func isValidIBAN(_ value: String) -> Bool {
    let iban = compactCode(value)
    let characters = Array(iban)
    guard (15...34).contains(characters.count),
          characters[0...1].allSatisfy({ $0.isASCII && $0.isLetter }),
          characters[2...3].allSatisfy({ $0.isASCII && $0.isNumber }),
          characters.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }) else { return false }
    var remainder = 0
    for character in characters[4...] + characters[0..<4] {
        guard let digit = character.wholeNumberValue ?? character.asciiValue.map({ Int($0) - 55 }) else { return false }
        remainder = (digit < 10 ? remainder * 10 + digit : remainder * 100 + digit) % 97
    }
    return remainder == 1
}

/// True for a BIC of 8 or 11 characters: 6 letters for bank and country, then letters or digits.
func isValidBIC(_ value: String) -> Bool {
    let bic = Array(compactCode(value))
    guard bic.count == 8 || bic.count == 11 else { return false }
    return bic.prefix(6).allSatisfy { $0.isASCII && $0.isLetter } && bic.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber) }
}

/// An IBAN in groups of four for reading, like "DE89 3704 0044 0532 0130 00".
func formatIBAN(_ value: String) -> String {
    var result = ""
    for (index, character) in compactCode(value).enumerated() {
        if index > 0 && index % 4 == 0 {
            result.append(" ")
        }
        result.append(character)
    }
    return result
}

/// Positive cents as a decimal number with a dot and always two decimals, like "12.34" or "5.00".
func decimalAmount(_ cents: Int) -> String {
    String(cents / 100) + "." + String(format: "%02d", cents % 100)
}

/// A web link that starts with https:// and has a host. Nil for anything else, also for http://.
func webURL(_ value: String) -> URL? {
    guard let url = URL(string: value.trimmingCharacters(in: .whitespacesAndNewlines)),
          url.scheme?.lowercased() == "https",
          let host = url.host(), !host.isEmpty else { return nil }
    return url
}

/// A method as it is stored: usernames without "@" or link, IBAN and BIC compact in capitals, texts trimmed.
/// Only bank accounts keep a name (the account holder) and a BIC, only links keep a name (their label).
func cleanMethod(_ method: PayMethod) -> PayMethod {
    var result = method
    let value = method.value.trimmingCharacters(in: .whitespacesAndNewlines)
    switch method.kind {
    case .paypal, .revolut, .wise:
        result.value = handle(value) ?? value
    case .sepa:
        result.value = compactCode(value)
    case .link, .manual:
        result.value = value
    }
    let name = singleLine(method.name ?? "")
    result.name = (method.kind == .sepa || method.kind == .link) && !name.isEmpty ? name : nil
    let bic = compactCode(method.bic ?? "")
    result.bic = method.kind == .sepa && !bic.isEmpty ? bic : nil
    return result
}

/// The link that opens the provider to pay `cents` to this method, nil for a bank transfer, a manual method
/// or a method with an invalid username or link.
///
/// PayPal.Me gets the amount and currency in its path ("https://paypal.me/anna/12.34EUR"). Revolut and Wise open
/// the plain profile, because they document no way to fill in an amount, so the payer copies it. No provider documents
/// a note in its link, so `note` is only part of the bank transfer QR code.
func link(_ method: PayMethod, cents: Int, currency: String, note: String) -> URL? {
    switch method.kind {
    case .paypal:
        guard let user = handle(method.value) else { return nil }
        let code = currency.uppercased()
        guard cents > 0, code.count == 3, code.allSatisfy({ $0.isASCII && $0.isLetter }) else {
            return URL(string: "https://paypal.me/\(user)")
        }
        return URL(string: "https://paypal.me/\(user)/\(decimalAmount(cents))\(code)")
    case .revolut:
        return handle(method.value).flatMap { URL(string: "https://revolut.me/\($0)") }
    case .wise:
        return handle(method.value).flatMap { URL(string: "https://wise.com/pay/me/\($0)") }
    case .link:
        return webURL(method.value)
    case .sepa, .manual:
        return nil
    }
}

/// The payload of an EPC069-12 QR code ("GiroCode") for a SEPA credit transfer, nil when it cannot be made.
///
/// Version 002 in UTF-8 with lines separated by LF: service tag, version, character set, "SCT", the optional BIC,
/// the beneficiary name (at most 70 characters), the IBAN, the amount as "EUR12.34", an empty purpose, an empty
/// structured reference and the note as free text (at most 140 characters). Trailing empty lines are left out.
/// Euro only, from 0.01 to 999999999.99. The note is shortened when the payload would pass 331 bytes.
/// Nil for another currency, an amount out of range, an invalid IBAN or BIC, or an empty name.
func epcPayload(name: String, iban: String, bic: String? = nil, cents: Int, currency: String, note: String) -> String? {
    let account = compactCode(iban)
    let code = compactCode(bic ?? "")
    let holder = String(singleLine(name).prefix(70))
    guard currency == "EUR", (1...99_999_999_999).contains(cents), isValidIBAN(account), !holder.isEmpty,
          code.isEmpty || isValidBIC(code) else { return nil }
    var text = String(singleLine(note).prefix(140))
    while true {
        var payload = ["BCD", "002", "1", "SCT", code, holder, account, "EUR" + decimalAmount(cents), "", "", text].joined(separator: "\n")
        while payload.hasSuffix("\n") {
            payload.removeLast()
        }
        if payload.utf8.count <= 331 {
            return payload
        }
        guard !text.isEmpty else { return nil }
        text.removeLast()
    }
}

/// The payload of the bank transfer QR code of a method, nil for other kinds or when `epcPayload` gives none.
func epcPayload(_ method: PayMethod, cents: Int, currency: String, note: String) -> String? {
    guard method.kind == .sepa else { return nil }
    return epcPayload(name: method.name ?? "", iban: method.value, bic: method.bic, cents: cents, currency: currency, note: note)
}

/// The problems of a payment method: a valid username, IBAN with account holder and optional BIC, a web link,
/// or a text for a manual method.
func methodErrors(_ method: PayMethod) -> [FormError] {
    switch method.kind {
    case .paypal, .revolut, .wise:
        return handle(method.value) == nil ? [.badHandle] : []
    case .sepa:
        var errors: [FormError] = []
        if isBlank(method.name ?? "") {
            errors.append(.noName)
        }
        if !isValidIBAN(method.value) {
            errors.append(.badIBAN)
        }
        if let bic = method.bic, !bic.isEmpty, !isValidBIC(bic) {
            errors.append(.badBIC)
        }
        return errors
    case .link:
        return webURL(method.value) == nil ? [.badLink] : []
    case .manual:
        return isBlank(method.value) ? [.noInstructions] : []
    }
}

/// What a method shows under its name: the profile link, the IBAN in groups, the link's host or the manual text.
func methodDetail(_ method: PayMethod) -> String {
    switch method.kind {
    case .paypal: "paypal.me/" + method.value
    case .revolut: "revolut.me/" + method.value
    case .wise: "wise.com/pay/me/" + method.value
    case .sepa: formatIBAN(method.value)
    case .link: webURL(method.value)?.host() ?? method.value
    case .manual: method.value
    }
}

/// The name of a method in lists: the label of a link when it has one, otherwise the kind.
func methodName(_ method: PayMethod) -> String {
    if method.kind == .link, let name = method.name, !name.isEmpty {
        return name
    }
    return methodTitle(method.kind)
}

private let qrContext = CIContext()

/// A QR code with error correction level M as an image with 10 pixels per module and no quiet zone.
/// Draw it with `.interpolation(.none)` on white with padding so it stays sharp and readable.
func qrCode(_ text: String) -> UIImage? {
    let filter = CIFilter.qrCodeGenerator()
    filter.message = Data(text.utf8)
    filter.correctionLevel = "M"
    guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 10, y: 10)),
          let image = qrContext.createCGImage(output, from: output.extent) else { return nil }
    return UIImage(cgImage: image)
}
