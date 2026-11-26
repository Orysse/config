{ ... }:
let
  palette = import ./_palette.nix;
in
{
  flake.nixosModules.systemTheme =
    {
      pkgs,
      lib,
      ...
    }:
    let
      cursorName = "BreezeX-RosePine-Linux";
      cursorSize = 24;

      # No Rosé Pine GTK theme in nixpkgs: adw-gtk3 (Adwaita for GTK3, matching libadwaita)
      # recoloured with the palette through gtk.css, read by GTK3 and GTK4 alike.
      gtkThemeName = "adw-gtk3-dark";
      gtkCss = pkgs.writeText "platine-gtk.css" (
        with palette;
        ''
          @define-color accent_color #${accent};
          @define-color accent_bg_color #${accent};
          @define-color accent_fg_color #${bg0};
          @define-color destructive_color #${red};
          @define-color destructive_bg_color #${red};
          @define-color destructive_fg_color #${bg0};
          @define-color success_color #${aqua};
          @define-color warning_color #${yellow};
          @define-color error_color #${red};
          @define-color window_bg_color #${bg0};
          @define-color window_fg_color #${fg};
          @define-color view_bg_color #${bg0};
          @define-color view_fg_color #${fg};
          @define-color headerbar_bg_color #${bg1};
          @define-color headerbar_fg_color #${fg};
          @define-color headerbar_backdrop_color #${bg0};
          @define-color sidebar_bg_color #${bg1};
          @define-color sidebar_fg_color #${fg};
          @define-color sidebar_backdrop_color #${bg1};
          @define-color card_bg_color #${bg1};
          @define-color card_fg_color #${fg};
          @define-color dialog_bg_color #${bg1};
          @define-color dialog_fg_color #${fg};
          @define-color popover_bg_color #${bg1};
          @define-color popover_fg_color #${fg};
          @define-color borders #${bg2};
        ''
      );
    in
    {
      environment.systemPackages = [
        pkgs.adwaita-icon-theme
        pkgs.rose-pine-cursor
        pkgs.adw-gtk3
      ];

      # Colour 0 is the console background: bg0, like niri and the greeter, so the VT seen for
      # a moment between the greeter and the session does not flash Rosé Pine's overlay blue.
      console.colors = [ palette.bg0 ] ++ builtins.tail palette.ansi;

      environment.sessionVariables = {
        GTK_THEME = gtkThemeName;
        XCURSOR_THEME = cursorName;
        XCURSOR_SIZE = toString cursorSize;
        # fzf (tmux extrakto, url picker): rose-pine/fzf from the palette, terminal background.
        FZF_DEFAULT_OPTS =
          with palette;
          "--color=fg:#${grey},bg:-1,hl:#${accent},fg+:#${fg},bg+:#${bg2},hl+:#${accent}"
          + ",border:#${bg3},header:#${aqua},gutter:-1,spinner:#${yellow},info:#${aqua}"
          + ",pointer:#${purple},marker:#${red},prompt:#${grey}";
      };

      # The palette for GTK3 and GTK4 apps, as a symlink to the store (read only, rebuilt).
      systemd.user.tmpfiles.rules = [
        "L+ %h/.config/gtk-3.0/gtk.css - - - - ${gtkCss}"
        "L+ %h/.config/gtk-4.0/gtk.css - - - - ${gtkCss}"
      ];

      programs.dconf.enable = true;
      programs.dconf.profiles.user.databases = [
        {
          settings = with lib.gvariant; {
            "org/gnome/desktop/interface" = {
              gtk-theme = gtkThemeName;
              color-scheme = "prefer-dark";
              cursor-theme = cursorName;
              cursor-size = mkInt32 cursorSize;
            };
          };
        }
      ];
    };
}
