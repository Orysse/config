# Refonte de l'UX du laptop (niri, Plex, interruptions)

*   **Auteur :** Abel Chartier
*   **Statut :** Proposed, en attente de validation par l'auteur (relu avec EGM, étapes 5 à 9, le 2026-11-25)
*   **Date :** 2026-11-25 (révisé après relecture le même jour)
*   **Source :** `/home/abel/Documents/Perso/InfraVC/concepts_brief.md`. Ce document se suffit à lui-même : le brief n'est utile que pour l'historique des débats.
*   **Config concernée :** `/home/abel/config`, le flake NixOS du laptop `thinkpad`. Tous les chemins sont relatifs à ce dossier, sauf mention contraire.

--------------------------------------------------------------------------------

## Vue d'ensemble

Le laptop est le seul poste de l'auteur. Il sert surtout au travail (terminal et navigateur), parfois à la navigation. Aujourd'hui, il tourne sous River « classic » : un compositeur en tuiles piloté par `riverctl`, avec rivercarro pour la mise en page. Chaque fenêtre porte un ou plusieurs « tags », l'équivalent des bureaux virtuels.

L'usage tient en une règle : un tag par tâche. Le terminal est sur le tag 1, le navigateur sur le tag 2, et chaque nouvelle tâche prend le premier tag libre.

Ce document remplace le compositeur, le terminal, le shell interactif, les polices et le thème. Il ajoute ce qui manque : notifications, protection contre les gels, historique du presse-papiers et contrôle de la musique. Tout passe par des applications existantes configurées dans le flake. Seuls les menus fuzzel sont des scripts, courts.

Trois mécanismes de la config conditionnent le plan :

* **L'impermanence.** La racine est effacée à chaque démarrage. Seuls les chemins listés dans `modules/system/impermanence/default.nix` survivent. `~/.config` survit en entier, mais `~/.cache` et la plupart de `~/.local/share` sont perdus.
* **import-tree.** Il charge automatiquement chaque fichier `.nix` suivi par git sous `modules/`, sauf ceux dont le chemin contient un `_`. Un nouveau fichier doit donc être ajouté à git, au moins avec `git add -N`. Un nouveau module NixOS doit aussi être ajouté à la liste de `modules/system/desktop/default.nix`, sinon il n'est pas importé.
* **`inputs.wrappers` (nix-wrapper-modules).** Il fournit des fonctions `wrappers.<outil>.wrap` qui construisent un paquet avec sa configuration intégrée (fuzzel, kitty, zsh, tmux le font déjà). Pour lire les sources épinglées : `nix flake archive --json | jq -r .inputs.wrappers.path`, puis `wrapperModules/<lettre>/<outil>/module.nix`. Les modules niri, mako, ghostty, atuin, fish et helix y existaient le 2026-11-25. Les noms exacts de leurs options se confirment au premier build de chaque étape.

La migration se fait en générations NixOS successives (G0 à G11d), une par changement. River reste sélectionnable à la connexion jusqu'à son retrait, qui n'arrive qu'après une semaine sous niri sans retour en arrière.

## Le problème

1. **Les fenêtres d'appoint encombrent les tâches.** Un `ssh -L`, un serveur local ou un `watch` ouvrent un terminal dans le tag courant. River découpe l'écran, donc la fenêtre qu'on lit rétrécit. L'auteur déplace alors ces fenêtres à la main vers des tags du fond et doit retenir lesquels sont occupés. River ne sait pas nommer un tag.
2. **Le poste ne prévient de rien.** Sans démon de notifications, `notify-send` n'aboutit nulle part. Une commande longue se termine sans qu'on le sache. Une saturation mémoire gèle toute la machine, barre comprise, sans indiquer la cause.
3. **La barre montre du bruit et cache l'essentiel.**
   * Le débit réseau change toutes les 2 secondes.
   * À cause de l'ordre des règles CSS (`modules/features/waybar/style.css:49-59`), le tag courant et les tags urgents ressemblent aux autres.
   * La barre n'existe que sur l'écran interne.
4. **L'habillage n'a pas de logique d'ensemble.**
   * IosevkaTerm est trop étroite pour l'auteur.
   * Les couleurs sont écrites en dur dans 9 fichiers.
   * Aucune règle ne fixe le sens d'une couleur ou d'un glyphe.
   * Le mur de pochettes (music-wall, une petite application GTK maison) a un bug de rendu, et son UX ne plaît pas.

Une raison de fond s'y ajoute : River classic est remplacé par River 0.4, dont le modèle est différent. Améliorer la config River actuelle, c'est investir dans une branche sans avenir.

Les outils du quotidien (terminal, shell) changent aussi. L'auteur a passé ses applications en revue et choisi de les remplacer là où un outil existant fait mieux : Ghostty plutôt que kitty, fish plutôt que zsh en interactif, atuin pour l'historique. Ces changements entrent dans le même plan, parce qu'ils touchent les mêmes fichiers (polices, couleurs, environnement) que le reste.

**Solution proposée :**

* **niri**, un compositeur à défilement, remplace River. Une nouvelle fenêtre s'ajoute en colonne à droite, sans rétrécir les autres : les fenêtres d'appoint restent dans leur tâche, hors de l'écran. niri garde toujours un espace vide après le dernier, si bien que le « premier tag libre » devient automatique.
* **mako, earlyoom et Ghostty** couvrent les interruptions.
* **La barre est réduite** à ce que l'auteur regarde.
* **L'identité visuelle a des règles** : IBM Plex, Everforest sombre, un sens par couleur.
* **fuzzel devient la porte d'entrée** pour les applis, les projets, le presse-papiers et les albums.
* **music-wall disparaît**, remplacé par les touches média et un menu d'albums, en attendant un chantier musique séparé.

## Objectifs

Chaque objectif se vérifie sur la machine. L'étape concernée est entre parenthèses.

* **Plus aucune fenêtre déplacée à la main pour la cacher.** Un `ssh -L` ouvert dans une tâche y reste sans réduire la fenêtre lue (G2).
* **Chaque interruption a un canal.**
  * `notify-send` affiche une notification.
  * Une commande de plus de 10 s qui se termine dans un terminal non regardé envoie une notification, sauf dans tmux (voir Risques).
  * Une saturation mémoire tue un processus au lieu de geler la machine, et l'auteur en est prévenu (G0, G1, G4).
* **La barre montre l'état sans rien qui bouge en continu.**
  * Plus de débit réseau.
  * L'espace courant et les espaces urgents se distinguent.
  * La barre apparaît sur tous les écrans (G2, G9).
* **Un seul vocabulaire visuel.**
  * Plex et Everforest sombre dans waybar, fuzzel, mako, Ghostty, swaylock, tuigreet, starship et tmux.
  * Aucun carré vide à la place d'un glyphe.
  * Toutes les couleurs viennent d'un seul fichier (G8).
* **Un retour arrière à chaque étape.**
  * River reste sélectionnable jusqu'à G11a.
  * Le shell de login reste zsh jusqu'à G11d.
  * kitty reste installé jusqu'à G11b.
* **Pas plus de raccourcis qu'aujourd'hui.** River en a 74 (61 en mode normal, 2 à la souris, 6 en mode resize, 5 écran verrouillé). niri en aura 63, plus 2 gestes souris intégrés.
* **La musique se contrôle sans fenêtre.**
  * Les touches média fonctionnent, même écran verrouillé.
  * La barre affiche le morceau en cours (G3).

