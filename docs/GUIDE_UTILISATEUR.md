# mMOUSE : guide d'utilisation

mMOUSE règle vos souris sous macOS depuis la barre de menus : boutons, défilement, pointeur et gestes, avec des réglages propres à chaque souris et à chaque application. Version 1.4.3, macOS 14 ou plus récent.

## Installer et démarrer

1. Téléchargez `mMOUSE.zip` sur la page des versions de [github.com/starbudweiser/mMOUSE](https://github.com/starbudweiser/mMOUSE/releases), décompressez-le et placez l'application dans Applications.
2. Ouvrez mMOUSE et autorisez le contrôle du Mac (voir ci-dessous). Le bouton « Activer mMOUSE » reste grisé tant qu'il manque.
3. Choisissez le démarrage à l'ouverture de session. Si Logi Options+ est installé, vous pouvez aussi demander son blocage automatique.

![Écran de préparation](img/wizard-fr.png)

Tant que vous ne réglez rien, mMOUSE laisse la souris telle quelle. Chaque changement s'applique et s'enregistre aussitôt.

### Autoriser le contrôle du Mac

Avec macOS 27.3 ou plus récent, un petit panneau affiche les étapes. Cliquez sur « Ouvrir Réglages Système » : le volet « Ignorer les protections du système et des apps » s'ouvre et le panneau reste à côté.

1. Cliquez sur +, puis sur mMOUSE sous « Demande récente ».
2. Choisissez « Ignorer les protections système ». « Choisir des apps » ne suffit pas : mMOUSE ne recevrait ni les clics ni la molette.
3. Validez chaque avertissement rouge, puis cliquez sur « Permettre d'ignorer les protections du système et des apps ».
4. Entrez votre mot de passe si macOS le demande.

Avant macOS 27.3, activez mMOUSE dans Réglages Système > Confidentialité et sécurité > Accessibilité. Une autorisation donnée avant la mise à jour vers macOS 27.3 reste valable.

## La fenêtre

![Vue d'ensemble](img/overview-fr.png)

- À gauche, vos souris et les profils par application.
- En haut, Suspendre, Importer, Réglages et Réduire en icône.
- À droite, la souris choisie (liaison, batterie, identifiant) et le test en direct, qui affiche ce que vos réglages déclenchent.

## Boutons

![Page Boutons](img/buttons2-fr.png)

- **Détecter un bouton** : actionnez chaque bouton et molette, puis cliquez sur Terminer.
- Les souris Logitech, Razer, SteelSeries et Corsair répertoriées reçoivent leur dessin. Sinon, choisissez une forme. Choisissez un bouton puis cliquez sur le dessin pour le placer ; vous pouvez le renommer.
- Déclencheurs : court, long (environ une demi-seconde), double, maintenu. « Maintenu » garde la touche ou le clic enfoncé et remplace les autres.
- Actions : page précédente ou suivante, Mission Control, App Exposé, bureaux, afficher le bureau, Launchpad ou Apps, lecture, pistes, volume, silence, luminosité, clic gauche, droit ou molette, raccourci clavier, fichier script ou Raccourci macOS, ne rien faire.
- « Avec les touches » ⌃ ⌥ ⇧ ⌘ : un réglage propre à la combinaison.
- La molette latérale et les commandes lues directement sur la souris n'ont que l'appui court. Le clic gauche n'est jamais réaffecté.

Un bouton absent de la liste est géré dans la souris (résolution, changement d'appareil) : il n'envoie rien au Mac.

## Défilement

![Page Défilement](img/smooth-fr.png)

| Mode | Effet |
| --- | --- |
| Système | macOS décide. À l'horizontale, une sensibilité de ×1 à ×10 multiplie chaque cran. |
| Lignes | De 1 à 10 lignes par cran. |
| Pixels | De 5 à 200 pixels par cran. |
| Fluide | La page glisse au lieu de sauter. |

- Le sens s'inverse axe par axe.
- Fluide, style « Par cran » ou « Continu » ; préréglages Doux, Naturel, Vif ; curseurs Réponse, Vitesse, Accélération, Inertie.
- « Bloquer le rebond en fin de page » est coché d'origine.
- ⇧, ⌘, ⌥ ou ⌃ avec la molette : comme macOS, horizontal, zoom, précis ou rapide.
- Les pavés tactiles ne sont pas touchés.

## Pointeur

![Page Pointeur](img/pointer-fr.png)

- Accélération désactivable, vitesse de 0 à 3, sensibilité de 400 à 3 200. « Revenir aux valeurs de macOS » annule le tout.
- Pointeur en défilement : maintenez le bouton choisi et déplacez la souris.
- La fenêtre survolée peut prendre le focus.
- Doubles clics parasites : ignorés sous un délai de 10 à 100 ms.

## Gestes

![Page Gestes](img/gestures-fr.png)

- Maintenir et glisser : une action par direction, distance de déclenchement de 20 à 200 px.
- Boutons ensemble : deux boutons pressés en même temps.
- Bouton maintenu et molette : volume, onglets, zoom, bureaux, défilement horizontal ou luminosité.

## Profils par application

![Profil d'appli](img/app-fr.png)

« Ajouter une appli » propose les applis ouvertes ou n'importe quelle application. Un profil peut se limiter à une souris ou à un écran, et ne remplace que les règles que vous ajoutez : défilement, touches ⇧ ⌘ ⌥ ⌃, pointeur, appuis court, long et double. Les gestes restent communs. Priorité : écran, appli, souris, général.

## Souris Logitech

![Onglet Logitech](img/logitech-fr.png)

L'onglet apparaît pour une souris Logitech en Bluetooth ou par câble, avec la Surveillance de la saisie autorisée. Derrière un récepteur, ce n'est pas encore pris en charge. Selon le modèle : résolution du capteur, molette haute résolution ou inversée, boutons confiés à mMOUSE, batterie avec alerte sous 15 %. Rien n'est écrit tant que vous n'avez pas choisi une valeur.

### Logi Options+

![Confirmation du blocage](img/dialog-fr.png)

Le blocage arrête l'agent de Logitech et l'empêche de redémarrer, sans rien désinstaller. Les claviers et les autres appareils perdent alors leurs réglages Logitech. Il se fait à la main, quand une souris Logitech est connectée, ou tant que mMOUSE tourne. « Rétablir » ou « Quitter mMOUSE » relance ce que mMOUSE avait bloqué.

## Réglages

![Page Réglages](img/settings-fr.png)

- Service : démarrage à l'ouverture de session, relance après un arrêt imprévu, démarrage sans fenêtre, redémarrage du service.
- Icône : barre de menus, Dock, les deux ou aucun ; icône monochrome ou en couleur ; fermeture et ⌘M en réduction ; batterie à côté de l'icône.
- Mises à jour automatiques ou à la demande.
- Exporter et importer les réglages. Un fichier qui lance des scripts est signalé avant d'être appliqué.
- Importer depuis LinearMouse : les commandes shell ne sont jamais reprises, et ce qui n'a pas d'équivalent est listé.
- Apparence : sombre, clair sable ou auto ; français, anglais, espagnol, italien ; police très lisible ; taille de 90 à 150 % (⌥ +, ⌥ −, ⌥ 0, ou avec ⌘), dans la limite de l'écran.

## En cas de souci

| Situation | À faire |
| --- | --- |
| La souris réagit mal | ⌃ ⌥ ⌘ M suspend tous les réglages. |
| Aucun réglage n'agit | Vérifiez l'autorisation de contrôler le Mac et que le service n'est pas suspendu. |
| Actions en double | Bloquez Logi Options+. |
| La souris Logitech ne répond pas | Bluetooth ou câble, et Surveillance de la saisie autorisée. |
| Plus de fenêtre ni d'icône | Ouvrez de nouveau mMOUSE. |

Les réglages sont dans `~/Library/Application Support/mMOUSE/config.json`.
