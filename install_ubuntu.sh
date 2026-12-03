#!/bin/bash
set -euo pipefail
trap 'echo "❌ Script failed at line $LINENO."; exit 1' ERR

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export DEBIAN_FRONTEND=noninteractive

if [ "$(id -u)" -eq 0 ]; then
  echo "❌ Run this as your normal user (not root / sudo). It calls sudo when needed."
  exit 1
fi

bashrc_add() { # bashrc_add <marker> <content>
  if ! grep -qF "$1" ~/.bashrc; then
    printf '\n%s\n' "$2" >>~/.bashrc
    echo "✅ Added '$1' to ~/.bashrc"
  fi
}

echo "🔧 Updating package lists..."
sudo apt update

echo "📦 Installing essential development tools..."
sudo apt install -y python3-pip python3-venv tmux git curl wget gnupg ca-certificates \
  software-properties-common apt-transport-https unzip zip pigz build-essential ruby-full \
  gh rclone sshfs bubblewrap htop tree direnv fontconfig dconf-cli

echo "📦 Installing clipboard, search, fuzzy finding, media tools..."
# Install one by one so a package missing on this Ubuntu release doesn't abort the rest
for pkg in xclip wl-clipboard ripgrep fd-find fzf poppler-utils chafa imagemagick \
  ffmpeg ffmpegthumbnailer vlc libreoffice remmina gnome-network-displays nautilus \
  gnome-control-center gnome-shell-extension-manager gnome-shell-extensions docker.io docker-compose-v2 docker-compose-plugin docker-compose epub-thumbnailer; do
  sudo apt install -y "$pkg" >/dev/null 2>&1 && echo "  ✅ $pkg" || echo "  ℹ️  $pkg not available, skipping"
done
sudo apt install -y libfuse2t64 2>/dev/null || sudo apt install -y libfuse2 || true

# fd is installed as fdfind on Ubuntu
mkdir -p ~/.local/bin
ln -sf "$(command -v fdfind)" ~/.local/bin/fd

echo "📦 Installing Alacritty..."
sudo apt install -y alacritty || {
  echo "ℹ️  alacritty not in apt, trying snap..."
  sudo snap install alacritty --classic
}

echo "🐳 Enabling Docker (adding $USER to docker group)..."
getent group docker >/dev/null || sudo groupadd docker
sudo usermod -aG docker "$USER" || true

# ----------------------------
# NERD FONT (JetBrainsMono, used by alacritty)
# ----------------------------
if ! fc-list | grep -qi "JetBrainsMono Nerd Font"; then
  echo "🔤 Installing JetBrainsMono Nerd Font..."
  mkdir -p ~/.local/share/fonts/JetBrainsMonoNF
  curl -fL -o /tmp/JetBrainsMono.tar.xz https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.tar.xz
  tar -xJf /tmp/JetBrainsMono.tar.xz -C ~/.local/share/fonts/JetBrainsMonoNF
  rm -f /tmp/JetBrainsMono.tar.xz
  fc-cache -f
else
  echo "ℹ️  JetBrainsMono Nerd Font already installed"
fi

# ----------------------------
# GUI APPS (same as NixOS: brave, vscode, chromium, discord, postman, tailscale, anydesk)
# ----------------------------
if ! command -v brave-browser >/dev/null; then
  echo "🌐 Installing Brave..."
  sudo curl -fsSLo /usr/share/keyrings/brave-browser-archive-keyring.gpg https://brave-browser-apt-release.s3.brave.com/brave-browser-archive-keyring.gpg
  echo "deb [signed-by=/usr/share/keyrings/brave-browser-archive-keyring.gpg] https://brave-browser-apt-release.s3.brave.com/ stable main" | sudo tee /etc/apt/sources.list.d/brave-browser-release.list >/dev/null
  sudo apt update && sudo apt install -y brave-browser || echo "⚠️  Brave install failed"
fi

if ! command -v code >/dev/null; then
  echo "💻 Installing VS Code..."
  curl -fsSL https://packages.microsoft.com/keys/microsoft.asc | gpg --dearmor | sudo tee /usr/share/keyrings/packages.microsoft.gpg >/dev/null
  echo "deb [arch=amd64 signed-by=/usr/share/keyrings/packages.microsoft.gpg] https://packages.microsoft.com/repos/code stable main" | sudo tee /etc/apt/sources.list.d/vscode.list >/dev/null
  sudo apt update && sudo apt install -y code || echo "⚠️  VS Code install failed"
fi

if ! command -v tailscale >/dev/null; then
  echo "🔒 Installing Tailscale..."
  curl -fsSL https://tailscale.com/install.sh | sh || echo "⚠️  Tailscale install failed"
