import com.android.build.gradle.LibraryExtension
import com.android.build.gradle.AppExtension
import org.jetbrains.kotlin.gradle.dsl.JvmTarget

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
    tasks.withType<JavaCompile> {
        options.compilerArgs.add("-Xlint:-options")
    }
}

subprojects {
    afterEvaluate {
        val androidLib = extensions.findByType<LibraryExtension>()
        if (androidLib != null) {
            androidLib.compileOptions.sourceCompatibility = JavaVersion.VERSION_11
            androidLib.compileOptions.targetCompatibility = JavaVersion.VERSION_11
        }
        val androidApp = extensions.findByType<AppExtension>()
        if (androidApp != null) {
            androidApp.compileOptions.sourceCompatibility = JavaVersion.VERSION_11
            androidApp.compileOptions.targetCompatibility = JavaVersion.VERSION_11
        }
    }
}

subprojects {
    tasks.withType<org.jetbrains.kotlin.gradle.tasks.KotlinCompile>().configureEach {
        compilerOptions.jvmTarget.set(JvmTarget.JVM_11)
    }
}

subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
