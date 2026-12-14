#!/usr/bin/env bash
set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

export LANGUAGE=C.UTF-8
export LC_ALL=C.UTF-8

info() { echo -e "${GREEN}[INFO]${NC} $1"; }
warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
error() { echo -e "${RED}[ERROR]${NC} $1"; exit 1; }

DOTFILES_DIR="$HOME/.dotfiles"
DOTFILES_REPO_HTTPS="https://github.com/csessh/.dotfiles.git"
DOTFILES_REPO_SSH="git@github.com:csessh/.dotfiles.git"

# Detect OS
detect_os() {
    if [ "$(uname -s)" != "Linux" ]; then
        error "Unsupported operating system: $(uname -s)"
    fi

    if [ -f /etc/fedora-release ]; then
        echo "fedora"
    elif [ -f /etc/os-release ]; then
        . /etc/os-release
        case "$ID" in
            ubuntu) echo "ubuntu" ;;
            nixos) echo "nixos" ;;
            debian) echo "debian" ;;
            *) echo "linux" ;;
        esac
    else
        echo "linux"
    fi
}

OS=$(detect_os)
info "Detected OS: $OS"

# Detect CPU architecture
detect_arch() {
    case "$(uname -m)" in
        x86_64)  echo "x86_64" ;;
        aarch64) echo "aarch64" ;;
        *)       error "Unsupported architecture: $(uname -m)" ;;
    esac
}

ARCH=$(detect_arch)
info "Detected architecture: $ARCH"

# Upgrade system packages
upgrade_system() {
    info "Upgrading system packages..."

    case "$OS" in
        fedora)
            sudo dnf upgrade -y
            ;;
        ubuntu|debian)
            sudo apt-get update
            sudo apt-get upgrade -y
            ;;
    esac
}

# Install essential packages (needed before nix/home-manager)
install_essentials() {
    info "Installing essential packages..."

    case "$OS" in
        fedora)
            sudo dnf install -y git stow curl zsh unzip make
            ;;
        ubuntu|debian)
            sudo apt-get install -y git stow curl zsh unzip make
            ;;
    esac
}

# Install Nix
install_nix() {
    # Check filesystem instead of command (nix may not be in PATH yet)
    if [ -d "/nix" ]; then
        info "Nix is already installed"
    else
        info "Installing Nix..."

        case "$OS" in
            fedora)
                # Use Fedora's native Nix package (has SELinux policies)
                sudo dnf install -y nix
                sudo systemctl enable --now nix-daemon
                ;;
            *)
                # Use official installer for other distros
                curl -L https://nixos.org/nix/install | sh -s -- --daemon --yes
                ;;
        esac
    fi

    source_nix
}

# Source nix environment
source_nix() {
    if [ -e '/nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh' ]; then
        . '/nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh'
    elif [ -e "$HOME/.nix-profile/etc/profile.d/nix.sh" ]; then
        . "$HOME/.nix-profile/etc/profile.d/nix.sh"
    fi
}

# Clone dotfiles
clone_dotfiles() {
    if [ -d "$DOTFILES_DIR" ]; then
        info "Dotfiles already exist, pulling latest changes..."
        git -C "$DOTFILES_DIR" pull --ff-only || warn "Could not pull latest changes"
    else
        info "Cloning dotfiles via HTTPS..."
        git clone "$DOTFILES_REPO_HTTPS" "$DOTFILES_DIR"
    fi

    # Ensure remote is SSH for future pushes (handles both fresh clone and existing HTTPS clone)
    info "Ensuring remote is set to SSH for future pushes..."
    git -C "$DOTFILES_DIR" remote set-url origin "$DOTFILES_REPO_SSH"
}

# Stow packages
stow_package() {
    local package=$1
    info "Stowing $package..."
    cd "$DOTFILES_DIR"
    stow -R "$package" 2>/dev/null || stow "$package"
}

