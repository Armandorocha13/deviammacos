#!/usr/bin/env bash
# =============================================================================
#  deviammacos - visual estilo macOS (escuro) para Debian 13 com Xfce
#
#  Uso (direto do terminal, na sessão gráfica, como usuário normal):
#    curl -fsSL https://raw.githubusercontent.com/Armandorocha13/deviammacos/main/install.sh | bash
#
#  Opções (depois de "bash -s --"):
#    --leve          sem desfoque (para placa de vídeo fraca)
#    --sem-widgets   não instala os widgets de relógio e sistema (Conky)
#    --sem-login     não mexe na tela de login
#    --desfazer      volta o visual que estava antes da instalação
#
#  Exemplo:
#    curl -fsSL https://raw.githubusercontent.com/Armandorocha13/deviammacos/main/install.sh | bash -s -- --leve
# =============================================================================

# Tudo fica dentro de main(): assim o bash lê o script inteiro antes de rodar,
# o que é necessário quando ele chega pelo "wget | bash".

REPO_URL="https://github.com/Armandorocha13/deviammacos.git"
DATA_DIR="$HOME/.local/share/deviammacos"
LOG="$DATA_DIR/install.log"
BIN_DIR="$HOME/.local/bin"
WALL_DIR="/usr/share/backgrounds/deviammacos"
PLUGIN_DIR="/usr/share/xfce4/panel/plugins"

MODO="completo"
WIDGETS=1
LOGIN=1
DESFAZER=0

# ---------------------------------------------------------------- utilidades --
c_ok=$'\e[32m'; c_info=$'\e[36m'; c_warn=$'\e[33m'; c_err=$'\e[31m'; c_off=$'\e[0m'
info() { printf '%s==>%s %s\n' "$c_info" "$c_off" "$*"; }
ok()   { printf '%s ok%s %s\n' "$c_ok" "$c_off" "$*"; }
warn() { printf '%s !!%s %s\n' "$c_warn" "$c_off" "$*"; }
fail() { printf '%sERRO:%s %s\n' "$c_err" "$c_off" "$*" >&2; exit 1; }

# roda um comando guardando a saída no log
run() { "$@" >>"$LOG" 2>&1 </dev/null; }

# xfconf-query com ponto como separador decimal
xq() { LC_ALL=C xfconf-query "$@" >>"$LOG" 2>&1; }
xset_() { xq -c "$1" -p "$2" -n -t "$3" -s "$4"; }

has_plugin() { [ -f "$PLUGIN_DIR/$1.desktop" ]; }
pkg_exists() { apt-cache show "$1" >/dev/null 2>&1; }

# ----------------------------------------------------------------- checagens --
checagens() {
  [ "$(id -u)" -eq 0 ] && fail "rode como seu usuário normal, sem sudo. O script pede a senha quando precisar."
  [ -r /etc/debian_version ] || fail "este script é para Debian."
  command -v xfconf-query >/dev/null || fail "Xfce não encontrado. O script só funciona com a interface Xfce."
  [ -n "${DISPLAY:-}" ] || fail "rode dentro da sessão gráfica (abra o Terminal na área de trabalho)."
  case "${XDG_CURRENT_DESKTOP:-}" in
    *XFCE*|*xfce*) ;;
    *) warn "a sessão atual não parece ser Xfce (${XDG_CURRENT_DESKTOP:-desconhecida}). Continuando mesmo assim." ;;
  esac
  if command -v curl >/dev/null; then
    curl -fsS -o /dev/null https://github.com 2>/dev/null || fail "sem internet. Conecte e rode de novo."
  elif command -v wget >/dev/null; then
    wget -q --spider https://github.com 2>/dev/null || fail "sem internet. Conecte e rode de novo."
  fi

  info "Vou precisar da sua senha para instalar pacotes."
  sudo -v </dev/tty || fail "não foi possível usar o sudo. Seu usuário precisa ser administrador."
  # mantém o sudo ativo enquanto o script roda
  ( while true; do sudo -n true 2>/dev/null; sleep 50; kill -0 "$$" 2>/dev/null || exit; done ) &
}

