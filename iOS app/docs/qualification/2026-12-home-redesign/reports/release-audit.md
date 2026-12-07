# HCG News Release build audit

- Built product: `HCGNews.app`
- Toolchain: Xcode 26.6 Build version 17F113 
- Audited: 2026-12-05T04:20Z

## 1. Info.plist

```
CFBundleIdentifier = com.hakmicapitalgroup.hcgnews 
CFBundleDisplayName = HCG News 
CFBundleShortVersionString = 1.0.0 
CFBundleVersion = 3 
MinimumOSVersion = 17.0 
DTSDKName = iphoneos26.5 
DTXcode = 2660 
ITSAppUsesNonExemptEncryption = false 
NSAppTransportSecurity = (not set)
UIBackgroundModes = (not set)
CFBundleURLTypes = (not set)
LSApplicationQueriesSchemes = (not set)
NSHumanReadableCopyright = © 2026 Hakmi Capital Group 
LSApplicationCategoryType = public.app-category.news 
UIDeviceFamily = Array { 1 2 } 
(no NS…UsageDescription permission strings)
```

- ✅ Bundle id is com.hakmicapitalgroup.hcgnews
- ✅ Version 1.0.0 (3)
- ✅ ITSAppUsesNonExemptEncryption = NO (export compliance: exempt)
- ✅ No App Transport Security exceptions (HTTPS only)
- ✅ No background modes
- ✅ No permission prompts (camera, location, contacts, tracking …)
- ✅ Built with the iOS 26 SDK

## 2. Privacy manifest

```
{
  "NSPrivacyAccessedAPITypes" => [
    0 => {
      "NSPrivacyAccessedAPIType" => "NSPrivacyAccessedAPICategoryUserDefaults"
      "NSPrivacyAccessedAPITypeReasons" => [
        0 => "CA92.1"
      ]
    }
    1 => {
      "NSPrivacyAccessedAPIType" => "NSPrivacyAccessedAPICategoryFileTimestamp"
      "NSPrivacyAccessedAPITypeReasons" => [
        0 => "C617.1"
      ]
    }
  ]
  "NSPrivacyCollectedDataTypes" => [
    0 => {
      "NSPrivacyCollectedDataType" => "NSPrivacyCollectedDataTypeEmailAddress"
      "NSPrivacyCollectedDataTypeLinked" => true
      "NSPrivacyCollectedDataTypePurposes" => [
        0 => "NSPrivacyCollectedDataTypePurposeAppFunctionality"
      ]
      "NSPrivacyCollectedDataTypeTracking" => false
    }
    1 => {
      "NSPrivacyCollectedDataType" => "NSPrivacyCollectedDataTypeUserID"
      "NSPrivacyCollectedDataTypeLinked" => true
      "NSPrivacyCollectedDataTypePurposes" => [
        0 => "NSPrivacyCollectedDataTypePurposeAppFunctionality"
      ]
      "NSPrivacyCollectedDataTypeTracking" => false
    }
    2 => {
      "NSPrivacyCollectedDataType" => "NSPrivacyCollectedDataTypePhotosorVideos"
      "NSPrivacyCollectedDataTypeLinked" => true
      "NSPrivacyCollectedDataTypePurposes" => [
        0 => "NSPrivacyCollectedDataTypePurposeAppFunctionality"
      ]
      "NSPrivacyCollectedDataTypeTracking" => false
    }
    3 => {
      "NSPrivacyCollectedDataType" => "NSPrivacyCollectedDataTypeOtherUserContent"
      "NSPrivacyCollectedDataTypeLinked" => true
      "NSPrivacyCollectedDataTypePurposes" => [
        0 => "NSPrivacyCollectedDataTypePurposeAppFunctionality"
      ]
      "NSPrivacyCollectedDataTypeTracking" => false
    }
  ]
  "NSPrivacyTracking" => false
  "NSPrivacyTrackingDomains" => [
  ]
}
```
- ✅ PrivacyInfo.xcprivacy is in the bundle and valid
- ✅ Tracking is declared false

## 3. Required-reason APIs referenced by the executable

| API category | In binary | Declared in manifest |
|---|---|---|
| UserDefaults | **referenced** | CA92.1 |
| File timestamp (stat/getattrlist/modification dates) | **referenced** | C617.1 |
| System boot time | not found | not declared |
| Disk space | not found | not declared |
| Active keyboards | not found | not declared |

A **referenced** API that is "not declared" must be added to the manifest, with its reason, before submission.

## 4. Network hosts embedded in the app

```
https://beta.hakmicapitalgroup.com
https://news.hakmicapitalgroup.com
https://qggdyzoydveafkmjgkpq.supabase.co
```

- ✅ No analytics, advertising or tracking SDK hosts

