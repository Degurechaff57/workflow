#!/bin/bash

sudo apt update
sudo apt install git curl ca-certificates unzip tar build-essential \
  zsh alacritty cmake ninja-build gdb fzf ripgrep fd-find \
  python3 python3-venv python3-pip pkg-config xclip wl-clipboard

curl https://sh.rustup.rs -sSf | sh
cargo install --locked zellij