# Install server packages needing system integration (Docker, Tailscale), no GUI apps
install_server_packages() {
    info "Installing server packages for $OS..."

    case "$OS" in
        fedora)
            # Add Docker repository
            if ! sudo dnf repolist | grep -q docker-ce; then
                info "Adding Docker repository..."
                sudo dnf -y install dnf-plugins-core
                sudo dnf config-manager addrepo --from-repofile=https://download.docker.com/linux/fedora/docker-ce.repo
            fi

            if ! sudo dnf repolist | grep -q tailscale; then
                info "Adding Tailscale repository..."
                sudo dnf config-manager addrepo --from-repofile=https://pkgs.tailscale.com/stable/fedora/tailscale.repo
            fi

            # Install packages (no pam-u2f)
            sudo dnf install -y \
                ca-certificates \
                curl \
                wget \
                openssl \
                docker-ce \
                docker-ce-cli \
                containerd.io \
                docker-buildx-plugin \
                docker-compose-plugin \
                tailscale

            sudo systemctl enable --now docker tailscaled
            ;;

        ubuntu|debian)
            # Add Docker repository
            if ! apt-cache policy | grep -q docker; then
                info "Adding Docker repository..."
                sudo apt-get update
                sudo apt-get install -y ca-certificates curl gnupg
                sudo install -m 0755 -d /etc/apt/keyrings
                curl -fsSL https://download.docker.com/linux/$OS/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
                sudo chmod a+r /etc/apt/keyrings/docker.gpg
                echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/$OS $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null
            fi

            if [ ! -f /etc/apt/sources.list.d/tailscale.list ]; then
                info "Adding Tailscale repository..."
                local codename
                codename=$(. /etc/os-release && echo "$VERSION_CODENAME")
                curl -fsSL "https://pkgs.tailscale.com/stable/$OS/$codename.noarmor.gpg" | sudo tee /usr/share/keyrings/tailscale-archive-keyring.gpg > /dev/null
                curl -fsSL "https://pkgs.tailscale.com/stable/$OS/$codename.tailscale-keyring.list" | sudo tee /etc/apt/sources.list.d/tailscale.list > /dev/null
            fi

            sudo apt-get update
            # Install packages (no libpam-u2f)
            sudo apt-get install -y \
                ca-certificates \
                curl \
                wget \
                openssl \
                docker-ce \
                docker-ce-cli \
                containerd.io \
                docker-buildx-plugin \
                docker-compose-plugin \
                tailscale

            sudo systemctl enable --now docker tailscaled
            ;;

        *)
            warn "Unknown OS: $OS - skipping server package installation"
            warn "Please install Docker and Tailscale manually"
            ;;
    esac
}

# Add user to docker group for rootless docker commands
setup_docker_group() {
    if groups "$USER" | grep -q docker; then
        info "User already in docker group"
        return
    fi

    info "Adding $USER to docker group..."
    sudo usermod -aG docker "$USER"
    warn "You'll need to log out and back in for docker group membership to take effect"
}

# Install oh-my-zsh and set up shell config
setup_shell() {
    # Step 1: Install oh-my-zsh if not present
    if [ ! -f "$HOME/.oh-my-zsh/oh-my-zsh.sh" ]; then
        # A failed install leaves ~/.oh-my-zsh holding only the stowed custom/ (or folded into a symlink
        # to it), and the installer refuses to run over an existing directory
        if [ -e "$HOME/.oh-my-zsh" ]; then
            info "Clearing incomplete oh-my-zsh..."
            (cd "$DOTFILES_DIR" && stow -D shell)
            if [ -d "$HOME/.oh-my-zsh" ]; then
                find "$HOME/.oh-my-zsh" -depth -type d -empty -delete
            fi
            if [ -e "$HOME/.oh-my-zsh" ]; then
                error "$HOME/.oh-my-zsh has no oh-my-zsh.sh but holds files stow doesn't own; move it aside and re-run"
            fi
        fi

        info "Installing oh-my-zsh..."
        local installer
        installer=$(mktemp)
        curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh -o "$installer"
        RUNZSH=no CHSH=no sh "$installer"
        rm -f "$installer"
    else
        info "oh-my-zsh is already installed"
    fi

    # Step 2: Remove stock zshrc (conflicts with stow)
    if [ -f "$HOME/.zshrc" ] && [ ! -L "$HOME/.zshrc" ]; then
        info "Removing stock .zshrc..."
        rm -f "$HOME/.zshrc"
    fi

    # Step 3: Stow shell config
    stow_package "shell"
}

