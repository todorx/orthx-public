import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Upload signing. key.properties and the keystore itself are deliberately not
// in git: losing the upload key means no further updates to the same Play
// listing. tool/generate_keystore.ps1 writes this file.
val keystoreProperties = Properties().apply {
    val f = rootProject.file("key.properties")
    if (f.exists()) f.inputStream().use { load(it) }
}

val voiceAssets = layout.buildDirectory.dir("generated/voice-assets")
val syncVoiceData by tasks.registering(Sync::class) {
    from(rootProject.file("../ios/Runner/RHVoiceData"))
    into(voiceAssets.map { it.dir("RHVoiceData") })
}
tasks.configureEach {
    if (name.startsWith("merge") && name.endsWith("Assets")) dependsOn(syncVoiceData)
}

android {
    namespace = "com.pravoslaven.pravoslaven"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.pravoslaven_kalendar"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // The read-aloud voice: the RHVoice engine and a JNI bridge, in
    // src/main/cpp. Built with the NDK that Flutter pins above.
    externalNativeBuild {
        cmake {
            path = file("src/main/cpp/CMakeLists.txt")
            version = "3.22.1"
        }
    }

    // The voice data is shared with iOS, which bundles it from
    // ios/Runner/RHVoiceData. It is copied to a build folder first so that it
    // lands in the APK as assets/RHVoiceData and nothing else from ios/Runner
    // comes with it.
    sourceSets.getByName("main").assets.srcDir(voiceAssets.get().asFile)

    signingConfigs {
        if (keystoreProperties.getProperty("storeFile") != null) {
            create("upload") {
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            // Falls back to the debug key when key.properties is absent, so
            // `flutter run --release` still works on a fresh clone. A build
            // signed that way is for local testing only -- Play rejects it,
            // and tool/build_release.ps1 refuses to produce one.
            signingConfig = signingConfigs.findByName("upload")
                ?: signingConfigs.getByName("debug")
            // Keeps the JNI entry points of the read-aloud voice from being renamed.
            proguardFile("proguard-rules.pro")
        }
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
