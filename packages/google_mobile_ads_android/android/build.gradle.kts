group = "io.flutter.plugins.googlemobileads"
version = "10.0.0-dev.1"

buildscript {
    val kotlinVersion = "2.4.0"
    repositories {
        google()
        mavenCentral()
    }

    dependencies {
        classpath("com.android.tools.build:gradle:9.1.0")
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

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

android {
    namespace = "io.flutter.plugins.googlemobileads"
    compileSdk = 36

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        minSdk = 24
    }

    lint {
        disable.add("InvalidPackage")
    }

    dependencies {
        // Post-Play-Services v10+: Decagon Android + UMP 4.0.0 exclusively.
        api("com.google.android.libraries.ads.mobile.sdk:ads-mobile-sdk:1.5.0")
        implementation("com.google.android.ump:user-messaging-platform:4.0.0")
        implementation("androidx.lifecycle:lifecycle-process:2.11.0")
        implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.10.2")

        testImplementation("junit:junit:4.13.2")
        testImplementation("org.mockito:mockito-core:5.24.0")
        testImplementation("org.robolectric:robolectric:4.17")
        testImplementation("androidx.test:core:1.7.0")
    }

    testOptions {
        unitTests {
            isIncludeAndroidResources = true
            isReturnDefaultValues = true
            all {
                it.jvmArgs("--add-opens=java.base/jdk.internal.access=ALL-UNNAMED")
                it.testLogging {
                    events("passed", "skipped", "failed", "standardOut", "standardError")
                    showStandardStreams = true
                }
            }
        }
    }
}
