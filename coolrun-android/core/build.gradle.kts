plugins {
    alias(libs.plugins.kotlin.jvm)
    alias(libs.plugins.kotlin.serialization)
}

kotlin {
    jvmToolchain(17)
}

dependencies {
    implementation(libs.kotlinx.serialization.json)
    implementation(libs.kotlinx.coroutines.core)
    testImplementation(libs.junit)
}

tasks.test {
    useJUnit()
    val fixturesDir = rootProject.projectDir.parentFile.resolve("tests/fixtures").absolutePath
    systemProperty("coolrun.fixtures.dir", fixturesDir)
}