## Non-objectifs

* **Pas d'application graphique maison.** Rien ne remplace music-wall à part un menu fuzzel.
* **Pas de refonte de la musique.** Le menu d'albums et les touches sont un état intermédiaire. La place de la musique dans le poste et le sort de `wall.int.abe.lc` relèvent d'un chantier ultérieur.
* **Pas de thème clair**, pas de darkman. wlsunset gère le soir.
* **Pas de remplacement de tmux.** shpool ou sesh pourront être étudiés après le retrait de River.
* **Pas d'essai de Helix pendant la migration.** Il commence après G11d (voir « Après G11 »).
* **Pas de terminal rapide Ghostty**, ni de fish comme shell de login.
* **Pas de centre de notifications**, ni de panneau ou de menu cliquable dans la barre.
* **Pas de migration vers River 0.4.**
* **Aucun changement dans les dépôts du homelab.**

## Parcours utilisateur clés

### Parcours 1 : ouvrir une tâche avec une redirection SSH

* **Contexte :** session niri. L'espace 1 contient le terminal, l'espace 2 Firefox.
* **Action :** Super+P, choix de `homelab-cluster`. Le menu va sur l'espace vide du bas, le nomme `homelab-cluster` et y ouvre un terminal dans le dossier. L'auteur ouvre une deuxième colonne, lance `ssh -N -L …`, puis revient sur la première avec Super+H.
* **Résultat :** la colonne SSH est hors de l'écran, à droite, dans le même espace. La fenêtre de travail garde toute sa largeur, et la barre affiche `3 homelab-cluster`.

### Parcours 2 : une commande longue finit pendant qu'on lit la doc

* **Contexte :** `nixos-rebuild build` tourne dans Ghostty, hors tmux, sur l'espace 1. L'auteur est sur Firefox, espace 2.
* **Action :** la commande se termine.
* **Résultat :**
  * Une notification mako apparaît en bas à droite, avec la commande et sa durée. Elle disparaît au bout de 5 s.
  * Super+N la ferme. Super+Maj+N rappelle la dernière notification fermée.

### Parcours 3 : un ami met de la musique

* **Contexte :** Feishin est ouvert dans un espace que l'auteur a nommé `musique`. L'ami ne connaît pas niri.
* **Action :** Super+O ouvre la vue d'ensemble, et l'ami clique sur Feishin au trackpad.
* **Résultat :** la barre affiche `artiste — titre`, et les touches média pilotent la lecture.

### Parcours 4 : niri ne convient pas un matin

* **Contexte :** entre G2 et G11a.
* **Action :** se déconnecter, F3 dans tuigreet, choisir River.
* **Résultat :** River démarre avec les mêmes démons, puisque ce sont des services utilisateur partagés (G1), les mêmes notifications et le même presse-papiers. Les touches de River n'ont pas changé. Aucune reconstruction n'est nécessaire.

## Plan technique

### 3.1 Faits vérifiés pendant le draft et la relecture

* **Versions.** Toutes les versions visées sont dans le nixpkgs épinglé (vérifié le 2026-11-25 avec `nix eval .#nixosConfigurations.thinkpad.pkgs.<paquet>.version`). niri est en 26.04, Ghostty en 1.4.0, fish en 4.9.3, swaylock-effects en 1.7.0.0.
* **Module niri de `inputs.wrappers`.** Il exécute `niri validate` sur la config à la construction. Il corrige aussi `niri.service` pour pointer vers le binaire enveloppé, et expose `providedSessions`.
* **Ce que `programs.niri` (NixOS) active seul :**
  * la session ;
  * le portail GNOME et sa config `xdg.portal.config.niri` ;
  * gnome-keyring, en `mkDefault`.

  Or `services.gnome.gcr-ssh-agent.enable` prend par défaut la valeur de gnome-keyring. **L'agent ssh de GNOME démarrerait donc à côté de gpg-agent** et pourrait prendre `SSH_AUTH_SOCK`, ce qui casserait ssh avec la YubiKey. Il est désactivé explicitement.
* **Espaces nommés.**
  * Ceux qui sont déclarés dans la config apparaissent en haut au démarrage (`docs/wiki/Configuration:-Named-Workspaces.md:34` dans les sources de niri). Aucun n'est donc déclaré.
  * Un espace peut être nommé à la volée avec `set-workspace-name`.
* **Fenêtres récentes.** niri a un sélecteur intégré (`recent-windows`, depuis la 25.11). Il remplace un menu « fenêtres ».
* **Session River.** River démarre déjà `river-session.target`, lié à `graphical-session.target` (`modules/features/river/default.nix:31-37`). Des services utilisateur rattachés à `graphical-session.target` démarrent donc aussi sous River.
* **Agent ssh.** `programs.gnupg.agent.enableSSHSupport` est déjà actif (`modules/system/gpg/default.nix`). La ligne `SSH_AUTH_SOCK` de zsh est probablement redondante, mais c'est à vérifier en G7.
* **tmux** n'est lancé automatiquement par aucun terminal : on le démarre à la main.

### 3.2 La session

```text
greetd ─ tuigreet --sessions <wayland-sessions> --remember-session
            │                                   │
       niri-session                         river (wrapper)
            │                                   │ init : riverctl uniquement
       niri.service ──BindsTo──┐       river-session.target
                               ▼                │
                    graphical-session.target ◄──┘
                               │  wantedBy / partOf
   waybar · mako · cliphist · kanshi · swayidle · wob · swaybg · wlsunset · polkit · wl-clip-persist

  système : earlyoom ; portail gnome (niri, par programs.niri), wlr (River)
  touches niri ─► fuzzel ─► menus : projets, nommer, presse-papiers, albums
              ─► playerctl ─MPRIS─► Feishin
  menu albums ─HTTPS─► wall.int.abe.lc/wall/albums.json ; ─ws://127.0.0.1:4333─► Feishin
```

**Règle.** Chaque démon devient un service utilisateur. Le service est déclaré dans le module de son outil quand ce module existe (waybar, kanshi, wob, mako, cliphist). Les autres sont regroupés dans un module `session`.

La seule exception est xwayland-satellite : niri le lance lui-même quand il est dans le PATH.

Les services ont un PATH minimal. Chaque commande y est donc appelée par chemin absolu (`lib.getExe`), ou par `path = [ … ]` quand elle lance d'autres programmes, comme swayidle qui appelle swaylock et wlopm. Les journaux vont dans journald : `journalctl --user -u <service>`.

### 3.3 niri

* **Activation.** `programs.niri.enable` avec le niri enveloppé, et `services.gnome.gcr-ssh-agent.enable = false` (voir 3.1). `xwayland-satellite` est ajouté à `systemPackages`.
* **Config.** `modules/features/niri/config.kdl` est lisible tel quel. Les couleurs de la palette y sont injectées à la construction, puis la config est validée.
* **Entrées.** Clavier `us`, variante `intl`, option `ctrl:nocaps`. Trackpad : défilement naturel, tap, drag-lock. Ce sont les réglages actuels de `river/init:81-85`.
* **Écrans.** Aucun bloc `output` : kanshi reste seul à régler les écrans.
* **Mise en page.**
  * Pas de bordure. Liseré de focus de 2 px, vert sur la fenêtre active, gris sur les autres.
  * Écart de 4 px entre les fenêtres, nécessaire pour voir le liseré.
  * Largeurs proposées : 1/3, 1/2, 2/3. Largeur par défaut : 1/2.
