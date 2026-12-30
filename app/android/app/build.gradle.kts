plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "dev.rsmonitor.rs_monitor"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "dev.rsmonitor.rs_monitor"
        // Centrais multimídia costumam ter Android 8–12.
        minSdk = 26
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // Celular e centrais são ARM. Sem x86/x86_64 (só emulador) o APK perde ~19 MB de MapLibre e Valhalla.
    // Não dá para usar ndk.abiFilters: o plugin do Flutter limpa o filtro e põe o x86_64 de volta.
    packaging {
        jniLibs {
            excludes += listOf("lib/x86/**", "lib/x86_64/**")
        }
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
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

dependencies {
    implementation("androidx.car.app:app:1.4.0")
    implementation("androidx.media:media:1.7.0")
    implementation("androidx.core:core-ktx:1.13.1")
    // Roteamento offline (Valhalla 3.9.1 nativo, MIT). O Kotlin só repassa JSON: ver routing/ValhallaBridge.kt.
    implementation("io.github.rallista:valhalla-mobile:0.6.4")
    // Mapa nativo no Android Auto (car/CarMapPresenter.kt). Mesma versão que o plugin maplibre_gl 0.28 usa no celular.
    implementation("org.maplibre.gl:android-sdk-opengl:13.7.1")
}
