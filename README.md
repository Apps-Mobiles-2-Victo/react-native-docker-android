## Android Docker Image for react native
[![CircleCI](https://dl.circleci.com/status-badge/img/gh/react-native-community/docker-android/tree/main.svg?style=svg)](https://dl.circleci.com/status-badge/redirect/gh/react-native-community/docker-android/tree/main)
![Publish](https://github.com/react-native-community/docker-android/workflows/Publish/badge.svg)
[![Docker Pulls](https://img.shields.io/docker/pulls/reactnativecommunity/react-native-android.svg)](https://hub.docker.com/r/reactnativecommunity/react-native-android) 


## Motivation
This is an implementation of https://github.com/react-native-community/discussions-and-proposals/blob/master/proposals/0036-Official-Docker.md.

## Showcase
https://github.com/react-native-community/ci-sample

## Dockerhub Image
see https://hub.docker.com/r/reactnativecommunity/react-native-android/

The image preloads the Gradle Wrapper distribution selected by the
`GRADLE_VERSION` build argument. Its wrapper cache is stored in
`GRADLE_USER_HOME=/opt/gradle-home`, so `./gradlew` can start without
downloading Gradle in ephemeral CI containers.

Sous WSL, le script de création vérifie automatiquement que l’image
`react-native-android` est disponible. Si elle ne l’est pas, il récupère
l’image publiée sur GHCR ou la construit localement. Pour préparer l’image
manuellement :

```sh
./scripts/build-docker-image-wsl.sh
```

Pour créer un nouveau projet React Native dans `examples/` avec cette image,
fournir son nom en argument ou le saisir lorsque le script le demande :

```sh
./scripts/create-react-native-project-wsl.sh MonProjet
# ou
./scripts/create-react-native-project-wsl.sh
```

Les nouveaux projets sont configurés pour inclure le bundle JavaScript dans
l'APK Debug et désactiver le support de développement React Native dans ce
mode autonome.

Les projets générés sont configurés pour compiler uniquement l’ABI `x86_64`,
comme le projet d’exemple, afin d’éviter de compiler les bibliothèques natives
pour plusieurs architectures. Le cache de build Gradle est aussi activé pour
réutiliser les résultats entre les builds. Pour cibler un appareil physique,
ajuster `reactNativeArchitectures` dans `android/gradle.properties` (par
exemple `arm64-v8a`). Ils sont configurés pour Android seulement; les fichiers
iOS, ESLint et Jest ne sont pas inclus.

Le cache npm est conservé dans le volume Docker `npm-cache`.

## Projet de test Hello World Android

Un petit projet React Native utilisant Gradle se trouve dans
[examples/android-hello-world](./examples/android-hello-world). Il affiche
« Bonjour Android ! » et inclut les bibliothèques natives pour les architectures
`x86_64`.

Depuis la racine du dépôt, construire l’APK autonome (la variante `release`
embarque le bundle JavaScript, sans serveur Metro) dans l’image Docker :

```sh
./scripts/build-android-app-wsl.sh android-hello-world
# ou, sans argument, le script demande le nom du projet
```

Par défaut, Gradle et la compilation native utilisent deux processus de
travail en parallèle. Ajouter `--no-parallel` pour désactiver la compilation
parallèle et limiter l’utilisation mémoire :

```sh
./scripts/build-android-app-wsl.sh --no-parallel android-hello-world
```

Par défaut, le script construit un APK Release. Utiliser `--debug` pour
construire la variante Debug :

```sh
./scripts/build-android-app-wsl.sh --debug android-hello-world
```

L'APK Debug est produit dans
`examples/android-hello-world/android/app/build/outputs/apk/debug/app-debug.apk`.
Cette commande inclut le bundle JavaScript dans l'APK et désactive le support
de développement React Native pour que l'application démarre sans Metro. Le
menu de développement n'est donc pas disponible dans cet APK autonome.

Les compilations Release et Debug s’exécutent en deux invocations Gradle : les
bibliothèques natives d’abord, puis l’APK. Chaque invocation utilise
`--no-daemon`, ce qui libère la mémoire du processus Gradle entre les deux
étapes.

Le script conserve les caches Gradle, Android et des gestionnaires de paquets
dans les volumes Docker `gradle-home-cache`, `android-sdk-cache`, `npm-cache`
et `yarn-cache`. Les téléchargements sont ainsi réutilisés aux exécutions
suivantes. L’installation des dépendances suit le fichier de verrouillage du
projet (`npm ci` pour `package-lock.json`, Yarn pour `yarn.lock`). Avec
`--no-parallel`, Gradle et les tâches natives utilisent un seul processus de
travail. Le tas Gradle est plafonné à 1 Go dans les deux modes.

Le fichier produit est
`examples/android-hello-world/android/app/build/outputs/apk/release/app-release.apk`.

Pour installer et démarrer l’APK sur l’AVD d’Android Studio depuis WSL, vous devez exposer le serveur ADB Windows sur le réseau commun entre WSL et Windows. 

Android Studio démarre son propre serveur ADB, qui ne peut pas être utilisé depuis WSL. Pour contourner ce problème, if faut démarrer ADB server nous-même avant que Android Studio ne le fasse.

Donc, à faire une fois par démarrage de votre ordinateur:

* Si Android Studio est ouvert
    * Le fermer
    * Vérifier dans le gestionnaire de tâches qu’aucun processus `adb.exe` n’est en cours d’exécution. Si c’est le cas, le tuer.
* Dans un terminal Windows (ou une commande directement via `Win + R`), démarrer ADB en l’exposant sur toutes les interfaces réseaux (-a):

```powershell
adb -a start-server
```

Relancer ensuite Android Studio et l’AVD (émulateur), puis exécuter depuis WSL :

```sh
./scripts/run-android-app-wsl.sh android-hello-world
# ou, sans argument, le script demande le nom du projet
```

Pour installer et démarrer l'APK Debug, le construire d'abord avec
`./scripts/build-android-app-wsl.sh --debug android-hello-world`, puis lancer :

```sh
./scripts/run-android-app-wsl.sh --debug android-hello-world
```

Pour afficher en continu les entrées logcat du processus de l'application :

```sh
./scripts/logcat-android-app-wsl.sh android-hello-world
```

L'application doit déjà être démarrée. Pour plusieurs AVD, choisir celui à
utiliser avec `ANDROID_SERIAL=emulator-5554`.

Pour exécuter une commande dans le contexte de l'application avec `run-as` :

```sh
./scripts/run-as-android-app-wsl.sh android-hello-world ls -l databases
```

Pour récupérer une base SQLite d'une application Debug sur WSL :

```sh
./scripts/run-as-android-app-wsl.sh NitroTest cat databases/mabd.db > mabd.db
```

Le nom du projet permet au script de déterminer automatiquement
`applicationId` depuis `android/app/build.gradle`. La commande est exécutée
sur l'AVD sélectionné ; définir `ANDROID_SERIAL` si plusieurs AVD sont
connectés.

Le script utilise le serveur ADB Windows à l’adresse `localhost` si
`networkingMode=mirrored` est configuré dans `[wsl2]` de `.wslconfig`; sinon,
il utilise l’adresse de passerelle WSL. Ces valeurs peuvent être remplacées
avec `ADB_HOST` et `ADB_PORT` (par défaut `5037`). Pour plusieurs
AVD, choisir celui à utiliser avec
`ANDROID_SERIAL=emulator-5554 ./scripts/run-android-app-wsl.sh android-hello-world`.

L’APK de test est signé avec la clé de débogage du modèle React Native ; ne pas
l’utiliser pour une publication.

Original version is split from react-native repo, see https://github.com/facebook/react-native/blob/988366a4179d87d667e5d9396efdfba4cbbe0b2e/ContainerShip/Dockerfile.android-base.

---

NOTES S Trottier

Versions utilisées dans le Dockerfile original: 

Ubuntu 22.04
Android Platform 37.0
Build Tools 37.0.0
NDK 28.2.13676358
Gradle 9.4.1
Node.js 22.14
Yarn (version non fixée)
JDK 17.

docker build .

> time to build on Dell laptop: Intel i7 11800H with 32GB RAM, Docker Desktop:  335s
> image size: 6.5GB

> basé sur debian bookworm-slim: 285s
> image size: 6.64 GB rapportés (4.77 GB de layers) - blobs compressés

APK résultant: 
~/repos/AppsMobiles2/react-native-docker-android/examples/android-hello-world/android/app/build/outputs/apk/release/app-release.apk

---

Optimisation:

Build arm64-v8a et x86-64

Avec seulement un changement au titre dans App.tsx: 2m28s

-v ~/.gradle/caches:/root/.gradle/caches: 2m18s

Avec un volume Docker pour le home Gradle + --configuration-cache: 19s !!

## METRO (*pas supporté*)

Pour le développement avec Metro, construire l'image puis démarrer le serveur
dans un terminal :

```sh
./scripts/build-docker-image-wsl.sh
./scripts/start-metro-wsl.sh android-hello-world
```

Dans un second terminal, construire puis lancer la variante Debug connectée à
Metro :

```sh
./scripts/build-android-app-wsl.sh --metro android-hello-world
./scripts/run-android-app-wsl.sh --metro android-hello-world
```

Le serveur écoute sur le port `8081` (modifiable avec `METRO_PORT`).
Avec `--metro`, le script configure automatiquement `adb reverse` sur l'AVD
sélectionné via `ADB_HOST` et `ADB_PORT`. Le port `8081` de l'AVD est
redirigé vers le port Metro sur la machine du serveur ADB. Ce port doit donc
être accessible sur `localhost` depuis Windows lorsque le serveur ADB est
sous Windows.

Si le port Metro est modifié, utiliser la même valeur pour les deux scripts :

```sh
METRO_PORT=8082 ./scripts/start-metro-wsl.sh android-hello-world
METRO_PORT=8082 ./scripts/run-android-app-wsl.sh --metro android-hello-world
```

Le serveur s'exécute sans interface graphique dans le conteneur.