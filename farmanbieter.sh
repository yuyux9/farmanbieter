#!/usr/bin/env bash
#
# farmanbieter — CulhwchFarm (flag farm) deploy script
# by yuyu from 893crew
#
# Bash-only features are used below ([[ ]], &>, pipefail), so if this script was
# started by a POSIX shell (sh/dash/busybox) re-exec it under bash instead of
# dying on the first bashism.
if [ -z "${BASH_VERSION:-}" ]; then
    if [ -f "${0:-}" ] && command -v bash >/dev/null 2>&1; then
        exec bash "$0" "$@"
    fi
    echo "farmanbieter.sh: bash is required - run it with: bash farmanbieter.sh" >&2
    exit 1
fi
set -euo pipefail

#~WELCOME MESSAGE~
cat << "EOF"
                                                                                        ..       .                    s                             
   oec :                                                                         . uW8"        @88>                 :8                             
 @88888                 .u    .      ..    .     :                   u.    u.   `t888         %8P                 .88                  .u    .   
 8"*88%        u      .d88B :@8c   .888: x888  x888.        u      x@88k u@88c.  8888   .      .         .u      :888ooo      .u     .d88B :@8c  
 8b.        us888u.  ="8888f8888r ~`8888~'888X`?888f`    us888u.  ^"8888""8888"  9888.z88N   .@88u    ud8888.  -*8888888   ud8888.  ="8888f8888r 
u888888> .@88 "8888"   4888>'88"    X888  888X '888>  .@88 "8888"   8888  888R   9888  888E ''888E` :888'8888.   8888    :888'8888.   4888>'88"  
 8888R   9888  9888    4888> '      X888  888X '888>  9888  9888    8888  888R   9888  888E   888E  d888 '88%"   8888    d888 '88%"   4888> '    
 8888P   9888  9888    4888>        X888  888X '888>  9888  9888    8888  888R   9888  888E   888E  8888.+"      8888    8888.+"      4888>      
 *888>   9888  9888   .d888L .+     X888  888X '888>  9888  9888    8888  888R   9888  888E   888E  8888L       .8888Lu= 8888L       .d888L .+   
 4888    9888  9888   ^"8888*"     "*88%""*88" '888!` 9888  9888   "*88*" 8888" .8888  888"   888&  '8888c. .+  ^%888*   '8888c. .+  ^"8888*"    
 '888    "888*""888"     "Y"         `~    "    `"`   "888*""888"    ""   'Y"    `%888*%"     R888"  "88888%      'Y"     "88888%       "Y"      
  88R     ^Y"   ^Y'                                    ^Y"   ^Y'                    "`         ""      "YP'                 "YP'                  
  88>                                                                                                                                            
  48                                                                                                                                            
  '8                                                                                                                                            
  "                                                                                                                                            

                                                                      [yuyu]
                                                                    [893crew~]

EOF

#~HELPERS~
log_ok()   { gum style --foreground 2 "$@"; }
log_warn() { gum style --foreground 3 "$@"; }
log_err()  { gum style --foreground 1 "$@"; }

#~RANDOM PASSWORD~ (pipefail-safe)
gen_password() {
    local length="${1:-32}"
    set +o pipefail
    LC_ALL=C tr -dc 'A-Za-z0-9' < /dev/urandom | head -c "$length"
    set -o pipefail
    echo
}

apt_install() {
    gum spin --spinner dot --title "Installing $*" -- sudo apt-get install -y "$@"
}

#~OS CHECK~
APT_OS=false
if [ -f /etc/os-release ]; then
    # shellcheck disable=SC1091
    . /etc/os-release
else
    ID="unknown"
fi
case "${ID:-unknown}" in
    ubuntu|debian|kali|linuxmint|pop|raspbian) APT_OS=true ;;
    *) APT_OS=false ;;
esac

#~MAKE SURE WE HAVE A DOWNLOADER~ (needed for the gum install)
if ! command -v curl &> /dev/null && ! command -v wget &> /dev/null; then
    sudo apt-get update && sudo apt-get install -y curl wget
fi

