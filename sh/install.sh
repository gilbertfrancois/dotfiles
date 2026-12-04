#!/usr/bin/env bash
set -xe

function link {
    # param: src 
    #    src file or folder inside this repo
    # param: dst
    #    dst location inside the $HOME folder
    rm -rf ${HOME}/$2
    ln -s ${HOME}/.dotfiles/$1 ${HOME}/$2
}

function add_env {
    FILE_PATH="${HOME}/.${1}"
    if [ -f "${FILE_PATH}" ]; then
        if grep -q ".dotfiles/sh/profile" ${FILE_PATH}
        then
            echo "  - Shell profile already added to ${FILE_PATH}."
        else
            echo "source ${HOME}/.dotfiles/sh/profile" >> ${FILE_PATH}
            echo "  - Shell profile added to ${FILE_PATH}."
        fi
    fi
}

function install_oh_my_zsh {
    # Under Ansible, curl/zsh are pre-installed and the login shell is set via
    # the user module, so skip the privileged bits here.
    if [ -z "${DOTFILES_ANSIBLE:-}" ]; then
        if [[ `uname -s` == "Linux" ]]; then
            sudo dnf install curl zsh
        elif [[ `uname -s` == "Darwin" ]]; then
            brew install curl
        fi
    fi
    rm -rf ${HOME}/.oh-my-zsh
    RUNZSH=no CHSH=no sh -c "$(curl -fsSL https://raw.github.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"
    link sh/gilbert.zsh-theme .oh-my-zsh/themes/gilbert.zsh-theme
    if [ -z "${DOTFILES_ANSIBLE:-}" ]; then
        chsh -s /bin/zsh
    fi
}

install_oh_my_zsh
link sh/zshrc .zshrc
# NOTE: do not link sh/profile to ~/.profile. GDM sources ~/.profile with
# /bin/sh (dash) and sh/profile uses bashisms, which breaks the graphical login.

echo "--- Adding stuff to the shell profile."
add_env bash_profile
add_env bashrc

