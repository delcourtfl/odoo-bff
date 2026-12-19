# Ubuntu/Debian guest
sudo apt install openssh-server
sudo systemctl enable --now ssh

touch /srv/git/myrepo.git/git-daemon-export-ok

git daemon \
  --reuseaddr \
  --base-path=/srv/git \
  --listen=192.168.56.1 \
  --port=9418 \
  --verbose

--forbid-override=receive-pack 

sudo useradd --home-dir /srv/git --system --shell /usr/sbin/nologin git
sudo useradd \
    --system \
    --no-create-home \
    --home-dir /nonexistent \
    --shell /usr/sbin/nologin \
    gitdaemon
sudo useradd --system --no-create-home --home-dir /nonexistent --shell /usr/sbin/nologin 

sudo -u gitdaemon test -r /home/odoo/GitHub/odoo/sandbox \
  && echo "READ: YES" || echo "READ: NO"
sudo -u gitdaemon test -w /home/odoo/GitHub/odoo/sandbox \
  && echo "WRITE: YES" || echo "WRITE: NO"
sudo -u gitdaemon test -x /home/odoo/GitHub/odoo/sandbox \
  && echo "EXECUTE/TRAVERSE: YES" || echo "EXECUTE/TRAVERSE: NO"

sudo useradd --system --home-dir /home/odoo/GitHub/odoo --shell /usr/sbin/nologin gitdaemon

git daemon --reuseaddr --base-path=/home/odoo/GitHub/odoo --listen=192.168.129.2 --port=9418 --verbose

# By default, only upload-pack service is enabled, which serves git fetch-pack and git ls-remote clients, which are invoked from git fetch, git pull, and git clone.

sudo git daemon --user=gitdaemon --group=gitdaemon --reuseaddr --base-path=/home/odoo/GitHub/odoo --listen=192.168.129.2 --port=9418 --verbose

# ssh use 3022 -> 22 on host -> guest

ssh -p 3022 defl@127.0.0.1

ip -br addr

git ls-remote git://192.168.56.1/odoo.git

sudo ufw allow in on vboxnet0 \
  from 192.168.56.101 to 192.168.56.1 \
  port 9418 proto tcp

# Add rule for the git daemon

nc -vz -w 3 192.168.56.1 9418
Connection to 192.168.56.1 9418 port [tcp/git] succeeded

# fatal: base-path '/home/odoo/GitHub/odoo' does not exist or is not a directory
# [215648] [215823] Disconnected (with error)

git daemon --user=gitdaemon --group=gitdaemon --reuseaddr --base-path=/home/odoo/GitHub/odoo --listen=192.168.56.1 --port=9418 --verbose

# Okay so now I can clone and fetch myself in the vm !

git clone git://192.168.56.1/odoo
git clone git://192.168.56.1/enterprise

# add new group -> put odoo and gitdaemon on it -> make the gitdaemon owner of the main + git folder

sudo git daemon --user=gitdaemon --group=gitaccess --reuseaddr --base-path=/home/odoo/GitHub/odoo --listen=192.168.56.1 --port=9418 --verbose

sudo chown gitdaemon:gitdaemon /home/odoo/GitHub/odoo
sudo chown gitdaemon:gitdaemon /home/odoo/GitHub/odoo/odoo/.git
sudo chown gitdaemon:gitdaemon /home/odoo/GitHub/odoo/enterprise/.git

sudo GIT_TRACE=1 git daemon can hel in the debug

error: could not lock config file /home/odoo/GitHub/odoo/enterprise/.git/config: Permission denied
error: Unable to write upstream branch configuration
# Was due to some leftover of the custom group which was not used in the end
sudo gpasswd -d defl gitaccess
sudo chgrp -R odoo /home/odoo/GitHub/odoo/odoo/.git

drwxr-xr-x  55 odoo users   4096 nov 16 14:37  .config

remote: warning: unable to access '/root/.config/git/attributes': Permission denied
let's ignore for now, it still seems to work and at least it shows that there are some restrictions

sudo chown gitdaemon:odoo /home/odoo/GitHub/odoo
sudo chown gitdaemon:odoo /home/odoo/GitHub/odoo/odoo/.git
sudo chown gitdaemon:odoo /home/odoo/GitHub/odoo/enterprise/.git

# Yep better to change only the owner to the daemon, but allow odoo users to write
# Still use opw on the host
# Share the branch to the llm
# Llm fetch branch if needed and work on it
# Then shows the diff / commit result that the host will extract by ssh

if [ "$color_prompt" = yes ]; then
    PS1='${debian_chroot:+($debian_chroot)}\[\033[01;32m\]\u@\h\[\033[00m\]:\[\033[01;34m\]\w\[\033[00m\]\$ '
else
    PS1='${debian_chroot:+($debian_chroot)}\u@\h:\w\$ '
fi

change prompt color
	nano ~/.bashrc
	modify into PS1='\[\033[1;37;41m\] VM \[\033[0m\] \[\033[1;31m\]\u@\h\[\033[0m\]:\[\033[1;34m\]\w\[\033[0m\]\$ '
	source ~/.bashrc

mkdir -p ~/.local/bin
grep -q 'HOME/.local/bin' ~/.bashrc || echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.bashrc
source ~/.bashrc

# (in the bashrc as well)
export ODOO_BASE=/home/odoo/GitHub/odoo

cp bwrap-claude.sh ~/.local/bin/
chmod +x ~/.local/bin/bwrap-claude.sh

VBoxManage list vms
VBoxManage startvm "ClaudeVM" --type headless

# TODO Intall requirements
sudo apt update
apt show python3 | grep Version
sudo apt install -y python3 python3-pip python3-venv

python3 -m venv .venv
source .venv/bin/activate

python3 -m pip install --upgrade pip setuptools wheel

# Also need to configure skills

pip install --upgrade --force-reinstall -r requirements.txt

sudo apt install postgresql postgresql-client
 sudo -u postgres createuser -d -R -S $USER
 createdb $USER

sudo apt install postgresql-server-dev-18

# Install pgvector as well

sudo apt-get install libsasl2-dev python-dev-is-python3 libldap2-dev libssl-dev
# Could find a download url from google direclty and curl it -> And use chromium
scp -P 3022 google-chrome-stable_current_amd64.deb defl@127.0.0.1:~/Download

sudo dpkg -i google-chrome-stable_current_amd64.deb

# VM file transfers (SSH port 3022)
alias tovm='scp -P 3022'
alias fromvm='scp -P 3022 defl@127.0.0.1:'

ssh -p 3022 defl@127.0.0.1 \
  'cd ~/GitHub/odoo && git diff HEAD -- path/to/folder' \
  > /path/on/host/changes.patch

extract ID

Host claude-vm
    HostName 127.0.0.1
    Port 3022
    User defl
    IdentityFile ~/.ssh/odoo-vm
    IdentitiesOnly yes

ssh-keygen -t ed25519 -f ~/.ssh/claude-vm
ssh-copy-id -i ~/.ssh/odoo-vm.pub -p 3022 defl@127.0.0.1

sudo apt install tmux

git ls-remote git://10.0.2.2/odoo-bff
