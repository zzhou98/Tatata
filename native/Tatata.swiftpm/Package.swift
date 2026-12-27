// swift-tools-version: 5.9
import AppleProductTypes
import PackageDescription

let package = Package(
  name: "Tatata",
  defaultLocalization: "en",
  platforms: [.iOS("17.0")],
  products: [
    .iOSApplication(
      name: "Tatata",
      targets: ["AppModule"],
      bundleIdentifier: "com.tatatastudio.botanical.library",
      displayVersion: "1.7.140",
      bundleVersion: "183",
      appIcon: .asset("AppIcon"),
      accentColor: .presetColor(.green),
      supportedDeviceFamilies: [.phone, .pad],
      supportedInterfaceOrientations: [
        .portrait, .landscapeLeft, .landscapeRight,
        .portraitUpsideDown(.when(deviceFamilies: [.pad])),
      ],
      additionalInfoPlistContentFilePath: "Display.plist"
    )
  ],
  targets: [
    .executableTarget(
      name: "AppModule", path: ".", exclude: ["Display.plist"],
      resources: [
        .process("Resources")
      ])
  ],
  swiftLanguageVersions: [.v5]
)
