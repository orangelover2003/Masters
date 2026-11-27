// swift-tools-version: 5.9

// Tideline as a Swift Playgrounds app: open this folder in Swift Playgrounds on iPad
// (or in Xcode on a Mac) and press Run.

import PackageDescription
import AppleProductTypes

let package = Package(
    name: "Tideline",
    platforms: [
        .iOS("17.0")
    ],
    products: [
        .iOSApplication(
            name: "Tideline",
            targets: ["AppModule"],
            bundleIdentifier: "app.tideline.storyteller",
            teamIdentifier: "",
            displayVersion: "0.1",
            bundleVersion: "1",
            appIcon: .asset("AppIcon"),
            accentColor: .asset("AccentColor"),
            supportedDeviceFamilies: [
                .pad,
                .phone
            ],
            supportedInterfaceOrientations: [
                .portrait,
                .landscapeRight,
                .landscapeLeft,
                .portraitUpsideDown(.when(deviceFamilies: [.pad]))
            ],
            capabilities: [
                .microphone(purposeString: "Tideline listens while you tell your stories, so it can keep them in your own words."),
                .speechRecognition(purposeString: "Tideline turns what you say into words on the screen, so your stories can be written into your book."),
                .photoLibrary(purposeString: "Family can add old photographs of the people in your stories."),
                .outgoingNetworkConnections()
            ],
            appCategory: .lifestyle
        )
    ],
    targets: [
        .executableTarget(
            name: "AppModule",
            path: ".",
            exclude: [
                "UI/Orb.metal"
            ],
            resources: [
                .process("Resources")
            ]
        )
    ]
)
