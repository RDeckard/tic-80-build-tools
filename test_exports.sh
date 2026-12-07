#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "$0")" && pwd)"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"
mkdir stubs
export PATH="$work/stubs:$PATH"
cat > stubs/tic80 <<'END'
#!/usr/bin/env bash
set -eu
if [[ $1 == --version ]]; then
    if [[ $CASE == bad_version ]]; then echo 'version failed' >&2; exit 3; fi
    echo '1.4'
    exit 0
fi
if [[ $5 == 'help export & exit' ]]; then
    if [[ $CASE == old ]]; then echo 'win linux rpi mac html'; else echo 'win linux linuxarm mac html'; fi
    exit 0
fi
read -r load cart sep export kind file alone <<< "$5"
echo "$kind" >> targets
case "$CASE:$kind" in
  all_failed:*|one_failed:win) echo 'status 17' >&2; exit 17 ;;
  empty:mac) touch "$file"; exit 0 ;;
  no_file:linux) exit 0 ;;
  unrelated:linux) echo other > "$(dirname "$file")/unrelated"; exit 0 ;;
  invalid:linuxarm) echo 'error: invalid parameters.'; exit 0 ;;
  wrong_cart:html) echo 'project loading error' ;;
  bad_stderr:win) echo 'file downloading error :(' >&2 ;;
esac
echo data > "$file"
END
cat > stubs/zip <<'END'
#!/usr/bin/env bash
set -eu
if [[ $1 == --version ]]; then exit 0; fi
if [[ $CASE == bad_zip ]]; then echo 'zip failure' >&2; exit 4; fi
echo archive > "$2"
END
chmod +x stubs/tic80 stubs/zip

check() {
    export CASE="$1"
    mkdir "$CASE"
    (
        cd "$CASE"
        touch game.lua
        status=0
        local args=()
        if [[ $CASE != no_zip ]]; then args+=(-z); fi
        ruby "$root/build" "${args[@]}" game.lua >log 2>&1 || status=$?
        if [[ $status != "$2" ]] || ! grep -qF "$3" log; then cat log; exit 1; fi
        if [[ $status != 0 ]] && grep -q 'Successfully' log; then cat log; exit 1; fi
        if [[ $CASE != bad_version ]]; then [[ $(wc -l <targets) -eq 5 ]]; fi
        if [[ $CASE == old ]]; then grep -qx rpi targets; fi
        if [[ $CASE == modern ]]; then grep -qx linuxarm targets; fi
        if [[ $CASE == bad_zip ]]; then test -s dists/*/game-linux; fi
        if [[ $CASE == unrelated ]]; then test -s dists/*/unrelated; fi
        if [[ $CASE == no_zip ]]; then test -s dists/*/game-rpi; fi
    )
    echo "$CASE OK"
}

check modern 0 'Successfully'
check no_zip 0 'Successfully'
check old 0 'Successfully'
check bad_version 1 'version failed'
check all_failed 1 'status 17'
check one_failed 1 'Failed targets: win.'
check empty 1 'No complete new artifact.'
check no_file 1 'No complete new artifact.'
check unrelated 1 'No complete new artifact.'
check bad_stderr 1 'file downloading error'
check invalid 1 'invalid parameters'
check wrong_cart 1 'project loading error'
check bad_zip 1 'zip failure'
