import Foundation

/// Finds the company that owns an address in the public registry (RDAP), for example "Microsoft Corporation".
public enum AddressOwner {
    /// The owner of `address`, or `nil` if the lookup fails. The app sends only the address.
    public static func lookUp(_ address: String) async -> String? {
        // The container can write any log line, so only a plain IPv4 address goes into the URL.
        guard address.wholeMatch(of: #/\d{1,3}(\.\d{1,3}){3}/#) != nil,
              let url = URL(string: "https://rdap.org/ip/\(address)"),
              let (data, _) = try? await URLSession.shared.data(from: url) else { return nil }
        return owner(inRDAP: data)
    }

    /// The registrant organization, else the name of the network, for example "MSFT".
    /// Some registries also list maintainer accounts as registrants, so only an `org` counts.
    static func owner(inRDAP data: Data) -> String? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        for entity in json["entities"] as? [[String: Any]] ?? [] {
            guard (entity["roles"] as? [String])?.contains("registrant") == true,
                  let card = (entity["vcardArray"] as? [Any])?.last as? [[Any]] else { continue }
            let value = { (key: String) in card.first { $0.first as? String == key }?.last as? String }
            if value("kind") == "org", let name = value("fn") { return name }
        }
        return json["name"] as? String
    }
}