* **Animations.** Celles de niri par défaut. On ne les règle que si un rebond se voit.
* **Fenêtres récentes.** Seulement Super+Tab et Super+Maj+Tab.
* **Captures d'écran.** Actions intégrées. Les fichiers vont dans `~/Pictures/Screenshots/`, dossier déjà persisté.
* **Règle de fenêtre.** « Save Image As » est flottante.

### 3.4 Raccourcis

Ce tableau ne concerne que niri. Sous River, aucune touche ne change, sauf le retrait de lignes mortes (voir Risques) : River reste un repli stable.

| Groupe | Touche | Action | Par rapport à River |
| --- | --- | --- | --- |
| Système | Super+Return | terminal (kitty, puis Ghostty en G5) | même |
| | Super+D | fuzzel : applis | même |
| | Super+Q | fermer la fenêtre | même |
| | Super+Maj+E | quitter (avec confirmation) | même |
| | Super+X | verrouiller | même |
| | Super+S / Impr | capture interactive / capture de l'écran | même |
| | Super+N / Super+Maj+N | fermer la notification / rappeler la dernière fermée | nouvelles |
| | Super+O | vue d'ensemble | nouvelle |
| | Super+Tab / Super+Maj+Tab | fenêtres récentes | nouvelles |
| Menus | Super+P | projets | nouvelle |
| | Super+Maj+P | nommer l'espace courant | nouvelle |
| | Super+V | presse-papiers | **change** (était : flottant) |
| | Super+M | albums | **change** (était : monocle) |
| Navigation | Super+H / L | colonne à gauche / à droite | **change** (était : largeur de la zone principale) |
| | Super+J / K | fenêtre au-dessous / au-dessus, sinon espace voisin | proche |
| | Super+Maj+H / L | déplacer la colonne | **change** (était : nombre de fenêtres principales) |
| | Super+Maj+J / K | déplacer la fenêtre, sinon vers l'espace voisin | proche |
| Mise en page | Super+R | largeur suivante | **change** (était : mode resize) |
| | Super+F / Super+Maj+F | colonne en pleine largeur / plein écran | proche |
| | Super+Virgule / Super+Point | ranger la fenêtre dans la colonne / l'en sortir | **change** (était : écran suivant) |
| | Super+Maj+V | flottant | déplacée |
| Espaces | Super+1…9 / Super+Maj+1…9 | aller à l'espace / y envoyer la colonne | même |
| Écrans | Super+Ctrl+H / L ; Super+Ctrl+Maj+H / L | écran voisin / y envoyer la colonne | déplacées (étaient : Super+[Maj+]Virgule/Point) |
| Musique | Super+[ / ] / \ ; XF86AudioPrev / Next / Play | précédent / suivant / lecture-pause | nouvelles, actives écran verrouillé |
| Volume, luminosité | 5 touches XF86 | wob | mêmes, actives écran verrouillé |

**Neuf touches changent de sens :** V, M, H, L, Maj+H, Maj+L, R, Virgule et Point. C'est le coût principal pour les doigts, assumé : garder les anciens sens imposerait sous niri des touches moins naturelles, pour toujours. La fiche du premier jour les liste en tête.

**Supprimées sous niri :**

* Super+Espace (zoom) et Super+W (bascule monocle) ;
* les quatre flèches, qui plaçaient la zone principale ;
* Super+A (music-wall) ;
* Super+Alt+HJKL et Super+Alt+Ctrl+HJKL, pour déplacer et aligner les fenêtres flottantes ;
* le mode resize.

**Nommer l'espace (Super+Maj+P).** fuzzel s'ouvre en simple champ :

```text
┌──────────────────────────────────────────┐
│ nom de l'espace › kube▏                  │
└──────────────────────────────────────────┘
```

* Entrée applique le nom. Un champ vide retire le nom. Échap annule.
* La barre affiche alors `▍1  2 web  3 kube  4`. Un espace sans nom n'affiche que son numéro, et l'espace courant porte le trait vert `▍`.

### 3.5 Menus fuzzel

Les menus sont au nombre de quatre (applis, projets, presse-papiers, albums), plus le champ de nommage. Trois menus envisagés sont abandonnés, parce que d'autres outils couvrent déjà leur usage :

* fenêtres : la vue d'ensemble et les fenêtres récentes ;
* hôtes SSH : la complétion de fish ;
* session : Super+X et Super+Maj+E.

Le menu applis est fuzzel lui-même. Les quatre autres sont des scripts `writeShellApplication`, qui passent shellcheck à la construction, regroupés dans un module `menus`. Ils n'existent que sous niri.

* **Projets :**
  ```text
  dir = zoxide query -l | fuzzel --dmenu --prompt 'projet › '   ; vide → sortir
  aller à l'espace vide du bas de l'écran courant
  le nommer basename(dir)
  y lancer : sh -c 'cd "$1" && exec "$TERMINAL"' _ dir
  ```
  `cd` fonctionne avec kitty comme avec Ghostty. Si un espace porte déjà ce nom, le comportement de `set-workspace-name` (refus ou déplacement du nom) n'est pas documenté. Il est vérifié en G2. Le script ne contient aucune règle pour ce cas.
* **Nommer :** `fuzzel --dmenu --lines 0`, puis `set-workspace-name`, ou `unset-workspace-name` si le champ est vide.
* **Presse-papiers :** `cliphist list | fuzzel --dmenu | cliphist decode | wl-copy`.
* **Albums :**
  ```text
  curl -fsS https://wall.int.abe.lc/wall/albums.json   ; échec → notification « wall.int injoignable »
  | jq → lignes « artiste — album · année <tab> id »  | fuzzel --dmenu (l'id reste masqué)
  echo '{"event":"play-album","id":"<id>"}' | websocat -1 ws://127.0.0.1:4333
  échec → notification « Feishin n'écoute pas sur 4333 »
  ```
  * `wall.int.abe.lc` est une page du cluster du homelab. Elle publie la liste des albums de la bibliothèque Navidrome, et n'est joignable que sur le réseau local ou par le VPN.
  * Le port 4333 est le contrôle distant de Feishin. Il faut l'activer dans les réglages de Feishin.
  * `play-album` n'est pas documenté par Feishin : il est vérifié en G3.

### 3.6 Barre (waybar)

* **Une seule config pour les deux sessions.** Elle contient `river/tags` et `niri/workspaces`, et chaque module devrait se désactiver seul hors de son compositeur (vérifié en G2). Sinon, le service choisit la config selon `$XDG_CURRENT_DESKTOP`.
* **Gauche : les espaces.** Le format est `{index} {name}`. Les classes CSS sont `.active`, `.focused`, `.urgent` et `.empty`, L'espace vide du bas porte `.empty`. Le CSS de GTK n'a pas `display: none` : on le rend invisible avec `min-width: 0; padding: 0; font-size: 0`. Le résultat est vérifié à l'écran en G2.
* **Droite, dans l'ordre :**
  * `mpris` : `artiste — titre`, en violet, 40 caractères maximum ;
  * le réseau, avec WireGuard réduit à un glyphe juste après ;
  * `cpu` et `memory`, invisibles sous 80 % (`states.warning = 80`, `format = ""`, `format-warning` avec `{usage}` pour le CPU et `{percentage}` pour la mémoire) ;
  * la batterie ;
  * l'horloge.
