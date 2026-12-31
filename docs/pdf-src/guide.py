"""mMOUSE, document « Guide d'utilisation » (FR | EN)."""
from socle_pdf import *

d = Doc("guide", ("Guide d'utilisation", "User Guide"), "cover-presentation.jpg")
d.cover(("Boutons, défilement, pointeur, gestes, profils par application et souris Logitech.",
         "Buttons, scrolling, pointer, gestures, per-app profiles and Logitech mice."))
d.toc()

S1 = ("Premiers pas", "Getting started")
d.opener("1", S1, ("Installer mMOUSE, lui autoriser le contrôle du Mac et reconnaître la fenêtre.",
                   "Install mMOUSE, allow it to control the Mac and learn your way around the window."), "opener.jpg", S1)
d.add(title(S1, ("Au premier lancement", "On first launch")) +
      steps([("Téléchargez <code>mMOUSE.zip</code> sur la page des versions du dépôt, décompressez-le et placez l'application dans le dossier Applications. Il faut macOS 14 ou plus récent.",
              "Download <code>mMOUSE.zip</code> from the releases page of the repository, unzip it and move the app to your Applications folder. You need macOS 14 or later."),
             ("Ouvrez mMOUSE, puis autorisez le <b>contrôle du Mac</b> : un panneau donne les étapes. Le bouton « Activer mMOUSE » reste grisé tant qu'il manque.",
              "Open mMOUSE, then allow <b>control of the Mac</b>: a panel gives the steps. The “Enable mMOUSE” button stays greyed out until you do."),
             ("Choisissez le démarrage à l'ouverture de session. Si Logi Options+ est installé, vous pouvez aussi demander son blocage automatique.",
              "Choose whether mMOUSE starts at login. If Logi Options+ is installed, you can also have it blocked automatically.")]) +
      shot("wizard", ("L'écran de préparation.", "The setup screen.")),
      S1)
d.add(title(("La fenêtre", "The window"), ("Vue d'ensemble", "Overview")) +
      shot_marked("overview", [(10, 42), (72, 8.5), (33, 19), (58, 19), (94, 11), (88, 55)],
          [("Vos souris et les profils par application.", "Your mice and the per-app profiles."),
           ("Suspendre, Importer, Réglages et Réduire en icône.", "Pause, Import, Settings and Minimize to icon."),
           ("Le schéma de la souris et ses boutons.", "The mouse drawing and its buttons."),
           ("Le défilement et le pointeur en raccourci.", "Shortcuts to scrolling and pointer settings."),
           ("La souris choisie : liaison, batterie, identifiant.", "The selected mouse: connection, battery, identifier."),
           ("Le test en direct affiche ce que vos réglages déclenchent.", "The live test shows what your settings trigger.")]) +
      note(("Tant que vous ne réglez rien, mMOUSE laisse la souris telle quelle. Chaque changement s'applique et s'enregistre aussitôt.",
            "Until you set something, mMOUSE leaves the mouse as it is. Every change is applied and saved at once.")),
      S1)

S2 = ("Boutons", "Buttons")
d.opener("2", S2, ("Appui court, long, double ou maintenu sur chaque commande.",
                   "Short, long, double or held press on every control."), "opener.jpg", S2, right=True)
d.add(title(S2, ("La page Boutons", "The Buttons page")) +
      shot("buttons2", ("Le schéma, le tableau des affectations et, à droite, le réglage du bouton choisi.",
                        "The drawing, the assignment table and, on the right, the settings of the selected button.")) +
      bullets([("<b>Détecter un bouton</b> : actionnez chaque bouton et molette, puis cliquez sur Terminer. La liste reprend ce que votre souris envoie vraiment.",
                "<b>Detect a button</b>: use every button and wheel, then click Finish. The list then matches what your mouse really sends."),
               ("Le dessin est reconnu pour les souris Logitech, Razer, SteelSeries et Corsair répertoriées. Sinon, choisissez une <b>forme</b>.",
                "Listed Logitech, Razer, SteelSeries and Corsair mice get their drawing automatically. Otherwise pick a <b>shape</b>."),
               ("Choisissez un bouton puis cliquez sur le dessin pour le placer. Vous pouvez aussi le renommer.",
                "Pick a button, then click on the drawing to place it. You can rename it too.")]),
      S2)