# Install TPM (Tmux Plugin Manager)
install_tpm() {
    if [ -d "$HOME/.tmux/plugins/tpm" ]; then
        info "TPM is already installed"
        return
    fi

    info "Installing TPM..."
    git clone https://github.com/tmux-plugins/tpm "$HOME/.tmux/plugins/tpm"
}

# Change default shell to zsh
set_default_shell() {
    if [ "$SHELL" = "/bin/zsh" ] || [ "$SHELL" = "/usr/bin/zsh" ]; then
        info "Shell is already zsh"
        return
    fi

    info "Changing default shell to zsh..."
    sudo chsh -s "$(command -v zsh)" "$USER"
}

# NixOS declares packages, services and the login shell (home-manager/.config/home-manager/nixos/),
# so only the user-level steps run there.
bootstrap_nixos() {
    clone_dotfiles
    setup_shell
    install_tpm

    # Pre-create so stow links files into them; a folded directory would put secrets in the repo
    mkdir -p "$HOME/.claude" "$HOME/.config/ccstatusline"
    mkdir -p "$HOME/.ssh"
    chmod 700 "$HOME/.ssh"

    info "Stowing configuration packages..."
    for pkg in git nvim tmux bat fastfetch ghostty ssh claude; do
        stow_package "$pkg"
    done

    info "Building bat cache..."
    bat cache --build

    info "Bootstrap complete!"
}

# Main
main() {
    info "Starting bootstrap..."

    if [ "$OS" = "nixos" ]; then
        bootstrap_nixos
        return
    fi

    # Step 1: Upgrade system packages
    upgrade_system

    # Step 2: Install essentials (git, stow, curl, zsh, unzip)
    install_essentials

    # Step 3: Clone dotfiles (needed for stow)
    clone_dotfiles

    # Step 4: Install Nix
    install_nix

    # Step 5: Stow nix config to enable flakes
    stow_package "nix"

    # Step 6: Stow home-manager config (remove any existing config first)
    if [ -d "$HOME/.config/home-manager" ] && [ ! -L "$HOME/.config/home-manager" ]; then
        info "Removing existing home-manager config..."
        rm -rf "$HOME/.config/home-manager"
    fi
    stow_package "home-manager"

    # The old bootstrap's host-type file (it defaulted to desktop); home-manager refuses to switch while
    # it says desktop, and running this server-only bootstrap is the consent to drop it
    rm -f "$HOME/.config/host-type"

    # Step 7: Apply home-manager configuration via nix run (--impure to read $USER/$HOME)
    if [ "$ARCH" = "aarch64" ]; then
        HM_CONFIG="linux-arm-server"
    else
        HM_CONFIG="linux-server"
    fi
    info "Applying home-manager configuration ($HM_CONFIG)..."
    nix run home-manager -- switch --impure --flake "$DOTFILES_DIR/home-manager/.config/home-manager#$HM_CONFIG"

    # Source nix profile to get home-manager in PATH
    source_nix
    if [ -e "$HOME/.nix-profile/etc/profile.d/hm-session-vars.sh" ]; then
        set +u  # hm-session-vars.sh checks unbound variables
        . "$HOME/.nix-profile/etc/profile.d/hm-session-vars.sh"
        set -u
    fi
    export PATH="$HOME/.nix-profile/bin:$PATH"

    # Step 8: Install system packages (Docker, Tailscale)
    install_server_packages

    # Step 9: Add user to docker group
    setup_docker_group

    # Step 10: Set up shell (oh-my-zsh + stow shell config)
    setup_shell

    # Step 11: Install TPM
    install_tpm

    # Step 12: Stow remaining configs
    info "Stowing configuration packages..."
    for pkg in git nvim tmux bat fastfetch; do
        stow_package "$pkg"
    done

    # Step 13: Build bat cache for custom themes
    info "Building bat cache..."
    bat cache --build

    # Step 14: Set default shell
    set_default_shell

    info "Bootstrap complete!"
    warn "Please log out and back in for all changes to take effect."
}

main "$@"
