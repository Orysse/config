# Platine : un bureau qui suit l'album en cours (shell Quickshell : fond, fil, feuille, notifications)

*   **Auteur :** Abel Chartier
*   **Statut :** Proposed (révisé le 2026-11-26 : un seul shell, Quickshell). Aucune question ouverte : la palette de base est tranchée (Rosé Pine Main, 2026-11-26) et les autres le sont par les réponses recommandées. G11a est fait (commit f333007 : River et `music-wall` retirés). La sécurité est reportée : G14 n'est ni commité ni basculé (`switch`) avant le traitement de « Sécurité : à traiter avant G14 ».
*   **Date :** 2026-11-26
*   **Sources :** trois drafts de `/home/abel/Documents/Perso/desktop-drafts/plan/` (`01-information.md`, `02-theming.md`, `03-technique.md` en v2). Les recherches `research/04-ambient-info.md` et `research/05-awwwards-ux.md` et les maquettes de `/home/abel/Pictures/platine/` ne servent que de contexte (« 04 règle n », « R1 » à « R20 »). Ce document se suffit à lui-même.
*   **Config concernée :** `/home/abel/config`, flake NixOS du laptop `thinkpad`. Suite de `docs/laptop-ux-revamp.md` (G0 à G11d, dont G11a : River retiré), mêmes règles : une génération par étape, `nixos-rebuild build`, `test`, puis `switch`, `git add -N` pour tout nouveau fichier, travail non commité de l'auteur jamais embarqué (`git add -p`). Les chemins sont relatifs à ce dossier.

--------------------------------------------------------------------------------

## Décision : Rosé Pine Main (2026-11-26)

Tout ce qui se lit (texte, syntaxe, surfaces) vient d'une palette fixe. Seul l'accent suit l'album. Le propriétaire a choisi **Rosé Pine Main** ; `02-theming.md` recommandait Kanagawa Dragon, gardé comme second (Alternatives, H). Tous les contrastes de 3.7 sont recalculés avec les valeurs de Rosé Pine.

Mesures du 2026-11-26 (chroma en OKLCH, contrastes WCAG, `fg:bg0` pour le texte sur bg0) :

| | Dragon | Rosé Pine Main | Catppuccin Mocha | Tokyo Night |
| --- | --- | --- | --- | --- |
| bg0 | `#181616` | `#191724` | `#1e1e2e` | `#1a1b26` |
| Chroma de bg0 | **0.003** | 0.025 | 0.030 | 0.021 |
| Chroma moyenne des accents | **0.050** | 0.091 | 0.103 | 0.130 |
| `fg:bg` | 10.8 | 13.4 | 11.3 | 10.6 |
| Commentaire:fond | **4.2** | 3.4 | 3.4 | 2.8 |
| Ports officiels (sur 12 applis) | 3 | **11** | 12, dont 2 périmés | 6 |
| Mapping base16 | propre | vert ANSI = pine à 3.4:1 | propre | faux (rouge = lavande `#C0CAF5`) |
| Variante claire | Lotus, jaune franc (C 0.063) | Dawn, propre | Latte, propre | Day, par un gris |

* **Coûts acceptés.** Un fond violet (C 0.025 pour bg0, 0.03 à 0.04 pour les surfaces). Un `love` (`#eb6f92`, C 0.156) plus saturé que le plafond de l'accent (0.13) : réservé aux erreurs (3.7). Un vert ANSI à corriger : `pine` n'a que 3.4:1, `leaf` (`#95b1ac`) le remplace. Un commentaire à 3.4:1 et un secondaire à 5.5:1, plus faibles qu'avec Dragon (4.2 et 7.3).
* **Gains.** Des ports officiels pour 11 applis sur 12, dont le thème Firefox sur AMO (le `.xpi` signé, que la palette ne pourrait pas produire), le fichier kitty de `kitty-themes`, `vimPlugins.rose-pine` ; la variante Dawn, disponible plus tard si la variante jour est voulue ; atuin. Presque tous les autres consommateurs restent générés depuis `_palette.nix` (fuzzel, starship, swaylock, niri, tmux, fish, QML du shell).
* **Écartés.** Dragon : meilleur fond et meilleurs contrastes de texte, mais 3 ports sur 12 et aucun thème Firefox. **Catppuccin** : dominante bleu-violet la plus marquée, deux ports périmés (gtk archivé en 2024-06, firefox intact depuis 2023-07). **Tokyo Night** : accents les plus saturés, mapping base16 faux, 6 ports sur 12.
* **Conséquences.** `_palette.nix`, nvim, kitty et Firefox changent, le reste est généré. Les éléments 49 à 52 et 56, la table de 3.7 et les opacités sont réécrits ; le test de G19 les confirme.

## Arbitrages déjà pris

