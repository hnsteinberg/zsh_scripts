#!/usr/bin/env zsh
setopt null_glob

cmd="$1"
ZIG_INSTALL_DIR="$HOME/.zvm/versions/"
ZIG_BIN_DIR="$HOME/.zvm/bin/"
ZIG_SYMLINK="$ZIG_BIN_DIR/zig"

if [[ ! -d "$ZIG_INSTALL_DIR" ]]; then
  mkdir -p "$ZIG_INSTALL_DIR"
fi

if [[ ! -d "$ZIG_BIN_DIR" ]]; then
  mkdir -p "$ZIG_BIN_DIR"
fi

function install() {
  install_version=$1
  remote_versions=$(get_remote_versions | jq -r --arg version "$install_version" '.[] | select(.version == $version) | .link')
  tar_name=$(basename $remote_versions)
  curl -O --output-dir /tmp $remote_versions
  mkdir "$ZIG_INSTALL_DIR/$install_version"
  tar xf "/tmp/$tar_name" -C $ZIG_INSTALL_DIR/$install_version --strip-components=1
}

function zig_symlink_exists() {
  [[ -L "$ZIG_SYMLINK" && ! -e "$ZIG_SYMLINK" ]]
}

function version_is_valid() {
  version=$1
  if [[ ! -d "$ZIG_INSTALL_DIR/$version" ]]; then
    echo "Version $version is not installed"
    return 1
  fi
  if [[ ! -e "$ZIG_INSTALL_DIR/$version/zig" ]]; then
    echo "No zig executable for version $version"
  fi
}

function lookup_zig_dirs() {
  for path_name in $ZIG_INSTALL_DIR*; do
    folder_name="${path_name##*/}"
    print $folder_name
  done
}

function parse_package_entry() {
  OS=""
  ARCHITECTURE=""
  case $OSTYPE in
    darwin*)
      OS='macos'
      ;;
    linux*)
      OS='linux'
      ;;
    *)
      echo "error parsing os"
      return 1
      ;;
  esac
  case $(uname -p) in
    arm)
      ARCHITECTURE="aarch64"
      ;;
    x86_64)
      ARCHITECTURE="x86_64"
      ;;
    *)
      echo "i dont know this architecture"
      return 1
      ;;
  esac
  echo "${ARCHITECTURE}-${OS}"
}

function get_remote_versions() {
  OS_ENTRY=$(parse_package_entry)
  curl -s https://ziglang.org/download/index.json | jq "
    to_entries
    | map (
        select(.value[\"${OS_ENTRY}\"] != null)
        | {
            version: .key,
            link: .value.\"${OS_ENTRY}\".tarball
        }
    )
  "
}

case $cmd in
  ls)
    lookup_zig_dirs
    ;;
  ls-remote)
    get_remote_versions
    ;;
  install)
    install $2
    ;;
  version)
    if zig_symlink_exists; then
      . $ZIG_SYMLINK version
    else
      echo "No zig version found"
    fi
    ;;
  use)
    if version_is_valid $2; then
      ln -s -f $ZIG_INSTALL_DIR/$2/zig $ZIG_SYMLINK
    fi
    ;;
  rmall)
    rm -rf $ZIG_INSTALL_DIR/*
    zig_symlink_exists && rm $ZIG_SYMLINK
    ;;
  *)
    echo "Unknown command $cmd"
    echo "Available commands: ls ls-remote install version use rmall"
    ;;
esac