#~INSTALL GUM~
echo " "
if ! command -v gum &> /dev/null; then
    echo "gum not found, installing gum..."
    if [ "${APT_OS}" = true ]; then
        sudo mkdir -p /etc/apt/keyrings
        curl -fsSL https://repo.charm.sh/apt/gpg.key | sudo gpg --dearmor --yes -o /etc/apt/keyrings/charm.gpg
        echo "deb [signed-by=/etc/apt/keyrings/charm.gpg] https://repo.charm.sh/apt/ * *" | sudo tee /etc/apt/sources.list.d/charm.list
        sudo apt-get update && sudo apt-get install -y gum
    else
        # static binary fallback for non-apt distros
        GUM_VERSION="v0.14.5"
        case "$(uname -m)" in
            x86_64)      GUM_ARCH="x86_64" ;;
            aarch64|arm64) GUM_ARCH="arm64" ;;
            *) echo "Unsupported architecture for the gum binary. Install gum manually: https://github.com/charmbracelet/gum#installation"; exit 1 ;;
        esac
        curl -fsSL "https://github.com/charmbracelet/gum/releases/download/${GUM_VERSION}/gum_0.14.5_linux_${GUM_ARCH}.tar.gz" \
            | sudo tar -xzf - -C /usr/local/bin gum
    fi
    if ! command -v gum &> /dev/null; then
        gum style --foreground 1 "Failed to install gum. Please install it manually."
        exit 1
    fi
    gum style --foreground 2 "gum installed successfully."
fi

[ "${APT_OS}" = true ] || log_warn "Non apt-based OS detected (${ID}). Auto-install of git/docker may fail — install them manually if needed."

#~CHECK IF YOU ARE CONNECTED TO THE WORLD~
echo " "
ONLINE=false
for host in https://github.com https://gitlab.com https://deb.debian.org; do
    if curl -fsS --max-time 5 -o /dev/null "$host" 2>/dev/null || wget -q --spider --timeout=5 "$host" 2>/dev/null; then
        ONLINE=true
        break
    fi
done
if [ "${ONLINE}" = true ]; then
    gum style --foreground 2 --bold --margin "1" "Ok, you are online, let's begin."
else
    gum style --foreground 1 --bold --margin "1" "Seems like you are offline, I cannot reach github.com/gitlab.com/deb.debian.org."
    if ! gum confirm "Continue anyway? (only makes sense if everything is already installed)"; then
        gum style --foreground 1 "User declined. Exiting..."
        exit 1
    fi
fi

#~USER AGREEDMENT~
echo " "
if ! gum confirm "This script will install, set, and deploy CulhwchFarm. Do you want to continue?"; then
    gum style --foreground 1 "User declined. Exiting..."
    exit 1
fi
echo " "

#~INSTALLING FARM N CHECKING FOR GIT~
echo " "
if ! command -v git &> /dev/null; then
    apt_install git
    gum style --foreground 2 "Git successfully installed!"
else
    gum style --foreground 2 "Git is already installed!"
fi

#~CLONING FARM~ (idempotent: re-runs update instead of failing)
echo " "
if [ -d CulhwchFarm/.git ]; then
    if gum confirm "CulhwchFarm is already cloned here. Pull the latest version?"; then
        (cd CulhwchFarm && git pull --ff-only && git submodule update --init --recursive) \
            || gum style --foreground 3 "Could not update CulhwchFarm, continuing with the local copy."
    fi
elif gum confirm "Git is ready. Do you want to clone and set up CulhwchFarm?"; then
    git clone --recurse-submodules https://github.com/arkiix/CulhwchFarm.git
    gum style --foreground 2 "CulhwchFarm repository cloned successfully!"
else
    gum style --foreground 1 "What do you want from me then, kutabare..."
    exit 1
fi
cd CulhwchFarm || { gum style --foreground 1 "CulhwchFarm directory not found. Exiting..."; exit 1; }
echo " "

