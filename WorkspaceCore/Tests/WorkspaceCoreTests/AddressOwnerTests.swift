import XCTest
@testable import WorkspaceCore

final class AddressOwnerTests: XCTestCase {
    func testTakesTheRegistrantOrganizationAndSkipsMaintainers() {
        let json = """
            {"name": "UK-MICROSOFT-20060628", "entities": [
              {"roles": ["registrant"], "vcardArray": ["vcard", [["fn", {}, "text", "MICROSOFT-MAINT"], ["kind", {}, "text", "individual"]]]},
              {"roles": ["abuse"], "vcardArray": ["vcard", [["fn", {}, "text", "Abuse"], ["kind", {}, "text", "org"]]]},
              {"roles": ["registrant"], "vcardArray": ["vcard", [["fn", {}, "text", "Microsoft Limited"], ["kind", {}, "text", "org"]]]}
            ]}
            """
        XCTAssertEqual(AddressOwner.owner(inRDAP: Data(json.utf8)), "Microsoft Limited")
    }

    func testTakesTheNetworkNameWithoutARegistrantOrganization() {
        XCTAssertEqual(AddressOwner.owner(inRDAP: Data(#"{"name": "MSFT", "entities": []}"#.utf8)), "MSFT")
        XCTAssertNil(AddressOwner.owner(inRDAP: Data("not json".utf8)))
    }

    func testLooksUpOnlyPlainAddresses() async {
        let result = await AddressOwner.lookUp("1.2.3.4/../../evil")
        XCTAssertNil(result)
    }
}
