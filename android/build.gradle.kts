allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")
}

// Some plugins (e.g. home_widget) still declare jvmTarget 1.8 while their
// dependencies ship JVM 11+ bytecode, which fails :<plugin>:compileReleaseKotlin.
// Force every module's Kotlin compile to the app's target (17).
subprojects {
    tasks.withType<org.jetbrains.kotlin.gradle.tasks.KotlinCompile>().configureEach {
        compilerOptions {
            jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
        }
    }
    // Java/Kotlin target mismatch inside plugin modules is downgraded to a
    // warning via kotlin.jvm.target.validation.mode in gradle.properties:
    // the build JDK is 17, so javac can read Kotlin's v17 bytecode fine.
    // Some plugins compile against an older SDK than the app (37); bump them
    // so their AAR metadata check passes (runs after their own evaluation).
    listOf("com.android.library", "com.android.application").forEach { pluginId ->
        plugins.withId(pluginId) {
            val bump: () -> Unit = {
                (extensions.getByName("android") as com.android.build.gradle.BaseExtension).compileSdkVersion(37)
            }
            if (state.executed) bump() else afterEvaluate { bump() }
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
