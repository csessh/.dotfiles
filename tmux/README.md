# tmux

Terminal multiplexer configuration.

## Configuration

```bash
cd ~/.dotfiles
stow tmux
```

## Files

`.tmux.conf` sources `~/.config/tmux/conf.d/*.conf` in filename order, then loads plugins. `@plugin` lines stay in `.tmux.conf` because TPM only reads them from there.

| File | Contents |
|------|----------|
| `10-options.conf` | Prefix, clipboard, indexing, nvim settings, mouse, screensaver |
| `20-keys.conf` | Key bindings |
| `30-statusbar.conf` | Status bar, pane border labels |
| `40-theme.conf` | Cyberdream mode indicator and message colours |

## Plugin Manager

[TPM](https://github.com/tmux-plugins/tpm) (Tmux Plugin Manager):
```bash
git clone https://github.com/tmux-plugins/tpm ~/.tmux/plugins/tpm
```

## Plugins

- **tmux-mode-indicator**: Visual mode indicator
- **vim-tmux-navigator**: Seamless nvim/tmux navigation
- **tmux-better-mouse-mode**: Enhanced mouse support
- **tmux-resurrect**: Session persistence

## Theme

Cyberdream color palette with custom mode indicators:
- Green: Normal
- Orange: Wait/Prefix
- Yellow: Copy mode
- Red: Sync mode

The active pane border follows the same colours. Status bar, windows, pane borders and copy-mode selection use Cyberdream hex values, not the terminal's ANSI palette.

## Key Bindings

Prefix: `C-Space` (Ctrl+Space)

### Pane Navigation

| Binding | Action |
|---------|--------|
| `<prefix>h` | Select pane left |
| `<prefix>j` | Select pane down |
| `<prefix>k` | Select pane up |
| `<prefix>l` | Select pane right |
| `C-h/j/k/l` | Seamless nvim/tmux navigation (vim-tmux-navigator) |

### Pane Management

| Binding | Action |
|---------|--------|
| `<prefix>H` | Swap pane left |
| `<prefix>J` | Swap pane down |
| `<prefix>K` | Swap pane up |
| `<prefix>L` | Swap pane right |
| `M-h/j/k/l` | Resize pane by 5 units (no prefix) |

### Splits

| Binding | Action |
|---------|--------|
| `<prefix>s` | Horizontal split (preserves cwd) |
| `<prefix>v` | Vertical split (preserves cwd) |

### Session Management (tmux-resurrect)

| Binding | Action |
|---------|--------|
| `<prefix>C-s` | Save session |
| `<prefix>C-r` | Restore session |

### Other

| Binding | Action |
|---------|--------|
| `<prefix>r` | Reload config |
| `<prefix>t` | Set pane label (shown in pane border) |
| `<prefix>T` | Rename window |
| `<prefix>Enter` | Toggle synchronize-panes |

## Settings

- **Index**: Starts at 1
- **Mouse**: Enabled
- **Status bar**: Top
- **Scroll speed**: 1 line per scroll
- **Escape time**: 1ms (for nvim compatibility)

## Screensaver

After 15 minutes of inactivity, `cmatrix` runs as a screensaver.

## Dependencies

Installed via Nix home-manager (see `home-manager/.config/home-manager/packages.nix`).
