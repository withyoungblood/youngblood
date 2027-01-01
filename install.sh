#!/bin/sh
# Installs the youngblood command in ~/.youngblood/bin. After that, `youngblood update` runs this script from the latest release.
#
# It downloads the command from a GitHub release:
#
#   curl -fsSL https://github.com/withyoungblood/youngblood/releases/latest/download/install.sh | sh
#
# In a clone of the repository, ./install.sh builds the command from that folder instead.
# It also installs the version of Blood that Youngblood was tested with, unless that is here already.
set -eu

repo=withyoungblood/youngblood
# The release workflow puts the release's tag here. Without one, the latest release is downloaded.
release=
# Keep in step with `toolchain` in workspace.blood. The checksum is of Blood's own installer, which checks the rest.
blood_version=0.0.23
blood_installer_sha256=efcfc001edd1fe2ca77705a0efbed7b780ce7efc7516ed6d64ec13699e1c6fc3

fail() {
  echo "error: $1" >&2
  shift
  for line in "$@"; do echo "$line" >&2; done
  exit 1
}

has() { command -v "$1" > /dev/null 2>&1; }

sha256_of() {
  if has sha256sum; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -d ' ' -f 1
}

# Downloads an address to a file. An HTTP error counts as a failure, so an error page is never taken for the file.
fetch() {
  has curl || fail "curl is not installed. Install it with your package manager." "On Debian and Ubuntu: sudo apt install curl"
  curl -fsSL --retry 3 "$1" -o "$2"
}

check_clang() {
  case $(uname -s) in
    Darwin) how="To install it: xcode-select --install" ;;
    *) how="Install it with your package manager. On Debian and Ubuntu: sudo apt install clang" ;;
  esac
  # On a Mac without the Command Line Tools there is a clang that only offers to install them, so this runs it.
  about=$(clang --version 2> /dev/null) || fail "Blood needs Clang 16 or later." "$how"
  major=$(echo "$about" | sed -n 's/.*clang version \([0-9][0-9]*\).*/\1/p' | head -1)
  # Apple numbers its own, and its 15 is based on 16.
  case $about in *Apple*) oldest=15 ;; *) oldest=16 ;; esac
  if [ -n "$major" ] && [ "$major" -lt "$oldest" ]; then
    fail "Blood needs Clang 16 or later. This computer has $(echo "$about" | head -1)." "$how"
  fi
}

install_blood() {
  if [ -x "$HOME/.blood/toolchains/v$blood_version/blood" ] && has blood; then return; fi
  if [ "$(blood --version 2> /dev/null | cut -d ' ' -f 2)" = "$blood_version" ]; then return; fi
  echo "Installing Blood $blood_version"
  fetch "https://raw.githubusercontent.com/anomalyco/blood/v$blood_version/tools/install/install.sh" "$work/blood.sh" ||
    fail "cannot download the Blood installer. Check your internet connection, and try again."
  [ "$(sha256_of "$work/blood.sh")" = "$blood_installer_sha256" ] || fail "the checksum of the Blood installer is incorrect. Nothing was installed."
  # Someone who uses another version keeps it as the default. Blood picks the version that a project asks for.
  if has blood; then set -- --no-default; else set --; fi
  sh "$work/blood.sh" --version "$blood_version" "$@" || fail "cannot install Blood. See the reason above."
}

build() {
  echo "Building youngblood from $1"
  # `youngblood update` compares this with main.
  if ! made_from=$(git -C "$1" rev-parse --verify HEAD 2> /dev/null); then
    made_from=unknown
  elif [ -n "$(git --no-optional-locks -C "$1" status --porcelain -- cli lib databases workspace.blood package.lock)" ]; then
    made_from=changed
  fi
  (cd "$1" && blood pkg fetch && blood build youngblood_cli.main --release -o "$work/youngblood")
}

download() {
  case $(uname -sm) in
    "Darwin arm64") file=youngblood-macos-arm64 ;;
    "Linux x86_64") file=youngblood-linux-x86_64 ;;
    "Linux aarch64") file=youngblood-linux-arm64 ;;
    *) fail "there is no download for $(uname -sm). Use a Mac with Apple silicon, or Linux on x86-64 or ARM." ;;
  esac
  echo "Downloading youngblood ${release:-(latest release)}"
  releases=https://github.com/$repo/releases
  if [ -n "$release" ]; then from=$releases/download/$release; else from=$releases/latest/download; fi
  { fetch "$from/$file" "$work/$file" && fetch "$from/SHA256SUMS" "$work/SHA256SUMS"; } ||
    fail "cannot download youngblood. See the reason above." "Check your internet connection, and that $releases has a release. Then try again."
  wanted=$(awk -v file="$file" '$2 == file { print $1 }' "$work/SHA256SUMS")
  [ -n "$wanted" ] && [ "$(sha256_of "$work/$file")" = "$wanted" ] || fail "the checksum of the download is incorrect. Nothing was installed. Try again."
  mv "$work/$file" "$work/youngblood"
  made_from=release
}

# Prints what is left to do. It isn't done here, because these files and settings are the person's own.
# A new terminal does not keep this session's PATH, so the command always adds both folders.
show_next_steps() {
  missing=
  for folder in "$target" "$HOME/.blood/bin"; do
    case ":$old_path:" in
      *":$folder:"*) ;;
      # Blood can also come from another folder that is on the PATH.
      *) if [ "$folder" = "$target" ] || ! (PATH=$old_path; has blood); then missing=1; fi ;;
    esac
  done
  if [ -n "$missing" ]; then
    line="export PATH=\"$target:$HOME/.blood/bin:\$PATH\""
    case $(basename "${SHELL:-sh}") in
      zsh) add="echo '$line' >> ~/.zshrc" ;;
      bash) if [ "$(uname -s)" = Darwin ]; then add="echo '$line' >> ~/.bash_profile"; else add="echo '$line' >> ~/.bashrc"; fi ;;
      fish) add="fish_add_path $target $HOME/.blood/bin" ;;
      *) add="echo '$line' >> ~/.profile" ;;
    esac
    echo
    echo "Your terminal cannot find youngblood yet. Run this command. Then start a new terminal:"
    echo
    echo "  $add"
  fi
}

# Everything is in a function, so that a download of this script that stops halfway does nothing.
main() {
  target=${YOUNGBLOOD_HOME:-$HOME/.youngblood}/bin
  old_path=$PATH
  # A Git hook sets these, and they would name another repository.
  unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
  has git || fail "Youngblood needs Git. Install Git, and try again."
  check_clang
  mkdir -p "$target"
  # In the same folder, so that the last step replaces the old command at once.
  work=$(mktemp -d "$target/.install.XXXXXX")
  trap 'rm -rf "$work"' EXIT
  trap 'exit 1' HUP INT TERM
  PATH="$HOME/.blood/bin:$PATH"
  # With `| sh`, $0 is the shell.
  clone=$(dirname "$0")
  if [ "$(basename "$0")" = install.sh ] && [ -f "$clone/cli/new.blood" ]; then
    install_blood
    build "$clone"
  else
    download
    install_blood
  fi
  chmod +x "$work/youngblood"
  installed=$("$work/youngblood" version) || fail "the new command cannot run on this computer. It was not installed."
  echo "$made_from" > "$work/installed"
  mv "$work/youngblood" "$target/youngblood"
  # After the command, so that one that is interrupted in between is updated again instead of never.
  mv "$work/installed" "$target/../installed"
  echo "Installed $(echo "$installed" | head -1) in $target"
  show_next_steps
}

main "$@"