1. **État runtime dans `$XDG_RUNTIME_DIR/platine`** (`/run/user/1000/platine`, mode 0700, créé à la connexion par `systemd.user.tmpfiles`, effacé à la déconnexion ; pas de `RuntimeDirectory=`, qui l'effacerait à chaque arrêt du suiveur). `~/.local/state` est effacé au démarrage sur ce système impermanent : il n'apporterait rien. Les drafts 01 et 02 citent l'ancien chemin, remplacé partout.
2. **kitty : accent par un fichier inclus et SIGUSR1.** Le socket de contrôle à distance est retiré (`allow_remote_control yes` et `listen_on unix:/tmp/kitty`, `modules/features/kitty/kitty.conf:9-10`). Le vecteur le plus court est le canal par séquences d'échappement du tty (DCS `@kitty-cmd`) : un `cat` de fichier piégé, une session ssh ou des journaux chargés de tags suffisent à faire `send-text` ou `launch`. Le socket est en plus joignable par tout processus de l'utilisateur. `allow_remote_control no` coupe les deux. C'est un correctif de sécurité, fait dès G12 puisqu'aucun fichier du dépôt n'utilise ce socket. Le mode calme passe aussi par l'include.
3. **Un seul shell : Quickshell** (adopté pour réduire les dépendances). Un processus dessine le fond et le poster, le fil, la feuille, les notifications et l'OSD, et remplace swaybg, waybar, mako et wob. Il rend inutiles awww, matugen et un fil en Rust. fuzzel, swaylock et polkit-gnome restent. La feuille a donc une vraie animation d'entrée : l'ancienne limite de waybar disparaît.
4. **Pas d'horloge sur le poster de l'espace vide.** Elle ne coûte plus rien en QML (un `Text` lié à l'horloge), mais l'heure reste dans la feuille seule : décision conservée, réversible (question 2). Le poster ne porte ni le nom de l'espace ni une mention d'état.
5. **Palette de base :** Rosé Pine Main (2026-11-26), voir la section précédente.
6. **Générations G12 à G20 conservées**, avec la liste explicite de dépendances nouvelles (3.12). **G14 est gardé** par « Sécurité : à traiter avant G14 » : ni commit ni `switch` avant, puis relecture de 3.8 sur le diff.
7. **Le shell ne lit jamais `mpris:artUrl`** (jeton Subsonic en clair), n'affiche aucune icône de notification et rend tout texte de métadonnée en `PlainText` (3.8).
8. **Constat de sécurité hors périmètre :** le jeton Subsonic de Feishin circule en clair dans MPRIS (« Sécurité : à traiter avant G14 », ligne M8).

## Résumé

Le laptop (niri, waybar, mako, wob, fuzzel, kitty, fish, Feishin) a aujourd'hui un seul état visuel, quelle que soit la musique. Platine ajoute un shell Quickshell et un service qui suit Feishin par MPRIS, récupère la pochette sur le homelab (`wall.int.abe.lc`) et en tire deux choses :

* **le fond** : pochette floutée, grain, titre géant et pochette nette, dessinés en QML. Il sert de poster sur l'espace vide et de décor à la vue d'ensemble ;
* **une couleur d'accent**, qui colore l'anneau de focus niri, le fil et la feuille, le curseur kitty et fuzzel.

Deux surfaces nouvelles lisent cet état : **le fil**, bande de 8 px en haut de chaque écran, et **la feuille**, page de 256 px affichée par Super+B. Le principe qui les règle : l'état n'est pas un événement (04 règle 1). Au repos, une seule zone de l'écran dit « rien à faire » ou « quelque chose demande un humain ». Le reste est à la demande.

Autour du shell, deux pièces restent hors de son processus pour des raisons de sécurité : le **suiveur `platine`** (bash, seul à avoir le réseau et seul écrivain des fichiers runtime) et l'**assainisseur `platine-cover`** (oneshot isolé, seul à décoder une image venue du réseau). La contrainte qui structure le plan : **l'octet distant ne sort jamais du bac à sable**. Le shell ne charge qu'un PNG de 512 px produit par l'assainisseur et republié par `platine` après validation.

Trois mécanismes de la config conditionnent le plan (voir `laptop-ux-revamp.md`) :

* **L'impermanence.** `/` est un tmpfs de 2,8 GiB. `~/.cache` n'est pas persisté, donc le cache de pochettes meurt au redémarrage, c'est voulu.
* **import-tree.** Un nouveau module vit dans `modules/features/platine/`, est ajouté à git (`git add -N`) et à la liste de `modules/system/desktop/default.nix` dans la même génération. Les chemins contenant `_` (`_shell/`, `_policy.xml`) ne sont pas importés comme modules.
* **`inputs.wrappers`.** Il a un module `quickshell` (options `configFile`, `configDir`, `components`, `info`). Les QML sont dans le store : tout ce qui change à l'exécution passe par des fichiers lus par `FileView` ou inclus par niri, kitty et fuzzel. Après un `test` ou un `switch`, les unités utilisateur retirées tournent encore et `quickshell` n'est pas relancé de façon sûre : chaque génération concernée les arrête à la main (3.11).

## Le problème

1. **Le bureau est identique quelle que soit la musique.** La musique n'a de place qu'à l'intérieur de Feishin et dans un segment de texte de la barre.
2. **Aucune règle ne dit ce qui interrompt ni ce qui reste visible.** waybar affiche en permanence essid, piste, batterie et heure, et CPU ou RAM au-delà de 80 %. Les alertes critiques du homelab (vmalert) n'arrivent pas sur le laptop. On ne sait pas d'un coup d'œil si quelque chose demande une action.
3. **La palette est Everforest** : 11 modules lisent `_palette.nix`, d'autres l'écrivent en dur ou la tirent d'un port externe (inventaire en G12), sans distinction entre ce qui est fixe et ce qui peut bouger. Un accent venu d'ailleurs ne pourrait se brancher nulle part.
4. **Quatre démons graphiques et quatre configs** (swaybg, waybar, mako, wob) pour ce qu'un seul shell peut faire, et aucun ne sait dessiner un fil géométrique ni animer une feuille.
5. **kitty expose un socket de contrôle ouvert** (`/tmp/kitty`, arbitrage 2), que rien ne justifie.
6. **Afficher une pochette est une surface d'attaque.** Récupérer une image sur le réseau et la décoder est le chemin classique d'une compromission (décodeur C, tags non fiables, URL de pochette qui porte un jeton).

**Solution proposée :**

* **Un shell Quickshell** (fond, fil, feuille, notifications, OSD) qui ne lit que des fichiers et des PNG assainis.
* **Un suiveur `platine`** (bash) et **un assainisseur `platine-cover`** (ImageMagick réduit à JPEG et PNG, sans réseau, sans accès à `/persistent`).
* **Une palette de base statique** (`_palette.nix`) et **un accent dynamique** (teinte libre, ton verrouillé) appliqué au shell par `FileView` et à niri, kitty et fuzzel par des fichiers inclus.
* **Des replis partout** : arrêter le suiveur rend le bureau statique et complet, et le shell redémarre seul s'il plante.

## Objectifs

Chaque objectif se vérifie sur la machine. La génération concernée est entre parenthèses.

* **Un changement d'album change fond et accent en moins de 4 s.** Le poster, l'anneau niri, le curseur kitty et le prochain lancement de fuzzel suivent (G14, G15). Cinq « suivant » en une seconde donnent un seul rendu. Homelab coupé : le fond ne bouge pas, une ligne de journal, pas de boucle de relance.
* **Aucun octet distant n'est décodé hors du bac à sable.** Les sondes de G14 montrent que l'unité ne voit ni `/persistent`, ni `~/.ssh`, ni le bus de session, ni le réseau. `/tmp/kitty` n'existe plus (G12). Un test au build interdit `trackArtUrl` dans le shell. Plus aucun autre décodeur d'image distante dans le dépôt : `music-wall` est retiré (G11a).
* **Une seule zone du fil signale qu'un humain est attendu** : le coin droit, rouge ou ambre, avec la cause dans la feuille (G16, G17).
* **Super+B affiche la feuille** avec une entrée animée de moins de 400 ms. Elle se masque seule après 8 s et ne prend jamais le clavier (G17).
* **Un seul processus graphique** tient fond, fil, feuille, notifications et OSD. swaybg, mako et wob partent avec leur remplaçant (G13, G18a, G18b), waybar après une semaine sous G19 (G20).
* **Le texte courant tient 4.5:1 sur la feuille quelle que soit la pochette.** 40 pochettes sur 40 passent le test (G19).
* **Un retour arrière à chaque étape.** Chaque consommateur a un repli statique, et la génération précédente est toujours démarrable.
* **Le mode calme existe** : verre opaque, animations coupées, une touche (G19).

## Non-objectifs

* **Pas d'horloge au repos** ni dans le fil ni sur le poster (arbitrage 4).
* **Pas de variante jour** : elle demanderait un plancher de luminance, un second jeu d'alphas, six systèmes à suivre et une matrice de tests doublée. Rosé Pine Dawn la rend possible plus tard (même nommage de clés, palette propre), mais elle reste hors périmètre.
* **Pas de lanceur QML ni de verrou QML.** fuzzel garde les menus (`--dmenu` synchrone, sélecteur de partage d'écran du portail). swaylock garde son correctif d'empreinte. polkit-gnome reste : un agent Polkit est une boîte de mot de passe administrateur, à ne pas mélanger avec ce chantier.
* **Pas de contrôle dans la feuille.** Rien n'est cliquable, ni boutons, ni paroles, ni file d'attente.
* **Pas d'icônes ni d'images dans les notifications.** Comme `icons=0` de mako aujourd'hui.
* **Pas d'autre lecteur que Feishin** dans cette version (question 8).
* **Pas de changement dans les dépôts du homelab.** L'API des alertes se lit telle quelle.
* **Reporté faute de source** : soulignements de commande, coin « en direct », touche YubiKey, ne pas déranger, entrées de lanceur, VPN dans le coin droit, swaylock lisant l'accent.

## Parcours utilisateur clés

### Parcours 1 : lancer un album

* **Contexte :** session niri, Feishin ouvert, espace de travail en terminal.
* **Action :** Super+M, choisir un album.
* **Résultat :** en moins de 4 s, le poster passe en fondu à la nouvelle pochette (800 ms), l'anneau de focus, le curseur kitty et le fil prennent la couleur de l'album, et la ligne de piste du fil apparaît.

### Parcours 2 : savoir où on en est sans quitter le terminal

* **Contexte :** on code, un `nixos-rebuild` tourne dans une autre colonne.
* **Action :** Super+B.
* **Résultat :** la feuille glisse depuis le haut (260 ms), montre le nom de l'espace, la piste, l'heure et quatre lignes d'état. Le clavier reste au terminal. Elle disparaît seule après 8 s.

### Parcours 3 : une alerte critique du homelab

* **Contexte :** étiquette critique de vmalert, `for:` écoulé.
* **Action :** aucune.
* **Résultat :** le coin droit du fil devient un bloc rouge, une notification tombe sous ce coin. Super+N la ferme. Super+B affiche `■ homelab  1 critique  etcd-quorum  12 min`. À la résolution, le bloc devient blanc 60 s puis s'efface.

## Plan technique

### 3.1 Faits vérifiés le 2026-11-26

* **Versions** (`nix eval .#nixosConfigurations.thinkpad.pkgs.<attr>.version`) : quickshell 0.3.2, Qt 6.12.0, niri 26.04, waybar 0.16.0, kitty 0.51.0, fuzzel 1.15.0, mako 1.11.0, playerctl 2.4.1 (déjà dans `core/default.nix:59`), imagemagick 7.1.2-35, hanken-grotesk 0-unstable-2024-01-30, systemd 262.
* **Coût réel en disque** (clôture du paquet moins celle de `/run/current-system`) : quickshell **12,0 MiB** (1,1 GiB de clôture totale), ImageMagick réduit 7,1 MiB, hanken-grotesk 1,8 MiB. Pour comparaison : awww 9,2, matugen 11,1, eww 22,3, ironbar 148,7 MiB. waybar, mako, wob, fuzzel et swaybg sont déjà installés.
* **Qt est déjà là, mais seulement à cause de `moonlight-qt`** (`modules/flavors/gaming/default.nix:28-29`, chaîne relevée avec `nix why-depends`) : qtbase, qtdeclarative, qtwayland, qtsvg, environ 385 MiB. Sans la saveur gaming, Quickshell coûterait environ 400 MiB.
* **Quickshell 0.3.2 fournit nativement** des surfaces layer-shell et `background_effect` (flou demandé au compositeur) ; les services MPRIS, Notifications (serveur `org.freedesktop.Notifications`), Pipewire, UPower et Network ; Polkit, PAM, `session_lock` ; `Quickshell.Io` (`Socket`, `Process`, `FileView` avec `watchChanges` et `atomicWrites`, `IpcHandler` pour `quickshell ipc call`) ; `ext_workspace`, que niri implémente et qui ne connaît que les espaces, pas les colonnes. Rien n'est spécifique à niri, aucune entrée de flake n'est nécessaire.
* **Qt Quick** : `QtQuick.Effects` (MultiEffect : flou, saturation) est dans qtdeclarative 6.12.0. `qtimageformats` n'est pas dans la clôture : Qt décode JPEG, PNG, GIF, BMP et PPM, plus SVG par qtsvg.
* **ImageMagick prototypé** : politique en place, un rendu complet de fond prend 1,37 s et 136 MiB. L'histogramme d'accent sort `#FE4239` en 10 ms. Il **interprète** `%[…]` dans le texte et lit `@fichier` sans politique, mais le texte n'y passe plus dans cette version. La politique bloque PNM, SVG et MSL. Le préfixe `jpeg:` empêche le reniflage du format.
* **Feishin, MPRIS.** `mpris:artUrl` contient le jeton Subsonic en clair, sur HTTP. `xesam:album`, `xesam:albumArtist` et `mpris:trackid` sont présents. Le lecteur s'appelle `Feishin` ; Firefox en publie un aussi.
* **`albums.json`** : 760 entrées (`id artist name year plays created cover`). Les 760 `id` suivent `^[A-Za-z0-9]{22}$`. 754 `cover` suivent `^al-[A-Za-z0-9]{22}_[0-9a-f]{16}$`, les 6 autres valent `null`. `GET /wall/c/<cover>.jpg` renvoie `image/jpeg`, ~20 KiB, HSTS. `*.int.abe.lc` résout par joker vers `192.168.1.241` : la résolution d'un nom ne prouve rien.
* **niri.** `include optional=true` accepte un chemin absolu ou `~/`. Un fichier absent donne un avertissement, **un fichier invalide fait échouer le rechargement**. `place-within-backdrop` ne vaut que pour une couche `background` qui ignore les zones exclusives. La crate `niri-ipc` fournit `EventStreamState` et `WindowLayout.tile_pos_in_workspace_view` (lus dans les sources).
* **kitty.** `kill -SIGUSR1` recharge la config ; `include` développe les variables d'environnement. **fuzzel** : `include=` en chemin absolu.
* **systemd 262, unités utilisateur.** `DynamicUser=` et `IPAccounting=` sont réservés aux services système. Les options d'espace de noms impliquent `PrivateUsers=yes` (`user.max_user_namespaces = 46249`, disponibles).
* **Système de fichiers.** `/run/user/1000` est un tmpfs de 1,1 GiB. Les sources sous `/persistent` échappent à `ProtectHome=`, mais `preservation` monte par bind `~/.ssh`, `~/.gnupg`, `~/.config` et le trousseau sous `/home/abel` : ceux-là restent lisibles (ligne M1 de la section Sécurité).
* **OSD aujourd'hui.** Les touches appellent `osd-volume` et `osd-brightness` (`niri/config.kdl:135-139`), qui alimentent wob. Les deux scripts vivent dans `modules/features/wob/` et seul niri les appelle (`rg -n osd- modules`, River retiré). `makoctl dismiss` et `makoctl restore` sont sur Super+N et Super+Maj+N.

### 3.2 Architecture

```text
 Feishin ──MPRIS──┬──────────────────────────────► quickshell (un processus, service utilisateur)
                  │                                   Wall    : fond + poster, couche background
                  ▼                                   Fil     : 8 px, couche top, état niri par $NIRI_SOCKET
 platine.service (suiveur bash)                       Feuille : couche overlay, glisse, Super+B (ipc)
   │ réseau, albums.json, curl cover.jpg              Notifs  : serveur org.freedesktop.Notifications
   │ systemctl --user start --wait ...                Osd     : volume (Pipewire), luminosité (ipc)
   ▼                                                    ▲ lit seulement : cover.png, now.json, accent,
 platine-cover@<id>.service (oneshot, bac à sable)      │ ceiling, alerts.json, calm (FileView watchChanges)
   work/<id>/ : cover.png 512×512, colors, gray         │
   │                                                    │
   └─► platine valide, calcule accent et ceiling ───────┘
       et publie dans $XDG_RUNTIME_DIR/platine/ (tmp + rename)
         ├─► accent.kdl → niri (include, rechargement auto)
         ├─► kitty.conf → pkill -USR1 -x kitty
         └─► fuzzel.ini → lu au prochain lancement
 platine-alerts.timer (60 s) ── curl API d'alertes ──► alerts.json (seul fichier qu'elle écrit)
```

Le `platine-theme` de `02-theming.md` est ici le couple suiveur et assainisseur. **Un seul écrivain par fichier** : le suiveur publie tout ce que lisent le shell, niri, kitty et fuzzel (`platine calm` appelle la même fonction de publication, sous `flock`) ; `platine-cover@<id>` n'écrit que dans `work/<id>/` ; `platine-alerts` n'écrit que `alerts.json`. Le shell ne fait que lire.

**Cycle de vie du dossier.** `systemd.user.tmpfiles` crée à la connexion `%t/platine` (0700), `work/` et trois fichiers vides `accent.kdl`, `kitty.conf`, `fuzzel.ini` (type `f` : jamais écrasés). Vides, ils laissent jouer les replis du store, et fuzzel n'a jamais d'include absent. Supprimer le dossier ramène les replis jusqu'à `systemd-tmpfiles --user --create`.

**Le suiveur `platine`** (`writeShellApplication`, shellcheck au build, ne décode aucune image), séquence par changement de piste :

1. **Déclencheur.** `playerctl --player=Feishin --follow metadata --format '{{mpris:trackid}} {{status}}'` ; la ligne ne sert que de déclencheur. Debounce sans minuterie : `while read -r line; do while read -r -t 0.8 next; do line=$next; done; handle "$line"; done` (la variable `next` évite qu'un délai écoulé vide `line`). Un test au build rejoue trois lignes en 0,2 s : un seul `handle`, avec la dernière. Seul Feishin est suivi (question 8).
2. **Album.** `xesam:album` et `xesam:albumArtist` sont relus un par un dans des variables, jamais découpés sur un séparateur que le tag pourrait contenir. On ne lit **jamais** `mpris:artUrl` et on ne journalise aucune métadonnée brute. `albums.json` est mis en cache dans `%t/platine/` (1 h, ou sur un échec de correspondance, au plus une fois par 5 min ; l'URL réutilise `albums_url` et le motif curl + jq de `menus/default.nix:60-67`). Correspondance par `jq --arg` sur `artist == albumArtist && name == album`, sinon sur le nom seul s'il est unique, sinon pas d'album. `id` et `cover` sont validés par les regex de 3.1 **avant** tout usage dans un chemin ou une URL.
3. **Téléchargement** dans `%t/platine/work/<id>/cover.jpg` (de nouveau si `cover` change) : `curl --fail -sS --proto '=https' --max-redirs 0 --max-time 10 --max-filesize 2000000 -o "$dir/cover.tmp" -- "https://wall.int.abe.lc/wall/c/$cover.jpg"`. TLS vérifié, jamais `-k`. Le fichier doit commencer par `ff d8 ff`.
4. **Assainissement.** `systemctl --user start --wait platine-cover@<id>.service` (oneshot, 10 s au plus). Il n'écrit que dans `work/<id>/` : `cover.png`, `colors` (histogramme de 6 couleurs) et `gray` (histogramme de gris, 64×64). Les lignes arrivées pendant l'attente restent dans le tube ; la boucle de l'étape 1 les lit ensuite, le dernier gagne, rien à fusionner ni à relancer.
5. **Calcul et validation**, en jq dans le suiveur (jamais dans le décodeur) : `accent` (règle de 3.7, hex `^#[0-9a-f]{6}$`) et `ceiling` (formule de 3.7 sur `gray`, nombre dans [0,1] par construction). Une sortie hors format n'est pas publiée : une ligne de journal, le bureau garde l'état précédent.
6. **Publication**, dans cet ordre, chaque fichier par temporaire du même dossier puis `mv` (niri ne lit jamais un `accent.kdl` à moitié écrit : un fichier invalide fait échouer son rechargement) : `cover.png`, `ceiling`, `accent`, puis `now.json` (titre, artiste et année venus d'`albums.json`, plus le statut ; le shell recharge la pochette quand `album_id` change, donc après les autres), puis `accent.kdl`, `kitty.conf`, `fuzzel.ini` (depuis l'accent validé et l'état de `calm`) et `pkill -USR1 -x kitty`. On garde les 50 derniers dossiers `work/` (~0,5 MiB chacun, en tmpfs).

| Situation | Fond | Accent |
| --- | --- | --- |
| rien ne joue au démarrage | aplat `bg0` | repli `palette.accent` (fichiers runtime vides) |
| pause, arrêt, lecteur non Feishin, album introuvable, `cover` nul | inchangé (dernier album) | inchangé |
| homelab injoignable, rendu en échec ou plus de 10 s | inchangé, une ligne de journal | inchangé |
| `platine` arrêté | le shell garde le dernier poster | les fichiers restent jusqu'à la fin de session |

**Fichiers d'état** (`$XDG_RUNTIME_DIR/platine/`, mode 0700) :

| Fichier | Contenu | Écrivain | Lecteurs |
| --- | --- | --- | --- |
| `now.json` | `{"album_id","title","artist","album","year","status"}` | platine | shell (poster, feuille) |
| `cover.png` | PNG RGB 8 bits, 512×512, sans métadonnées, copié de `work/<id>/` | platine | shell |
| `accent`, `ceiling` | `#rrggbb` ; coefficient de plafond du fond dans [0,1] (3.7) | platine | shell |
| `accent.kdl`, `calm.kdl` (calme seulement), `kitty.conf`, `fuzzel.ini` | une à trois lignes | platine | niri, kitty, fuzzel |
| `work/<id>/` | `cover.jpg` (platine), `cover.png`, `colors`, `gray` (platine-cover@) | platine, platine-cover@ | platine |
| `alerts.json` | `{"at","ok","critical":[{"name","since"}],"warning":[…]}` | platine-alerts | shell |
| `calm` | présence = mode calme | `platine calm` | platine, shell |

La progression vient de `Mpris.position` dans le shell : elle n'est écrite nulle part.

### 3.3 Le fil

Bande de 8 px en haut de chaque sortie, couche `Top`, zone exclusive de 8 px (les fenêtres commencent à y = 8, question 6). **Aucun texte.** Chaque zone a un seul sens, et la couleur ne porte jamais seule : la forme et la position doublent (04 règle 3).

* **Bande des colonnes (y 0 à 3).** Minimap fidèle à niri : un segment par colonne de l'espace de la sortie, largeur proportionnelle à celle de la colonne, 3 px d'écart, 6 px au minimum. La colonne focalisée est en accent. Le viewport est en blanc 55 %, le reste en blanc 18 %. La visibilité vient de `tile_pos_in_workspace_view` ; sinon repli sur la colonne focalisée et les voisines qui tiennent à l'écran.
* **Ligne de piste (y 6 et 7, 2 px), écran principal seulement** (eDP-1, sinon la première sortie vivante). Piste blanc 16 %, remplissage accent jusqu'à `position / durée`. En pause : remplissage blanc 45 % figé. Rien ne joue : **rien du tout, pas même le fond** (04 règle 4). Elle s'arrête à x = W-16.
* **Coin droit « attention » (16 × 8 px, toutes les sorties).** Un seul emplacement pour tout ce qui est anormal. Il affiche la cause la plus grave, jamais un compteur.

  | État | Forme | Causes retenues pour G16 |
  | --- | --- | --- |
  | critique | bloc rouge plein 16 × 8 | alerte homelab critique après `for:` ; batterie ≤10 % en décharge |
  | avertissement | trait ambre 16 × 2 (y 6 et 7) | alerte warning ; batterie ≤20 % |
  | résolu | bloc blanc 60 s, puis rien | une cause critique vient de disparaître (« ok après le mal ») |
  | repos | rien | |

  Une alerte qui flappe n'allume pas le bloc : il faut que `for:` soit écoulé côté vmalert. Un `alerts.json` périmé (plus de 3 min) n'allume rien : L1 passe à `?` (3.4). Reporté : « homelab injoignable », qui demande de savoir qu'on devrait le joindre (SSID, `wg show` sans root). L'accent n'y est jamais utilisé, même quand la pochette est rouge : l'alerte garde sa position et sa forme.
* **Cas limites.** Une colonne : un segment pleine largeur, sans cas spécial. Au-delà de 24 colonnes : plus d'écart, gris alternés. Espace vide : un trait blanc 18 % pleine largeur (preuve que le fil existe), le poster est dessous. Plein écran : fil masqué sur cette sortie. Plusieurs écrans : un fil par sortie (`Variants { model: Quickshell.screens }`), coins dupliqués. Shell planté : un fil gelé est pire qu'un fil absent, d'où `Restart=always` (1 s).
* **Animation.** Le glissement de l'accent d'une colonne à l'autre, 120 ms ease-out (`Behavior on x`). Le reste change d'un coup. Mode calme : 0 ms.

### 3.4 La feuille

Surface de verre en couche `Overlay`, ancrée en haut avec 8 px de marge (le fil reste visible au-dessus), pleine largeur, **256 px de haut (y 8 à 264), toujours**. Seule la tonalité d'une ligne change, jamais la mise en page. Grille 1920 × 1200 : marges 64 px, trois zones de 560 px, gouttières 56 px. Quatre tailles : **96** (nom de l'espace, heure), **32** (titre), **18** (états, artiste), **14** mono (touches, temps). Polices : IBM Plex Sans (Bold 700 pour le nom de l'espace et l'heure, le 800 des maquettes n'existe pas) et IBM Plex Mono, déjà installées ; Hanken Grotesk reste au titre du poster.

* **Zone A, espace.** Nom en gras 96 px, ou le numéro s'il n'y a pas de nom. Dessous (18 px) : les autres espaces par leur nom (le point « activité » est reporté, faute de source). En bas, en mono 14 px à gris plein : `Super+O vue  Super+D lancer  Super+M albums  Super+B fermer`.
* **Zone B, piste.** Pochette 160 × 160 (`cover.png` réduite), titre 32 px sur une ligne, artiste 18 px, `album · année` 18 px en gris secondaire, trait de progression 2 px en accent, temps `2:10 / 4:46` en mono 14 px. Quand rien ne joue : pochette du dernier album à 50 % de saturation et d'opacité, titre `à l'arrêt`, ligne `dernier : Isles, Bicep, il y a 2 h`, ligne mono `Super+M  choisir un album`, pas de trait de progression.
* **Zone C, état.** L'heure en 96 px alignée à droite, puis quatre lignes de 18 px. Les lignes normales sont en `grey2`, une ligne anormale passe en `fg` avec un glyphe de forme (■ critique, ▲ avertissement) et un mot.

  | Ligne | Normal | Anormal |
  | --- | --- | --- |
  | L1 homelab | `homelab  ok` | `■ homelab  1 critique  etcd-quorum  12 min` ; `▲ homelab  2 avertissements` ; `? homelab  données périmées` (`alerts.json` de plus de 3 min) |
  | L2 réseau | `Wi-Fi maison  ·  wg0  ·  ↓ 2,4 ↑ 0,3 MiB/s` | `▲ hors ligne` (« VPN absent » reporté : handshake) |
  | L3 machine | `cpu ▂▃▅▃▂▁▂▄  ·  batterie 62 %, 3 h 10` | `▲ batterie 18 %` ; `■ batterie 6 %, 0 h 15` (contexte kube reporté, ligne M6 de la section Sécurité) |
  | L4 exceptions | vide | liste séparée par ` · ` : `redémarrage requis`, `3 notifications manquées` (les autres entrées, partage d'écran, ne pas déranger, disque, build, attendent leur source) |

  Si plus de deux alertes brûlent, L1 donne le nombre et la plus grave. La liste complète est dans Grafana.
* **Règles de contenu.** Tout est lu, rien n'est cliquable. Le squelette est fixe. Une anomalie se voit par la forme (glyphe, mot, 100 %), jamais par une couleur nouvelle : au repos deux couleurs, neutre et accent (R6). Une source muette depuis trois périodes (3 min pour `alerts.json`, relevé toutes les 60 s) passe à `?` en `grey2`, jamais à « ok ». Texte courant : 4 lignes de lecture au plus par zone.
* **Comportement.** Super+B bascule (`quickshell ipc call feuille toggle` ; niri ne voit pas le relâchement d'une touche). `keyboardFocus: None` : on lit sans quitter le terminal, donc **Échap n'est pas géré** (question 3). Masquage par un `Timer` de 8 s ; un changement de piste ou d'alerte met à jour sur place sans prolonger. Elle se ferme aussi au changement d'espace ou de focus (après 400 ms, pour ne pas se fermer à l'ouverture), lu dans l'état niri **du même processus**, et à l'ouverture du lanceur ou de la vue d'ensemble. Une seule feuille, sur la sortie focalisée. Bloquée à la capture d'écran (`block-out-from "screen-capture"`).
* **Animation.** Entrée 260 ms ease-out, puis la pochette et le texte décalés de 60 ms (total sous 400 ms), sortie 180 ms (R10 à R12). La surface n'existe que pendant l'animation et l'ouverture. Mode calme : apparition immédiate, verre opaque.
* **Données (liste complète des sources de G17).** MPRIS et `now.json` pour la piste ; `alerts.json` pour L1 ; `Network` (NetworkManager sur D-Bus : Wi-Fi, wg0, compteurs `Device.Statistics`, donc sans réseau propre) pour L2 ; `UPower` pour la batterie et `FileView` sur `/proc/stat` pour les étincelles (calculées en JS, relu par un `Timer` et `reload()` pendant que la feuille est ouverte seulement, inotify ne notifiant rien sur procfs) pour L3 ; la comparaison `/run/booted-system` contre `current-system` et le compteur de notifications manquées du shell pour L4.

### 3.5 Notifications, OSD, vue d'ensemble, lanceur

Le budget est de **trois interruptions par jour** en régime normal (04 règle 6). Au-delà, c'est la règle vmalert ou le seuil qu'on corrige, pas l'utilisateur. Tout le reste va à l'historique, jamais en popup : alerte warning, alerte résolue, changement de piste, Wi-Fi ou VPN reconnecté, build réussi dans une colonne visible, mises à jour.

| N° | Événement | Urgence | Statut dans ce plan |
| --- | --- | --- | --- |
| N1 | touche YubiKey attendue | critique, centrée | reporté (détecteur et bande blanche du fil à concevoir) |
| N2 | alerte homelab critique | critique, id = groupe Alertmanager, fermée à la résolution | **G18a** : le shell la lève lui-même depuis `alerts.json` (id = nom d'alerte), sans libnotify ni bus côté `platine-alerts` ; avant G18a, seul le coin du fil signale |
| N3 | batterie ≤7 % en décharge | critique, une fois par cycle | reporté (le coin droit du fil couvre déjà la batterie) |
| N4 | fin de commande longue hors de vue, plus de 60 s | basse ou normale | reporté (demande un canal fish ou kitty vers le fil) |
| N5 | earlyoom a tué un processus | normale | existe déjà, passe par D-Bus (G0) |
| N6 | VPN tombé plus de 30 s hors du réseau maison | basse | reporté |
| N7 | retour d'action (menu albums, capture, erreur de config niri) | basse, 3 s | existe déjà, passe par D-Bus |

* **Notifications (G18a).** `NotificationServer` du shell avec `bodyMarkupSupported: false`, `imageSupported: false`, `actionsSupported: false`, qui reproduit mako `icons=0`. En haut à droite, 16 px sous le fil, sous le coin « attention ». Trois visibles au plus, regroupées par application et titre, texte neutre sur verre dense (0.94), accent seulement sur un repère. Le contenu est le fait et la durée, sans bouton. Les critiques restent jusqu'à Super+N. Super+N ferme, Super+Maj+N rappelle (`quickshell ipc call notifs dismiss` et `restore`). Une seule appli peut tenir le nom D-Bus : mako est retiré dans la même génération (`libnotify`, donc `notify-send`, n'arrivait que par mako et passe dans le module platine). N2 est créée en interne à l'apparition d'un nom dans `alerts.json` et retirée à la résolution ; N5 et N7 arrivent par D-Bus.
* **OSD (G18b).** `Osd.qml` remplace wob. Une seule source par grandeur : le volume est lu sur Pipewire par le shell (`osd-volume` ne fait que le régler), la luminosité arrive par `quickshell ipc call osd show brightness <valeur>` depuis `osd-brightness`. Actif écran verrouillé comme aujourd'hui (`allow-when-locked`).
* **Ne pas déranger : reporté.** Ses déclencheurs (plein écran, partage d'écran) dépendent d'un événement de l'IPC niri non vérifié. La règle cible : aucun mode ne coupe N1, les autres vont à l'historique, le manuel expire après 2 h. L'état vivra dans le shell.
* **Vue d'ensemble (Super+O).** Il ne porte aucune information en plus de ce que niri affiche. Il montre le poster derrière les espaces (`place-within-backdrop`). La feuille se ferme à son ouverture.
* **Poster.** C'est `Wall.qml`, visible quand aucune fenêtre ne le couvre. Titre géant (300 px, Hanken Grotesk 900), `artiste · année` en 22 px, pochette nette 300 px en bas à droite, fond = pochette floutée, et en bas à gauche, en mono 14 px à gris plein, `Super+D lancer · Super+M albums`. Rien d'autre : pas d'heure (arbitrage 4), pas d'alerte, pas de progression. Sans pochette : le titre seul, pas d'encadré vide.
* **Lanceur (Super+D).** fuzzel. Les entrées `› albums`, `› presse-papiers` et `› nommer l'espace` existent par leurs touches. Les entrées nouvelles (`› ne pas déranger`, `› mode calme`, `› notifications`, `› vpn`, `› touches`) sont reportées. Le mode calme a sa touche (G19). Niveau 2 au plus.

### 3.6 Fond et poster en QML

`Wall.qml` est un `PanelWindow` par écran : `WlrLayershell.layer: Background`, espace de noms `platine-wall`, `exclusionMode: Ignore`. Côté niri, `layer-rule { match namespace="^platine-wall$"; place-within-backdrop true; }` fait aussi du poster le fond de la vue d'ensemble.

* **Flou.** `Image { source: cover.png; sourceSize: 240×150 }` agrandi, puis `MultiEffect { blurEnabled: true; blurMax: 64; blur: 1.0 }`. Même idée de réduction puis agrandissement qu'avec ImageMagick, sur le GPU. Le résultat est figé (`layer.enabled`) jusqu'au prochain album. La source est `file://…/cover.png?` suivi de l'`album_id` de `now.json`, avec `cache: false` : l'URL ne change pas d'un album à l'autre et Qt servirait sinon l'ancienne pochette.
* **Grain.** Une tuile de bruit de 256 px générée **au build** (`pkgs.imagemagick`, déjà dans le système, dépendance de build seulement), répétée par `Image { fillMode: Tile }` à 30 % d'opacité. Elle est figée : pas de bandes de bruit multi-fil.
* **Ton et plafond.** `MultiEffect.brightness` et `saturation`, puis un voile `bg0` dont l'opacité suit le coefficient `ceiling` calculé par `platine-cover` (3.7). La valeur se règle et se vérifie en G19.
* **Typographie.** `Text` avec `FontLoader` sur `HankenGrotesk-Black.ttf` (chemin du store). Qt passe par HarfBuzz et fontconfig : mise en forme complexe et polices de repli fonctionnent, à condition qu'une police couvre l'écriture (question 9). `fontSizeMode: Text.HorizontalFit` ajuste les titres longs. **`textFormat: Text.PlainText` est obligatoire** sur tout texte de métadonnée : sinon Qt interprète le texte riche (`<img src=…>` chargerait une image).
* **Fondu.** Deux couches dont l'opacité s'anime sur 800 ms. 0 ms en mode calme. Chaque changement d'album invalide le flou mis en cache par `xray` de niri, une fois par album : coût GPU à mesurer sur batterie.

### 3.7 Palette de base et accent dynamique

**Deux couches et un écrivain.** Le store (immuable, généré par Nix depuis `_palette.nix`) porte texte, ANSI, syntaxe, surfaces et opacités de verre, plus l'accent de repli `palette.accent`. L'état runtime (3.2) ne surcharge que l'accent et, en calme, les alphas. Chaque consommateur lit le store, puis un fichier optionnel. Fichier absent : accent de repli, le bureau est complet sans Platine (R20). Les QML reçoivent la palette par `info` (3.9).

**Palette cible dans `modules/system/systemTheme/_palette.nix`** (Rosé Pine Main, noms de clés conservés, clé `accent` ajoutée, valeurs copiées avec un commentaire d'origine, sans IFD). **Source :** `base16-schemes` 2026-01-15, `share/themes/rose-pine.yaml`, recoupé avec `kitty-themes` `rose-pine.conf` (upstream `rose-pine/kitty`) et `vimPlugins.rose-pine` 3.0.2 `palette.lua` ; seul `leaf` ne vient que de ce dernier :

| Clé | Valeur | Clé | Valeur |
| --- | --- | --- | --- |
| bg0 | `191724` (base) | red | `eb6f92` (`love`, erreurs seulement) |
| bg1 | `1f1d2e` (surface) | orange | `ebbcba` (`rose`) |
| bg2 | `26233a` (overlay) | yellow | `f6c177` (`gold`) |
| bg3 | `524f67` (`highlight_high`, 2.3:1, séparateurs seulement) | green | `95b1ac` (`leaf`, à la place de `pine` `31748f`, 3.4:1 : 7.7:1) |
| fg | `e0def4` (`text`, 13.4:1) | aqua, blue | `9ccfd8` (`foam`, 10.4:1) |
| grey0 | `6e6a86` (`muted`, commentaire, 3.4:1) | purple | `c4a7e7` (`iris`, 8.4:1) |
| grey, grey2 | `908caa` (`subtle`, secondaire, 5.5:1) | **accent** (repli) | `c4a7e7` (`iris` : L 0.78, C 0.095, 8.4:1 sur bg0, 3.9:1 sur fond plafonné) |

`ansi` (fichier kitty officiel `rose-pine.conf`, sauf le vert) : `26233a eb6f92 95b1ac f6c177 9ccfd8 c4a7e7 ebbcba e0def4 6e6a86 eb6f92 95b1ac f6c177 9ccfd8 c4a7e7 ebbcba e0def4`. Le vert officiel (`pine`, 3.4:1 sur `191724`) est remplacé par `leaf` (7.7:1), écart assumé ; le noir officiel `26233a` est à 1.2:1 sur bg0, comme dans le thème officiel (invisible comme texte, utile en fond). `grey` et `grey2` sont une seule valeur.

**Surfaces dynamiques et statiques.** Une surface est dynamique si c'est un signe d'état peu dense (anneau, progression, curseur) et si un rechargement ne perturbe pas une lecture. Tout ce qui est lu (syntaxe, ANSI, diff, erreur) est fixe : le vert d'un `git diff` ne dépend pas de l'album.

| Surface | Classe | Mécanisme |
| --- | --- | --- |
| niri : anneau de focus actif | dynamique | `include optional=true` de `accent.kdl` après `layout{}` ; un re-parse de config |
| shell : colonne focalisée du fil, progression, trait de la feuille | dynamique | `FileView { path: "…/accent"; watchChanges: true }` ; texte sur accent = `bg0` |
| fuzzel : `prompt`, `match`, `selection-match` | dynamique | `include=` de `fuzzel.ini`, relu à chaque lancement |
| kitty : curseur, `active_border_color` | dynamique | `include` de `kitty.conf` + SIGUSR1 (arbitrage 2) |
| fond d'écran | dynamique | poster QML, plafonné |
| fish, starship, nvim, tmux, atuin, btop, `LS_COLORS`, GTK, curseur souris | statique | store ; la syntaxe est de l'information |
| tuigreet, console Linux | statique | `console.colors = palette.ansi` |
| swaylock | statique (G12) | l'accent runtime est reporté |

**Extraction de l'accent, sans matugen.** `platine-cover` sort les 6 couleurs dominantes de la pochette (`-resize 64x64 -colors 6`, histogramme avec la proportion de chacune, fichier `colors`). Un `jq` d'environ 25 lignes, dans le suiveur, choisit le candidat puis applique le clamp. Règle de choix provisoire : écarter les candidats de chroma OKLCH sous 0.035 ou de proportion sous 1 %, garder celui qui maximise proportion × chroma. Elle remplace le score Material de matugen et **doit être validée sur de vraies pochettes** : seules des images synthétiques ont été essayées. Cas à y tester : pochette grise ou blanche (repli ; matugen aurait renvoyé le bleu `#4285f4`), pochette noir et blanc avec un petit logo rouge (on garde le logo), pochettes à deux grandes zones de teinte. Un `checkPhase` couvre des couleurs connues.

**Clamp en OKLCH, teinte libre et ton verrouillé :**

```text
(L_s, C_s, h) = oklch(source)
si C_s < 0.035 : accent = palette.accent                    # pochette achromatique
sinon          : accent = gamut_map(L = 0.78, C = clamp(C_s, 0.06, 0.13), h)
garde-fous     : WCAG(accent, bg0) >= 3 et WCAG(accent, fond plafonné) >= 3 ; sinon L += 0.02 (max 0.88)
```

`gamut_map` réduit C à L et h constants, par dichotomie en 12 pas, jusqu'à entrer dans sRGB. Le `checkPhase` fixe au moins 6 vecteurs (hex en entrée, accent attendu : gris, blanc, noir, rouge saturé, bleu, jaune), calculés une fois par une implémentation de référence indépendante (CSS Color 4).

Mesuré à L = 0.78 : accent:`bg0` entre 8.3 et 9.3 selon la teinte, accent:fond plafonné (Y 0.08) entre 3.8 et 4.3, texte `bg0` sur accent entre 8.3 et 9.3 (balayage de la teinte par pas de 10°, C = 0.06 et 0.13). L'accent n'est jamais une couleur de texte courant. Pas d'interpolation : le rechargement est un saut, coordonné avec le fondu du fond (R12). Replis : pochette absente ou assainisseur en erreur : fichiers d'accent supprimés, le store fournit `palette.accent`. Aligner l'accent sur la couleur de base la plus proche a été écarté (Alternatives).

**Décision sur `love` et le plafond de chroma (2026-11-26) : le plafond reste à C 0.13, L 0.78.** `love` (`#eb6f92`, L 0.70, C 0.156) est plus saturé que l'accent, mais à L 0.78 la teinte de `love` (h 4°) ne dépasse pas C 0.136 dans sRGB : relever le plafond n'a pas de sens, et l'abaisser sous 0.13 appauvrirait l'accent sans rien corriger. `love` est **réservé aux erreurs** : rouge ANSI, diff supprimé, `text-wrong` de swaylock, coin d'alerte critique du fil. Ni l'accent de repli, ni un décor, ni un état normal ne l'utilisent. Le rouge d'erreur est donc la couleur la plus saturée de l'écran, ce qui est voulu. Une pochette rose ou rouge (h 340° à 20°) donne un accent proche de `love` mais plus clair (L 0.78 contre 0.70) ; l'alerte reste portée par sa forme (le coin) et non par la teinte seule.

**Contraste sur le verre.** Le flou ne réduit pas les extrêmes d'un aplat, le pire cas est donc l'aplat.

1. **Le plafond du fond (invariant n° 1).** Le fond n'existe que **plafonné** (p99 de Y ≤ 0,08, soit ~`#505050`) ou en aplat `bg0`. Jamais de pochette brute derrière du texte. Formule : `g = min(1, (0.08 / Y_p99)^(1/2.4))`. `platine` calcule `g` en jq (percentile 99 de la luminance, linéarisée, lue dans l'histogramme `gray` de `platine-cover`) et l'écrit dans `ceiling` ; le shell l'applique. Si le calcul échoue, aplat `bg0`.
2. **Les verres.**

| Surface | opacité | `fg` / secondaire, fond plafonné | `fg` / secondaire, blanc brut |
| --- | --- | --- | --- |
| Feuille | **0.70** | 11.0 / 4.5 | 4.9 / 2.0 |
| Lanceur fuzzel | **0.84** | 12.2 / 5.0 | 8.2 / 3.4 |
| Notifications du shell | **0.94** | ~12.9 / ~5.3 | ~11.4 / ~4.7 |
| kitty `background_opacity` | **0.88** | 12.5 / 5.1 | 9.4 / 3.9 |

Règles : **jamais d'alpha sur du texte**, on utilise les gris pleins (`grey2`). Les maquettes atténuaient le texte par alpha (`.45` donne 3.0:1) : c'est un défaut à corriger. Le texte `fg` des maquettes (`#f3f1ec`) devient `#e0def4`, l'emphase passe par la taille et le poids. Le commentaire (`grey0`, 2.8 à 3.3:1 sur les verres plafonnés) ne passe 4.5:1 sur aucun verre : placeholders et éléments désactivés seulement. Le secondaire (`grey2` = `subtle`) passe 4.5:1 sur la feuille plafonnée avec 0.01 de marge : relever l'opacité de la feuille si G19 le contredit. kitty à 0.88 n'est valable que tant que le plafond est la règle. Les blur `saturation 1.5` et `noise 0.04` des maquettes sont conservés : ils ne changent pas la luminance.

**Mode calme (G19).** Trois réglages, un seul écrivain :

* verre : `calm.kdl` (include en dernier) coupe le blur des règles kitty et fuzzel ; `fuzzel.ini` passe à 0.95-1.0 ; `kitty.conf` runtime passe `background_opacity 1.0` (SIGUSR1) ; le shell, qui lit `calm`, passe ses verres à 0.95-1.0. Un seul écrivain : `platine calm` écrit `calm` puis lance la publication de 3.2 sous `flock`, qui régénère ces trois fichiers ;
* animations : `animations { off }` dans `calm.kdl`, fondu et glissement du shell à 0 ms ;
* fond : coupe franche. Le fil devient plein pour indiquer le mode.

### 3.8 Sécurité

**Menace.** Une pochette ou des tags piégés (fichiers Soulseek importés par beets, serveur `wall` compromis, réseau local hostile si le TLS cédait). Un décodeur compromis ne doit lire aucun secret (`/persistent`, `~/.ssh`, `~/.gnupg`, trousseau), n'ouvrir aucun socket (bus de session, Wayland, gpg-agent), ne rien exfiltrer, et ne rien laisser que ses sorties.

**`DynamicUser=` est impossible** en unité utilisateur. Le remplacent : `PrivateUsers=yes` (implicite), la séparation des rôles en trois unités, et un système de fichiers construit par liste blanche.

`platine-cover@.service` (une instance par id d'album, oneshot, la seule unité qui décode) :

```text
UMask=0077  NoNewPrivileges=yes  PrivateUsers=yes  Environment=MAGICK_THREAD_LIMIT=1 OMP_NUM_THREADS=1 HOME=/nonexistent
ProtectSystem=strict  ProtectHome=tmpfs  BindPaths=%t/platine/work/%i  InaccessiblePaths=/persistent -/mnt -/media
PrivateTmp=yes PrivateDevices=yes PrivateIPC=yes PrivateNetwork=yes  RestrictAddressFamilies=none
ProtectKernelTunables=yes ProtectKernelModules=yes ProtectKernelLogs=yes ProtectControlGroups=yes
ProtectClock=yes ProtectHostname=yes ProtectProc=invisible ProcSubset=pid
RestrictNamespaces=yes RestrictRealtime=yes RestrictSUIDSGID=yes LockPersonality=yes MemoryDenyWriteExecute=yes
SystemCallArchitectures=native  SystemCallFilter=@system-service
SystemCallFilter=~@privileged @mount @debug @cpu-emulation @obsolete @raw-io @reboot @swap @module @clock
MemoryMax=256M MemorySwapMax=0 TasksMax=4 CPUQuota=100% RuntimeMaxSec=10 LimitCORE=0 LimitFSIZE=4M LimitNOFILE=32
```

* **`platine.service`** (suiveur : réseau et bus, aucun décodage) : `NoNewPrivileges`, `ProtectSystem=strict`, `ReadWritePaths=%t/platine`, `InaccessiblePaths=/persistent`, `PrivateTmp=yes`, `RestrictAddressFamilies=AF_UNIX AF_INET AF_INET6`, `MemoryMax=128M`.
* **`quickshell.service`** : `Restart=always`, `RestartSec=1`, `NoNewPrivileges`, `PrivateNetwork=yes`, `InaccessiblePaths=/persistent`, `ProtectHome=read-only`, `ReadWritePaths=%C/quickshell` (cache QML). Il n'a besoin d'aucun réseau : alertes et pochettes arrivent par des fichiers, NetworkManager se lit sur D-Bus. Il garde le bus de session complet, parce qu'il en est le serveur de notifications.

**Limites connues.** Pour `platine` et `quickshell`, qui tiennent le bus de session, ce durcissement protège des accidents, pas d'un processus compromis. Les limites et les correctifs prévus sont dans « Sécurité : à traiter avant G14 », qui garde G14.

**Politique ImageMagick** (`_policy.xml`, réduite, à retester) : lecture `JPEG`, écriture `PNG` et `PNG24`, `HISTOGRAM` et `INFO` ; ni `CAPTION`, ni lecture PNG, ni freetype. Ressources : `thread 1`, `memory 256MiB`, `area 16MP`, `disk 0`, `time 20`. Aucun délégué, aucun filtre, `path @*` refusé. La pochette est toujours ouverte avec le préfixe `jpeg:`. Texte complet à l'élément 64.

**Ce que le shell décode.** Seulement `cover.png`, la tuile de grain et les polices du store. **Il ne lie jamais `MprisPlayer.trackArtUrl`** : Qt irait chercher l'URL en HTTP, avec le jeton, et décoderait l'image distante dans le processus le plus exposé. Un test au build l'impose : `! grep -rn trackArtUrl _shell/`. Les notifications n'ont ni icône ni image (`image-data` et `image-path` ne sont pas décodés), et leur texte est en `PlainText`.

**Texte des métadonnées.** Les tags sont non fiables. Le suiveur nettoie ce qui entre dans `now.json` : caractères de contrôle C0 et C1 et marques bidi (U+202A à U+202E, U+2066 à U+2069) supprimés, 120 caractères au plus. Les valeurs passent par `jq --arg`, jamais par `sh -c`, `eval`, un nom d'unité ou un fichier de config : seuls des hex validés entrent dans `accent.kdl`, `kitty.conf` et `fuzzel.ini`.

**Réseau limité au homelab.** `IPAddressAllow=` et `IPAddressDeny=` reposent sur des programmes BPF de cgroup que le gestionnaire utilisateur ne peut pas charger : **en unité utilisateur ils sont au mieux ignorés** (à vérifier en G14), et ne doivent pas être présentés comme une protection. La limite réelle est structurelle : le décodeur et le shell n'ont **aucun** réseau, et le suiveur ne parse que du JSON et ne construit ses URL qu'avec un hôte fixe et des identifiants validés. Si la relecture juge cela insuffisant, l'option est un service système `DynamicUser=yes` avec `IPAddressAllow=192.168.1.241` pour le téléchargement.

**Risque restant.** Une pochette piégée doit d'abord exploiter libjpeg-turbo ou ImageMagick dans `platine-cover`, où elle reste enfermée : sans réseau, sans socket, sans `~`, avec 256 MiB et 10 s. Pour atteindre le shell, il faudrait une **deuxième** faille, dans libpng côté Qt, déclenchée par un PNG que le décodeur compromis aurait forgé. Sans compromission, l'attaquant ne contrôle que la valeur des pixels d'un PNG de 512×512, pas sa structure. Le shell est un gros processus Qt et JS qui tient le bus de session. Une faille dans son traitement des notifications D-Bus, venue d'une appli locale, reste hors de portée de ce plan, comme avec mako aujourd'hui.

**kitty.** Le socket `/tmp/kitty` est supprimé (arbitrage 2). Si kitty a besoin de la télécommande pour autre chose, elle reviendra en `socket-only` dans `$XDG_RUNTIME_DIR`, jamais dans `/tmp`.

**Relecture obligatoire avant le commit et le `switch` de G14**, sur le diff, en plus de « Sécurité : à traiter avant G14 » :

1. la politique ImageMagick, `jpeg:` partout, la sortie `png24` de taille fixe ;
2. l'efficacité réelle des bacs à sable, mesurée (`systemd-analyze --user security`, sondes de G14) ;
3. chaque endroit où une métadonnée touche QML (`PlainText`), jq, un nom de fichier ou un fichier de config ;
4. les regex d'`id` et de `cover`, la construction de l'URL, le TLS (quelle AC signe `wall.int.abe.lc`, et si l'épinglage vaut sa maintenance) ;
5. le shell : pas de `trackArtUrl`, pas d'icône de notification, `PrivateNetwork`, et ce qu'il fait du bus (pas de filtrage par `xdg-dbus-proxy`, puisqu'il est le serveur de notifications) ;
6. la règle d'accent : une valeur hors `^#[0-9a-f]{6}$` casserait niri dans `accent.kdl` et injecterait une directive dans `kitty.conf`.

### 3.9 Le framework : Quickshell

**Pourquoi pas waybar pour le fil.** Le fil fait 8 px de géométrie sans texte : des segments proportionnels aux colonnes niri, un viewport, des pointillés, une progression. waybar n'affiche que des widgets texte GTK : pas de largeur au pixel, pas de colonnes dans `niri/workspaces`, un `exec` par seconde pour la progression.

| | Quickshell | eww | ironbar | AGS/Astal |
| --- | --- | --- | --- | --- |
| Ajout réel | 12 MiB (Qt déjà là) | 22 MiB | 149 MiB | hors nixpkgs (entrée de flake) |
| niri | IPC par `Socket` + JS ; `ext_workspace` ; qml-niri en option | script de reconstruction d'état | module espaces natif | à écrire |
| Fil géométrique | rectangles et animations QML | boîtes CSS, animation limitée | non | oui |
| Notifications | serveur natif | non | client de swaync seulement | oui |
| Poster avec flou et texte | oui | non | non | partiel |
| Feuille animée | transitions QML | révélateurs seulement | non | oui |

**Retenu : Quickshell**, le seul qui couvre fond, fil, feuille, notifications et OSD dans un processus, pour 12 MiB dans l'état actuel du système. eww et ironbar laisseraient mako, wob et un outil de fond en place. AGS ajouterait une entrée de flake et GJS.

**Ce qu'il remplace :** swaybg, waybar (barre et feuille), mako, wob. **Ce qu'il ne remplace pas :**

* **fuzzel**, parce que `menu-albums`, `menu-clipboard` et `menu-name-workspace` utilisent `fuzzel --dmenu` et que le sélecteur de partage d'écran du portail aussi. Un lanceur QML demanderait de recréer un dmenu synchrone derrière `quickshell ipc`, avec un retour par fichier : plus de code que fuzzel n'en coûte (0 MiB) ;
* **swaylock**, pour son correctif d'empreinte : `session_lock` et PAM existent dans Quickshell, mais remplacer le verrou n'apporte rien et peut le casser sans bruit ;
* **polkit-gnome**, pour l'instant.

**Intégration niri.** `Socket { path: Quickshell.env("NIRI_SOCKET") }` : on écrit `"EventStream"` puis on lit des lignes JSON, et un `NiriState.js` d'environ 90 lignes recopie `EventStreamState` de `niri-ipc` (espaces, fenêtres, `pos_in_scrolling_layout`, `tile_size`, `tile_pos_in_workspace_view`). Les actions passent par un second `Socket`. qml-niri donnerait ces données toutes prêtes, au prix d'un plugin C++ à construire contre le Qt de nixpkgs : pas retenu, repli si le JS se révèle fragile. Un test unitaire au build, sous `node` (`nativeCheckInputs`, jamais dans le système), rejoue un enregistrement de `niri msg --json event-stream` (fichier fixe) dans `NiriState.js` et compare l'état obtenu. Il ne détecte pas un changement de protocole : la garde réelle est à l'exécution (champ absent ou inconnu : journalisé, repli sur la colonne focalisée).

**Empaquetage.** `packages.quickshell = inputs.wrappers.wrappers.quickshell.wrap { inherit pkgs; configDir = <dossier du store>; }`. Les QML vivent dans `modules/features/platine/_shell/`. Les valeurs de Nix (chemin d'état, polices, tuile de grain, palette) arrivent par l'option `info` du wrapper : un singleton `NixInfo`, importé par `import NixInfo` depuis `QML2_IMPORT_PATH`. Pas de `Config.qml` généré : il serait absent de `_shell/` et casserait le rechargement à chaud. Pour développer : `QML2_IMPORT_PATH=<celui du service> qs -p ~/config/modules/features/platine/_shell` (chemin exact relevé en G13). Les QML du store ne changent jamais et `restartTriggers` ne garantit pas de relance pour une unité utilisateur : après un `test` ou un `switch`, `systemctl --user daemon-reload && systemctl --user restart quickshell` (3.11).

**Binds.** Le binaire `qs` du PATH n'est pas enveloppé et ne trouve aucune instance : tout appel passe par `quickshell ipc call` du paquet enveloppé, injecté dans `niri/default.nix` par un placeholder `@quickshell@` du `replaceStrings`, comme `@menu-albums@`, et par `runtimeInputs` pour les scripts (à vérifier en G13 : `--path` accepté avec `ipc`). Super+B : `ipc call feuille toggle`. Super+N et Super+Maj+N : `ipc call notifs dismiss` et `restore`. `osd-brightness` appelle `ipc call osd show brightness <valeur>`, `osd-volume` règle seulement le volume.

### 3.10 Accent hors du shell

Les chemins absolus supposent `users.users.abel.uid = 1000`, fixé en G12 (`modules/system/core/user.nix`). Chaque include est optionnel ou tolère un fichier absent.

1. **niri** : `include optional=true "/run/user/1000/platine/accent.kdl"` après `layout {}`, puis `calm.kdl` en dernier. Le fichier contient `layout { focus-ring { active-color "#rrggbb"; } }`. `niri validate` au build passe avec un include absent (avertissement).
2. **kitty** : `include ${XDG_RUNTIME_DIR}/platine/kitty.conf` (`cursor`, `active_border_color`, plus `background_opacity 1.0` en calme) et `pkill -USR1 -x kitty`. Aucun socket.
3. **fuzzel** : `include=/run/user/1000/platine/fuzzel.ini` dans `[main]`, qui contient `[colors]` (`match`, `prompt`, `selection-match`). Lu à chaque lancement. Le fichier existe toujours, vide au pire (tmpfiles, 3.2) ; à tester en G12 avec un `include=` de test vers un fichier vide.
4. **Shell** : `FileView` sur `accent`, `ceiling`, `now.json`, `alerts.json` et `calm`. Ni `accent.css` ni `mako.ini`.

### 3.11 Étapes

Mêmes règles que `laptop-ux-revamp.md` 3.11 : une génération par étape, `build`, `test`, `switch`, une journée d'usage normal avant la suivante, un commit par génération avec ses seuls fichiers. Chaque bloc Vérification inclut les points `[Gn]` de « À vérifier », tranchés et notés dans le commit. swaybg, mako et wob partent avec leur remplaçant (deux serveurs ne coexistent pas) ; seul waybar attend une semaine.

**Unités utilisateur retirées.** `nixos-rebuild test` et `switch` ne les arrêtent pas : swaybg, mako, wob et waybar tournent jusqu'à la reconnexion. Après chaque `test`, avant les vérifications : G13 `systemctl --user stop swaybg`, G18a `stop mako`, G18b `stop wob`, G20 `stop waybar`, puis `systemctl --user daemon-reload && systemctl --user restart quickshell`. Après un `--rollback` : reconnexion.

Retour arrière commun : `nixos-rebuild switch --rollback`, puis reconnexion.

| N° | Contenu | Critère de passage |
| --- | --- | --- |
| G12 | palette Rosé Pine Main (tranchée), palette de base statique, accent de repli, uid 1000, dossier runtime (tmpfiles), includes niri, retrait du socket kitty | un `accent.kdl` écrit à la main change l'anneau ; `/tmp/kitty` n'existe plus |
| G13 | Quickshell et fond statique (remplace swaybg) | fond visible, vue d'ensemble comprise ; RSS et CPU au repos mesurés (cible 0 %) |
| G14 | suiveur, assainisseur et poster par album (**gardé par « Sécurité : à traiter avant G14 »**) | album lancé : poster en fondu sous 4 s ; sondes refusées |
| G15 | accent dans niri, kitty, fuzzel | tout suit l'album en moins de 4 s |
| G16 | fil et alertes | un segment par colonne ; coin droit allumé par une alerte de test |
| G17 | feuille (Super+B) | entrée animée sous 400 ms ; masquage à 8 s |
| G18a | notifications (remplace mako) | `notify-send` s'affiche ; le shell tient le nom D-Bus |
| G18b | OSD (remplace wob) | volume et luminosité s'affichent, écran verrouillé compris |
| G19 | calme et test de contraste | 40 pochettes sur 40 passent ; calme on/off sans relance |
| G20 | retrait de waybar, après une semaine sous G19 sans rouvrir la barre | plus rien n'appelle `waybar` |
| Après G20 | Firefox et GTK selon la palette | une semaine sous G20 |

### 3.12 Dépendances nouvelles

| Nom | Attribut nixpkgs | Pourquoi | Ajout réel | Génération |
| --- | --- | --- | --- | --- |
| rose-pine (nvim) | `vimPlugins.rose-pine` (vérifié : `vimplugin-rose-pine-3.0.2-unstable-2026-05-15`) | thème nvim, `variant = "main"`, remplace `vimPlugins.everforest` | négligeable | G12 |
| Quickshell 0.3.2 | `pkgs.quickshell` (via `inputs.wrappers.wrappers.quickshell`) | fond, fil, feuille, notifications, OSD | 12 MiB (Qt fourni par moonlight-qt) | G13 |
| Hanken Grotesk | `pkgs.hanken-grotesk` | titre du poster | 1,8 MiB | G14 |
| ImageMagick réduit + politique | `pkgs.imagemagick_light.override { … }` | assainir la pochette, histogramme, plafond | 7,1 MiB | G14 |

Retirés au fil des générations : swaybg (G13), mako (G18a), wob (G18b), waybar (G20). Ne s'ajoutent pas au système : `nodejs` (test de rejeu, build seulement) et `grim` (captures manuelles de G13 et G19, par `nix shell`). Pas ajoutés : awww, matugen, fil Rust et ses crates, freetype dans ImageMagick. Déjà présents et réutilisés : `playerctl`, `curl`, `jq`, `coreutils`, `pkgs.imagemagick` (build seulement, tuile de grain). `adw-gtk3` 6.5, `bibata-cursors` 2.0.7 et le thème Firefox appartiennent à la génération « Ensuite ».

### 3.13 Risques

* **Un seul processus pour tout.** Une fuite mémoire ou un plantage QML touche toutes les surfaces à la fois : fond, fil, feuille, notifications, OSD. Mitigation : `Restart=always` (1 s), mesure du RSS en G13 et G18a, `MemoryMax` fixé d'après ces mesures. Pendant le redémarrage, les notifications reçues sont perdues.
* **Qt coûte environ 400 MiB le jour où `moonlight-qt` part.** Il n'est aujourd'hui dans le système que par la saveur gaming. À décider en connaissance de cause (question 10).
* **ImageMagick reste un décodeur C.** Le plan B est un outil Rust (`image` limité à jpeg et png, `zune-jpeg`, ~3 MiB, ~80 lignes, accent compris, mémoire sûre) qui le remplacerait sans rien changer d'autre.
* **`NiriState.js` recopie à la main la logique d'`EventStreamState`.** Un changement de l'IPC de niri le casse sans bruit : le test de rejeu est obligatoire, à réenregistrer à chaque montée de niri. qml-niri est le repli.
* **Le choix d'accent n'est plus celui de matugen** et n'a été essayé que sur des images synthétiques. Validation sur de vraies pochettes en G14, puis sur 40 en G19.
* **Le shell tient le bus de session** et le nom `org.freedesktop.Notifications`. Deux serveurs en même temps perdent des notifications : un seul actif par génération.
* **Le plafond du fond dépend d'effets GPU** (MultiEffect) qu'on ne peut pas mesurer dans le shell : seul le test de G19, par captures, le prouve.

## Alternatives envisagées

* **B. eww, ironbar, AGS/Astal.** eww (334 MiB de clôture) demande de reconstruire l'état niri en shell et jq et laisse mako, wob et un outil de fond. ironbar ajoute 149 MiB. AGS n'est plus empaqueté et ajouterait une entrée de flake et GJS.
* **C. Un assainisseur en Rust, vips ou Pillow.** vips pèse 280 MiB sans être plus sûr, Pillow n'apporte rien en sûreté. Le Rust reste le plan B (3.13).
* **D. Stylix.** Il donnerait `rose-pine` gratuit et GTK, Firefox et nvim en une option. Ses cibles posent `programs.<app>.*` et n'atteignent pas les paquets enveloppés, il ne couvre ni niri ni atuin, et il ajouterait un second propriétaire sur `console.colors` et `GTK_THEME`. Les hex ont été vérifiés contre le YAML base16 et copiés dans `_palette.nix`.
* **E. Accent aligné sur l'accent de base le plus proche.** Erreur de teinte moyenne 15,1°, jusqu'à 48°. Mesuré avec la base Dragon, non refait pour Rosé Pine : trois teintes sur sept (cyan, bleu, violet) donnent un anneau quasi gris (C 0.025 à 0.033).
* **H. Kanagawa Dragon, second de la décision de palette.** Fond neutre (C 0.003), accents ternes (C moyenne 0.050), commentaire à 4.2:1, `fg:bg` 10.8 ; mais 3 ports officiels sur 12, ni Firefox ni GTK, et un `.xpi` Firefox impossible à construire depuis la palette. Valeurs mesurées, retenues en repli : bg0 `#181616`, fg `#c5c9c5`, grey0 `#737c73`, grey2 `#a6a69c` (7.3:1), accent `#c8c093` (9.8:1). Rejeté : le propriétaire a préféré les ports officiels et la variante claire à la neutralité du fond.
* **F. kitty par `allow_remote_control socket-only` et mot de passe limité à `set-colors`.** Les couleurs seraient poussées à chaud sans perdre celles posées par une appli, mais une surface de contrôle resterait ouverte (socket 0600 dans `%t` ; `socket-only` ferme le canal tty). Rejeté par l'arbitrage 2 ; si SIGUSR1 perd des couleurs d'applis, la question se rouvre.
* **G. Service système avec `DynamicUser` pour le téléchargement** : `IPAddressAllow=192.168.1.241` y fonctionne, au prix d'un service système qui écrit dans la session de l'utilisateur. Gardé en réserve (3.8). **ntfy pour les alertes** : push instantané, mais il faut un service dans le cluster ; le poll de 60 s suffit tant qu'aucun téléphone ne reçoit les mêmes alertes (question 7).

## Exigences non fonctionnelles

* **Sécurité.** Voir 3.8 : décodage dans une unité sans réseau ni accès aux données ; shell sans réseau ; `trackArtUrl` interdit au build ; notifications sans image ; texte en `PlainText` ; `/tmp/kitty` supprimé ; hex d'accent revalidé ; TLS toujours vérifié.
* **Performance.** Assainisseur : quelques dizaines de ms par pochette, plafond 256 MiB et 10 s. Suiveur : 128 MiB au plus. Shell : RSS mesuré en G13, CPU de 0 % au repos visé (un `Timer` d'une seconde pendant la lecture seulement), fond figé entre deux albums. Dossiers `work/` : 50 au plus (~25 MiB de tmpfs).
* **Fiabilité.** Toute écriture est atomique. Chaque consommateur a un repli statique. Le shell redémarre en 1 s. Une source muette depuis trois périodes s'affiche `?`, jamais « ok ».
* **Accessibilité.** Texte courant à 4.5:1 au moins, 96 px à 3:1, composants non textuels à 3:1. Une anomalie se voit par un glyphe et un mot, pas par la couleur seule. Le mode calme existe pour qui supporte mal le verre ou le mouvement.

## Questions tranchées

Le plan détaillé applique les réponses recommandées (entre parenthèses), toutes réversibles. Plus aucune question n'est ouverte : la palette est tranchée (Rosé Pine Main, en tête de document).

1. **Palette de base :** Rosé Pine Main, tranchée le 2026-11-26 (« Décision : Rosé Pine Main »). Firefox : le thème AMO officiel Rosé Pine, signé, installé comme l'actuel `.xpi` ; l'option (b), le thème sombre intégré avec `ui.systemUsesDarkTheme`, est écartée.
2. **L'heure au repos.** Elle n'est que dans la feuille. Avec QML, une heure sur le poster ne coûte plus rien ; une heure de 14 px dans le coin droit du fil casserait « un coin = une anomalie ». La laisser dans la feuille seule, ou l'ajouter au poster ? (Feuille seule.)
3. **Échap sur la feuille.** Sans focus clavier, Échap ne marche pas. Avec un focus à la demande, la feuille avalerait la frappe pendant 8 s. (Super+B plus temporisation de 8 s.)
4. **Alerte critique pendant un film en plein écran.** La laisser passer (corps masqué en partage), ou la retenir jusqu'à la sortie et ne garder que le coin rouge ? (La laisser passer.) À trancher avec la détection du plein écran, qui est reportée.
5. **Dernier album au repos.** Le fond reste sur le dernier album après une nuit de veille, mais pas après une déconnexion ni un redémarrage (arbitrage 1 : retour à l'aplat `bg0`). Préférer un retour neutre après 30 min d'arrêt, ou persister un seul `last.json` / lire `getAlbumList2 recent` de Navidrome au démarrage ? (Garder le dernier album, ne rien persister.)
6. **Zone exclusive de 8 px.** Le fil réserve 8 px en haut, sinon il recouvre la première ligne des terminaux. (Réserver.)
7. **Source des alertes du laptop.** Poll de l'API vmalert ou Alertmanager toutes les 60 s (rien à déployer, jusqu'à 1 min de retard), ou `ntfy subscribe` (push, un service ntfy dans le cluster) ? Et l'URL exacte, à relever sur nuc1. (Poll.)
8. **Autres lecteurs.** Feishin seulement, ou aussi Firefox (YouTube) ? Le MPRIS du shell les voit tous : il faudrait filtrer, et il n'y aurait pas d'`albums.json` pour valider la pochette. (Feishin seulement.)
9. **Écritures hors latin.** Installer une police CJK (Noto, ~100 MiB), ou laisser le repli de fontconfig ? Qt sait mettre en forme ces écritures, il lui faut une police qui les couvre. (Repli de fontconfig, à juger sur un album japonais.)
10. **`moonlight-qt` reste-t-il sur le laptop ?** Sinon Quickshell coûte environ 400 MiB de Qt. (Il reste : sinon, réévaluer le choix de framework avant G13.)

## À vérifier

Tout ce qui n'a pas été lu ou mesuré dans la version installée. Chaque point est tranché dans la génération indiquée.

* [G12] `niri validate` au build avec un `include optional=true` d'un fichier absent (attendu : avertissement).
* [G12] fuzzel accepte un `include=` vers un fichier vide ; `systemd-tmpfiles --user --create` crée `%t/platine` et ses fichiers vides.
* [G12] Rien en dehors du dépôt n'utilise `/tmp/kitty` : `rg -n 'kitty @|/tmp/kitty|KITTY_LISTEN_ON' ~/.config ~/.local/bin` avant le retrait.
* [G12] Rosé Pine Main à l'œil dans nvim et kitty : fond violet (C 0.025) sur l'écran réel ; vert ANSI (`leaf` `#95b1ac`) lisible dans `git diff` et `ls` ; `love` seul rouge de l'écran ; le curseur kitty officiel (`#524f67`, 2.3:1) remplacé par l'accent de repli ; identifiant du thème AMO Rosé Pine à relever.
* [G13] Le blend du compositeur se fait en espace encodé ou linéaire : en linéaire, tous les composites de 3.7 seraient plus clairs. Mesure par capture d'un pixel.
* [G13] RSS et CPU au repos du shell ; `kill -9` relancé en 1 s ; `layer-rule` de niri par espace de noms (`platine-wall`, la feuille) ; quelle couche niri dessine dans la vue d'ensemble ; chemin du singleton `NixInfo` ; `quickshell --path X ipc call …` accepté ; `comm` réel de quickshell pour earlyoom.
* [G13] `background_effect` de Quickshell accepté par niri 26.04 (flou de la feuille et du lanceur) ; fusion de `background-effect` entre `window-rule` quand `calm.kdl` le redéfinit en dernier (G19).
* [G14] `Position`, `Seeked` et la période de mise à jour de `Mpris.position` pour Feishin ; le MPRIS du shell filtre bien `Feishin` ; `artUrl` n'est jamais lu.
* [G14] `IPAddressAllow` et `IPAddressDeny` ignorés ou appliqués en unité utilisateur (sonde). Score de `systemd-analyze --user security platine-cover@<id>.service` sous 2,0.
* [G14] La politique réduite laisse écrire `png24:` (le format `PNG24` est enregistré à part de `PNG`) et refuse tout le reste (`magick x.svg x.png`).
* [G14] Règle de choix d'accent sur de vraies pochettes (images synthétiques seulement jusqu'ici) : gris, blanc, noir et blanc avec logo, deux zones de teinte.
* [G14] Le coefficient `ceiling` calculé sur `cover.png` plafonne bien le fond flouté rendu par MultiEffect ; la pochette nette (bas à droite) n'est pas plafonnée : vérifier qu'aucune boîte de texte ne passe dessus.
* [G14] Qui signe `wall.int.abe.lc`, épinglage ou non ; `Image` avec `?album_id` et `cache: false` recharge bien la pochette ; le p99 calculé par `platine` sur `gray` égale un calcul indépendant.
* [G15] Nom réel du processus kitty enveloppé (`ps -o comm= -C kitty`) pour `pkill -USR1 -x` ; effet d'un rechargement complet (couleurs posées par une appli, opacité changée à chaud). Coût réel du rechargement niri (`include`) : attendu quelques ms.
* [G16] `tile_pos_in_workspace_view` dans l'event-stream de la version installée, et un enregistrement fiable pour le test de rejeu de `NiriState.js` ; un événement de plein écran ou de partage d'écran (reporté avec ne pas déranger).
* [G16] URL et forme exactes de l'API d'alertes (vmalert, Alertmanager), lues sur nuc1. Le DNS répond par joker : une résolution ne prouve rien.
* [G17] `block-out-from "screen-capture"` accepté par les layer-rules de la feuille  ; `Device.Statistics` de NetworkManager donne wg0 et les débits sous `PrivateNetwork`.
* [G18a] `NotificationServer` : `imageSupported` et `bodyMarkupSupported` effectivement respectés (une notification `-i /chemin.png` s'affiche sans image) ; placement centré pour N1 (reporté).
* [G19] La valeur de `ceiling` et le voile, sur 40 pochettes dont blanc pur, jaune pur, noir, gris 50 % et bandes (formule) ; une capture `grim` manuelle confirme le blend.
* [reporté] `wg show` sans root, handshake WireGuard et règle « on devrait joindre le homelab » ; un canal kitty ou fish vers le fil (soulignements de commande), un événement de partage d'écran, `yubikey-touch-detector` 1.15.0 (socket), la lecture de l'accent par swaylock.

## Sécurité : à traiter avant G14

Décision du propriétaire : la sécurité est traitée plus tard et pas refaite ici. **G14 n'est ni commité ni basculé (`switch`) tant que chaque ligne ci-dessous n'a pas une décision, un correctif ou un risque accepté, noté dans le commit.** G12 et G13 n'en dépendent pas. Source : revue du 2026-11-26 (`/home/abel/Documents/Perso/desktop-drafts/plan/review-egm.md`).

| N° | Constat | Correctif proposé |
| --- | --- | --- |
| B1 | `platine` et `quickshell` tiennent le bus de session : un pair peut appeler `StartTransientUnit` (`systemd-run --user`) et obtenir un processus sans bac à sable, ainsi que le trousseau (`org.freedesktop.secrets`). `connect()` sur gpg-agent ou Wayland passe même en lecture seule. Leur durcissement ne protège que des accidents. | « Réseau et bus ne partagent jamais un processus » : curl dans `platine-fetch@<id>.service` (`AF_INET AF_INET6`, `ProtectHome=tmpfs`, `BindPaths=%t/platine/work/%i`, `LimitFSIZE=4M`), `platine` en `PrivateNetwork=yes`. Écrire en 3.8 que ces deux unités valent l'utilisateur (`xdg-dbus-proxy` n'y change rien). Sonde d'évasion `systemd-run --user` en G14. |
| B2 | Les includes runtime exécutent du code : niri accepte `binds { spawn "sh" … }`, kitty `map … launch`, `shell`, `env`. Tout écrivain de `%t/platine` y a accès, `quickshell` compris (`ProtectHome=read-only` ne couvre pas `/run/user`) et `platine-alerts` (JSON venu du réseau). | `%t/platine/include/` (accent.kdl, calm.kdl, kitty.conf, fuzzel.ini) écrit par `platine` seul ; `alerts/` seul chemin inscriptible de `platine-alerts` ; `%t/platine` en `BindReadOnlyPaths` pour le shell ; relecture « qui peut écrire les includes ». (N2 par le shell : déjà adopté.) |
| M1 | Les binds de `preservation` (`~/.ssh`, `~/.gnupg`, `~/.config`, `~/.kube`, trousseau) restent lisibles pour `platine` (sans `ProtectHome`) et le shell (`read-only`). | `ProtectHome=tmpfs` partout, puis `BindReadOnlyPaths=%t/bus %t/wayland-1 %t/pipewire-0 …` pour le shell. |
| M2 | Un assainisseur compromis contrôle tous les octets de `cover.png` ; `QImageReader` sonde le contenu (GIF, BMP, ICO, PPM, SVG par qtsvg). | `platine` vérifie signature PNG et IHDR (512×512, profondeur 8, type 2) avant de publier, ou sortie `rgb:` de 786 432 octets avec en-tête `P6` posé par `platine`. |
| M3 | La sonde de G14 teste un sous-ensemble écrit à la main : `ls` sur un socket n'est pas un `connect()`, `/tmp/kitty` n'existe plus, le score de `systemd-analyze` note des options. | `platine-cover-probe@` généré du même attrset `serviceConfig` (seul `ExecStart` change) ; vrais `connect()` (`busctl --user`, `--system`, gpg-agent), `socket(AF_NETLINK)`, écriture hors du dossier lié, `cat /proc/1/cmdline` ; le score n'est pas une barrière. |
| M4 | Des métadonnées non fiables atteignent le shell hors du nettoyage : il lit `trackTitle` par MPRIS (Firefox y publie par Media Session) ; `PlainText` n'est qu'une consigne (`Text` vaut `AutoText`) ; `grep trackArtUrl` se contourne par `metadata["mpris:artUrl"]`. | Titre, artiste et album depuis `now.json` seulement ; MPRIS pour `position`, `length` et `playbackState` du seul `org.mpris.MediaPlayer2.Feishin` ; composant unique `PlainText.qml` et test au build refusant tout `Text {`, `Label {`, `TextEdit {` nu ; grep étendu à `-i 'arturl\|\.metadata'` ; la vraie barrière est `PrivateNetwork`. |
| M5 | `PrivateNetwork=yes` sur le shell cache `wg0` et `/proc/net/dev`. | Déjà adopté en G17 : NetworkManager par D-Bus (`Device.Statistics`). Reste l'âge du handshake (`wg show` demande root) : `net.json` écrit par une unité hors netns, avec « VPN absent ». |
| M6 | `kubectl config current-context` lance un lecteur du kubeconfig (identifiants) depuis le shell. | `platine` écrit un `kube-context` nettoyé, lu à l'ouverture de la feuille ; le shell ne touche jamais `~/.kube` ; contexte kube de L3 reporté jusque-là. |
| M7 | Justification du socket kitty : corrigée dans l'arbitrage 2 (canal par séquences d'échappement). | Si la télécommande revient : `socket-only`, `remote_control_password` limité à `set-colors`, socket 0600 dans `%t`. |
| M8 | Feishin : `mpris:artUrl` (`http://navidrome-api.int.abe.lc/rest/getCoverArt.view?…&u=abelc&s=…&t=…`) porte `t = md5(mot de passe + s)` avec `s` à côté. Navidrome ne garde aucun nonce : la paire se rejoue sans limite sur toute l'API et le mot de passe se casse hors ligne. HTTPS ne protège que le fil, pas le bus ni les journaux du proxy (query string, VictoriaLogs). « Régénérer le jeton » veut dire changer le mot de passe. Platine ne lit jamais `artUrl` (3.8). | Changer le mot de passe ; utilisateur Navidrome dédié à Feishin, non admin (vérifier si `abelc` l'est), mot de passe aléatoire ; extension OpenSubsonic API key si la version la gère ; retirer `t` et `s` des journaux du proxy ; demander à Feishin une pochette locale (`file://`). |
| N13 | Le premier décodage des octets Soulseek a lieu sur le homelab : le bac à sable du laptop protège d'un `wall` compromis ou d'un TLS cassé. `--max-filesize` est ignoré pour les tailles inconnues sur un vieux curl. | À écrire en 3.8 ; `LimitFSIZE=4M` sur l'unité de téléchargement. |


--------------------------------------------------------------------------------

## Plan d'implémentation détaillé

Chaque élément est un fichier à créer, modifier ou supprimer. La numérotation continue celle de `laptop-ux-revamp.md` (éléments 1 à 47). Pour chaque nouveau fichier : `git add -N`. Pour chaque nouveau module NixOS : l'ajouter à `modules/system/desktop/default.nix` dans la **même** génération. Le travail non commité de l'auteur n'est jamais embarqué : `git add -p` pour `kitty/kitty.conf`, `firefox/default.nix` et `flake.lock` s'ils portent encore du travail. Tout chemin cité vaut pour l'état du dépôt au 2026-11-26, après G11a (commit f333007).

### G12 : palette de base statique, accent de repli, retrait du socket kitty

**Préalable :** la palette est tranchée (Rosé Pine Main, 2026-11-26). G11a est fait. `id -u` doit afficher 1000 avant de fixer l'uid.

48. **`modules/system/core/user.nix` (modifier).** `users.users.abel.uid = 1000` dans le bloc existant, et `systemd.user.tmpfiles.rules` du dossier runtime (3.2) : `d %t/platine 0700`, `d %t/platine/work`, `f` pour `accent.kdl`, `kitty.conf`, `fuzzel.ini`.
49. **`modules/system/systemTheme/_palette.nix` (modifier).** Valeurs de 3.7, clé `accent`, liste `ansi`, commentaire d'en-tête qui cite la source (`base16-schemes` 2026-01-15, `rose-pine.yaml`, `kitty-themes` `rose-pine.conf`, `vimPlugins.rose-pine` `lua/rose-pine/palette.lua` pour `leaf`). waybar, mako et wob lisent déjà la palette par clé : ils passent à Rosé Pine sans autre changement et disparaissent plus tard. **Inventaire des consommateurs** : lisent `_palette.nix` : fish, tmux, niri, fuzzel, swaylock, starship, kitty, core (`vivid`), waybar, mako, wob ; en dur ou port externe : `kitty/default.nix:25` (`themeFile`), nvim (plugin et `colorscheme.lua`), Firefox (`.xpi`), `systemTheme/default.nix:13-22` (GTK `Everforest-Dark`, `everforest-cursors`), `niri/config.kdl:20` (xcursor), `vivid-everforest.yml`, `session/default.nix:19` (image swaybg), `README.md:26`.
50. **`modules/system/systemTheme/vivid-everforest.yml` (renommer en `vivid-platine.yml`) et `modules/system/core/default.nix` (modifier).** Mêmes clés `@cle@`, le dérivé `lsColors` lit le nouveau nom.
51. **`modules/features/kitty/default.nix` et `kitty.conf` (modifier, `git add -p`).**
    * `themeFile = "everforest_dark_medium"` devient `themeFile = "rose-pine"` (fichier officiel de `kitty-themes`, aucun fichier généré : `extraConfig` vient après le thème) ; ajouter `color2 #95b1ac` et `color10 #95b1ac` (le vert officiel `pine` `#31748f` n'a que 3.4:1), `cursor` = `palette.accent` (le curseur officiel `#524f67` est à 2.3:1), `background_opacity 0.88`.
    * **Retirer `allow_remote_control yes` et `listen_on unix:/tmp/kitty`** (lignes 9-10). L'`include` du fichier d'accent n'arrive qu'en G15.
52. **`modules/features/nvim/default.nix` et `lua/plugins/colorscheme.lua` (modifier).** `vimPlugins.everforest` devient `vimPlugins.rose-pine` : `require("rose-pine").setup{ variant = "main", styles = { transparency = true } }` puis `vim.cmd.colorscheme("rose-pine")`. Pas de port atuin ni fish : les `fish_color_*` sont déjà générés depuis `palette` et atuin n'a pas de thème aujourd'hui, un port n'enlèverait aucun travail.
53. **`modules/features/starship/default.nix` (modifier).** Palette `everforest` devient `platine`, `accent = palette.accent`.
54. **`modules/features/niri/default.nix` et `config.kdl` (modifier).** `@green@` devient `@accent@` (repli) ; `include optional=true "/run/user/1000/platine/accent.kdl"` après `layout {}` et `include optional=true ".../calm.kdl"` en dernier.
55. **`modules/features/fuzzel/default.nix` (modifier).** `green` devient `accent` (y compris `border`, ligne 31) ; la clé `prompt` n'existe pas encore ; fond à 0.84. L'`include=` arrive en G15.
56. **`modules/features/tmux/default.nix`, `fish/default.nix`, `swaylock/default.nix` (modifier).** `green` utilisé comme accent devient `accent` ou un gris ; la bordure active de tmux prend `grey`. swaylock ne change que ses valeurs de palette (`red` = `love` y reste l'erreur ; `green` = `leaf`).

**Vérification :**

* `nixos-rebuild build` réussit (donc `niri validate` avec includes absents), puis `test`.
* `id -u` affiche 1000.
* `journalctl --user -b | rg -i 'include|import'` montre des avertissements et aucune erreur.
* `systemd-tmpfiles --user --create`, puis `echo 'layout { focus-ring { active-color "#ff958e"; } }' > /run/user/1000/platine/accent.kdl` change l'anneau sans relancer niri. Un `accent.kdl` invalide laisse niri sur l'ancienne config et affiche une erreur.
* `ls /tmp/kitty` échoue, `kitty @ ls` échoue.
* Verrou et empreinte après `test` (swaylock a changé de couleurs).

**Retour arrière :** génération précédente.

### G13 : Quickshell et fond statique (remplace swaybg)

57. **`modules/features/platine/default.nix` (créer).** `flake.nixosModules.platine` (`moduleWithSystem`). Paquet `quickshell` enveloppé (`configDir` = `_shell/`, palette et chemins par `info`), service `quickshell.service` (durcissement de 3.8), tuile de grain générée au build.
58. **`modules/features/platine/_shell/shell.qml` et `Wall.qml` (créer).** `Wall.qml` : aplat `bg0` et grain, pas encore de pochette.
59. **`modules/features/session/default.nix` (modifier).** Retrait du service `swaybg` et de l'image `terra-nova-everforest.jpg` (seule cette ligne la lit).
60. **`modules/features/niri/config.kdl` (modifier).** Section `blur {}` (valeurs de `isles/niri.kdl` : passes 4, offset 5, noise 0.04, saturation 1.5), `layer-rule { match namespace="^platine-wall$"; place-within-backdrop true; }`, flou de kitty et du lanceur.
61. **`modules/system/desktop/default.nix` et `modules/system/core/default.nix` (modifier).** Ajouter `platine` ; ajouter le `comm` réel de quickshell à `--avoid` d'earlyoom (lignes 48-51), waybar y reste jusqu'à G20.

**Dépendances nouvelles :** `quickshell`.

**Vérification :**

* Après `test` : arrêter swaybg et relancer quickshell (3.11). `systemctl --user is-active quickshell` ; fond visible, y compris dans la vue d'ensemble (Super+O).
* RSS (`ps -o rss`) et CPU au repos (`pidstat 5`, cible 0 %) notés.
* `kill -9` du shell : relancé en 1 s. `qs -p` sur l'arbre de travail recharge à chaud.

**Retour arrière :** génération précédente (swaybg revient), puis reconnexion.

### G14 : suiveur, assainisseur et poster par album

**Préalable :** « Sécurité : à traiter avant G14 » traitée, puis relecture de sécurité de 3.8 sur le diff, avant le commit et le `switch`.

62. **`modules/features/platine/default.nix` (modifier).** Paquets `platine`, `platine-cover`, `platine-magick` ; unités `platine.service` et `platine-cover@.service` de 3.8, séquence de 3.2 ; `checkPhase` pour le debounce, le clamp jq (vecteurs de 3.7), le plafond, les regex et le nettoyage du texte ; test au build `! grep -rn trackArtUrl _shell/`.
63. **`platine-magick`.**

    ```text
    pkgs.imagemagick_light.override {
      libjpegSupport = true; libpngSupport = true; zlibSupport = true; freetypeSupport = false;
      librawSupport = false; libultrahdrSupport = false; lcms2Support = false; fftwSupport = false;
    }   # + postInstall : cp ${./_policy.xml} $out/etc/ImageMagick-7/policy.xml
    ```

    Les commandes de `platine-cover` (dans `work/<id>/`) :

    ```text
    magick jpeg:cover.jpg -resize 512x512^ -gravity center -extent 512x512 -strip -depth 8 -type TrueColor png24:cover.png
    magick jpeg:cover.jpg -resize 64x64 -colors 6 -format %c histogram:info:- > colors
    magick jpeg:cover.jpg -resize 64x64 -colorspace Gray -depth 8 -format %c histogram:info:- > gray
    ```
64. **`modules/features/platine/_policy.xml` (créer).**

    ```xml
    <policymap>
      <policy domain="resource" name="memory" value="256MiB"/> <policy domain="resource" name="map" value="512MiB"/>
      <policy domain="resource" name="width" value="8KP"/> <policy domain="resource" name="height" value="8KP"/>
      <policy domain="resource" name="area" value="16MP"/> <policy domain="resource" name="disk" value="0"/>
      <policy domain="resource" name="time" value="20"/> <policy domain="resource" name="thread" value="1"/>
      <policy domain="resource" name="list-length" value="16"/>
      <policy domain="delegate" rights="none" pattern="*"/> <policy domain="filter" rights="none" pattern="*"/>
      <policy domain="path" rights="none" pattern="@*"/> <policy domain="module" rights="none" pattern="*"/>
      <policy domain="module" rights="read|write" pattern="{JPEG,PNG,HISTOGRAM,INFO}"/>
      <policy domain="coder" rights="none" pattern="*"/> <policy domain="coder" rights="read" pattern="JPEG"/>
      <policy domain="coder" rights="write" pattern="{PNG,PNG24,HISTOGRAM,INFO}"/>
    </policymap>
    ```
65. **`modules/features/platine/_shell/Wall.qml` (modifier).** Pochette floutée, titre, pochette nette, fondu (3.6) ; `FontLoader` sur Hanken Grotesk.

**Dépendances nouvelles :** `platine-magick`, `hanken-grotesk`.

**Vérification :**

* `systemd-analyze --user security platine-cover@<id>.service` : score sous 2,0.
* Sonde : `systemd-run --user --wait --pipe -p ProtectHome=tmpfs -p InaccessiblePaths=/persistent -p PrivateNetwork=yes -p RestrictAddressFamilies=none … ls /persistent/home/abel ~/.ssh /run/user/1000/bus /tmp/kitty` refuse tout, et `curl https://wall.int.abe.lc/` échoue.
* `IPAddressDeny=any` sur une sonde utilisateur : noter s'il est appliqué ou ignoré.
* `magick x.svg x.png` est refusé par `platine-magick`.
* Un album dans Feishin change le poster (et la pochette, sans cache Qt) en moins de 4 s ; cinq « suivant » rapides donnent un seul rendu.
* Titre piège (`<img src="http://x">`, `%[pixel:p]`, `@/etc/passwd`, U+202E) : affiché littéralement, sans requête réseau.
* Wi-Fi désactivé : rien ne bouge, une ligne de journal.
* `file /run/user/1000/platine/work/*/cover.png` donne partout 512 x 512 ; 50 dossiers au plus après 60 albums.

**Retour arrière :** `systemctl --user stop platine` laisse le dernier poster ; génération précédente pour tout retirer.

### G15 : accent dans niri, kitty, fuzzel

66. **`modules/features/platine/default.nix` (modifier).** Écriture d'`accent.kdl`, `kitty.conf` et `fuzzel.ini` (hex revalidé, rename atomique), `pkill -USR1 -x kitty` : étape 6 de 3.2. Les fichiers vides existent déjà (élément 48).
67. **`modules/features/kitty/kitty.conf` (modifier, `git add -p`).** `include ${XDG_RUNTIME_DIR}/platine/kitty.conf`.
68. **`modules/features/fuzzel/default.nix` (modifier).** `include=` vers `fuzzel.ini`.

**Dépendances nouvelles :** aucune.

**Vérification :**

* Un changement d'album change en moins de 4 s l'anneau niri, le curseur kitty (toutes les fenêtres, tmux compris) et la couleur de correspondance de fuzzel au lancement suivant.
* Vider les trois fichiers (`: > accent.kdl`…) ramène les replis sans erreur.

**Retour arrière :** génération précédente.

### G16 : le fil et les alertes

**Préalable :** relever sur nuc1 l'URL et le format de l'API d'alertes (question 7).

69. **`modules/features/platine/_shell/Fil.qml` et `NiriState.js` (créer).** `Fil.qml` (~130 lignes) : un `PanelWindow` par écran, couche `Top`, hauteur 8, `exclusiveZone: 8`. Segments par `Repeater` de `Rectangle`, progression d'après `Mpris.position` (un `Timer` d'une seconde pendant la lecture), coin droit d'après `alerts.json` et la batterie `UPower`. `NiriState.js` (~90 lignes) : `Socket` sur `NIRI_SOCKET`, `EventStream`, état des espaces et fenêtres.
70. **`modules/features/platine/_shell/test/event-stream.jsonl` (créer) et test de rejeu.** Un enregistrement fixe de `niri msg --json event-stream` est rejoué dans `NiriState.js` sous `node` (build seulement) et l'état est comparé à l'attendu : test unitaire. La garde réelle est à l'exécution (3.9). À réenregistrer à chaque montée de niri.
71. **`modules/features/platine/default.nix` (modifier).** Paquet `platine-alerts` et ses unités `platine-alerts.service` et `.timer` (60 s) : `curl --fail --proto '=https' --max-time 5 --max-filesize 1000000` sur l'API, filtre `state == "firing"` par jq vers `alerts.json` (tmp + `mv`, seul fichier écrit). Aucun bus : `RestrictAddressFamilies=AF_INET AF_INET6`, `ReadWritePaths=%t/platine`. N2 n'est pas émise ici : c'est le shell en G18a.

**Dépendances nouvelles :** aucune.

**Vérification :**

* Le test de rejeu passe au build.
* Une colonne : un segment pleine largeur. Huit colonnes : huit segments, viewport juste.
* La progression avance seule et reste juste après un saut dans la piste.
* Une alerte critique de test allume le coin droit ; plein écran masque le fil ; un fil par écran avec kanshi ; les fenêtres commencent à y = 8.
* Homelab coupé : un `alerts.json` de plus de 3 min n'allume rien (L1 passe à `?` en G17).

**Retour arrière :** génération précédente (le fil n'a pas de démon à part).

### G17 : la feuille

72. **`modules/features/platine/_shell/Feuille.qml` (créer).** ~220 lignes : couche `Overlay`, `keyboardFocus: None`, hauteur 256, marge haute 8. Animation d'entrée de 260 ms (pochette puis texte décalés de 60 ms) et de sortie de 180 ms ; `Timer` de 8 s ; fermeture au changement d'espace ou de focus après 400 ms ; `IpcHandler` `feuille` avec `toggle`. Données et lignes L1 à L4 de 3.4 : ce sont les seules sources de G17.
73. **`modules/features/niri/config.kdl` (modifier).** Super+B lance `@quickshell@ ipc call feuille toggle`. `layer-rule` de la feuille : `background-effect`, et `block-out-from "screen-capture"` si les layer-rules l'acceptent.

**Dépendances nouvelles :** aucune.

**Vérification :**

* L'entrée glisse en moins de 400 ms ; on continue de taper dans kitty feuille ouverte.
* Masquage à 8 s et au changement de focus.
* L1 à L4 justes, `?` homelab coupé depuis 3 min.
* CPU du shell au repos inchangé feuille fermée.

**Retour arrière :** génération précédente. La barre waybar du bas est toujours là.

### G18a : notifications (remplace mako)

74. **`modules/features/platine/_shell/Notifs.qml` (créer).** ~160 lignes, `NotificationServer` réglé comme en 3.5, placement en haut à droite, historique et `restore` ; N2 créée depuis `alerts.json`.
75. **`modules/system/desktop/default.nix`, `modules/features/niri/config.kdl` (modifier) et `modules/features/mako/` (supprimer).** `mako` sort de la liste et son dossier est supprimé (import-tree définirait sinon encore `packages.mako`) ; `pkgs.libnotify` passe dans le module platine ; Super+N et Super+Maj+N appellent `@quickshell@ ipc call notifs dismiss` et `restore`. `earlyoom` et kitty (`notify_on_cmd_finish`) restent inchangés, ils passent par D-Bus.

**Vérification :**

* Après `test` : arrêter mako et relancer quickshell (3.11). `notify-send t` s'affiche. `busctl --user status org.freedesktop.Notifications` donne un PID dont `ps -o comm= -p <pid>` est quickshell.
* Une alerte critique de test dans `alerts.json` crée N2 et la retire à la résolution.
* Une notification critique reste ; `restore` fonctionne.
* Une notification avec `-i /chemin.png` s'affiche sans image.
* earlyoom notifie (`tail /dev/zero` dans un cgroup limité).

**Retour arrière :** génération précédente (mako revient), puis reconnexion. Ne jamais laisser les deux serveurs actifs.

### G18b : OSD (remplace wob)

76. **`modules/features/platine/_shell/Osd.qml` (créer).** ~60 lignes, volume par Pipewire, luminosité par `quickshell ipc`.
77. **`modules/features/platine/default.nix` (modifier), `modules/features/wob/` (supprimer), `modules/system/desktop/default.nix` (modifier).** Les deux `writeShellApplication` `osd-volume` et `osd-brightness`, avec leurs scripts et `runtimeInputs` (wireplumber, gawk, brightnessctl, plus le binaire quickshell), passent dans le module platine : niri (`config.kdl:135-139`) est leur seul appelant (`rg -n osd- modules`, River retiré), donc supprimer `wob/` ne casse rien d'autre. `osd-volume` règle seulement le volume, `osd-brightness` appelle `ipc call osd show brightness`. Puis `wob/` (avec `wob-daemon.sh` et le service) est supprimé et `wob` sort de la liste.

**Vérification :** après `test`, arrêter wob et relancer quickshell (3.11) ; volume, muet et luminosité s'affichent, écran verrouillé compris.

**Retour arrière :** génération précédente, puis reconnexion.

### G19 : mode calme et test de contraste

78. **`modules/features/platine/default.nix` (modifier).** Sous-commande `platine calm [on|off|toggle]` : écrit ou supprime `calm`, puis lance la publication de 3.2 sous `flock`, qui écrit ou supprime `calm.kdl`, régénère `fuzzel.ini` et `kitty.conf` (3.7) et envoie `pkill -USR1`. Le shell lit `calm` : verres opaques, sans fondu ni glissement, fil plein.
79. **`modules/features/niri/config.kdl` (modifier).** Super+Maj+B lance `platine calm toggle` (libre dans la table de `laptop-ux-revamp.md` 3.4).
80. **Paquet `platine-contrast-test` (créer).** Ni niri imbriqué ni poignée IPC. `nix run .#platine-contrast-test -- 40` tire 40 albums avec pochette de `albums.json` (`shuf` à graine fixe), télécharge chaque pochette, applique les commandes `magick` de `platine-cover` (même paquet, même politique) puis le calcul de `ceiling` de `platine`, et évalue en jq le pire cas de plafond × voile × opacité de 3.7 (`fg` et secondaire sur la feuille, le lanceur et kitty ; accent sur le fond plafonné). Sortie : `contrast.tsv` dans `$XDG_RUNTIME_DIR/platine/test/`. Le `checkPhase` du paquet applique la même formule à une dizaine d'images extrêmes générées par magick (blanc, jaune pur, noir, gris 50 %, bandes, damier). Le voile est le dernier effet de la chaîne, la saturation reste ≤ 1. Une capture `grim` manuelle d'une pochette claire (`nix shell nixpkgs#grim`) confirme le blend mesuré en G13.

**Dépendances nouvelles :** aucune.

**Vérification :**

* 40 sur 40 : texte courant ≥ 4.5:1, ≥ 9.5:1 en calme.
* `contrast.tsv` et la capture manuelle sont relus, en particulier pour les pochettes grises, blanches ou presque monochromes (règle d'accent comprise).
* Calme on puis off sans relancer de session ; l'état calme survit au changement d'album.

**Retour arrière :** `platine calm on` ramène à un bureau statique ; génération précédente.

### G20 : retrait de waybar

**Préalable :** une semaine sous G19 sans rouvrir la barre.

81. **`modules/system/desktop/default.nix`, `modules/system/core/default.nix` et `modules/features/waybar/` (modifier, supprimer).** Le module `waybar` sort de la liste et son dossier est supprimé (service, `style.css`, `custom/wireguard`) ; waybar sort de `--avoid` d'earlyoom (lignes 48-51).

**Dépendances nouvelles :** aucune.

**Vérification :** après `test`, `systemctl --user stop waybar` et relance de quickshell (3.11) ; `rg -i waybar modules/` ne trouve plus rien ; la barre a disparu et aucun appel ne casse.

**Retour arrière :** génération précédente (waybar revient), puis reconnexion.

### Après G20

82. **Firefox et GTK**, selon la palette retenue, en une génération : `adw-gtk3` et un `gtk.css` généré (`@define-color accent_bg_color`, `window_bg_color`), `bibata-cursors` pour le curseur, thème AMO officiel Rosé Pine (question 1), `fetchurl` du `.xpi` signé comme l'actuel, à la place du `.xpi` Everforest de `firefox/default.nix` (`git add -p`).


### Plan de vérification

* **Construction :** `nix flake check`, puis `nixos-rebuild build --flake .#thinkpad` (`niri validate`, shellcheck, `checkPhase` du clamp et du plafond, debounce, test de rejeu de `NiriState.js` et grep de `trackArtUrl` tournent au build). `nixos-rebuild test` avant chaque `switch`.
* **Non-régression visuelle :** `platine-contrast-test` à chaque changement de palette, de plafond ou d'opacités, au minimum en G19. Le rendu du fond, du fil, de la feuille et des notifications se vérifie à l'écran, une fois par génération.
