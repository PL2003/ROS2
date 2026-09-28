#!/usr/bin/env bash
#
# ROS 2 Humble & Simulation Environment Installer
# Compatible with: Ubuntu 22.04 LTS (Native & WSL2)
#

set -e

GREEN='\030[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
RED='\033[0;31m'
NC='\033[0m'

prompt_confirm() {
  local item_name="$1"
  read -r -p "$(echo -e "${CYAN}Do you want to install ${YELLOW}${item_name}${CYAN}? [y/N]: ${NC}")" response
  case "$response" in
    [yY][eE][sS]|[yY]) 
      return 0
      ;;
    *)
      return 1
      ;;
  esac
}

check_apt_pkg() {
  dpkg -l "$1" 2>/dev/null | grep -q "^ii"
}

check_cmd() {
  command -v "$1" >/dev/null 2>&1
}

echo -e "${GREEN}=======================================================${NC}"
echo -e "${GREEN}      ROS 2 Humble & Simulation Installer             ${NC}"
echo -e "${GREEN}=======================================================${NC}"
echo ""

# -------------------------------------------------------------------
# 1. System Essentials & Prerequisites
# -------------------------------------------------------------------
echo -e "${YELLOW}[1/6] Checking Prerequisites & Build Tools...${NC}"

PREREQS=(curl gnupg lsb-release build-essential git python3-pip)
TO_INSTALL=()

for pkg in "${PREREQS[@]}"; do
  if check_apt_pkg "$pkg"; then
    echo -e "  [✔] ${pkg} is already installed."
  else
    TO_INSTALL+=("$pkg")
  fi
done