# -------------------------------------------------------------------- backup --
backup() {
  local dest="$DATA_DIR/backup-original"
  if [ -d "$dest" ]; then
    ok "backup do visual original já existe"
    return
  fi
  mkdir -p "$dest"
  local xml="$HOME/.config/xfce4/xfconf/xfce-perchannel-xml"
  for ch in xsettings xfwm4 xfce4-desktop xfce4-panel; do
    [ -f "$xml/$ch.xml" ] && cp "$xml/$ch.xml" "$dest/"
  done
  [ -d "$HOME/.config/xfce4/panel" ] && cp -r "$HOME/.config/xfce4/panel" "$dest/panel-dir"
  [ -f /etc/lightdm/lightdm-gtk-greeter.conf ] && cp /etc/lightdm/lightdm-gtk-greeter.conf "$dest/"
  ok "backup do visual atual salvo em $dest"
}

# ------------------------------------------------------------------- pacotes --
pacotes() {
  info "Instalando pacotes (pode levar alguns minutos)..."
  run sudo apt-get update
  run sudo DEBIAN_FRONTEND=noninteractive apt-get install -y \
    git sassc libglib2.0-dev-bin libxml2-utils x11-xserver-utils fontconfig \
    || fail "falha ao instalar pacotes básicos. Veja $LOG"

  local opcionais=(picom conky-all fonts-inter fonts-noto-color-emoji fastfetch
                   xfce4-whiskermenu-plugin xfce4-docklike-plugin
                   xfce4-pulseaudio-plugin xfce4-power-manager-plugins)
  local p
  for p in "${opcionais[@]}"; do
    if pkg_exists "$p"; then
      run sudo DEBIAN_FRONTEND=noninteractive apt-get install -y "$p" || warn "não instalou $p"
    fi
  done
  ok "pacotes instalados"
}

# ------------------------------------------------------- arquivos do projeto --
arquivos_do_repo() {
  local here
  here="$(cd "$(dirname "${BASH_SOURCE[0]:-.}")" 2>/dev/null && pwd || true)"
  if [ -n "$here" ] && [ -f "$here/config/picom.conf" ]; then
    SRC="$here"
  else
    SRC="$DATA_DIR/repo"
    if [ -d "$SRC/.git" ]; then
      run git -C "$SRC" pull --ff-only || true
    else
      rm -rf "$SRC"
      run git clone --depth 1 "$REPO_URL" "$SRC" || fail "não consegui baixar o repositório."
    fi
  fi
  ok "arquivos do deviammacos prontos"
}

# --------------------------------------------------------------------- temas --
temas() {
  info "Instalando tema WhiteSur (janelas, ícones e cursor)..."
  local tmp
  tmp="$(mktemp -d)"
  local r
  for r in WhiteSur-gtk-theme WhiteSur-icon-theme WhiteSur-cursors; do
    run git clone --depth 1 "https://github.com/vinceliuice/$r.git" "$tmp/$r" \
      || fail "não consegui baixar $r."
  done

  # instalação no sistema (assim a tela de login também usa o tema)
  ( cd "$tmp/WhiteSur-gtk-theme" && run sudo ./install.sh -c dark -c light ) \
    || warn "o tema de janelas deu aviso; veja $LOG"
  ( cd "$tmp/WhiteSur-icon-theme" && run sudo ./install.sh -t default ) \
    || warn "o tema de ícones deu aviso; veja $LOG"
  ( cd "$tmp/WhiteSur-cursors" && run sudo ./install.sh ) \
    || warn "o cursor deu aviso; veja $LOG"

  rm -rf "$tmp"
  [ -d /usr/share/themes/WhiteSur-Dark ] || [ -d "$HOME/.themes/WhiteSur-Dark" ] \
    || fail "o tema WhiteSur-Dark não foi instalado. Veja $LOG"
  ok "tema, ícones e cursor instalados"
}

# --------------------------------------------------------- fonte e aparência --
escolher_fonte() {
  if fc-list | grep -qi "Inter"; then FONT="Inter"
  elif fc-list | grep -qi "Noto Sans"; then FONT="Noto Sans"
  else FONT="DejaVu Sans"; fi
}

