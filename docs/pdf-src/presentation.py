"""mMOUSE, document « Présentation » (FR | EN)."""
from socle_pdf import *

d = Doc("presentation", ("Présentation", "Overview"), "cover-presentation.jpg")
d.cover(("Régler ses souris sur Mac : boutons, défilement et pointeur, souris par souris et appli par appli.",
         "Set up your mice on the Mac: buttons, scrolling and pointer, mouse by mouse and app by app."))
d.toc()

P1 = ("Pourquoi mMOUSE", "Why mMOUSE")
d.opener("1", P1, ("macOS propose peu de réglages pour une souris à plusieurs boutons. mMOUSE les ajoute depuis la barre de menus.",
                   "macOS offers few settings for a mouse with extra buttons. mMOUSE adds them from the menu bar."), "opener.jpg", P1)
d.add(title(("Présentation", "Overview"), ("Ce que fait mMOUSE", "What mMOUSE does")) +
      cards([("Boutons", "Une action pour l'appui court, long, double ou maintenu, avec ou sans ⇧ ⌘ ⌥ ⌃. Les gestes ajoutent le glissé, les paires de boutons et la molette.",
              "Buttons", "An action for the short, long, double or held press, with or without ⇧ ⌘ ⌥ ⌃. Gestures add dragging, button pairs and the wheel."),
             ("Défilement", "Lignes, pixels ou mouvement fluide, sens inversé axe par axe. Les pavés tactiles ne changent pas.",
              "Scrolling", "Lines, pixels or smooth motion, reversed axis by axis. Trackpads stay as they are."),
             ("Profils", "Chaque souris garde ses réglages. Une appli ne remplace que ce que vous y changez, au besoin pour une souris ou un écran.",
              "Profiles", "Each mouse keeps its own settings. An app replaces only what you change in it, for one mouse or screen if needed."),
             ("Logitech", "Résolution, molette, boutons et batterie en Bluetooth ou par câble. Logi Options+ peut être bloqué, puis rétabli.",
              "Logitech", "Resolution, wheel, buttons and battery over Bluetooth or cable. Logi Options+ can be blocked and restored.")]) +
      shot("overview", ("La vue d'ensemble, avec des souris fictives.", "The overview, with made-up mice."), width="72%"),
      P1)

P2 = ("Comment ça marche", "How it works")
d.opener("2", P2, ("Autoriser, détecter, affecter. La fenêtre peut ensuite rester fermée.",
                   "Allow, detect, assign. After that the window can stay closed."), "opener.jpg", P2, right=True)
d.add(title(P2, ("En quatre étapes", "In four steps")) +
      steps([("<b>Autoriser.</b> Le contrôle du Mac permet à mMOUSE de lire les clics et la molette, puis de les remplacer.",
              "<b>Allow.</b> Control of the Mac lets mMOUSE read clicks and the wheel, then replace them."),
             ("<b>Détecter.</b> Actionnez chaque commande : mMOUSE retient ce que votre souris envoie et la montre sur un schéma.",
              "<b>Detect.</b> Use each control: mMOUSE records what your mouse sends and shows it on a drawing."),
             ("<b>Affecter.</b> Choisissez une action par bouton, réglez la molette et le pointeur, essayez dans le test en direct.",
              "<b>Assign.</b> Pick an action for each button, set up the wheel and pointer, try them in the live test."),
             ("<b>Oublier.</b> mMOUSE démarre avec la session et reste dans la barre de menus. <kbd>⌃ ⌥ ⌘ M</kbd> suspend tout.",
              "<b>Forget about it.</b> mMOUSE starts at login and stays in the menu bar. <kbd>⌃ ⌥ ⌘ M</kbd> pauses everything.")]) +
      shot("buttons2", ("Les affectations et le réglage d'un bouton.", "Assignments and the settings of one button.")),
      P2)

P3 = ("En bref", "At a glance")
d.opener("3", P3, ("La fiche technique et les limites connues.", "Technical facts and known limits."), "opener.jpg", P3)
d.add(title(P3, ("Fiche technique", "Facts and limits")) +
      table((["Sujet", "Détail"], ["Topic", "Detail"]),
          [(["Version", "1.4.3, licence MIT"], ["Version", "1.4.3, MIT license"]),
           (["Système", "macOS 14 ou plus, Apple Silicon et Intel"], ["System", "macOS 14 or later, Apple Silicon and Intel"]),
           (["Langues", "Français, anglais, espagnol, italien"], ["Languages", "French, English, Spanish, Italian"]),
           (["Autorisations", "Contrôle du Mac ; Surveillance de la saisie pour certaines commandes et Logitech"], ["Permissions", "Control of the Mac; Input Monitoring for some commands and Logitech"]),
           (["Données", "Réglages dans un fichier sur le Mac, lisible par vous seul"], ["Data", "Settings in a file on your Mac, readable by you only"])]) +
      h3(("Limites", "Limits")) +
      bullets([("Les souris derrière un récepteur Logitech Unifying ou Bolt n'ont pas encore les réglages matériels, et leur dessin se choisit à la main.",
                "Mice behind a Logitech Unifying or Bolt receiver have no hardware settings yet, and you pick their drawing yourself."),
               ("Les réglages matériels Logitech sont testés avec une souris simulée.", "Logitech hardware settings are tested against a simulated mouse."),
               ("Le réglage du pointeur et Mission Control reposent sur des interfaces privées de macOS, qu'une mise à jour du système peut casser.",
                "Pointer settings and Mission Control rely on private macOS interfaces that a system update could break."),
               ("mMOUSE agit une fois la session ouverte, pas sur l'écran de connexion.", "mMOUSE works once you are logged in, not on the login screen.")]),
      P3)

P4 = ("Licence et soutien", "License and support")
d.chapter("4", P4)
d.add(title(P4, ("Libre et gratuit", "Free and open source")) +
      identity("mMOUSE fait partie du DESKTOP MAC TOOLKIT.", "mMOUSE is part of the DESKTOP MAC TOOLKIT.") +
      text(["mMOUSE est publié sous <b>licence MIT</b>, en l'état et sans garantie. Le code source est sur <b>github.com/starbudweiser/mMOUSE</b>.",
            "Il s'inspire de LinearMouse, sans code commun ni lien avec ses auteurs."],
           ["mMOUSE is released under the <b>MIT license</b>, as is and without warranty. The source code is at <b>github.com/starbudweiser/mMOUSE</b>.",
            "It is inspired by LinearMouse, with no shared code and no affiliation with its authors."], tags=True) +
      note(("<b>♥ Soutenir le projet</b> : c'est facultatif et sans contrepartie, sur github.com/sponsors/starbudweiser.",
            "<b>♥ Support the project</b>: optional, with nothing in return, at github.com/sponsors/starbudweiser.")),
      P4)
