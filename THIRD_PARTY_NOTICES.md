# Third-party notices

The project uses the [MIT License](LICENSE). The following third-party components and assets retain their own licenses.

## Android

| Component | Use | License |
| --- | --- | --- |
| AndroidX Jetpack Compose (BOM 2026.09.00, including Material 3 and UI tooling) and Activity Compose 1.12.4 | UI and tooling | [Apache-2.0](https://android.googlesource.com/platform/frameworks/support/+/androidx-main/LICENSE.txt) |
| AndroidX CameraX 1.5.3 (`camera-camera2`, `camera-lifecycle`, `camera-view`) | Selfie camera | [Apache-2.0](https://android.googlesource.com/platform/frameworks/support/+/androidx-main/LICENSE.txt) |
| Kyant Backdrop 2.0.1 (`io.github.kyant0:backdrop`) | Glass effects. The effect chain in [Glass.kt](android/app/src/main/kotlin/io/github/duong6003/imhere/ui/Glass.kt) is adapted from Kyant0's AndroidLiquidGlass `LiquidButton` example. | [Apache-2.0](https://github.com/Kyant0/AndroidLiquidGlass/blob/kmp/LICENSE) |
| Nunito | Bundled typeface. Copyright 2014 The Nunito Project Authors. | [SIL Open Font License 1.1](android/app/src/main/res/raw/nunito_ofl.txt) |
| Kotlin 2.5.0 | Language, standard library, and build plugins | [Apache-2.0](https://github.com/JetBrains/kotlin/blob/master/license/LICENSE.txt) |
| kotlinx.serialization JSON 1.13.0 | Attendance JSON | [Apache-2.0](https://github.com/Kotlin/kotlinx.serialization/blob/master/LICENSE.txt) |
| JUnit 5.14.5 (BOM, Jupiter and Platform Launcher) | Unit tests | [EPL-2.0](https://www.eclipse.org/legal/epl-v20.html) |
| Gradle Wrapper 9.9.3 and Android Gradle Plugin 9.3.2 | Build tools | Apache-2.0 ([Gradle](https://github.com/gradle/gradle/blob/master/LICENSE), [Apache license text](https://www.apache.org/licenses/LICENSE-2.0)) |
| Official Android agent skills | Vendored development guidance from [android/skills](https://github.com/android/skills) at `3b5552a` | [Apache-2.0](android/.agents/skills/LICENSE.txt) |

Direct dependencies and build tool versions are declared in the [Android build](android/build.gradle.kts), [app module](android/app/build.gradle.kts), [core module](android/core/build.gradle.kts), and [Gradle Wrapper configuration](android/gradle/wrapper/gradle-wrapper.properties).

## iOS

The iOS targets use Apple SDK frameworks and the in-repo [ImHereFeature Swift package](ios/ImHerePackage/Package.swift). There are no external Swift packages.
