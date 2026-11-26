group = "com.azaiulv.native_step_channel"
version = "1.0-SNAPSHOT"

// Misma estructura que usan los plugins de Kotlin de Flutter (p. ej.
// sensors_plus): funciona con AGP 8 (esta app usa 8.11) y con AGP 9.
buildscript {
    val kotlinVersion = "2.2.0"

    repositories {
        google()
        mavenCentral()
    }

    dependencies {
        classpath("com.android.tools.build:gradle:8.12.1")
        classpath("org.jetbrains.kotlin:kotlin-gradle-plugin:$kotlinVersion")
    }
}

allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

plugins {
    id("com.android.library")
}

val agpMajor = com.android.Version.ANDROID_GRADLE_PLUGIN_VERSION.substringBefore('.').toInt()

// AGP 9 trae soporte de Kotlin integrado salvo que la app lo desactive con
// android.builtInKotlin=false.
val builtInKotlinEnabled =
    agpMajor >= 9 &&
        (providers.gradleProperty("android.builtInKotlin").orNull?.toBoolean() ?: true)

if (!builtInKotlinEnabled) {
    apply(plugin = "org.jetbrains.kotlin.android")
}

project.extensions.configure(org.jetbrains.kotlin.gradle.dsl.KotlinAndroidProjectExtension::class.java) {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

android {
    namespace = "com.azaiulv.native_step_channel"
    compileSdk = flutter.compileSdkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        minSdk = 21
        // UC-202: regla de conservación del campo que se lee por reflexión.
        consumerProguardFiles("consumer-rules.pro")
    }
}

dependencies {
    val kotlinVersion = "2.2.0"
    implementation("org.jetbrains.kotlin:kotlin-stdlib:$kotlinVersion")
}