aparencia() {
  info "Aplicando tema, fonte e botões das janelas..."
  xset_ xsettings /Net/ThemeName string "WhiteSur-Dark"
  xset_ xsettings /Net/IconThemeName string "WhiteSur-dark"
  xset_ xsettings /Gtk/CursorThemeName string "WhiteSur-cursors"
  xset_ xsettings /Gtk/CursorThemeSize int 24
  xset_ xsettings /Gtk/FontName string "$FONT 10"
  xset_ xsettings /Gtk/MonospaceFontName string "DejaVu Sans Mono 10"
  xset_ xsettings /Xft/Antialias int 1
  xset_ xsettings /Xft/HintStyle string "hintslight"
  xset_ xsettings /Xft/RGBA string "rgb"

  xset_ xfwm4 /general/theme string "WhiteSur-Dark"
  xset_ xfwm4 /general/button_layout string "CHM|"
  xset_ xfwm4 /general/title_alignment string "center"
  xset_ xfwm4 /general/title_font string "$FONT Bold 10"

  # cursor também fora dos apps GTK
  mkdir -p "$HOME/.icons/default"
  printf '[Icon Theme]\nInherits=WhiteSur-cursors\n' > "$HOME/.icons/default/index.theme"

  # apps GTK4 em modo escuro
  mkdir -p "$HOME/.config/gtk-4.0"
  printf '[Settings]\ngtk-application-prefer-dark-theme=1\n' > "$HOME/.config/gtk-4.0/settings.ini"
  ok "aparência aplicada"
}

# ------------------------------------------------------------ papel de parede --
papel_de_parede() {
  info "Aplicando papel de parede..."
  sudo mkdir -p "$WALL_DIR"
  sudo cp "$SRC/wallpapers/espaco.jpg" "$WALL_DIR/espaco.jpg"
  local img="$WALL_DIR/espaco.jpg"

  # área de trabalho limpa, sem ícones
  xset_ xfce4-desktop /desktop-icons/style int 0

  # aplica em todos os monitores e áreas de trabalho
  local mon ws props
  for mon in $(xrandr --listactivemonitors 2>/dev/null | awk 'NR>1 {print $NF}'); do
    for ws in 0 1 2 3; do
      xset_ xfce4-desktop "/backdrop/screen0/monitor$mon/workspace$ws/last-image" string "$img"
      xset_ xfce4-desktop "/backdrop/screen0/monitor$mon/workspace$ws/image-style" int 5
    done
  done
  props="$(xfconf-query -c xfce4-desktop -l 2>/dev/null | grep 'last-image$' || true)"
  while IFS= read -r p; do
    [ -n "$p" ] && xset_ xfce4-desktop "$p" string "$img"
  done <<< "$props"
  run xfdesktop --reload || true
  ok "papel de parede aplicado"
}