* **Supprimés :**
  * `network#speed` ;
  * les sélecteurs CSS morts ;
  * `output = "eDP-1"`, qui limitait la barre à l'écran interne.
* **Clics.** Ils sont désactivés sur `mpris` et `niri/workspaces` si le module le permet (vérifié en G2). Sinon, l'écart est noté dans le module.
* **Tailscale** n'est pas affiché. Le segment réseau ne voit que WireGuard. C'est accepté.

### 3.7 Interruptions

* **mako.**
  * En bas à droite, 8 px au-dessus de la barre de 36 px. Un commentaire rappelle que wob, centré en bas, a une marge de 88 px : les trois valeurs doivent rester cohérentes.
  * Durée d'affichage 5 s. Les notifications critiques restent affichées jusqu'à Super+N, avec une bordure rouge.
  * Titre en Plex Serif, corps en Plex Sans. Ni action ni icône, 3 notifications visibles au maximum.
* **Ghostty.** `notify-on-command-finish = unfocused`, `notify-on-command-finish-after = 10s`. La notification indique la commande et sa durée, pas son résultat.
* **earlyoom.**
  * Il est activé avec ses notifications, qui arrivent dans mako.
  * `--avoid '^(niri|river|waybar|gpg-agent|systemd)$'` évite qu'il tue la session ou l'agent de clés.
  * `--prefer` n'est pas réglé, donc il tue le plus gros processus, en pratique Firefox ou un build.

### 3.8 Identité visuelle

* **Polices.**
  * IBM Plex, limité aux familles sans, serif et mono par `ibm-plex.override { families = [ "sans" "serif" "mono" ]; }`, plus les symboles Nerd Font.
  * Plex Mono pour le travail (terminal, éditeur) avec Plex Mono Italic pour l'italique, Plex Sans pour le système (barre, menus, notifications), Plex Serif pour l'horloge du verrou et les titres de notification.
  * `fonts.fontconfig.defaultFonts` est réglé avec ces familles, et les symboles en repli.
* **Palette** : `modules/system/systemTheme/_palette.nix`, la seule source de couleurs. Le `_` du nom empêche import-tree de la charger comme module. Les valeurs sont celles d'Everforest dark medium, sans `#` :

  | Nom | Valeur | Nom | Valeur |
  | --- | --- | --- | --- |
  | bg0 | 2d353b | red | e67e80 |
  | bg1 | 343f44 | orange | e69875 |
  | bg2 | 3d484d | yellow | dbbc7f |
  | bg3 | 475258 | green | a7c080 |
  | fg | d3c6aa | aqua | 83c092 |
  | grey0 | 7a8478 | blue | 7fbbb3 |
  | grey | 859289 | purple | d699b6 |
  | grey2 | 9da9a0 | | |

  Elle contient aussi la liste `ansi` des 16 couleurs du thème kitty actuel (`kitty-themes`, `everforest_dark_medium.conf`) : `343f44 e67e80 a7c080 dbbc7f 7fbbb3 d699b6 83c092 859289 868d80 e67e80 a7c080 dbbc7f 7fbbb3 d699b6 83c092 9da9a0`.
* **Sens des couleurs, partout :**

  | Couleur | Sens |
  | --- | --- |
  | vert | ce qui a l'attention (focus, espace courant) |
  | jaune | à regarder |
  | rouge | échec, critique |
  | bleu | renvoi vers ailleurs |
  | violet | musique uniquement |
  | gris | contexte |

* **Glyphes.** Un glyphe désigne une catégorie (réseau, batterie, musique, horloge). Il est gris, et c'est la valeur qui porte la couleur.
* **Injection des couleurs.**
  * waybar : un en-tête `@define-color` généré, placé avant `style.css`.
  * niri : `replaceStrings` sur `config.kdl`, écrit avec `pkgs.writeText`.
  * Autres applis : valeurs Nix lues directement dans la palette.
* **Contraintes par appli.**
  * tuigreet dessine sur la console du noyau, qui n'a ni Plex ni couleurs 24 bits. Il est thémé par `console.colors` (la liste `ansi`) et des noms de couleur.
  * swaylock garde son patch d'empreinte : il passe seulement aux couleurs de la palette et à Plex.

### 3.9 Terminal et shell

* **Ghostty.**
  * Réglages : `font-family = IBM Plex Mono`, taille 16 comme kitty, couleurs de la palette, `window-decoration = none` et `confirm-close-surface = true`.
  * `shell-integration-features = ssh-env,ssh-terminfo`. Ghostty installe sa terminfo dans `~/.terminfo` sur l'hôte distant à la première connexion, ou retombe sur `xterm-256color`. Rien n'est donc à changer côté serveurs.
  * `command = fish` à partir de G7.
* **Environnement hors de zsh.**
  * `EDITOR=nvim` et `COLORTERM=truecolor` vont dans `environment.sessionVariables`.
  * `environment.extraInit` reçoit :
    * `LS_COLORS`, dont la valeur est générée à la construction par vivid comme aujourd'hui (trop longue pour pam_env) ;
    * `KUBECONFIG`, réécrit en sh POSIX. Le code actuel de zsh (`zsh/default.nix:271-272`) utilise `(N)` et `${(j.:.)…}`, qui ne sont que du zsh.

      ```text
      for f in "$HOME"/.kube/configs/*; do
        [ -e "$f" ] && KUBECONFIG="${KUBECONFIG:+$KUBECONFIG:}$f"
      done
      [ -n "$KUBECONFIG" ] && export KUBECONFIG
      ```
  * fish reçoit `extraInit` parce que la config fish de NixOS l'exécute au démarrage par foreign-env (`fenv`, valeur par défaut). Vérifié en G7.
  * `SSH_AUTH_SOCK` vient de l'agent gpg, à vérifier en G7.
* **fish.**
  * `programs.fish.enable` avec `package` = le fish enveloppé, pour n'avoir qu'un seul binaire.
  * Mode vi.
  * starship sur une ligne, zoxide et atuin.
  * Les alias de zsh deviennent des abréviations (liste en G7).
  * zsh reste le shell de login jusqu'à G11d, puis bash. fish n'est jamais shell de login, parce qu'il n'est pas POSIX : TTY, SSH entrant et scripts qui lisent `$SHELL` en dépendent.
* **atuin.**
  * Un seul atuin, enveloppé : `auto_sync = false`, sans vérification de mise à jour.
  * D'abord activé dans zsh, puis dans fish.
  * Sa base `.local/share/atuin` est persistée.

### 3.10 Musique (état intermédiaire)

* `playerctl` pilote Feishin par MPRIS : touches en 3.4, segment de barre en 3.6, menu albums en 3.5.
* Feishin n'a pas de règle de fenêtre. On le lance par fuzzel, et on nomme son espace `musique` si on le souhaite.
* music-wall reste lancé sous River, sans changement, et disparaît avec River en G11a.

### 3.11 Étapes

Une génération par étape, toutes selon les mêmes règles :

* noter le numéro de génération ;
* `nixos-rebuild build`, puis `test`, puis `switch` ;
* vérifier une fois par étape la connexion en TTY (Ctrl+Alt+F2) ;
* passer à l'étape suivante quand le critère tient depuis une journée de travail normale, et attendre une semaine avant chaque retrait ;
* un commit par génération, qui ne contient que les fichiers de l'étape.

Le retour arrière commun est `nixos-rebuild switch --rollback` puis une reconnexion. Il ne restaure pas les données persistées : `.config` et la base atuin.

