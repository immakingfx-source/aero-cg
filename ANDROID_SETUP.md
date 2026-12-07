# Android toolchain: версии и перегенерация

## Проблема

`android/` в этом проекте был создан Flutter 3.27.4 и содержал Gradle 8.3,
AGP 8.1.0, Kotlin 1.8.22. Свежие Flutter поднимают минимумы и валят сборку
по одному:

| Ошибка | Что требует | Исправлено на |
|---|---|---|
| `Gradle version (8.10.2) is lower than ... 8.14.0` | Gradle ≥ 8.14 | 8.14.3 |
| `Kotlin version (2.1.0) is lower than ... 2.2.20` | Kotlin ≥ 2.2.20 | 2.2.20 |
| `lintVitalAnalyzeRelease` на Gradle 8.14 | AGP ≥ 8.11 | 8.11.1 |

Проверенная комбинация (собрана с нуля, release APK 54.8 МБ):

```
Gradle  8.14.3   android/gradle/wrapper/gradle-wrapper.properties
AGP     8.11.1   android/settings.gradle
Kotlin  2.2.20   android/settings.gradle
```

## Вариант A — быстрый фикс (если осталось только это)

`android/settings.gradle`, в блоке `plugins`:

```groovy
id "com.android.application" version "8.11.1" apply false
id "org.jetbrains.kotlin.android" version "2.2.20" apply false
```

Затем:

```powershell
flutter clean
flutter build apk --release
```

## Вариант B — перегенерация (если Flutter просит ещё новее)

Ваш Flutter сам подставит согласованные версии. `flutter create .` поверх
существующего `android/` **не перезаписывает** файлы, поэтому папку надо убрать.

```powershell
cd X:\Work\!!SLG\aero_cg
Rename-Item android android_old
flutter create --platforms=android --org ai.syntx --project-name aero_cg .
```

`--org ai.syntx --project-name aero_cg` дают нужные `namespace` и
`applicationId` (`ai.syntx.aero_cg`) автоматически.

Затем вернуть четыре вещи (ладдера в `android_old` не нужна):

### 1. Ключ подписи

```powershell
Copy-Item android_old\app\aero-release.jks android\app\
Copy-Item android_old\key.properties    android\
```

### 2. Разрешение и запросы в `android/app/src/main/AndroidManifest.xml`

```xml
<uses-permission android:name="android.permission.RECORD_AUDIO" />

<application android:label="Aero CG" ...>
  ...
</application>

<queries>
  <intent><action android:name="android.speech.RecognitionService" /></intent>
</queries>
```

### 3. `minSdk` и подпись

Новый шаблон может быть на Kotlin DSL — тогда файл называется
`android/app/build.gradle.kts`. Правки ниже — для него; для Groovy
(`build.gradle`) синтаксис на одну ступень проще (см. текущий файл в проекте).

```kotlin
// вверху файла
import java.util.Properties
import java.io.FileInputStream

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    // ...
    defaultConfig {
        applicationId = "ai.syntx.aero_cg"
        minSdk = 24                      // speech_to_text + image_picker
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties["keyAlias"] as String?
            keyPassword = keystoreProperties["keyPassword"] as String?
            storeFile = keystoreProperties["storeFile"]?.let { file(it) }
            storePassword = keystoreProperties["storePassword"] as String?
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
        }
    }
}
```

### 4. Проверка

```powershell
flutter clean
flutter build apk --release
```

## Ошибка `:app:minifyReleaseWithR8` / «provider has no value»

Появляется, когда проект собирается на **AGP 9** (он требует Gradle ≥ 9.1).
AGP 9 читает только новый DSL, поэтому строки

```groovy
minifyEnabled = false
shrinkResources = false
```

в `app/build.gradle` игнорируются. R8-таск всё равно создаётся, но настройки
ProGuard у него нет — отсюда «Cannot query the value of this provider».

Два выхода:

**1. Вернуться на классический DSL (одна строка).** В `android/gradle.properties`:

```properties
android.newDsl=false
```

Именно это советует сам Flutter в своём сообщении об AGP 9.

**2. Откатить AGP к проверенной связке.** AGP 8.11 не работает на Gradle 9,
поэтому менять надо оба файла:

```properties
# android/gradle/wrapper/gradle-wrapper.properties
distributionUrl=https\://services.gradle.org/distributions/gradle-8.14.3-all.zip
```

```groovy
// android/settings.gradle
id "com.android.application" version "8.11.1" apply false
id "org.jetbrains.kotlin.android" version "2.2.20" apply false
```

Эта связка собрана и проверена в этом проекте. Ограничений по минимальному
AGP свежие Flutter не выставляют — проверки касаются Gradle и Kotlin.

**3. Остаться на AGP 9 насовсем** — тогда `build.gradle` надо переписать под
новый DSL по release notes AGP 9. Проект сейчас на классическом DSL, поэтому
без пункта 1 такой вариант не заработает.

## Про предупреждение «AGP 9+ / android.newDsl»

Это подсказка Flutter на случай, если в проекте окажется AGP 9. Пока AGP
зафиксирован на 8.11.1, она не проявится. Если решите перейти на AGP 9 —
добавьте в `android/gradle.properties`:

```properties
android.newDsl=false
```

## Если попросит compileSdk 36

```powershell
%LOCALAPPDATA%\Android\Sdk\cmdline-tools\latest\bin\sdkmanager.bat "platforms;android-36"
```

## Про NDK

Плагины (`image_picker`, `path_provider`, `printing`) просят NDK 27.0.12077973.
Это предупреждение, не ошибка: сборка проходит без него. Нужен только для
нативных частей — тогда в `android { }`:

```kotlin
ndkVersion = "27.0.12077973"
```