fi

for app in chromium postman discord; do
  if snap list "$app" >/dev/null 2>&1; then
    echo "ℹ️  snap $app already installed"
  else
    echo "📦 Installing snap $app..."
    sudo timeout 300 snap install "$app" || echo "⚠️  $app install failed/timed out"
  fi
done

if ! command -v anydesk >/dev/null; then
  echo "🖥️  Installing AnyDesk..."
  curl -fsSL https://keys.anydesk.com/repos/DEB-GPG-KEY | sudo gpg --dearmor -o /usr/share/keyrings/anydesk.gpg
  echo "deb [signed-by=/usr/share/keyrings/anydesk.gpg] http://deb.anydesk.com/ all main" | sudo tee /etc/apt/sources.list.d/anydesk.list >/dev/null
  sudo apt update && sudo apt install -y anydesk || echo "⚠️  AnyDesk install failed"
fi

# ----------------------------
# GIT + DIRENV + BASH (mirrors nixos/home/home.nix)
# ----------------------------
git config --global user.name "dariussingh"
git config --global user.email "darius2121.ds@gmail.com"

bashrc_add 'direnv hook bash' 'eval "$(direnv hook bash)"'

# UTF-8 locale: without it tmux/nvim show icons and Nerd Font glyphs as "_" or "?"
sudo apt install -y locales >/dev/null 2>&1 || true
sudo locale-gen en_US.UTF-8 >/dev/null 2>&1 || true
sudo update-locale LANG=en_US.UTF-8 >/dev/null 2>&1 || true
bashrc_add 'DOTFILES LOCALE' '# DOTFILES LOCALE
export LANG=en_US.UTF-8
export LC_ALL=en_US.UTF-8
alias tmux="tmux -u"'

bashrc_add 'DOTFILES ALIASES' '# DOTFILES ALIASES
alias sync-obsidian="cd ~/Development/Obsidian && ./sync_obsidian.sh"
alias mount-s24="cd ~/Development && sshfs i2v@192.168.1.24:/media/8tb_drive s24_8tb_drive"
alias mount-s21="cd ~/Development && sshfs i2v@192.168.1.21:/media/2tb_drive ./s21_2tb_drive/"
alias mount-datacrunch="cd ~/Development && sshfs root@31.22.104.149:/media ./datacrunch_drive"
alias rebuild-os="cd ~/dotfiles/ && ./install_ubuntu.sh"'

# ----------------------------
# INSTALL UV (Fast Python package/dependency manager)
# ----------------------------
echo "[+] Installing uv..."
curl -LsSf https://astral.sh/uv/install.sh | sh

export PATH="$HOME/.local/bin:$PATH"
if ! grep -q 'uv PATH' ~/.bashrc; then
  echo 'export PATH="$HOME/.local/bin:$PATH"  # uv PATH' >> ~/.bashrc
  echo "✅ Added uv path to ~/.bashrc"
fi

echo "✅ uv version: $(uv --version)"

# Alias pip -> uv pip
if ! grep -q 'alias pip=' ~/.bashrc; then
  echo 'alias pip="uv pip"' >> ~/.bashrc
  echo "✅ Added alias: pip -> uv pip"
else
  echo "ℹ️  pip alias already exists in ~/.bashrc, skipping..."
fi