if [ ${#TO_INSTALL[@]} -gt 0 ]; then
  echo -e "  Found missing prerequisites: ${TO_INSTALL[*]}"
  if prompt_confirm "system prerequisites (${TO_INSTALL[*]})"; then
    sudo apt-get update
    sudo apt-get install -y "${TO_INSTALL[@]}"
  else
    echo -e "  Skipping prerequisites."
  fi
else
  echo -e "  All basic prerequisites are already satisfied."
fi

echo ""

# -------------------------------------------------------------------
# 2. ROS 2 Repository & Keyring Setup
# -------------------------------------------------------------------
echo -e "${YELLOW}[2/6] Checking ROS 2 Repository Setup...${NC}"

KEYRING="/usr/share/keyrings/ros-archive-keyring.gpg"
ROS_LIST="/etc/apt/sources.list.d/ros2.list"

if [ -f "$KEYRING" ] && [ -f "$ROS_LIST" ]; then
  echo -e "  [✔] ROS 2 GPG Keyring and repository configuration found."
else
  if prompt_confirm "ROS 2 APT repository configuration"; then
    sudo apt-get update
    sudo apt-get install -y curl gnupg lsb-release
    
    KEYRING="/usr/share/keyrings/ros-archive-keyring.gpg"
    if [[ ! -s "$KEYRING" ]]; then
      curl -fsSL https://raw.githubusercontent.com/ros/rosdistro/master/ros.asc \
        | sudo gpg --dearmor --yes -o "$KEYRING"
    fi

    CODENAME="${UBUNTU_CODENAME:-$(lsb_release -cs)}"
    ARCH="$(dpkg --print-architecture)"

    echo "deb [arch=${ARCH} signed-by=${KEYRING}] http://packages.ros.org/ros2/ubuntu ${CODENAME} main" \
      | sudo tee /etc/apt/sources.list.d/ros2.list >/dev/null

    sudo apt-get update
    echo -e "  ROS 2 APT repository successfully added."
  else
    echo -e "  Skipping ROS 2 repository configuration."
  fi
fi

echo ""

# -------------------------------------------------------------------
# 3. ROS 2 Humble Desktop Installation
# -------------------------------------------------------------------
echo -e "${YELLOW}[3/6] Checking ROS 2 Humble Desktop...${NC}"

if check_apt_pkg "ros-humble-desktop"; then
  echo -e "  [✔] ros-humble-desktop is already installed."
else
  if prompt_confirm "ROS 2 Humble Desktop (Full Core Stack)"; then
    sudo apt-get update
    sudo apt-get install -y ros-humble-desktop
  else
    echo -e "  Skipping ROS 2 Humble Desktop installation."
  fi
fi

echo ""

# -------------------------------------------------------------------
# 4. ROS Development & Simulation Tools (colcon, rosdep, Gazebo)
# -------------------------------------------------------------------
echo -e "${YELLOW}[4/6] Checking ROS Development Tools & Gazebo...${NC}"

DEV_PACKAGES=(
  python3-colcon-common-extensions
  python3-rosdep
  ros-humble-gazebo-ros-pkgs
  ros-humble-joint-state-publisher-gui
  ros-humble-xacro
)

DEV_TO_INSTALL=()
for pkg in "${DEV_PACKAGES[@]}"; do
  if check_apt_pkg "$pkg"; then
    echo -e "  [✔] ${pkg} is already installed."
  else
    DEV_TO_INSTALL+=("$pkg")
  fi
done

if [ ${#DEV_TO_INSTALL[@]} -gt 0 ]; then
  if prompt_confirm "ROS 2 Dev Tools & Gazebo packages (${DEV_TO_INSTALL[*]})"; then
    sudo apt-get update
    sudo apt-get install -y "${DEV_TO_INSTALL[@]}"
  else
    echo -e "  Skipping development tools."
  fi
fi

# rosdep Initialization check
if [ -d "/etc/ros/rosdep/sources.list.d" ]; then
  echo -e "  [✔] rosdep is already initialized."
else
  if prompt_confirm "initialize rosdep"; then
    sudo rosdep init || true
    rosdep update
  fi
fi

echo ""

# -------------------------------------------------------------------
# 5. Shell Environment Sourcing (.bashrc)
# -------------------------------------------------------------------
echo -e "${YELLOW}[5/6] Checking Shell Environment Sourcing...${NC}"

ROS_SOURCE="source /opt/ros/humble/setup.bash"

if grep -Fxq "$ROS_SOURCE" ~/.bashrc; then
  echo -e "  [✔] ROS 2 setup.bash is already added to ~/.bashrc"
else
  if prompt_confirm "auto-source ROS 2 setup.bash in ~/.bashrc"; then
    echo "" >> ~/.bashrc
    echo "# ROS 2 Humble Setup" >> ~/.bashrc
    echo "$ROS_SOURCE" >> ~/.bashrc
    echo -e "  Added ROS 2 sourcing to ~/.bashrc."
  else
    echo -e "  Skipped modifying ~/.bashrc."
  fi
fi

echo ""

# -------------------------------------------------------------------
# 6. WSL-Specific Display Configuration (Auto-Detected)
# -------------------------------------------------------------------
echo -e "${YELLOW}[6/6] Checking Platform & Display Settings...${NC}"

if grep -qi microsoft /proc/version 2>/dev/null; then
  echo -e "  Detected Environment: ${GREEN}WSL2${NC}"
  
  if grep -q "DISPLAY" ~/.bashrc; then
    echo -e "  [✔] DISPLAY variable is already configured in ~/.bashrc"
  else
    if prompt_confirm "configure DISPLAY and OpenGL settings for Gazebo GUI in WSL2"; then
      echo "" >> ~/.bashrc
      echo "# WSL2 GUI / Gazebo Display Settings" >> ~/.bashrc
      echo 'export DISPLAY=:0' >> ~/.bashrc
      echo 'export LIBGL_ALWAYS_SOFTWARE=1' >> ~/.bashrc
      echo -e "  WSL display configurations added to ~/.bashrc."
    fi
  fi
else
  echo -e "  Detected Environment: ${GREEN}Native Ubuntu OS${NC}"
  echo -e "  [✔] Native display stack active. No special WSL flags required."
fi

echo ""
echo -e "${GREEN}=======================================================${NC}"
echo -e "${GREEN}            Setup Script Execution Complete            ${NC}"
echo -e "${GREEN}=======================================================${NC}"