#~SETTING UP FARM~ (always show the real password afterwards, whatever the answer is)
echo " "
if gum confirm "Ready to change your default dashboard password?"; then
    NEWPASS=$(gen_password 12)
    sed -i -E "s/^([[:space:]]*SERVER_PASSWORD:).*/\1 '${NEWPASS}'/" compose.yml
    if grep -q "SERVER_PASSWORD: '${NEWPASS}'" compose.yml; then
        gum style --foreground 2 "Password updated successfully!"
    else
        gum style --foreground 1 "Could not rewrite SERVER_PASSWORD in compose.yml — set it manually before the game!"
    fi
else
    gum style --foreground 1 "There is need to be y, but you pick n, fuck you, uwu."
    # read whatever password compose.yml actually has right now
    NEWPASS=$(sed -nE "s/^[[:space:]]*SERVER_PASSWORD: *'?([^'[:space:]]+)'?.*/\1/p" compose.yml | head -n1)
    [ -n "$NEWPASS" ] || NEWPASS='893'
    gum style --foreground 3 "Keeping the current password (${NEWPASS}). Change it in compose.yml before the game!"
fi

#~DEPLOYING FARM~
echo " "
if ! command -v docker &> /dev/null; then
    apt_install docker.io || apt_install docker
    gum style --foreground 2 "Docker successfully installed!"
else
    gum style --foreground 2 "Docker is already installed!"
fi

if docker compose version &> /dev/null; then
    gum style --foreground 2 "Docker Compose (plugin) is already installed!"
elif command -v docker-compose &> /dev/null; then
    gum style --foreground 2 "Docker Compose is already installed!"
else
    apt_install docker-compose-v2 || apt_install docker-compose
    docker compose version &> /dev/null || command -v docker-compose &> /dev/null \
        || { gum style --foreground 1 "Failed to install Docker Compose. Please install it manually."; exit 1; }
    gum style --foreground 2 "Docker Compose successfully installed!"
fi

echo " "
if gum confirm "Finally, do you want to deploy your farm?"; then
    if docker compose version &> /dev/null; then
        sudo docker compose up --build -d
    else
        # legacy v1 doesn't know about compose.yml
        sudo docker-compose -f compose.yml up --build -d
    fi
    if sudo docker ps --format '{{.Names}}' 2>/dev/null | grep -qi 'culhwchfarm'; then
        gum style --foreground 2 --border double --border-foreground 3 --margin "1" --padding "1" \
        "FARM IS RUNNING ON - http://localhost:8893 & FARM PASSWORD - ${NEWPASS}"
    else
        gum style --foreground 1 "Deploy finished, but farm containers don't seem to be running. Check: docker compose ps"
    fi
else
    gum style --foreground 1 "Deployment canceled by looser."
fi

echo " "
echo "

⠀⠀⠀⠀⠀⠀⢀⣤⣶⣶⣖⣦⣄⡀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⢀⣾⡟⣉⣽⣿⢿⡿⣿⣿⣆⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⢠⣿⣿⣿⡗⠋⠙⡿⣷⢌⣿⣿⠀⠀⠀⠀⠀⠀⠀
⣷⣄⣀⣿⣿⣿⣿⣷⣦⣤⣾⣿⣿⣿⡿⠀⠀⠀⠀⠀⠀⠀
⠈⠙⠛⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣧⡀⠀⢀⠀⠀⠀⠀
⠀⠀⠀⠸⣿⣿⣿⣿⣿⣿⣿⣿⣿⡟⠻⠿⠿⠋⠀⠀⠀⠀
⠀⠀⠀⠀⠹⣿⣿⣿⣿⣿⣿⣿⣿⡇⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠈⢿⣿⣿⣿⣿⣿⣿⣇⠀⠀⠀⠀⠀⠀⠀⡄
⠀⠀⠀⠀⠀⠀⠀⠙⢿⣿⣿⣿⣿⣿⣆⠀⠀⠀⠀⢀⡾⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠈⠻⣿⣿⣿⣿⣷⣶⣴⣾⠏⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠈⠉⠛⠛⠛⠋⠁⠀⠀⠀
                          "
gum style --foreground 6 --bold --align center "Thanks for using me, take care and good luck ^v^"
gum style --foreground 6 --bold --align center "by yuyu from 893crew"
