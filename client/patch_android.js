const fs = require('fs');
const path = require('path');

const clientDir = __dirname;
const androidDir = path.join(clientDir, 'android');
const appDir = path.join(androidDir, 'app');

console.log('--- Patching Android Project for LiveKit & WebRTC (SDK 36, minSdk 24) ---');

// 1. Detect and patch build.gradle or build.gradle.kts
let gradlePath = path.join(appDir, 'build.gradle');
let isKts = false;
if (!fs.existsSync(gradlePath)) {
  gradlePath = path.join(appDir, 'build.gradle.kts');
  isKts = true;
}

if (fs.existsSync(gradlePath)) {
  console.log(`Found Gradle file: ${path.basename(gradlePath)} (isKts: ${isKts})`);
  let gradleContent = fs.readFileSync(gradlePath, 'utf8');

  if (isKts) {
    // Kotlin DSL
    gradleContent = gradleContent.replace(/compileSdk\s*=.*$/m, 'compileSdk = 36');
    gradleContent = gradleContent.replace(/minSdk\s*=.*$/m, 'minSdk = 24');
    gradleContent = gradleContent.replace(/targetSdk\s*=.*$/m, 'targetSdk = 36');
    
    if (!gradleContent.includes('multiDexEnabled')) {
      gradleContent = gradleContent.replace(
        /(defaultConfig\s*\{[\s\S]*?)(versionName\s*=.*$)/m,
        '$1$2\n        multiDexEnabled = true'
      );
    }

    // Ensure release uses debug signing so CI can compile APK without a keystore
    if (gradleContent.includes('signingConfig')) {
      gradleContent = gradleContent.replace(/signingConfig\s*=.*$/m, 'signingConfig = signingConfigs.getByName("debug")');
    } else {
      gradleContent = gradleContent.replace(/release\s*\{/m, 'release {\n            signingConfig = signingConfigs.getByName("debug")');
    }
  } else {
    // Groovy DSL
    gradleContent = gradleContent.replace(/compileSdkVersion\s+.*$/m, 'compileSdkVersion 36');
    gradleContent = gradleContent.replace(/compileSdk\s*=.*$/m, 'compileSdk = 36');
    gradleContent = gradleContent.replace(/minSdkVersion\s+.*$/m, 'minSdkVersion 24');
    gradleContent = gradleContent.replace(/minSdk\s*=.*$/m, 'minSdk = 24');
    gradleContent = gradleContent.replace(/targetSdkVersion\s+.*$/m, 'targetSdkVersion 36');
    gradleContent = gradleContent.replace(/targetSdk\s*=.*$/m, 'targetSdk = 36');

    if (!gradleContent.includes('multiDexEnabled')) {
      gradleContent = gradleContent.replace(
        /(defaultConfig\s*\{[\s\S]*?)(versionName.*$)/m,
        '$1$2\n        multiDexEnabled true'
      );
    }

    // Ensure release uses debug signing so CI can compile APK without a keystore
    if (gradleContent.includes('signingConfig')) {
      gradleContent = gradleContent.replace(/signingConfig\s+.*$/m, 'signingConfig signingConfigs.debug');
    } else {
      gradleContent = gradleContent.replace(/release\s*\{/m, 'release {\n            signingConfig signingConfigs.debug');
    }
  }

  // Remove any legacy androidx.multidex:multidex dependency since minSdk 24 has native multidex
  gradleContent = gradleContent.replace(/implementation\s*\(?["']androidx\.multidex:multidex:[^"']+["']\)?/g, '// native multidex (minSdk 24)');

  fs.writeFileSync(gradlePath, gradleContent, 'utf8');
  console.log('Successfully patched Gradle build config with compileSdk = 36, minSdk = 24, and debug signing.');
} else {
  console.warn(`No build.gradle found in ${appDir}`);
}

// 2. Patch gradle.properties to suppress AGP warnings
const gradlePropsPath = path.join(androidDir, 'gradle.properties');
let props = fs.existsSync(gradlePropsPath) ? fs.readFileSync(gradlePropsPath, 'utf8') : '';
if (!props.includes('MULTIDEX_NOT_NEEDED')) {
  props += '\nandroid.sync.suppressAgpWarnings=MULTIDEX_NOT_NEEDED\n';
}
if (!props.includes('suppressUnsupportedCompileSdk')) {
  props += 'android.suppressUnsupportedCompileSdk=36\n';
}
fs.writeFileSync(gradlePropsPath, props, 'utf8');
console.log('Updated gradle.properties with suppression flags.');

// 3. Patch AndroidManifest.xml
const manifestPath = path.join(appDir, 'src', 'main', 'AndroidManifest.xml');
if (fs.existsSync(manifestPath)) {
  console.log('Found AndroidManifest.xml');
  let xml = fs.readFileSync(manifestPath, 'utf8');

  const permissions = `
    <uses-permission android:name="android.permission.INTERNET" />
    <uses-permission android:name="android.permission.RECORD_AUDIO" />
    <uses-permission android:name="android.permission.BLUETOOTH" />
    <uses-permission android:name="android.permission.BLUETOOTH_ADMIN" />
    <uses-permission android:name="android.permission.BLUETOOTH_CONNECT" />
`;

  if (!xml.includes('android.permission.RECORD_AUDIO')) {
    xml = xml.replace('<application', permissions + '\n    <application');
    console.log('Successfully injected microphone & Bluetooth permissions into AndroidManifest.xml.');
  } else {
    console.log('Permissions already present in AndroidManifest.xml.');
  }

  // Required on Android 11+ (API 30+) so speech_to_text and flutter_tts can discover system services
  const queriesBlock = `
    <queries>
        <intent>
            <action android:name="android.speech.RecognitionService" />
        </intent>
        <intent>
            <action android:name="android.intent.action.TTS_SERVICE" />
        </intent>
    </queries>
`;

  if (!xml.includes('android.speech.RecognitionService')) {
    if (xml.includes('<queries>')) {
      xml = xml.replace(
        '<queries>',
        `<queries>\n        <intent>\n            <action android:name="android.speech.RecognitionService" />\n        </intent>\n        <intent>\n            <action android:name="android.intent.action.TTS_SERVICE" />\n        </intent>`
      );
    } else {
      xml = xml.replace('<application', queriesBlock + '\n    <application');
    }
    console.log('Successfully injected Speech & TTS <queries> into AndroidManifest.xml.');
  } else {
    console.log('Speech & TTS <queries> already present in AndroidManifest.xml.');
  }

  fs.writeFileSync(manifestPath, xml, 'utf8');
} else {
  console.warn(`No AndroidManifest.xml found at ${manifestPath}`);
}

console.log('--- Patch complete ---');
