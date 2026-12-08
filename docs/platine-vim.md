# Platine en vim

> **Superseded** le 2026-12-08 par `docs/laptop-stock.md` : Platine est retiré de `main` et conservé sur la branche `platine-v2`.

Dernière passe UX avant l'eye candy : naviguer dans Platine comme dans le nvim de l'auteur, avec les réflexes de niri. Ce document décrit le workflow complet ; rien n'est codé.

Sources des réflexes : `modules/features/nvim` (leader Espace, Snacks picker, oil sur `-`, flash sur `s`, Ctrl+hjkl entre splits, Alt+j/k déplace une ligne) et `modules/features/niri/config.kdl` (Mod+hjkl, Mod+1…9, Mod+[ ] \ pour la musique).

## 1. Trois couches

| Couche | Touche | Ce qu'elle gouverne |
|---|---|---|
| niri | Mod+… | Fenêtres, colonnes, espaces. Inchangé. |
| Leader global | Mod+Espace | Le shell : lancer, musique, presse-papiers, verrou, session. Popup which-key. |
| Surfaces Platine | mode normal vim | Dans le lecteur, le picker, la feuille : hjkl, `g`, `:`, leader Espace. |

Les raccourcis directs actuels (Mod+D, Mod+P, Mod+V, Mod+B, Mod+Maj+P, Mod+X) restent : le leader global les regroupe, il ne les remplace pas.

## 2. Vocabulaire

* **Buffer** : une vue ouverte dans le lecteur. Un album, un artiste, une playlist, la file d'attente, et les quatre pages (accueil, bibliothèque, écoute, visuel). Ouvrir quelque chose crée ou réactive son buffer.
* **Jumplist** : l'historique des buffers visités, parcouru avec Ctrl+O et Ctrl+I.
* **Picker** : la fenêtre de recherche floue façon Snacks, une seule pour tout le shell, avec des sources (bibliothèque, récents, buffers, applis, presse-papiers…).
* **Oil** : `-` remonte d'un niveau (morceau → album → artiste → tous les artistes).

## 3. Leader global : Mod+Espace

Mod+Espace ouvre un popup which-key en bas de l'écran (mono 14 px, une colonne par groupe), puis attend une lettre. Échap annule.

| Suite | Action | Raccourci direct existant |
|---|---|---|
| `f` | picker : applis et actions de session | Mod+D |
| `m` | picker : bibliothèque musicale, sans ouvrir le lecteur | — |
| `p` | ouvrir le lecteur sur le dernier buffer | Mod+P |
| `c` | picker : presse-papiers | Mod+V |
| `n` | nommer l'espace | Mod+Maj+P |
| `b` | feuille | Mod+B |
| `l` | verrouiller | Mod+X |
| `L` | verrouiller sur le lecteur | — |
| `s` | session (veille, redémarrer, quitter) | Mod+Maj+E |
| `z` | mode calme | Mod+Maj+B |