d.add(title(("Actions", "Actions"), ("Ce qu'un bouton peut faire", "What a button can do")) +
      table((["Famille", "Actions"], ["Group", "Actions"]),
          [(["Pages", "Page précédente, page suivante"], ["Pages", "Previous page, next page"]),
           (["Bureaux", "Mission Control, App Exposé, bureau précédent ou suivant, afficher le bureau, Launchpad ou Apps"], ["Desktops", "Mission Control, App Exposé, previous or next desktop, show desktop, Launchpad or Apps"]),
           (["Média", "Lecture et pause, pistes, volume, silence, luminosité"], ["Media", "Play and pause, tracks, volume, mute, brightness"]),
           (["Souris", "Clic gauche, clic droit, clic molette"], ["Mouse", "Left, right or middle click"]),
           (["Clavier", "Un raccourci que vous saisissez"], ["Keyboard", "A shortcut you record"]),
           (["Script", "Un fichier script ou un Raccourci macOS"], ["Script", "A script file or a macOS Shortcut"]),
           (["Aucune", "Comme d'origine, ou Ne rien faire"], ["None", "Default behaviour, or Do nothing"])]) +
      h3(("Déclencheurs", "Triggers")) +
      bullets([("<b>Court</b>, <b>Long</b> (environ une demi-seconde) et <b>Double</b>. <b>Maintenu</b> garde la touche ou le clic enfoncé avec le bouton et remplace les autres déclencheurs.",
                "<b>Short</b>, <b>Long</b> (about half a second) and <b>Double</b>. <b>Held</b> keeps the key or click down as long as the button, and replaces the other triggers."),
               ("Sous « Avec les touches », cochez <kbd>⌃</kbd> <kbd>⌥</kbd> <kbd>⇧</kbd> <kbd>⌘</kbd> pour un réglage propre à cette combinaison.",
                "Under “With the keys”, tick <kbd>⌃</kbd> <kbd>⌥</kbd> <kbd>⇧</kbd> <kbd>⌘</kbd> to set something for that combination."),
               ("La molette latérale et les commandes lues directement sur la souris n'ont que l'appui court. Le clic gauche n'est jamais réaffecté.",
                "The side wheel and commands read straight from the mouse only have the short press. The left button is never remapped.")]) +
      note(("Un bouton absent de la liste est géré à l'intérieur de la souris (résolution, changement d'appareil) : il n'envoie rien au Mac.",
            "A button missing from the list is handled inside the mouse (resolution, device switch): it sends nothing to the Mac.")),
      S2)

S3 = ("Défilement", "Scrolling")
d.opener("3", S3, ("La distance par cran, le sens, les touches de modification et le défilement fluide.",
                   "Distance per notch, direction, modifier keys and smooth scrolling."), "opener.jpg", S3)
d.add(title(S3, ("Régler la molette", "Setting up the wheel")) +
      shot("smooth", ("Axes vertical et horizontal à gauche, défilement fluide à droite.", "Vertical and horizontal axes on the left, smooth scrolling on the right.")) +
      table((["Mode", "Effet"], ["Mode", "Effect"]),
          [(["Système", "macOS décide. À l'horizontale, une sensibilité de ×1 à ×10 multiplie chaque cran."], ["System", "macOS decides. On the horizontal axis, a ×1 to ×10 sensitivity multiplies each notch."]),
           (["Lignes", "De 1 à 10 lignes par cran."], ["Lines", "1 to 10 lines per notch."]),
           (["Pixels", "De 5 à 200 pixels par cran."], ["Pixels", "5 to 200 pixels per notch."]),
           (["Fluide", "La page glisse au lieu de sauter."], ["Smooth", "The page glides instead of jumping."])]),
      S3)