# ----------------------------------------------------- barra superior e dock --
painel() {
  info "Montando a barra superior e a dock..."
  run xfce4-panel --quit || true
  sleep 1
  xq -c xfce4-panel -p /panels -r -R || true
  xq -c xfce4-panel -p /plugins -r -R || true

  local P=xfce4-panel
  xq -c $P -p /panels -n -t int -s 1 -t int -s 2 --force-array
  xset_ $P /panels/dark-mode bool true

  # ---- painel 1: barra superior translúcida
  xset_ $P /panels/panel-1/position string "p=6;x=0;y=0"
  xset_ $P /panels/panel-1/length uint 100
  xset_ $P /panels/panel-1/position-locked bool true
  xset_ $P /panels/panel-1/size uint 28
  xset_ $P /panels/panel-1/icon-size uint 16
  xset_ $P /panels/panel-1/background-style uint 1
  xq -c $P -p /panels/panel-1/background-rgba -n \
     -t double -s 0.06 -t double -s 0.06 -t double -s 0.08 -t double -s 0.45

  local ids1=() id=1
  # menu de aplicativos (canto esquerdo)
  if has_plugin whiskermenu; then
    xset_ $P /plugins/plugin-$id string whiskermenu
    xset_ $P /plugins/plugin-$id/button-icon string "start-here"
    xset_ $P /plugins/plugin-$id/show-button-title bool false
  else
    xset_ $P /plugins/plugin-$id string applicationsmenu
    xset_ $P /plugins/plugin-$id/show-button-title bool false
  fi
  ids1+=("$id"); id=$((id+1))
  # espaço flexível
  xset_ $P /plugins/plugin-$id string separator
  xset_ $P /plugins/plugin-$id/expand bool true
  xset_ $P /plugins/plugin-$id/style uint 0
  ids1+=("$id"); id=$((id+1))
  # ícones do sistema (Wi-Fi, etc.)
  xset_ $P /plugins/plugin-$id string systray
  xset_ $P /plugins/plugin-$id/square-icons bool true
  xset_ $P /plugins/plugin-$id/icon-size uint 16
  ids1+=("$id"); id=$((id+1))
  if has_plugin pulseaudio; then
    xset_ $P /plugins/plugin-$id string pulseaudio
    ids1+=("$id"); id=$((id+1))
  fi
  if has_plugin power-manager-plugin; then
    xset_ $P /plugins/plugin-$id string power-manager-plugin
    ids1+=("$id"); id=$((id+1))
  fi
  # relógio no formato do Mac: "qua 2 dez  02:10"
  xset_ $P /plugins/plugin-$id string clock
  xset_ $P /plugins/plugin-$id/mode uint 2
  xset_ $P /plugins/plugin-$id/digital-layout uint 3
  xset_ $P /plugins/plugin-$id/digital-time-format string "%a %-d %b   %H:%M"
  xset_ $P /plugins/plugin-$id/digital-format string "%a %-d %b   %H:%M"
  ids1+=("$id"); id=$((id+1))
  xset_ $P /plugins/plugin-$id string separator
  xset_ $P /plugins/plugin-$id/style uint 0
  ids1+=("$id"); id=$((id+1))

  local args=() i
  for i in "${ids1[@]}"; do args+=(-t int -s "$i"); done
  xq -c $P -p /panels/panel-1/plugin-ids -n "${args[@]}" --force-array

  # ---- painel 2: dock centralizada
  xset_ $P /panels/panel-2/position string "p=10;x=0;y=0"
  xset_ $P /panels/panel-2/length uint 1
  xset_ $P /panels/panel-2/length-adjust bool true
  xset_ $P /panels/panel-2/position-locked bool true
  xset_ $P /panels/panel-2/size uint 56
  xset_ $P /panels/panel-2/icon-size uint 0
  xset_ $P /panels/panel-2/autohide-behavior uint 0
  xset_ $P /panels/panel-2/background-style uint 1
  xq -c $P -p /panels/panel-2/background-rgba -n \
     -t double -s 0.12 -t double -s 0.12 -t double -s 0.15 -t double -s 0.45

  local dock=20
  if has_plugin docklike; then
    xset_ $P /plugins/plugin-$dock string docklike
    dock_fixados "$dock"
  else
    warn "plugin docklike indisponível; usando a lista de janelas como dock"
    xset_ $P /plugins/plugin-$dock string tasklist
    xset_ $P /plugins/plugin-$dock/show-labels bool false
    xset_ $P /plugins/plugin-$dock/flat-buttons bool true
    xset_ $P /plugins/plugin-$dock/show-handle bool false
    xset_ $P /plugins/plugin-$dock/grouping uint 1
  fi
  xq -c $P -p /panels/panel-2/plugin-ids -n -t int -s "$dock" --force-array

  rm -rf "$HOME/.config/xfce4/panel/launcher-"* 2>/dev/null || true
  # se a sessão já reabriu o painel, só reinicia; senão, abre
  if pgrep -x xfce4-panel >/dev/null; then
    run xfce4-panel -r || true
  else
    ( setsid xfce4-panel >/dev/null 2>&1 </dev/null & )
  fi
  sleep 2
  ok "barra superior e dock prontas"
}

# apps fixados na dock (só os que existem neste computador)
dock_fixados() {
  local id="$1" apps=() d f
  for d in thunar org.xfce.thunar firefox-esr firefox chromium google-chrome \
           xfce4-terminal org.xfce.terminal code org.xfce.mousepad \
           libreoffice-startcenter xfce-settings-manager org.xfce.settings.manager; do
    for f in "/usr/share/applications/$d.desktop" "$HOME/.local/share/applications/$d.desktop"; do
      [ -f "$f" ] && { apps+=("$f"); break; }
    done
  done
  mkdir -p "$HOME/.config/xfce4/panel"
  {
    echo "[user]"
    printf 'pinned='; printf '%s;' "${apps[@]}"; echo
    echo "indicatorStyle=1"
    echo "indicatorOrientation=0"
    echo "showPreviews=true"
    echo "forceIconSize=true"
    echo "iconSize=40"
  } > "$HOME/.config/xfce4/panel/docklike-$id.rc"
}

