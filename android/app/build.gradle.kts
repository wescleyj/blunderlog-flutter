plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// A chave de assinatura não fica no repositório: vem do ambiente (ver docs/versoes.md).
val keystore = System.getenv("BLUNDERLOG_KEYSTORE")

android {
    namespace = "io.github.wescleyj.blunderlog"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "io.github.wescleyj.blunderlog"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (keystore != null) {
            create("release") {
                storeFile = file(keystore)
                storePassword = System.getenv("BLUNDERLOG_KEYSTORE_PASSWORD")
                keyAlias = "blunderlog"
                keyPassword = System.getenv("BLUNDERLOG_KEYSTORE_PASSWORD")
            }
        }
    }

    // Só 64 bits: sem isto as bibliotecas dos plugins deixariam instalar num aparelho em que o
    // app não abre.
    packaging {
        // Bibliotecas comprimidas dentro do APK: o download fica bem menor.
        jniLibs.useLegacyPackaging = true
        jniLibs.excludes += listOf("lib/armeabi-v7a/**", "lib/x86_64/**")
        // O app só usa o Stockfish "light"; os outros dois motores do pacote ficam de fora.
        jniLibs.excludes += listOf("**/libmultistockfish_chess.so", "**/libmultistockfish_variant.so")
    }

    buildTypes {
        release {
            // Sem a chave, serve só para testar: não atualiza uma versão instalada.
            signingConfig = signingConfigs.getByName(if (keystore != null) "release" else "debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

// O chessground traz dezenas de jogos de peças e texturas de tabuleiro; o app usa o conjunto
// padrão (cburnett) e o tabuleiro de cor lisa. O Flutter não poda recursos de pacotes.
tasks.configureEach {
    if (name.startsWith("copyFlutterAssets")) {
        doLast {
            outputs.files.asFileTree
                .matching {
                    include("**/packages/chessground/assets/boards/**")
                    include("**/packages/chessground/assets/piece_sets/**")
                    exclude("**/piece_sets/cburnett/**")
                }
                .forEach { it.delete() }
        }
    }
}
