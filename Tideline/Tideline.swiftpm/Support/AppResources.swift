import Foundation

/// Finds bundled files whether the app was built by Xcode (main bundle)
/// or by Swift Playgrounds (a package resource bundle inside the app).
enum AppResources {
    static func url(_ name: String, _ ext: String) -> URL? {
        let folders: [String?] = [nil, "Resources", "Fonts", "Sounds", "Images", "Resources/Fonts", "Resources/Sounds", "Resources/Images"]
        for bundle in bundles {
            for folder in folders {
                if let url = bundle.url(forResource: name, withExtension: ext, subdirectory: folder) { return url }
            }
        }
        return nil
    }

    private static let bundles: [Bundle] = {
        var found: [Bundle] = [.main]
        let nested = Bundle.main.urls(forResourcesWithExtension: "bundle", subdirectory: nil) ?? []
        found += nested.compactMap(Bundle.init(url:))
        found += Bundle.allBundles.filter { $0 != .main }
        return found
    }()
}