# ----------------------------
# INSTALL LAZYGIT
# ----------------------------
echo "📦 Installing LazyGit manually from GitHub..."
LAZYGIT_VERSION=$(curl -s https://api.github.com/repos/jesseduffield/lazygit/releases/latest | grep -oP '"tag_name": "\Kv[0-9.]+' )
curl -Lo lazygit.tar.gz "https://github.com/jesseduffield/lazygit/releases/download/${LAZYGIT_VERSION}/lazygit_${LAZYGIT_VERSION#v}_Linux_x86_64.tar.gz"
tar -xzf lazygit.tar.gz lazygit
sudo install lazygit /usr/local/bin/
rm lazygit lazygit.tar.gz
echo "✅ LazyGit $(lazygit --version) installed"

# ----------------------------
# INSTALL LATEST NEOVIM (AppImage)
# ----------------------------
echo "🌐 Downloading latest Neovim AppImage..."
curl -LO https://github.com/neovim/neovim/releases/latest/download/nvim-linux-x86_64.appimage
chmod u+x nvim-linux-x86_64.appimage

echo "📁 Installing Neovim to /opt/nvim..."
sudo mkdir -p /opt/nvim
sudo mv nvim-linux-x86_64.appimage /opt/nvim/nvim

if ! grep -q '/opt/nvim' ~/.bashrc; then
  echo 'export PATH="$PATH:/opt/nvim"' >>~/.bashrc
  echo "✅ Added /opt/nvim to PATH in ~/.bashrc"
else
  echo "ℹ️  /opt/nvim already in PATH"
fi

if ! grep -q '^export EDITOR=nvim$' ~/.bashrc; then
  echo 'export EDITOR=nvim' >>~/.bashrc
  echo "✅ Added EDITOR=nvim to ~/.bashrc"
else
  echo "ℹ️  EDITOR already set to nvim in ~/.bashrc"
fi

echo "✅ Neovim installed to /opt/nvim/nvim"

# ----------------------------
# INSTALL NVM + NODE + NPM
# ----------------------------
echo "📦 Installing NVM (Node Version Manager)..."
export NVM_DIR="$HOME/.nvm"
if [ ! -d "$NVM_DIR" ]; then
  curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.39.7/install.sh | bash
else
  echo "ℹ️  NVM already installed, skipping..."
fi

if ! grep -q 'NVM Configuration' ~/.bashrc; then
  cat <<'EOF' >>~/.bashrc

# NVM Configuration
export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"
[ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion"
EOF
  echo "✅ NVM setup added to ~/.bashrc"
else
  echo "ℹ️  NVM already configured in ~/.bashrc"
fi

export NVM_DIR="$HOME/.nvm"
if [ -s "$NVM_DIR/nvm.sh" ]; then
  . "$NVM_DIR/nvm.sh"
else
  echo "❌ NVM script not found at $NVM_DIR/nvm.sh"
  exit 1
fi

# Clean up the old npm prefix from earlier runs (conflicts with nvm)
if [ -f ~/.npmrc ]; then sed -i '/^prefix=/d;/^globalconfig=/d' ~/.npmrc; fi
sed -i '/# npm-global$/d' ~/.bashrc

echo "📥 Installing latest Node.js (LTS) via NVM..."
nvm install --lts || echo "⚠️  Node.js LTS may already be installed."
NODE_LTS_VERSION=$(nvm ls --no-colors | grep -oE 'v[0-9]+\.[0-9]+\.[0-9]+' | head -1)

if [[ -n "$NODE_LTS_VERSION" ]]; then
  nvm use --delete-prefix "$NODE_LTS_VERSION" --silent
  nvm alias default "$NODE_LTS_VERSION"
  echo "✅ Node.js: $(node -v), NPM: $(npm -v)"
else
  echo "❌ Failed to detect installed Node.js LTS version."
  exit 1
fi

# ----------------------------
# INSTALL DEV CONTAINERS CLI
# ----------------------------
echo "📦 Installing Dev Containers CLI..."
npm install -g @devcontainers/cli
echo "✅ Dev Containers CLI installed: $(devcontainer --version)"

# ----------------------------
# VIRTUALENV HELPERS (using uv)
# ----------------------------
echo "🛠️  Adding virtualenv helpers to ~/.bashrc..."
VENV_HELPERS='
# ----------------------------
# VIRTUALENV HELPERS
# ----------------------------
mkvirtualenv() {
  if [ -z "$1" ]; then
    echo "Usage: mkvirtualenv <env_name>"
  else
    uv venv "$HOME/.virtualenvs/$1"
    echo "✅ Virtualenv created at ~/.virtualenvs/$1"
    echo "💡 To activate it, run: workon $1"
  fi
}
workon() {
  if [ -z "$1" ]; then
    echo "Usage: workon <env_name>"
    echo "Available environments:"
    ls "$HOME/.virtualenvs"
  else
    local env_path="$HOME/.virtualenvs/$1"
    if [ -d "$env_path" ]; then
      source "$env_path/bin/activate"
    else
      echo "❌ No virtualenv named '\''$1'\'' found in ~/.virtualenvs/"
    fi
  fi
}
_complete_workon() {
  COMPREPLY=($(compgen -W "$(ls -1 "$HOME/.virtualenvs")" -- "${COMP_WORDS[1]}"))
}
complete -F _complete_workon workon
'

if ! grep -q 'VIRTUALENV HELPERS' ~/.bashrc; then
  echo "$VENV_HELPERS" >>~/.bashrc
  echo "✅ Virtualenv helpers added to ~/.bashrc"
else
  echo "ℹ️  Virtualenv helpers already exist in ~/.bashrc, skipping..."
fi

echo "📁 Creating ~/.virtualenvs directory..."
mkdir -p ~/.virtualenvs

echo "🌱 Creating base virtual environment: ~/.virtualenvs/base..."
uv venv ~/.virtualenvs/base
echo "✅ Base virtualenv created."
echo "💡 To activate it now, run: workon base"

# ----------------------------
# Install Neovim Python + Node support
# ----------------------------
echo "🐍 Installing neovim Python module in base virtualenv..."
uv pip install -U neovim --python ~/.virtualenvs/base/bin/python

echo "🟢 Installing neovim Node.js package..."
npm install -g neovim

# ----------------------------
# INSTALL CLAUDE CODE CLI (npm)
# ----------------------------
echo "🤖 Installing Claude Code CLI..."

# nvm installs global packages in its own user-writable dir (no sudo needed).
# Do NOT set an npm "prefix" - it is incompatible with nvm.

echo "📦 Installing Claude Code CLI globally..."
npm install -g @anthropic-ai/claude-code

echo "✅ Claude Code installed: $(claude --version 2>/dev/null || echo 'installed')"

echo "📦 Installing Codex CLI globally..."
npm install -g @openai/codex
echo "✅ Codex installed: $(codex --version 2>/dev/null || echo 'installed')"

echo "📦 Installing OpenCode globally..."
npm install -g opencode-ai


# ----------------------------
# FORCE INSTALL Lazy.nvim PLUGIN MANAGER
# ----------------------------
echo "📦 Installing Lazy.nvim plugin manager..."
LAZY_PATH="$HOME/.local/share/nvim/lazy/lazy.nvim"
rm -rf "$LAZY_PATH"
git clone https://github.com/folke/lazy.nvim.git "$LAZY_PATH"
echo "✅ Lazy.nvim freshly installed to $LAZY_PATH"

# ----------------------------
# SYMLINK CONFIGS
# ----------------------------
echo "🔗 Symlinking Neovim config: ~/.config/nvim -> $REPO_DIR/nvim"
mkdir -p ~/.config
rm -rf ~/.config/nvim
ln -sfn "$REPO_DIR/nvim" ~/.config/nvim

echo "🔗 Symlinking Alacritty config"
rm -rf ~/.config/alacritty
mkdir -p ~/.config/alacritty
ln -sfn "$REPO_DIR/alacritty/alacritty.toml" ~/.config/alacritty/alacritty.toml

echo "🔗 Symlinking tmux config"
mkdir -p ~/.tmux
ln -sfn "$REPO_DIR/tmux/tmux.conf" ~/.tmux/tmux.conf

# Link each skill individually (same as NixOS) so the skills dirs stay real, writable dirs
for dir in ~/.claude/skills ~/.config/opencode/skills ~/.codex/skills; do
  echo "🔗 Symlinking skills into $dir"
  [ -L "$dir" ] && rm -f "$dir"
  mkdir -p "$dir"
  for skill in "$REPO_DIR"/ai/skills/*/; do
    ln -sfn "${skill%/}" "$dir/$(basename "$skill")"
  done
done

echo 'source-file ~/.tmux/tmux.conf' > ~/.tmux.conf
echo "~/.tmux.conf has been replaced to source ~/.tmux/tmux.conf"

# ----------------------------
# INSTALL TPM (Tmux Plugin Manager)
# ----------------------------
echo "🔌 Installing TPM (Tmux Plugin Manager)..."
if [ ! -d ~/.tmux/plugins/tpm ]; then
  git clone https://github.com/tmux-plugins/tpm ~/.tmux/plugins/tpm
else
  echo "ℹ️  TPM already exists, skipping..."
fi

# ----------------------------
# INSTALL TMUX PLUGINS
# ----------------------------
echo "📜 Installing tmux plugins using TPM..."
tmux new-session -d -s plugin-install-session "sleep 1; tmux source-file ~/.tmux.conf; ~/.tmux/plugins/tpm/bin/install_plugins; sleep 2"
sleep 4
tmux kill-session -t plugin-install-session 2>/dev/null || true
echo "✅ tmux plugins installed!"

# ----------------------------
# ADD DISPLAY SERVER CHECK TO ~/.bashrc
# ----------------------------
DISPLAY_CHECK='
# ----------------------------
# DISPLAY SERVER CHECK
# ----------------------------
if [ "$XDG_SESSION_TYPE" = "wayland" ]; then
    echo -e "\e[32mYou are running: Wayland\e[0m"
elif [ "$XDG_SESSION_TYPE" = "x11" ]; then
    echo -e "\e[31mYou are running: X11 (Xorg)\e[0m"
else
    echo -e "\e[33mDisplay server: Unknown ($XDG_SESSION_TYPE)\e[0m"
fi
'

if ! grep -q 'DISPLAY SERVER CHECK' ~/.bashrc; then
  echo "$DISPLAY_CHECK" >>~/.bashrc
  echo "✅ Display server check added to ~/.bashrc"
else
  echo "ℹ️  Display server check already exists in ~/.bashrc, skipping..."
fi

# ----------------------------
# GNOME SETTINGS + KEYBINDINGS (mirrors nixos/home/gnome.nix)
# ----------------------------
if command -v gsettings >/dev/null && [ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]; then
  echo "⌨️  Configuring GNOME workspaces and keybindings..."
  gsettings set org.gnome.mutter dynamic-workspaces false
  gsettings set org.gnome.desktop.wm.preferences num-workspaces 9
  for i in 1 2 3 4 5 6 7 8 9; do
    gsettings set org.gnome.desktop.wm.keybindings "switch-to-workspace-$i" "['<Alt>$i']"
    gsettings set org.gnome.desktop.wm.keybindings "move-to-workspace-$i" "['<Shift><Alt>$i']"
    # Ubuntu dock binds Super+N to launch apps; free it so it doesn't clash
    gsettings set org.gnome.shell.keybindings "switch-to-application-$i" "[]" 2>/dev/null || true
  done

  # Ctrl+W closes the window (overrides Ctrl+W in apps, e.g. closing browser tabs)
  gsettings set org.gnome.desktop.wm.keybindings close "['<Control>w']"
  # Super+Shift+S opens the screenshot tool instead of Print
  gsettings set org.gnome.shell.keybindings show-screenshot-ui "['<Shift><Super>s']"

  KB=/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings
  set_kb() { # idx name command binding
    gsettings set "org.gnome.settings-daemon.plugins.media-keys.custom-keybinding:$KB/custom$1/" name "$2"
    gsettings set "org.gnome.settings-daemon.plugins.media-keys.custom-keybinding:$KB/custom$1/" command "$3"
    gsettings set "org.gnome.settings-daemon.plugins.media-keys.custom-keybinding:$KB/custom$1/" binding "$4"
  }
  ALACRITTY="$(command -v alacritty || echo /snap/bin/alacritty)"
  set_kb 0 "Open Alacritty (Copilot Key)" "$ALACRITTY" "<Shift><Super>TouchpadOff"
  set_kb 1 "Open File Explorer"           "nautilus"    "<Super>e"
  set_kb 2 "Open VSCode"                  "code"        "<Super>period"
  set_kb 3 "Open Settings"                "gnome-control-center" "<Super><Shift>p"
  set_kb 4 "Open Brave"                   "brave-browser" "<Super>b"
  set_kb 5 "Open Alacritty (Menu Key)"    "$ALACRITTY"  "Menu"
  gsettings set org.gnome.settings-daemon.plugins.media-keys custom-keybindings \
    "['$KB/custom0/', '$KB/custom1/', '$KB/custom2/', '$KB/custom3/', '$KB/custom4/', '$KB/custom5/']"

  # Super+period is the emoji picker in IBus; unbind it so VSCode shortcut works
  gsettings set org.freedesktop.ibus.panel.emoji hotkey "[]" 2>/dev/null || true

  # Make Alacritty the default terminal
  gsettings set org.gnome.desktop.default-applications.terminal exec "$ALACRITTY" 2>/dev/null || true
  # Workspace number indicator in the top bar (from gnome-shell-extensions).
  # Edit enabled-extensions directly: `gnome-extensions enable` fails until the shell reloads.
  WS_EXT="workspace-indicator@gnome-shell-extensions.gcampax.github.com"
  if [ -d "/usr/share/gnome-shell/extensions/$WS_EXT" ]; then
    gsettings set org.gnome.shell disable-user-extensions false
    ENABLED="$(gsettings get org.gnome.shell enabled-extensions)"
    if [[ "$ENABLED" != *"$WS_EXT"* ]]; then
      if [[ "$ENABLED" == "@as []" || "$ENABLED" == "[]" ]]; then
        gsettings set org.gnome.shell enabled-extensions "['$WS_EXT']"
      else
        gsettings set org.gnome.shell enabled-extensions "${ENABLED%]}, '$WS_EXT']"
      fi
      echo "✅ Enabled Workspace Indicator extension"
    fi
  fi

  echo "✅ GNOME keybindings configured"
else
  echo "⚠️  No GNOME session/dbus detected; skipping keybindings. Re-run from a desktop terminal."
fi

# ----------------------------
# FINAL MESSAGE
# ----------------------------
echo "ℹ️  Log out/in so docker group + keybindings fully apply. Run: sudo tailscale up"
echo "🔄 Please run 'source ~/.bashrc' or restart your terminal to activate all changes."
echo "🎉 Full development environment setup is complete!"
