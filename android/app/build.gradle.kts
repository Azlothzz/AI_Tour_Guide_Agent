plugins {
    id("com.android.application")
    id("kotlin-android")
    id("com.google.gms.google-services")
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.example.polyu_guide"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.polyu_guide"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

dependencies {
    // Use Firebase BoM for version management
    implementation(platform("com.google.firebase:firebase-bom:34.10.0"))

    // Add the Firebase libraries you need (no versions!)
    implementation("com.google.firebase:firebase-analytics")     // optional
    implementation("com.google.firebase:firebase-firestore")     // required for Firestore

    // ... your other dependencies ...
}

allprojects {
    repositories {
        google()           // Must have this
        mavenCentral()
        maven { url = uri("https://maven.google.com") }  // explicit
    }
}

flutter {
    source = "../.."
}
