import java.util.Properties

plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.android)
    alias(libs.plugins.kotlin.compose)
}

// Cargar archivo .env
val envProps = Properties()
val envFile = rootProject.file(".env")
if (envFile.exists()) {
    envFile.inputStream().use { envProps.load(it) }
}

android {
    namespace = "andres.dev.musicnative"
    compileSdk = 36

    defaultConfig {
        applicationId = "andres.dev.musicnative"
        minSdk = 28
        targetSdk = 35
        versionCode = 1
        versionName = "1.0"

        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
        
        // Exponer la variable a Kotlin (removiendo comillas extrañas que puedan venir del .env)
        val clientId = envProps.getProperty("WEB_CLIENT_ID", "").removeSurrounding("\"")
        buildConfigField(
            "String", 
            "WEB_CLIENT_ID", 
            "\"$clientId\""
        )
        
        // API Key de YouTube Data API v3 (puede ser AppWebKey o AndroidKey)
        val youtubeApiKey = envProps.getProperty("AppWebKey", "").removeSurrounding("\"")
        buildConfigField(
            "String", 
            "YOUTUBE_API_KEY", 
            "\"$youtubeApiKey\""
        )
    }

    buildTypes {
        release {
            isMinifyEnabled = false
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }
    kotlinOptions {
        jvmTarget = "11"
    }
    buildFeatures {
        compose = true
        buildConfig = true
    }
}

dependencies {

    implementation(libs.androidx.core.ktx)
    implementation(libs.androidx.lifecycle.runtime.ktx)
    implementation(libs.androidx.activity.compose)
    implementation(platform(libs.androidx.compose.bom))
    implementation(libs.androidx.ui)
    implementation(libs.androidx.ui.graphics)
    implementation(libs.androidx.ui.tooling.preview)
    implementation(libs.androidx.material3)
    testImplementation(libs.junit)
    androidTestImplementation(libs.androidx.junit)
    androidTestImplementation(libs.androidx.espresso.core)
    androidTestImplementation(platform(libs.androidx.compose.bom))
    androidTestImplementation(libs.androidx.ui.test.junit4)
    debugImplementation(libs.androidx.ui.tooling)
    debugImplementation(libs.androidx.ui.test.manifest)

    // Media3 (ExoPlayer & MediaSession para Background)
    implementation(libs.androidx.media3.exoplayer)
    implementation(libs.androidx.media3.session)
    implementation(libs.androidx.media3.ui)
    implementation(libs.androidx.media3.common)

    // Navigation Compose
    implementation(libs.androidx.navigation.compose)

    // Image loading (Coil)
    implementation(libs.coil.compose)

    // ViewModel Compose
    implementation(libs.androidx.lifecycle.viewmodel.compose)

    // Iconos Material (Para SkipNext y SkipPrevious)
    implementation(libs.androidx.material.icons.extended)

    // Coroutines Asíncronas compatibles con Futures (Para ListenableFuture de Media3)
    implementation(libs.kotlinx.coroutines.guava)

    // DataStore (Preferences para ajustes de usuario)
    implementation(libs.androidx.datastore.preferences)

    // Google Sign-In (Credential Manager)
    implementation(libs.androidx.credentials)
    implementation(libs.androidx.credentials.play.services.auth)
    implementation(libs.googleid)

    // Networking & JSON para YouTube Scraper
    implementation("com.squareup.okhttp3:okhttp:4.12.0")
    implementation("com.google.code.gson:gson:2.10.1")

    // WebView para reproducir YouTube
    implementation("androidx.webkit:webkit:1.10.0")

    // YouTube Extractor (conecta directamente a YouTube como youtube_explode_dart)
    implementation("com.github.kdroidfilter:YtExtractor:1.0.3")
}