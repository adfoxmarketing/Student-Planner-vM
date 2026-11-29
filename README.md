# School Manager / مدير المدرسة

Application Flutter Android bilingue (English / العربية) pour élèves et enseignants. Elle fonctionne hors ligne avec SQLite, propose un thème clair/sombre et conserve les données localement.

## Fonctions

- Choix du rôle au premier lancement : Teacher ou Student.
- Activation Payhip simulée avec la clé de test `TEST-DEV-2024`.
- Emploi du temps hebdomadaire, cours 08:00–20:00, ajout et suppression de créneaux.
- Notes élève, calendrier avec notes hors ligne, suivi du tutorat et des paiements.
- Système de notation enseignant avec export CSV partageable.
- Support RTL arabe, polices Cairo, Material 3 et mode sombre.

## Règle de moyenne obligatoire

`CC`, `TP`, `Dev1` et `Dev2` sont sur 20 ; l’examen est sur 40 et est ajouté tel quel. La formule appliquée partout est exactement :

`(CC + TP + Dev1 + Dev2 + Exam) / 6`

Elle est utilisée dans les écrans Student Averages et Teacher Grading, ainsi que dans l’export CSV.

## Build

Le workflow `.github/workflows/build-apk.yml` utilise Flutter 3.22.0, Java 17, ajoute JitPack, génère les icônes et publie l’artefact `app-release-apk`.