d.add(title(("Mouvement", "Motion"), ("Fluide et touches", "Smoothness and keys")) +
      bullets([("Deux styles : <b>Par cran</b> (la page glisse puis ralentit après chaque cran) et <b>Continu</b> (elle suit la vitesse de la molette sans à-coup, puis s'arrête en douceur).",
                "Two styles: <b>Per notch</b> (the page glides and slows down after each notch) and <b>Continuous</b> (it follows the speed of the wheel without jerks, then eases to a stop)."),
               ("Trois préréglages, Doux, Naturel et Vif, et quatre curseurs : Réponse, Vitesse, Accélération, Inertie. Toucher un curseur passe en « Personnalisé ».",
                "Three presets, Soft, Natural and Quick, and four sliders: Response, Speed, Acceleration, Inertia. Moving a slider switches to “Custom”."),
               ("<b>Bloquer le rebond en fin de page</b> est coché d'origine.",
                "<b>Stop bouncing at page end</b> is ticked by default."),
               ("Les pavés tactiles ne sont pas touchés.", "Trackpads are left alone.")]) +
      h3(("Molette avec ⇧ ⌘ ⌥ ⌃", "Wheel with ⇧ ⌘ ⌥ ⌃")) +
      table((["Choix", "Effet"], ["Choice", "Effect"]),
          [(["Comme macOS", "Aucun changement"], ["As macOS", "No change"]),
           (["Défiler à l'horizontale", "La molette déplace la page de côté"], ["Scroll horizontally", "The wheel moves the page sideways"]),
           (["Zoomer", "Agrandit ou réduit avec ⌘ + et ⌘ −"], ["Zoom", "Zooms in and out with ⌘ + and ⌘ −"]),
           (["Défilement précis", "Pas quatre fois plus petits"], ["Precise scrolling", "Steps four times smaller"]),
           (["Défilement rapide", "Pas trois fois plus grands"], ["Fast scrolling", "Steps three times larger"])]),
      S3)

S4 = ("Pointeur et gestes", "Pointer and gestures")
d.opener("4", S4, ("Vitesse et accélération, puis les gestes avec un bouton maintenu.",
                   "Speed and acceleration, then gestures with a button held down."), "opener.jpg", S4, right=True)
d.add(title(("Pointeur", "Pointer"), ("Vitesse et confort", "Speed and comfort")) +
      shot("pointer", ("La courbe compare votre réglage (plein) à celui de macOS (pointillés).", "The curve compares your setting (solid) with macOS (dashed).")) +
      bullets([("Désactivez l'accélération, réglez la vitesse (0 à 3) et la sensibilité (400 à 3 200). « Revenir aux valeurs de macOS » annule le tout.",
                "Turn acceleration off, set the speed (0 to 3) and the sensitivity (400 to 3,200). “Return to macOS values” undoes it all."),
               ("<b>Pointeur en défilement</b> : maintenez le bouton choisi et déplacez la souris pour faire défiler.",
                "<b>Pointer as scroll</b>: hold the chosen button and move the mouse to scroll."),
               ("La fenêtre survolée peut prendre le focus. Les doubles clics parasites s'ignorent sous un délai de 10 à 100 ms.",
                "The hovered window can take focus. Accidental double clicks are ignored under a 10 to 100 ms delay.")]),
      S4)
d.add(title(("Gestes", "Gestures"), ("Trois sortes de gestes", "Three kinds of gestures")) +
      shot("gestures", ("La page Gestes.", "The Gestures page.")) +
      bullets([("<b>Maintenir et glisser</b> : une action par direction, avec une distance de déclenchement de 20 à 200 px.",
                "<b>Hold and drag</b>: one action per direction, with a trigger distance of 20 to 200 px."),
               ("<b>Boutons ensemble</b> : deux boutons pressés en même temps lancent une action.",
                "<b>Button combos</b>: two buttons pressed together run an action."),
               ("<b>Bouton maintenu et molette</b> : volume, onglets, zoom, bureaux, défilement horizontal ou luminosité.",
                "<b>Held button and wheel</b>: volume, tabs, zoom, desktops, horizontal scrolling or brightness.")]),
      S4)

