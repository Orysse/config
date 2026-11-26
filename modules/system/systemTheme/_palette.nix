# Rosé Pine Main, without "#". The only source of colors.
# Sources: base16-schemes 2026-01-15 rose-pine.yaml, kitty-themes rose-pine.conf,
# vimPlugins.rose-pine palette.lua (leaf only).
{
  bg0 = "191724"; # base
  bg1 = "1f1d2e"; # surface
  bg2 = "26233a"; # overlay
  bg3 = "524f67"; # highlight_high, separators only (2.3:1)
  fg = "e0def4"; # text
  grey0 = "6e6a86"; # muted, comments
  grey = "908caa"; # subtle, secondary text
  grey2 = "908caa";
  red = "eb6f92"; # love, errors only
  orange = "ebbcba"; # rose
  yellow = "f6c177"; # gold
  green = "95b1ac"; # leaf, instead of pine 31748f (3.4:1)
  aqua = "9ccfd8"; # foam
  blue = "9ccfd8";
  purple = "c4a7e7"; # iris
  # Fallback for the accent that follows the playing album (Platine).
  accent = "c4a7e7";
  # kitty-themes rose-pine.conf, green replaced by leaf.
  ansi = [
    "26233a" "eb6f92" "95b1ac" "f6c177" "9ccfd8" "c4a7e7" "ebbcba" "e0def4"
    "6e6a86" "eb6f92" "95b1ac" "f6c177" "9ccfd8" "c4a7e7" "ebbcba" "e0def4"
  ];
}