# ------------------------------------------------------ efeitos (vidro fosco) --
efeitos() {
  if ! command -v picom >/dev/null; then
    warn "picom indisponível; mantendo o compositor do próprio Xfce"
    xset_ xfwm4 /general/use_compositing bool true
    return
  fi
  info "Ativando efeitos ($MODO)..."
  mkdir -p "$HOME/.config/picom" "$BIN_DIR" "$HOME/.config/autostart"
  cp "$SRC/config/picom.conf" "$HOME/.config/picom/deviammacos-completo.conf"
  cp "$SRC/config/picom-leve.conf" "$HOME/.config/picom/deviammacos-leve.conf"
  cp "$HOME/.config/picom/deviammacos-$MODO.conf" "$HOME/.config/picom/picom.conf"

  # o compositor do Xfce precisa ficar desligado para o picom funcionar
  xset_ xfwm4 /general/use_compositing bool false

  cat > "$BIN_DIR/deviammacos-picom" <<'EOF'
#!/bin/sh
# inicia o picom; se a placa de vídeo não aceitar OpenGL, cai para o modo simples
CONF="$HOME/.config/picom/picom.conf"
pkill -x picom 2>/dev/null
sleep 0.5
picom --config "$CONF" >/dev/null 2>&1 &
sleep 2
if ! pgrep -x picom >/dev/null; then
  picom --config "$CONF" --backend xrender >/dev/null 2>&1 &
fi
EOF
  chmod +x "$BIN_DIR/deviammacos-picom"

  cat > "$BIN_DIR/deviammacos-modo" <<'EOF'
#!/bin/sh
# troca entre os modos: deviammacos-modo leve | completo | desligado
case "$1" in
  leve|completo)
    cp "$HOME/.config/picom/deviammacos-$1.conf" "$HOME/.config/picom/picom.conf"
    xfconf-query -c xfwm4 -p /general/use_compositing -s false
    "$HOME/.local/bin/deviammacos-picom"
    echo "Modo $1 ativado." ;;
  desligado)
    pkill -x picom
    xfconf-query -c xfwm4 -p /general/use_compositing -s true
    echo "Efeitos do picom desligados (compositor do Xfce ligado)." ;;
  *) echo "Uso: deviammacos-modo leve | completo | desligado" ;;
esac
EOF
  chmod +x "$BIN_DIR/deviammacos-modo"

  cat > "$HOME/.config/autostart/deviammacos-picom.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=deviammacos efeitos
Comment=Vidro fosco, sombras e cantos arredondados
Exec=$BIN_DIR/deviammacos-picom
X-GNOME-Autostart-enabled=true
Hidden=false
EOF
  ( setsid "$BIN_DIR/deviammacos-picom" >/dev/null 2>&1 </dev/null & )
  ok "efeitos ativos (modo $MODO)"
}

# -------------------------------------------------------------------- widgets --
widgets() {
  if [ "$WIDGETS" -eq 0 ] || ! command -v conky >/dev/null; then
    rm -f "$HOME/.config/autostart/deviammacos-conky.desktop"
    return
  fi
  info "Criando widgets de relógio e sistema..."
  local intervalo=2
  [ "$MODO" = "leve" ] && intervalo=3
  mkdir -p "$HOME/.config/conky"
  sed -e "s/__FONT__/$FONT/g" -e "s/__INTERVAL__/$intervalo/g" \
    "$SRC/config/conky.conf" > "$HOME/.config/conky/deviammacos.conf"

  cat > "$HOME/.config/autostart/deviammacos-conky.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=deviammacos widgets
Exec=sh -c "sleep 5; conky -c $HOME/.config/conky/deviammacos.conf"
X-GNOME-Autostart-enabled=true
Hidden=false
EOF
  pkill -f "conky -c $HOME/.config/conky/deviammacos.conf" 2>/dev/null || true
  ( setsid conky -c "$HOME/.config/conky/deviammacos.conf" >/dev/null 2>&1 </dev/null & )
  ok "widgets ativos"
}