S5 = ("Profils par application", "Per-app profiles")
d.opener("5", S5, ("Une appli peut remplacer une partie des réglages, et seulement cette partie.",
                   "An app can replace some of the settings, and only those."), "opener.jpg", S5)
d.add(title(S5, ("Créer un profil", "Creating a profile")) +
      shot("app", ("Un profil : quand il s'applique, puis ses règles.", "A profile: when it applies, then its rules.")) +
      bullets([("« Ajouter une appli » propose les applis ouvertes, ou n'importe quelle application du Mac.",
                "“Add an app” lists the running apps, or lets you choose any application."),
               ("Le profil peut se limiter à une souris ou à un écran.", "A profile can be limited to one mouse or one screen."),
               ("Les règles couvrent les deux axes de défilement, les touches ⇧ ⌘ ⌥ ⌃, le pointeur et les appuis court, long et double. Les gestes restent communs.",
                "Rules cover both scrolling axes, the ⇧ ⌘ ⌥ ⌃ keys, the pointer and the short, long and double presses. Gestures stay shared."),
               ("Priorité : écran, puis appli, puis souris, puis général. Un profil peut être désactivé sans être supprimé.",
                "Priority: screen, then app, then mouse, then general. A profile can be disabled without deleting it.")]),
      S5)

S6 = ("Souris Logitech", "Logitech mice")
d.opener("6", S6, ("Réglages écrits dans la souris, et blocage réversible de Logi Options+.",
                   "Settings written to the mouse, and a reversible block of Logi Options+."), "opener.jpg", S6, right=True)
d.add(title(S6, ("Dans la souris", "Inside the mouse")) +
      shot("logitech", ("L'onglet Logitech, ici avec des valeurs d'exemple.", "The Logitech tab, shown here with sample values.")) +
      bullets([("L'onglet apparaît pour une souris Logitech. Elle doit être en Bluetooth ou par câble, avec la <b>Surveillance de la saisie</b> autorisée. Derrière un récepteur, ce n'est pas encore pris en charge.",
                "The tab appears for a Logitech mouse. It must be connected over Bluetooth or cable, with <b>Input Monitoring</b> allowed. Mice behind a receiver are not supported yet."),
               ("Selon le modèle : résolution du capteur, molette haute résolution ou inversée, boutons confiés à mMOUSE, batterie avec alerte sous 15 %.",
                "Depending on the model: sensor resolution, high-resolution or reversed wheel, buttons handed to mMOUSE, battery with an alert below 15%."),
               ("Rien n'est écrit tant que vous n'avez pas choisi une valeur.", "Nothing is written until you choose a value.")]),
      S6)
d.add(title(("Logi Options+", "Logi Options+"), ("Éviter les doublons", "Avoiding double actions")) +
      shot("dialog", ("mMOUSE demande confirmation avant de bloquer.", "mMOUSE asks before blocking.")) +
      bullets([("Le blocage arrête l'agent de Logitech et l'empêche de redémarrer. Rien n'est désinstallé et aucun mot de passe n'est demandé.",
                "Blocking stops the Logitech agent and keeps it from restarting. Nothing is uninstalled and no password is asked."),
               ("Il vaut pour tout Logi Options+ : les claviers et les autres appareils perdent leurs réglages Logitech.",
                "It applies to all of Logi Options+: keyboards and other devices lose their Logitech settings."),
               ("Dans les réglages : à la main, quand une souris Logitech est connectée, ou tant que mMOUSE tourne.",
                "In the settings: by hand, when a Logitech mouse is connected, or while mMOUSE is running."),
               ("« Rétablir » ou « Quitter mMOUSE » relance ce que mMOUSE avait bloqué.",
                "“Restore” or “Quit mMOUSE” restarts what mMOUSE had blocked.")]),
      S6)