| N° | Contenu | Critère de passage |
| --- | --- | --- |
| G0 | polices, palette, earlyoom, btop, zathura, persistance d'atuin | rien ne change à l'écran ; Plex installé |
| G1 | démons en services utilisateur ; mako ; cliphist | sous River, rien ne manque après reconnexion ; journaux dans journald |
| G2 | niri à côté de River ; menus projets, nommer et presse-papiers ; choix de session ; barre pour niri ; fiche du premier jour | une journée sous niri : partage d'écran, écrans externes, verrou et empreinte, veille, Steam, `ssh-add -L` |
| G3 | touches média, segment `mpris`, menu albums (si `play-album` marche) | album lancé par Super+M ; touches actives écran verrouillé |
| G4 | Ghostty installé à côté de kitty | une journée dans Ghostty lancé à la main |
| G5 | Super+Return lance Ghostty sous niri (seul changement) | une semaine sans rouvrir kitty |
| G6 | atuin dans zsh | historique intact après redémarrage |
| G7 | environnement hors de zsh ; fish dans Ghostty | une semaine sans revenir à zsh à la main |
| G8 | polices par défaut ; palette dans toutes les applis | aucun carré vide, couleurs relues à l'écran |
| G9 | barre réduite | une semaine sans chercher ce qui a été retiré |
| G10 | swaylock rethémé ; swaylock-effects si le patch se porte | verrou et empreinte après veille |
| G11a | retrait de River, music-wall, satty | une semaine |
| G11b | retrait de kitty et d'Iosevka | une semaine |
| G11c | nettoyage de tmux | une semaine |
| G11d | retrait de zsh ; shell de login bash | une semaine |
| Après | Tridactyl ; puis essai de Helix | voir le plan |

### 3.12 Risques