`L` remet le verrou sur le lecteur derrière une suite de deux touches, ce qui évite de le déclencher par erreur (le problème de l'ancien Mod+P).

## 4. Le lecteur en mode normal

### Déplacement

| Touche | Action |
|---|---|
| `h j k l` | gauche, bas, haut, droite (dans une rangée, une liste, une grille) |
| `3j`, `5k` | les compteurs marchent : 3 lignes plus bas |
| `gg` / `G` | début / fin de la liste |
| Ctrl+D / Ctrl+U | une demi-page |
| Ctrl+H/J/K/L | changer de colonne ou de split : artistes / albums / morceaux dans la bibliothèque, paroles / file sur la page d'écoute |
| `s` | flash : une lettre sur chaque élément visible, la taper y saute ; `S` y saute et joue |
| `/` | chercher dans la liste affichée ; `n` / `N` occurrence suivante / précédente |

Les chiffres seuls deviennent des compteurs, ils ne changent plus de page.

### Ouvrir, remonter, revenir

| Touche | Action |
|---|---|
| `l` ou Entrée sur un artiste, une playlist | ouvrir son buffer |
| Entrée sur un album, un morceau | jouer (un album part du début, un morceau joue son album à partir de lui) |
| `l` sur un album | ouvrir l'album sans jouer |
| `-` | remonter d'un niveau (oil) ; depuis l'accueil : tous les artistes |
| Ctrl+O / Ctrl+I | buffer précédent / suivant dans la jumplist |
| Ctrl+^ | le buffer alterné (aller-retour entre deux vues) |
| `]b` / `[b` | buffer suivant / précédent dans la liste des buffers |
| `ga` `gb` `ge` `gv` | aller à l'accueil, la bibliothèque, l'écoute, le visuel |
| `gt` / `gT` | page suivante / précédente dans cet ordre |
| `q` ou `:q` | fermer le lecteur (l'état est gardé : Mod+P revient au même buffer) |
| Échap | sortir d'un mode (recherche, flash, sélection), puis fermer |

### Lecture

| Touche | Action |
|---|---|
| Espace Espace | lecture / pause |
| `]` / `[` | morceau suivant / précédent (comme Mod+] et Mod+[) |
| `>` / `<` | avancer / reculer de 10 s |
| `*` | favori sur le morceau en cours (aujourd'hui `s`, libéré pour flash) |

Mod+\, Mod+[ et Mod+] restent valables partout, y compris verrouillé.

### La file d'attente comme buffer éditable

La file (sur la page d'écoute, ou en plein écran avec `<leader>q`) se modifie comme du texte :

| Touche | Action |
|---|---|
| `dd`, `3dd` | retirer le morceau (ou 3) |
| `yy` | copier le morceau ; `yy` sur un album ailleurs copie l'album |
| `p` / `P` | coller après / avant la ligne courante (« jouer ensuite » = `p` sur la ligne en cours) |
| Alt+J / Alt+K | descendre / monter le morceau |
| `V` puis `j k`, `d`, `y` | sélection de lignes |
| `u` / Ctrl+R | annuler / refaire la dernière modification de la file |
| `a` partout | ajouter ce qui est sous le curseur en fin de file |

### Leader dans le lecteur : Espace

Après 300 ms, le popup which-key montre la suite. Les lettres suivent `picker.lua`.

| Suite | Action | Équivalent nvim |
|---|---|---|
| `<leader>ff` | picker : toute la bibliothèque (artistes, albums, morceaux, playlists) | find files |
| `<leader>fg` | picker : récents (albums écoutés) | recent |
| `<leader>fb` | picker : buffers ouverts | buffers |
| `<leader>lg` | picker : morceaux par titre | live grep |
| `<leader>sb` | picker restreint au buffer courant | search buffer |
| `<leader>sk` | picker : tous les raccourcis | keymaps |
| `<leader>:` | historique des commandes | command history |
| `<leader>q` | la file en plein écran | — |
| `<leader>a` | AutoDJ oui / non (aujourd'hui `d`) | — |
| `<leader>pl` | ajouter le morceau à une playlist (aujourd'hui `+`) | — |
| `<leader>bd` | fermer le buffer courant | — |
| `<leader>y` | copier « artiste – titre » dans le presse-papiers | yank système |
| Ctrl+P | picker : albums seulement | git files |

### Ligne de commande `:`

`:` ouvre une ligne en bas, avec complétion floue des commandes :

`:q`, `:play <recherche>`, `:add <recherche>`, `:autodj on|off`, `:fav`, `:pl <playlist>`, `:plnew <nom>`, `:shuffle`, `:clear` (vider la file après le morceau en cours), `:vis <preset>`, `:calm`.

Le texte tapé est passé en argument, jamais interprété par un shell.

## 5. Le picker (Snacks)

Une seule fenêtre de recherche pour tout le shell : le lanceur (Mod+D), le presse-papiers (Mod+V) et la musique utilisent le même composant. À gauche, la requête en grand et la liste ; à droite, l'aperçu (pochette, liste des morceaux d'un album, contenu d'une entrée du presse-papiers).

**Mode insertion** (à l'ouverture) : on tape ; Ctrl+J/K ou Ctrl+N/P pour se déplacer ; Ctrl+W efface un mot, Ctrl+U la ligne.

**Mode normal** (Échap) : `j k gg G`, `/` pour revenir à la requête, `i` aussi. Un second Échap ferme.

**Actions** (dans les deux modes) :

| Touche | Action |
|---|---|
| Entrée | action principale : jouer, lancer, coller |
| Ctrl+L | ouvrir comme buffer sans jouer (musique) |
| Ctrl+A | ajouter en fin de file |
| Alt+Entrée | jouer ensuite (juste après le morceau en cours) |
| Tab | marquer plusieurs entrées ; Entrée et Ctrl+A agissent sur toutes |
| Ctrl+Y | copier |

**Recherche floue** : sous-séquence façon fzf (`dfpk` trouve Daft Punk), bonus pour les débuts de mots et les correspondances contiguës. Préfixes de source : `a:` artistes, `l:` albums, `t:` morceaux, `p:` playlists.

**Index local** : `albums.json` et `artists.json` existent déjà. Il faut ajouter `songs.json` (titre, artiste, album, durée, id), rafraîchi au plus une fois par heure par le suiveur, comme les albums. Le filtrage se fait dans le shell, sans requête réseau à chaque touche.

## 6. Verrou sur le lecteur

Mêmes touches que le lecteur, avec trois différences :
* le leader global et les commandes qui sortent du lecteur (`:calm`, `<leader>y`, presse-papiers) sont désactivés ;
* `q`, `:q` et le dernier Échap demandent le mot de passe ;
* Tab sur le verrou normal ouvre toujours le lecteur (inchangé).

## 7. Which-key

Un bandeau en bas de l'écran, sur verre dense, en mono 14 px : le préfixe tapé à gauche (`␣ f`), puis les suites en colonnes, `touche  description`. Il apparaît 300 ms après le leader, et tout de suite si on tape `?` après un préfixe. Les touches qu'on tape avant 300 ms ne l'affichent jamais.

Il remplace les lignes d'aide en bas des pages (« j k rangée · h l album · … »), qui disparaissent.

## 8. Le front : des buffers à l'écran

Le lecteur montre ce qu'il est : des buffers dans un éditeur. Même palette, mêmes polices (Hanken Grotesk pour les titres, IBM Plex Mono pour la structure) ; le seul accent reste la couleur de la pochette.

* **Bufferline** en haut à gauche, à la place des onglets actuels (`1 accueil  2 bibliothèque …`) : les buffers ouverts, en mono 14 px, `accueil  │  Isles  │  Bicep  │  file`. Le courant en accent ; un `+` après `file` quand elle a été éditée à la main.
* **Statusline** en bas, sur une ligne, mono 14 px :
  `NORMAL  Bicep › Isles  ·  4/10          ▶ Apricots  2:10/4:46  ·  file 6  ·  autodj`.
  À gauche le mode (`NORMAL`, `INSERT`, `VISUAL`, `COMMAND`, `FLASH`) sur une pastille accent, le chemin du buffer et la position du curseur. À droite le morceau en cours et l'état de la file.
* **Ligne de commande** : `:` remplace la statusline par la saisie, la complétion s'ouvre au-dessus. `/` fait de même pour la recherche dans le buffer.
* **Numéros relatifs** dans toutes les listes (morceaux, artistes, file) : colonne mono grise à gauche, le numéro absolu sur la ligne du curseur, comme `relativenumber`. Ils rendent les compteurs (`3j`, `4dd`) lisibles.
* **Ligne du curseur** : un fond légèrement plus clair sur toute la largeur et le repère accent à gauche (celui d'aujourd'hui).
* **Fin de buffer** : sous la dernière ligne d'une liste courte, des `~` gris comme dans vim.
* **Which-key** : juste au-dessus de la statusline.
* **Flash** : les lettres apparaissent en accent inversé à gauche de chaque ligne visible ; le reste s'assombrit.

Les pochettes, le fond flou et le grain restent : c'est la passe eye candy qui les retouchera.

## 9. Ce qui disparaît ou change

| Aujourd'hui | Demain |
|---|---|
| `1` `2` `3` `4` pour les pages | `ga gb ge gv`, `gt gT` ; les chiffres deviennent des compteurs |
| page `?` (recherche) | `<leader>ff` et le picker |
| Espace = lecture/pause | Espace Espace |
| `s` = favori | `*` ; `s` = flash |
| `d` = AutoDJ | `<leader>a` |
| `+` = playlist | `<leader>pl` |
| `n` / `p` = suivant / précédent | `]` / `[` ; `n` sert à la recherche, `p` à coller |
| Tab / Maj+Tab entre pages | libérés (Tab sert au picker et au verrou) |
| lignes d'aide en bas des pages | which-key |

## 10. Trois scénarios

**Mettre un album précis.** Mod+P, `␣ff`, taper `isle bic`, Entrée. L'album d'Isles part et la page d'écoute s'affiche. Ou, sans ouvrir le lecteur : Mod+Espace `m`, même requête, Entrée.

**Préparer la suite.** Sur l'écoute, `␣ff` `boards`, Tab sur deux albums, Alt+Entrée : ils passent juste après le morceau en cours. `<leader>q` pour voir la file, `dd` sur un morceau en trop, Alt+K pour en remonter un. `u` si on s'est trompé.

**Explorer.** Sur un album, `-` remonte à l'artiste, `j j l` ouvre un autre album, `S` puis la lettre d'un morceau le joue. Ctrl+O revient à l'album de départ, Ctrl+^ fait l'aller-retour entre les deux.

## 11. Découpage

État au 2026-11-27 : étapes 1 à 3 faites, sauf flash (`s`/`S`) et `/ n N` hors bibliothèque ; la bibliothèque est devenue une arborescence façon oil (`/`, `/artiste`, `/artiste/album`), un buffer par dossier. `:shuffle` et `u` sur des modifications faites hors du lecteur ne sont pas couverts.

Le leader global (Mod+Espace, section 3) et le popup which-key (section 7) ont été essayés puis retirés : les raccourcis directs restent, et la touche en attente s'affiche dans la statusline, comme le showcmd de vim. Seule la liste de complétion de `:` subsiste.

1. **Picker et index** : composant picker, `songs.json`, sources musique, `<leader>ff fg fb lg`, Ctrl+P. Remplace la page `?`.
2. **Grammaire normale et front** : bufferline, statusline, numéros relatifs, leader et which-key, compteurs, `g…`, `-`, jumplist et buffers, `/ n N`, flash, nouvelles touches de lecture. Retrait des lignes d'aide.
3. **File éditable** : `dd yy p P V u`, Alt+J/K, ligne de commande `:`.
4. **Leader global** : Mod+Espace, which-key du shell, `L` pour le verrou sur le lecteur. Le lanceur et le presse-papiers migrent sur le picker.

Chaque étape est utilisable seule et testée dans le shell de test avant la suivante.

## 12. Points ouverts

* Taille de `songs.json` : à mesurer (nombre de morceaux), et vérifier que le filtrage flou reste sous 10 ms par touche.
* `u` sur la file : mpv n'a pas d'annulation, il faut garder l'état précédent côté shell et le rejouer (`playlist-clear` puis rechargement), ce qui coupe la lecture si le morceau en cours a été retiré.
* Ctrl+O et Ctrl+I : Qt ne distingue pas Ctrl+I de Tab ; il faudra peut-être Ctrl+I → Alt+O.
* `<leader>pl` et `:pl` écrivent dans Navidrome : même chemin que le `+` actuel (updatePlaylist).