S7 = ("Réglages et service", "Settings and service")
d.opener("7", S7, ("Démarrage, icône, autorisations, mises à jour, import et apparence.",
                   "Startup, icon, permissions, updates, import and appearance."), "opener.jpg", S7)
d.add(title(S7, ("La page Réglages", "The Settings page")) +
      shot("settings", ("Tous les réglages de l'application.", "All the app settings.")) +
      table((["Carte", "Contenu"], ["Card", "Contents"]),
          [(["Service", "Démarrage à l'ouverture de session, relance après un arrêt imprévu, démarrage sans fenêtre"], ["Service", "Start at login, restart after an unexpected stop, start without a window"]),
           (["Icône et présence", "Barre de menus, Dock, les deux ou aucun ; batterie à côté de l'icône"], ["Icon and presence", "Menu bar, Dock, both or neither; battery next to the icon"]),
           (["Autorisations", "Contrôle du Mac, et Surveillance de la saisie pour les commandes que macOS ignore"], ["Permissions", "Control of the Mac, and Input Monitoring for commands macOS ignores"]),
           (["Mises à jour", "Installation automatique ou recherche à la demande"], ["Updates", "Automatic installation or check on demand"])]),
      S7)
d.add(title(("Conserver et adapter", "Keep and adapt"), ("Import, apparence, secours", "Import, appearance, rescue")) +
      bullets([("<b>Exporter</b> et <b>Importer</b> vos réglages dans un fichier. mMOUSE signale un fichier qui lance des scripts avant de l'appliquer.",
                "<b>Export</b> and <b>Import</b> your settings as a file. mMOUSE warns you before applying a file that runs scripts."),
               ("<b>Importer depuis LinearMouse</b> reprend ce qui a un équivalent et liste le reste. Les commandes shell ne sont jamais reprises.",
                "<b>Import from LinearMouse</b> brings over what has an equivalent and lists the rest. Shell commands are never imported."),
               ("Thème sombre, clair sable ou automatique. Français, anglais, espagnol ou italien. Police très lisible en option.",
                "Dark, sand light or automatic theme. French, English, Spanish or Italian. Optional highly legible font."),
               ("Taille de l'interface de 90 à 150 % : <kbd>⌥ +</kbd>, <kbd>⌥ −</kbd>, <kbd>⌥ 0</kbd> (<kbd>⌘</kbd> fonctionne aussi), dans la limite de l'écran.",
                "Interface size from 90 to 150%: <kbd>⌥ +</kbd>, <kbd>⌥ −</kbd>, <kbd>⌥ 0</kbd> (<kbd>⌘</kbd> works too), as far as the screen allows.")]) +
      h3(("En cas de souci", "If something goes wrong")) +
      table((["Situation", "À faire"], ["Situation", "What to do"]),
          [(["La souris réagit mal", "<kbd>⌃ ⌥ ⌘ M</kbd> suspend tous les réglages."], ["The mouse misbehaves", "<kbd>⌃ ⌥ ⌘ M</kbd> pauses every setting."]),
           (["Aucun réglage n'agit", "Vérifiez le contrôle du Mac et que le service n'est pas suspendu."], ["Nothing takes effect", "Check control of the Mac and that the service is not paused."]),
           (["Actions en double", "Bloquez Logi Options+."], ["Actions happen twice", "Block Logi Options+."]),
           (["La souris Logitech ne répond pas", "Branchez-la en Bluetooth ou par câble et autorisez la Surveillance de la saisie."], ["The Logitech mouse does not answer", "Use Bluetooth or a cable and allow Input Monitoring."]),
           (["Plus de fenêtre ni d'icône", "Ouvrez de nouveau mMOUSE."], ["No window and no icon", "Open mMOUSE again."])]) +
      note(("Vos réglages restent sur le Mac, dans <code>~/Library/Application Support/mMOUSE/config.json</code>.",
            "Your settings stay on your Mac, in <code>~/Library/Application Support/mMOUSE/config.json</code>.")),
      S7)