# -------------------------------------------------------------- tela de login --
tela_de_login() {
  [ "$LOGIN" -eq 0 ] && return
  if [ ! -x /usr/sbin/lightdm-gtk-greeter ]; then
    warn "tela de login não é a do LightDM GTK; pulando essa parte"
    return
  fi
  info "Personalizando a tela de login..."
  sudo tee /etc/lightdm/lightdm-gtk-greeter.conf >/dev/null <<EOF
# gerado pelo deviammacos (o original está em $DATA_DIR/backup-original)
[greeter]
background=$WALL_DIR/espaco.jpg
theme-name=WhiteSur-Dark
icon-theme-name=WhiteSur-dark
cursor-theme-name=WhiteSur-cursors
cursor-theme-size=24
font-name=$FONT 11
indicators=~host;~spacer;~clock;~spacer;~session;~power
clock-format=%a %-d %b   %H:%M
position=50%,center 50%,center
user-background=false
EOF
  ok "tela de login personalizada"
}

# ------------------------------------------------------------------ desfazer --
desfazer() {
  local src="$DATA_DIR/backup-original"
  [ -d "$src" ] || fail "não encontrei backup em $src."
  info "Voltando ao visual original..."
  pkill -x picom 2>/dev/null || true
  pkill -f "conky -c $HOME/.config/conky/deviammacos.conf" 2>/dev/null || true
  rm -f "$HOME/.config/autostart/deviammacos-picom.desktop" \
        "$HOME/.config/autostart/deviammacos-conky.desktop"

  run xfce4-panel --quit || true
  pkill -x xfconfd 2>/dev/null || true
  sleep 1
  local xml="$HOME/.config/xfce4/xfconf/xfce-perchannel-xml"
  local ch
  for ch in xsettings xfwm4 xfce4-desktop xfce4-panel; do
    if [ -f "$src/$ch.xml" ]; then cp "$src/$ch.xml" "$xml/"; else rm -f "$xml/$ch.xml"; fi
  done
  if [ -d "$src/panel-dir" ]; then
    rm -rf "$HOME/.config/xfce4/panel"
    cp -r "$src/panel-dir" "$HOME/.config/xfce4/panel"
  fi
  if [ -f "$src/lightdm-gtk-greeter.conf" ]; then
    sudo -v </dev/tty && sudo cp "$src/lightdm-gtk-greeter.conf" /etc/lightdm/
  fi
  ( setsid xfce4-panel >/dev/null 2>&1 </dev/null & )
  run xfdesktop --reload || true
  ok "visual original restaurado. Saia da sessão e entre de novo para concluir."
  echo "Os temas continuam instalados; para removê-los, apague /usr/share/themes/WhiteSur* e /usr/share/icons/WhiteSur*."
}

# ----------------------------------------------------------------------- main --
main() {
  local a
  for a in "$@"; do
    case "$a" in
      --leve) MODO="leve" ;;
      --completo) MODO="completo" ;;
      --sem-widgets) WIDGETS=0 ;;
      --sem-login) LOGIN=0 ;;
      --desfazer) DESFAZER=1 ;;
      -h|--help)
        echo "Opções: --leve  --sem-widgets  --sem-login  --desfazer"
        echo "Detalhes: https://github.com/Armandorocha13/deviammacos"
        exit 0 ;;
      *) warn "opção desconhecida: $a" ;;
    esac
  done

  mkdir -p "$DATA_DIR"
  : > "$LOG"
  echo
  echo "  deviammacos - Debian com visual estilo macOS"
  echo "  modo: $MODO   (log em $LOG)"
  echo

  checagens

  if [ "$DESFAZER" -eq 1 ]; then
    desfazer
    exit 0
  fi

  backup
  pacotes
  arquivos_do_repo
  temas
  escolher_fonte
  aparencia
  papel_de_parede
  painel
  efeitos
  widgets
  tela_de_login

  echo
  ok "Pronto! Saia da sessão e entre de novo para tudo aparecer certinho."
  echo
  echo "  Comandos úteis:"
  echo "    deviammacos-modo leve        # tira o desfoque se ficar lento"
  echo "    deviammacos-modo completo    # volta o vidro fosco"
  echo "    deviammacos-modo desligado   # desliga todos os efeitos"
  echo "    curl -fsSL https://raw.githubusercontent.com/Armandorocha13/deviammacos/main/install.sh | bash -s -- --desfazer"
  echo
}

main "$@"