* **Un plantage de niri ferme tous les terminaux qui ne tournent pas dans tmux.** Pendant la migration, les déconnexions seront fréquentes. Les sessions longues (Claude Code) restent dans tmux, comme aujourd'hui.
* **La notification de fin de commande ne fonctionne pas dans tmux.** Ghostty ne voit pas les commandes lancées dans tmux, car l'OSC 133 ne traverse pas forcément tmux. C'est accepté.
* **La migration prend plusieurs semaines** (15 générations, dont 5 d'une semaine).
* **Le menu albums dépend d'une API non documentée de Feishin.** C'est le premier élément à abandonner si elle change.
* **Le verrou.** Tout changement de swaylock peut le casser sans bruit. Il faut toujours lancer `test` avant `switch`.

## Alternatives envisagées

**A. Rester sur River et ajouter une « remise ».** Une session tmux détachée accueillerait les processus d'appoint, avec un hook qui notifie leur mort.

* Pour : aucun changement de compositeur.
* Contre : traite le symptôme, pas la mise en page en tuiles qui le cause. Le « premier tag libre » demanderait un client de protocole en plus, et le tout s'accroche à River classic, en fin de vie.
* Rejeté par l'auteur : pas assez de gain. niri règle les deux problèmes sans code.

**B. River 0.4.**

* Contre : le coût de réécriture est celui de niri, sans le modèle à défilement.
* Rejeté par l'auteur.

**C. Notifications dans la barre** (« ligne d'écho » façon vim).

* Contre : dépend d'options de mako non vérifiées, ne permet qu'une ligne, et il faudrait écrire un écouteur D-Bus si mako ne suffit pas.
* Rejeté par l'auteur au profit de la popup mako, plus simple. swaync a été écarté pour son panneau cliquable.

**D. Pression mémoire (PSI) au lieu de CPU et RAM.**

* Contre : un module à écrire, et un indicateur que l'auteur ne lirait pas.
* Rejeté par l'auteur. earlyoom traite la cause.

**E. Réparer music-wall.**

* Pour : la réparation est probablement petite (taille de la surface avant affichage).
* Contre : l'auteur n'aime pas l'UX du mur, et c'est une application maison qui dépend de GTK, de layer-shell et d'une API non documentée.
* Rejeté par l'auteur.

**F. Un espace `musique` déclaré dans niri.**

* Contre : niri crée les espaces déclarés en haut, ce qui décale le terminal et le navigateur sur Super+2 et Super+3.
* Rejeté par l'auteur.

**G. Sept menus** (avec fenêtres, hôtes SSH, session).

* Contre : chacun des trois menus en plus fait doublon (voir 3.5).
* Rejeté par l'auteur.

**H. Autres choix, détaillés dans le brief.**

* Autres polices (Monaspace, Iosevka sur mesure, Recursive, Source, Geist, Atkinson) : rejetées par l'auteur. Seul Plex a une mono, une sans et une serif dessinées ensemble.
* Thème clair : rejeté. Les couleurs sont figées à la construction dans la plupart des applis.
* Retrait de tmux : rejeté, pour la survie des sessions longues.
* fish comme shell de login : rejeté, car il n'est pas POSIX.
* swaylock-effects tout de suite : rejeté, à cause du patch d'empreinte.
* qutebrowser : rejeté, faute de bloqueur de publicité.
* yazi : sans intérêt pour l'auteur.

## Exigences non fonctionnelles

* **Sécurité.**
  * **Agent ssh.** L'agent ssh de GNOME est désactivé (voir 3.1). On le vérifie en G2 avec `ssh-add -L`, qui doit lister la clé de la YubiKey.
  * **cliphist.** Il garde tout ce qui est copié, mots de passe compris. Sa base reste dans `~/.cache` et **n'est pas persistée** : elle est effacée à chaque démarrage. Elle est aussi limitée à 200 entrées.
  * **Port 4333 de Feishin.** Il écoute sur toutes les interfaces, et le pare-feu de NixOS le bloque depuis l'extérieur. On ne l'ouvre pas.
  * **Verrou.** Il n'est modifié qu'en G10.
* **Retour arrière.** Chaque génération reste démarrable, et River reste sélectionnable jusqu'à G11a.

--------------------------------------------------------------------------------

## Plan d'implémentation détaillé

Chaque élément est un fichier à créer, modifier ou supprimer. Les numéros de ligne cités correspondent à l'état du dépôt au 2026-11-25.

Pour chaque nouveau fichier, `.nix` ou non (`config.kdl`, l'image de fond déplacée) : `git add -N`, sinon le flake ne le voit pas. Pour chaque nouveau module NixOS : l'ajouter à la liste de `modules/system/desktop/default.nix` dans la **même** génération.

Le travail non commité de l'auteur n'est jamais embarqué, que ce soit la suppression de keepassxc et de `docs/password-manager.md`, `firefox/default.nix` ou `flake.lock`. Chaque commit ajoute ses fichiers un par un, avec `git add -p` pour un fichier qui contient aussi ce travail.

### G0 : préparation sans effet visible

1. **`modules/system/impermanence/default.nix` (modifier).** Ajouter `".local/share/atuin"` à `users.abel.directories`. fish n'a rien à persister : ses variables universelles sont dans `~/.config/fish/fish_variables`, déjà persisté.
2. **`modules/system/systemTheme/fonts.nix` (créer).** Module `flake.nixosModules.fonts` avec :
   ```text
   fonts.packages = [
     (ibm-plex.override { families = [ "sans" "serif" "mono" ]; })
     nerd-fonts.symbols-only
     nerd-fonts.iosevka-term
   ]
   ```
   Pas encore de `defaultFonts`.
3. **`modules/features/kitty/default.nix` (modifier).** Retirer `fonts.packages` (lignes 14-17).
4. **`modules/system/systemTheme/_palette.nix` (créer).** Attrset des valeurs de 3.8, avec la liste `ansi`.
5. **`modules/system/core/default.nix` (modifier).**
   * Ajouter :
     ```text
     services.earlyoom = {
       enable = true;
       enableNotifications = true;
       extraArgs = [ "--avoid" "^(niri|river|waybar|gpg-agent|systemd)$" ];
     };
     ```
   * Ajouter `btop` et `zathura` à `systemPackages`.
6. **`modules/system/desktop/default.nix` (modifier).** Ajouter `fonts` à la liste.

**Vérification :**

* `nixos-rebuild build` réussit.
* `systemctl status earlyoom` affiche `active (running)`.
* `fc-list | rg -c 'IBM Plex'` affiche un nombre non nul.
* `fc-list | rg -c Iosevka` affiche un nombre non nul : kitty est inchangé.
* `ls /persistent/home/abel/.local/share/atuin` réussit. Le préfixe `/persistent` est à confirmer dans `impermanence/default.nix`.

### G1 : démons en services utilisateur, notifications, presse-papiers

7. **`modules/features/session/default.nix` (créer).** Module `flake.nixosModules.session`. Il déclare un `systemd.user.services` pour chacun des démons suivants, tous avec `wantedBy = partOf = after = [ "graphical-session.target" ]` et `Restart = "on-failure"` :
   * **swaybg** : `swaybg -i ${./terra-nova-everforest.jpg} -m fill`. L'image est déplacée depuis `river/`.
   * **wlsunset** : `-l 48.85 -L 2.35 -t 4800`.
   * **polkit-gnome** : `${pkgs.polkit_gnome}/libexec/polkit-gnome-authentication-agent-1`.
   * **wl-clip-persist** : `--clipboard both`.
   * **swayidle** : les arguments actuels de `river/init:110-113` (verrou à 300 s, écran éteint à 600 s, verrou avant veille), avec `path = [ swaylock wlopm ]`. swaylock est le paquet du module `swaylock`.

   Le module garde aussi le portail pour River après G11a :
   ```text
   xdg.portal = {
     enable = true;
     wlr.enable = true;
     config.river.default = [ "wlr" "gtk" ];
   }
   ```
   Les réglages `wlr.settings` actuels passent de `river/default.nix:21-30` à ce module.
8. **`modules/features/waybar/default.nix`, `kanshi/default.nix`, `wob/default.nix` (modifier).** Chacun déclare son service sur le même modèle. Pour wob, le service lance `wob-daemon`. Le service waybar reçoit `path = [ iproute2 gawk coreutils ]` pour `custom/wireguard` (`ip`, `awk`, `paste`). Sans ce `path`, le segment disparaît sans erreur.
9. **`modules/features/mako/default.nix` (créer).** `packages.mako` avec le wrapper mako, plus un service utilisateur et `libnotify` dans `systemPackages`. Réglages :
   * `anchor=bottom-right` ;
   * `margin=0,8,44,0`, soit 36 de barre plus 8, avec un commentaire qui cite la barre (36) et wob (88) ;
   * `font=IBM Plex Sans 11` et `format=<span font_family="IBM Plex Serif"><b>%s</b></span>\n%b` ;
   * couleurs de la palette ;
   * `default-timeout=5000`, `max-visible=3`, `icons=0` ;
   * section `[urgency=critical]` avec `border-color` rouge et `default-timeout=0`.
10. **`modules/features/cliphist/default.nix` (créer).** Service `${pkgs.wl-clipboard}/bin/wl-paste --watch cliphist -max-items 200 store`, avec `path = [ cliphist ]`. Ne pas utiliser `lib.getExe pkgs.wl-clipboard`, qui ne désigne pas `wl-paste`. `cliphist` va dans `systemPackages`. Pas de persistance.
11. **`modules/features/river/init` (modifier).** Retirer exactement ces lignes :
    * 102 (`swaybg`), 104 (`wlsunset`), 105 (`POLKIT_AGENT`), 106 (`kanshi`), 107 (`waybar`), 108 (`wob-daemon`), 109 (`wl-clip-persist`) ;
    * 110 à 113 (`swayidle`).

    La ligne 103 (`music-wall --daemon &`) **reste**. Aucune touche River ne change.
12. **`modules/features/river/default.nix` (modifier).**
    * Retirer de `runtimePkgs` : `swaybg`, `wlsunset`, `wlopm`, `swayidle`, `wl-clip-persist`, `kanshi`, `waybar` et `wob-daemon`. Garder le reste.
    * Retirer `WALLPAPER_PATH` et `POLKIT_AGENT` de `replaceStrings` (lignes 51-58).
    * Retirer le bloc `xdg.portal` (lignes 21-30), maintenant dans `session`.
13. **`modules/system/desktop/default.nix` (modifier).** Ajouter `session`, `mako` et `cliphist`.

**Vérification, après reconnexion sous River :**

* `systemctl --user is-active swaybg wlsunset polkit-gnome wl-clip-persist swayidle waybar kanshi wob mako cliphist` affiche `active` dix fois.
* `notify-send test` affiche une notification en bas à droite, qui disparaît en 5 s.
* Après deux copies, `cliphist list | wc -l` affiche au moins 2.
* `journalctl --user -u waybar -b` affiche des lignes.
* Le partage d'écran fonctionne dans Firefox.

### G2 : niri à côté de River

14. **`modules/features/niri/default.nix` (créer).**
    * `packages.niri` avec `inputs.wrappers.wrappers.niri.wrap`. Sa config est `config."config.kdl".path = pkgs.writeText "config.kdl" (replaceStrings [ "@green@" … "@menu-projects@" … ] [ … ] (readFile ./config.kdl))`.
    * Module NixOS :
      ```text
      programs.niri = { enable = true; package = self'.packages.niri; };
      services.gnome.gcr-ssh-agent.enable = false;
      environment.systemPackages = [ xwayland-satellite ];
      ```
15. **`modules/features/niri/config.kdl` (créer).**
    * Blocs `input` (3.3) et `layout`.
    * `recent-windows`, avec seulement Super+Tab et Super+Maj+Tab.
    * `screenshot-path "~/Pictures/Screenshots/%Y-%m-%d_%H-%M-%S.png"`, `prefer-no-csd` et la règle « Save Image As ».
    * `binds` : la table de 3.4. Les touches de volume, de luminosité et de musique ont `allow-when-locked=true`. Les touches de musique n'arrivent qu'en G3.
    * Aucun bloc `output`, `workspace`, ni `spawn-at-startup`.
16. **`modules/features/menus/default.nix` (créer).**
    * `packages.menu-projects`, `menu-name-workspace` et `menu-clipboard`, en `writeShellApplication`, selon 3.5.
    * `runtimeInputs` : `fuzzel zoxide jq niri cliphist wl-clipboard`.
    * `TERMINAL` vaut `kitty` jusqu'en G5. Il est défini dans `environment.sessionVariables` de ce module, le seul endroit où il apparaît.
17. **`modules/features/greetd/default.nix` (modifier).**
    * Dans la commande actuelle `--time --remember --cmd river --theme …`, remplacer `--cmd river` par `--sessions ${config.services.displayManager.sessionData.desktops}/share/wayland-sessions --remember-session`. Ajouter `config` aux arguments du module.
18. **`modules/features/waybar/default.nix` et `style.css` (modifier).**
    * Ajouter `niri/workspaces` (`format = "{index} {name}"`) à côté de `river/tags`.
    * Retirer `output = "eDP-1"`.
    * CSS : pour River, placer `.occupied` avant `.focused` et `.urgent`. Pour niri, styler `.active`, `.focused` et `.urgent`, et réduire `.empty` à zéro (voir 3.6).
19. **`docs/niri-premier-jour.md` (créer).** Une dizaine de lignes :
    * Super+Return, Super+D, Super+X et Super+Maj+E ;
    * les 9 touches qui changent de sens ;
    * Super+S pour la capture ;
    * Super+Maj+P pour nommer l'espace ;
    * Super+Maj+/ pour l'aide intégrée de niri ;
    * « se déconnecter, F3 dans tuigreet, River ».
20. **`modules/system/desktop/default.nix` (modifier).** Ajouter `niri` et `menus`.

**Vérification :**

* `ls /run/current-system/sw/share/wayland-sessions` liste `niri.desktop` et `river.desktop`.
* Sous niri :
  * `ssh-add -L` affiche la clé de la YubiKey, et `systemctl --user is-active gcr-ssh-agent` affiche `inactive`.
  * `niri msg outputs` à quai montre les positions du profil kanshi.
  * `systemctl --user is-active waybar mako cliphist swayidle` affiche `active` quatre fois.
* Fonctions à tester :
  * partage d'écran dans Firefox, sous niri puis sous River ;
  * Steam démarre ;
  * après 600 s, l'écran s'éteint, sinon remplacer `wlopm --off` par `niri msg action power-off-monitors` ;
  * Super+P sur un projet deux fois de suite : noter le comportement du nom en double ;
  * waybar sous River : `river/tags` est présent et `niri/workspaces` absent sans erreur bloquante.

### G3 : musique

21. **`modules/features/menus/default.nix` (modifier).** Ajouter `menu-albums` (3.5), avec `runtimeInputs = [ curl jq fuzzel websocat libnotify ]`. L'URL et le port sont des constantes en tête du script.
22. **`modules/features/niri/config.kdl` (modifier).**
    * `playerctl previous`, `next` et `play-pause` sur Super+[, ], \ et XF86AudioPrev, Next, Play, avec `allow-when-locked=true`.
    * Super+M lance `menu-albums`, seulement si l'essai manuel de `play-album` a réussi : `echo '{"event":"play-album","id":"<un id>"}' | websocat -1 ws://127.0.0.1:4333`.
23. **`modules/features/waybar/default.nix` et `style.css` (modifier).** Module `mpris` (`{artist} — {title}`, `max-length = 40`, sans clic si possible), en violet.
24. **`modules/system/core/default.nix` (modifier).** Ajouter `playerctl` à `systemPackages`.

**Vérification :**

* `playerctl -l` affiche `Feishin` pendant la lecture.
* `wev` montre `XF86AudioPlay`, `XF86AudioNext` et `XF86AudioPrev` sur les touches Fn.
* Super+M puis Entrée lance l'album dans Feishin.
* Les touches restent actives écran verrouillé.

### G4 et G5 : Ghostty

25. **`modules/features/ghostty/default.nix` (créer, G4).** `packages.ghostty` avec le wrapper ghostty, réglé selon 3.9 et 3.7. Couleurs :
    * `palette = 0=#…` à `15=#…` depuis `ansi` ;
    * `background`, `foreground`, `cursor-color` et `selection-background` depuis la palette.

    Le module NixOS l'ajoute à `systemPackages`.
26. **`modules/system/desktop/default.nix` (modifier, G4).** Ajouter `ghostty`.
27. **`modules/features/menus/default.nix` et `niri/config.kdl` (modifier, G5).** `TERMINAL = "ghostty"`, et Super+Return lance `ghostty` sous niri. C'est le seul changement de G5. River garde kitty.

**Vérification :**

* G4 : `infocmp xterm-ghostty` réussit.
* G4 : le test terminfo distant attend G7. Avant cette étape, zsh force `TERM=xterm-256color`, et forcer `TERM` à la main contournerait la fonction `ssh` de Ghostty, celle qui installe la terminfo.
* G4 : `sleep 15` dans un espace non regardé déclenche une notification.

### G6 : atuin

28. **`modules/features/atuin/default.nix` (créer).** `packages.atuin` avec le wrapper atuin : `auto_sync = false`, `update_check = false`, `style = "compact"`. Le module NixOS l'ajoute à `systemPackages`.
29. **`modules/features/zsh/default.nix` (modifier).** Dans `zshrc`, définir `zvm_after_init` pour lancer `eval "$(atuin init zsh)"` après zsh-vi-mode, qui sinon écrase Ctrl-R.
30. **`modules/system/desktop/default.nix` (modifier).** Ajouter `atuin`.

Import unique, à la main : `HISTFILE=~/.local/share/zsh/history atuin import zsh`.

**Vérification :**

* Ctrl-R ouvre atuin.
* Après un redémarrage, `atuin history list | tail -3` montre les dernières commandes.

### G7 : environnement et fish

31. **`modules/system/core/default.nix` (modifier).**
    * `environment.sessionVariables = { EDITOR = "nvim"; COLORTERM = "truecolor"; }`.
    * `environment.extraInit` : `export LS_COLORS='<valeur générée par vivid>'`, puis la boucle `KUBECONFIG` de 3.9. Le dérivé `lsColors` est déplacé ici depuis `zsh/default.nix`.
32. **`modules/features/zsh/default.nix` (modifier).**
    * Retirer `export EDITOR`, `COLORTERM`, `TERM` (lignes 239-241), `LS_COLORS` (247) et `KUBECONFIG` (271-272).
    * Le bloc `SSH_AUTH_SOCK` de `zshenv` (220-222) **reste** pendant cette génération. Il ne part qu'en G11d avec zsh, et seulement si `systemctl --user show-environment | rg SSH_AUTH_SOCK` affiche le socket de gpg-agent. Sinon, il est déplacé dans `extraInit` sous la forme `export SSH_AUTH_SOCK="$(gpgconf --list-dirs agent-ssh-socket)"`.
33. **`modules/features/fish/default.nix` (créer).** `packages.fish` avec le wrapper fish.
    * Abréviations :
      * outils : `vim`, `ls`, `la`, `lst`, `tree` (eza), `c`, `d` (podman), `tf` (tofu), `k` (kubectl) ;
      * git : `g`, `ga`, `gaa`, `gb`, `gc`, `gcmsg`, `gco`, `gd`, `gds`, `gl`, `gp`, `gpf` (`git push --force-with-lease`), `grb`, `gst`, `gsw`, `glog`, avec le sens d'oh-my-zsh.
    * Dans `config.fish`, dans cet ordre : `fish_vi_key_bindings`, puis l'init de starship et de zoxide, puis `atuin init fish` en dernier. atuin prend Ctrl-R après le mode vi.

    Module NixOS :
    ```text
    programs.fish = { enable = true; package = self'.packages.fish; };
    programs.nix-index.enableFishIntegration = false;
    ```
34. **`modules/features/ghostty/default.nix` (modifier).** `command = fish`.
35. **`modules/features/starship/default.nix` (modifier).** `add_newline = false`, `line_break.disabled = true`.
36. **`modules/system/desktop/default.nix` (modifier).** Ajouter `fish`.

**Vérification dans fish :**

* `echo $EDITOR $KUBECONFIG` affiche `nvim` et les chemins de `~/.kube/configs`.
* `ssh-add -L` affiche la clé.
* `kubectl config get-contexts` liste les contextes.
* `git push --dry-run` réussit.
* Depuis fish dans Ghostty (`TERM` n'est plus forcé), `ssh <hôte> 'infocmp $TERM && tput colors'` affiche `xterm-ghostty` puis `256` ou plus. vim et tmux distants s'affichent correctement.

### G8 : identité visuelle

37. **`modules/system/systemTheme/fonts.nix` (modifier).**
    ```text
    fonts.fontconfig.defaultFonts = {
      monospace = [ "IBM Plex Mono" "Symbols Nerd Font Mono" ];
      sansSerif = [ "IBM Plex Sans" "Symbols Nerd Font" ];
      serif = [ "IBM Plex Serif" ];
    };
    ```
38. **`modules/system/systemTheme/default.nix` (modifier).** `console.colors = palette.ansi`.
39. **Fichiers qui contiennent des couleurs en dur (modifier).** Les trouver avec `rg -l '#?[0-9a-fA-F]{6}\b' modules/features`. Aujourd'hui : fuzzel, waybar (`style.css`), swaylock, wob, tmux, starship, zsh (vivid), `river/screenshot.sh` et music-wall. Les deux derniers partent en G11a.
    * Chaque couleur vient de `_palette.nix`, et `#4a555b` (`style.css:39`) devient `bg3`.
    * fuzzel : `font=IBM Plex Sans:size=12,Symbols Nerd Font:size=12`.
    * waybar : `style.css:2`, `font-family` passe de `"IosevkaTerm Nerd Font"` à `"IBM Plex Sans", "Symbols Nerd Font"`.
    * swaylock : `default.nix:25`, `font` passe de `"IosevkaTerm Nerd Font Mono"` à `"IBM Plex Sans"`. Ses couleurs ne changent qu'en G10, la seule étape qui touche au verrou.
    * greetd : `--theme` en noms de couleur ANSI.

**Vérification :**

* `fc-match monospace` affiche `IBM Plex Mono`, et `fc-match sans` affiche `IBM Plex Sans`.
* Aucun carré vide dans waybar, fuzzel, mako, starship et `ls`.
* Après un redémarrage, le profil Firefox est intact (onglets, extensions).

### G9 : barre réduite

40. **`modules/features/waybar/default.nix` et `style.css` (modifier).**
    * Retirer `network#speed`.
    * Réduire `custom/wireguard` à un glyphe placé juste après `network`.
    * Appliquer à `cpu` et `memory` les états de 3.6.
    * Retirer les sélecteurs morts `#window` et `#disk`.

**Vérification :** au-dessus de 80 % de CPU (`stress -c 12` pendant 10 s), le segment apparaît, puis disparaît.

### G10 : verrou

41. **`modules/features/swaylock/default.nix` (modifier).** La police est passée à Plex en G8. Cette étape applique les couleurs de la palette.
    * Essayer `swaylock-effects` avec `fingerprint.patch`, dans une branche locale.
    * Ne l'adopter que si le patch s'applique et que trois tests passent sous `nixos-rebuild test` : mot de passe juste, mot de passe faux, empreinte.
    * Sinon, ne rien changer.

### G11 : retraits, une génération chacun, une semaine d'écart

42. **G11a, River.**
    * Supprimer `modules/features/river/` en entier : init, `default.nix`, `screenshot.sh`, `screenshot-full.sh`, la touche Super+A et la ligne music-wall.
    * Supprimer `modules/features/music-wall/`.
    * Retirer `river` de `desktop/default.nix`, `river/tags` et `.occupied` de waybar, `xdg.portal.config.river` et `wlr.enable` de `session`, et `WLR_SCENE_DISABLE_DIRECT_SCANOUT`.
    * Retirer aussi `satty`, `grim` et `slurp`.
    * Corriger le commentaire de `modules/flavors/gaming/default.nix:25`.
    * Après le switch, effacer `~/.cache/music-wall`.
    * Vérification : `rg -i 'river|riverctl|music-wall' modules/` ne renvoie rien.
43. **G11b, kitty.**
    * Supprimer `modules/features/kitty/` et retirer `kitty` de `desktop/default.nix:13`.
    * Retirer `nerd-fonts.iosevka-term` de `fonts.nix`.
    * Vérification : `rg -i 'kitty|Iosevka' modules/` ne renvoie rien.
44. **G11c, tmux.**
    * Dans `tmux/smart-nav.sh` et `nvim/…/navigation.lua` (lignes 15-23), retirer les branches `swaymsg`, vestiges d'une ancienne config sway.
    * Dans `tmux/default.nix:25`, `shell = "${pkgs.zsh}/bin/zsh"` devient le fish enveloppé.
    * `ssh-host.sh` et `.tmux/resurrect` restent.
45. **G11d, zsh.**
    * Dans `modules/system/core/user.nix`, retirer `zsh` de la liste d'import (ligne 7). Ajouter `pkgs` aux arguments du module (`{ config, lib, pkgs, ... }`), puis `users.defaultUserShell = pkgs.bashInteractive` dans le bloc `config`. La ligne actuelle est dans `zsh/default.nix:32` et part avec le dossier.
    * Supprimer `modules/features/zsh/`, avec son overlay `zsh = self'.packages.zsh`.
    * Retirer `.local/share/zsh` de l'impermanence.
    * Vérification : `getent passwd abel` se termine par `/bash`. La connexion en TTY fonctionne.

### Après G11

46. **Tridactyl.** Dans `modules/features/firefox/default.nix`, en sa propre génération :
    * remplacer le XPI de Vimium par celui de Tridactyl, avec le même mécanisme (`fetchurl` épinglé et `install_url`) et ses réglages par défaut, sans `tridactylrc` ni native messenger ;
    * activer les préférences `sidebar.revamp = true` et `sidebar.verticalTabs = true` ;
    * commiter avec `git add -p` si le fichier contient encore du travail de l'auteur.
47. **Essai de Helix (deux semaines).**
    * Créer `modules/features/_lsp-servers.nix`, une fonction `pkgs: [ … ]` qui reprend les serveurs et formateurs de `nvim/default.nix:55-90`, sans `wl-clipboard`, `ripgrep` ni `jq`.
    * Dans `nvim/default.nix`, `runtimeTools = import ../_lsp-servers.nix pkgs ++ (with pkgs; [ wl-clipboard ripgrep jq ])`.
    * Créer `modules/features/helix/default.nix` avec le wrapper helix : thème `everforest_dark`, mêmes serveurs. L'ajouter à `desktop/default.nix`.
    * L'essai s'arrête si l'auteur rouvre nvim pour éditer plus d'une fois par jour.

### Plan de vérification

* **Construction :** `nix flake check`, puis `nixos-rebuild build --flake .#thinkpad`. La config niri et les menus (shellcheck) sont vérifiés à la construction.
* **Avant chaque `switch` :** `nixos-rebuild test`.
* **Critères par étape :** voir 3.11, avec la vérification listée à chaque étape.
* **Pas de test automatique de l'interface :** le rendu se vérifie à l'écran, une fois par étape.

--------------------------------------------------------------------------------

*Drafted with EGM*
