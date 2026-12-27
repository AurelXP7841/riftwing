# RiftWing

Jeu d'avion en 3D (Godot 4.5) : une vallée d'eau entre deux chaînes de montagnes, des ponts, des arbres, des arches, des éoliennes et des montgolfières à esquiver. 100 niveaux plus un mode infini, 4 qualités graphiques (jusqu'à Extrême), hangar de peintures. Textures et ciels : [Poly Haven](https://polyhaven.com) (CC0).

## Télécharger
Onglet **Releases** → `Build N` : `.exe` (Windows) ou `.apk` (Android). Windows peut afficher un avertissement SmartScreen (exe non signé) ; Android demande d'autoriser l'installation d'applications inconnues.

## Contrôles
| | PC | Android |
|---|---|---|
| Piloter | ZQSD / flèches / manette | glisser le pouce à gauche |
| Boost | Espace / Maj / A | bouton BOOST |
| Pause | Échap / Start | bouton pause ou Retour |

## Signature Android (recommandé)
Sans réglage, la clé est générée par la CI et gardée en cache ; GitHub peut l'effacer après 7 jours sans build, et il faudra alors désinstaller l'ancien APK avant d'installer le nouveau (la sauvegarde sera perdue). Pour une clé définitive, ajouter les secrets `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD` et `ANDROID_KEY_ALIAS` (mot de passe du magasin = mot de passe de la clé).

Développement : voir [README_AI.md](README_AI.md).