## 5. Cryptography (export compliance)

```
_SecItemAdd
_SecItemCopyMatching
_SecItemDelete
_SecItemUpdate
CryptoKit
SHA256
```

Expected: hashing (SHA-256 for sign-in PKCE), Keychain (SecItem) and system TLS only — all exempt.
- ✅ No custom encryption (CCCrypt / AES.GCM / ChaChaPoly not used)

## 6. Linked frameworks and embedded code

```
/System/Library/Frameworks/Foundation.framework/Foundation
/usr/lib/libobjc.A.dylib
/usr/lib/libSystem.B.dylib
/System/Library/Frameworks/AVFAudio.framework/AVFAudio
/System/Library/Frameworks/AVFoundation.framework/AVFoundation
/System/Library/Frameworks/Accessibility.framework/Accessibility
/System/Library/Frameworks/AuthenticationServices.framework/AuthenticationServices
/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation
/System/Library/Frameworks/CoreText.framework/CoreText
/System/Library/Frameworks/CoreTransferable.framework/CoreTransferable
/System/Library/Frameworks/CryptoKit.framework/CryptoKit
/System/Library/Frameworks/PhotosUI.framework/PhotosUI
/System/Library/Frameworks/Security.framework/Security
/System/Library/Frameworks/SwiftUI.framework/SwiftUI
/System/Library/Frameworks/UIKit.framework/UIKit
/System/Library/Frameworks/_PhotosUI_SwiftUI.framework/_PhotosUI_SwiftUI
/usr/lib/swift/libswiftAVFoundation.dylib
/usr/lib/swift/libswiftCore.dylib
/usr/lib/swift/libswiftCoreAudio.dylib
/usr/lib/swift/libswiftCoreFoundation.dylib
/usr/lib/swift/libswiftCoreImage.dylib
/usr/lib/swift/libswiftCoreLocation.dylib
/usr/lib/swift/libswiftCoreMIDI.dylib
/usr/lib/swift/libswiftCoreMedia.dylib
/usr/lib/swift/libswiftDarwin.dylib
/usr/lib/swift/libswiftDispatch.dylib
/usr/lib/swift/libswiftMetal.dylib
/usr/lib/swift/libswiftOSLog.dylib
/usr/lib/swift/libswiftObjectiveC.dylib
/usr/lib/swift/libswiftObservation.dylib
/usr/lib/swift/libswiftQuartzCore.dylib
/usr/lib/swift/libswiftSpatial.dylib
/usr/lib/swift/libswiftUniformTypeIdentifiers.dylib
/usr/lib/swift/libswiftXPC.dylib
/usr/lib/swift/libswift_Concurrency.dylib
/usr/lib/swift/libswiftos.dylib
/usr/lib/swift/libswiftsimd.dylib
```
No embedded frameworks (no third-party SDKs).
- ✅ No third-party frameworks embedded

## 7. Resources

- ✅ Bundled publication configuration present
- ✅ Bundled configuration contains no service-role or secret key
- ✅ Newsreader and Manrope fonts and their OFL licences present

Compiled asset catalog (name · appearance · size):
```
AccentColor              any                          NonexNone
AccentColor              UIAppearanceDark             NonexNone
AppIcon                  any                          1024x1024
AppIcon                  any                          120x120
AppIcon                  any                          152x152
AppIcon                  any                          167x167
AppIcon                  any                          180x180
AppIcon                  any                          20x20
AppIcon                  any                          29x29
AppIcon                  any                          40x40
AppIcon                  any                          58x58
AppIcon                  any                          60x60
AppIcon                  any                          76x76
AppIcon                  any                          80x80
AppIcon                  any                          87x87
AppIcon                  any                          NonexNone
FutureCommandCenter      any                          1600x907
HCGClassicLogo           any                          396x167
HCGClassicLogo           UIAppearanceDark             396x167
HCGFutureLogo            any                          1200x496
HCGFutureLogo            UIAppearanceDark             1200x496
HCGNewsWordmark          any                          1571x360
ZZZZPackedAsset-1.1.0-gamut0 any                          122x102
ZZZZPackedAsset-2.1.0-gamut0 any                          144x126
ZZZZPackedAsset-2.1.0-gamut0 any                          206x184
ZZZZPackedAsset-2.1.0-gamut0 any                          324x170
ZZZZPackedAsset-3.1.0-gamut0 any                          306x272
ZZZZPackedAsset-3.1.0-gamut0 any                          64x64
```
- ✅ HCGClassicLogo has Light and Dark variants
- ✅ HCGFutureLogo has Light and Dark variants
- ✅ App icon compiled into the catalog
- ✅ App icon declared in Info.plist (CFBundleIcons)

## Result

**All checks passed.**
