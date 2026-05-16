# dotfiles

Managed with [GNU Stow](https://www.gnu.org/software/stow/). Each top-level directory is a stow "package" mirroring its target layout under `$HOME`.

## Layout

```
bash/         -> ~/.bashrc
git/          -> ~/.gitconfig
nvim/         -> ~/.config/nvim/
tmux/         -> ~/.config/tmux/
lazygit/      -> ~/.config/lazygit/
lazydocker/   -> ~/.config/lazydocker/
htop/         -> ~/.config/htop/
```

## Install on a new machine

```sh
sudo apt install -y stow git
git clone git@github.com:<you>/dotfiles.git ~/dotfiles
cd ~/dotfiles
stow nvim tmux bash git lazygit lazydocker htop
```

If any of those targets already exist as real files, move/delete them first — stow refuses to overwrite.

### tmux plugins (TPM)

```sh
git clone https://github.com/tmux-plugins/tpm ~/.tmux/plugins/tpm
# inside tmux: prefix + I to install plugins
```

### neovim plugins (lazy.nvim)

First launch of `nvim` will bootstrap lazy.nvim and install plugins.

## Add a new tool

```sh
mkdir -p ~/dotfiles/foo/.config/foo
mv ~/.config/foo/* ~/dotfiles/foo/.config/foo/
rmdir ~/.config/foo
cd ~/dotfiles && stow foo
```

## Remove (unstow) a package

```sh
cd ~/dotfiles && stow -D nvim
```
