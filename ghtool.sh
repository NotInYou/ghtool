#!/data/data/com.termux/files/usr/bin/bash
# ghtool.sh - GitHub Tool for Termux (colorful full-screen menu)
# ZIP push + repo edit (add / replace / delete / move) ek hi jagah
# Use: bash ghtool.sh

ESC=$'\e'
R="${ESC}[0m";   B="${ESC}[1m"
RED="${ESC}[1;31m"; GRN="${ESC}[1;32m"; YEL="${ESC}[1;33m"
BLU="${ESC}[1;34m"; MAG="${ESC}[1;35m"; CYN="${ESC}[1;36m"
WHT="${ESC}[1;37m"; GRY="${ESC}[90m"

W=40
CFG="$HOME/.ghtool_cfg"

# ---------- Naya page (alternate screen) ----------
printf "${ESC}[?1049h"
trap 'printf "${ESC}[?1049l${R}\n"' EXIT
trap 'exit 130' INT

cls() { printf "${ESC}[2J${ESC}[H"; }

# ---------- Design helpers ----------
box_top() { printf "${CYN}╔"; printf '═%.0s' $(seq 1 $W); printf "╗${R}\n"; }
box_mid() { printf "${CYN}╠"; printf '═%.0s' $(seq 1 $W); printf "╣${R}\n"; }
box_bot() { printf "${CYN}╚"; printf '═%.0s' $(seq 1 $W); printf "╝${R}\n"; }
box_line() {
  local t="$1" c="${2:-$WHT}"
  local pad=$((W - ${#t} - 1)); [ $pad -lt 0 ] && pad=0
  printf "${CYN}║${R} ${c}%s${R}%*s${CYN}║${R}\n" "$t" "$pad" ""
}
header() {
  cls
  box_top
  box_line "GITHUB TOOL  -  Termux Manager" "$MAG"
  box_mid
  box_line "$1" "$YEL"
  box_bot
  echo
}
status() {
  echo "${CYN}User${R} : ${GRN}${GH_USER}${R}"
  echo "${CYN}Repo${R} : ${GRN}${GH_REPO}${R}   ${CYN}Branch${R} : ${GRN}${GH_BRANCH}${R}"
  echo
}
item() { printf "  ${YEL}[%s]${R} ${WHT}%s${R}\n      ${GRY}%s${R}\n" "$1" "$2" "$3"; }
ok()   { echo "${GRN}✔ $*${R}"; }
err()  { echo "${RED}✘ $*${R}"; }
warn() { echo "${YEL}! $*${R}"; }
info() { echo "${CYN}• $*${R}"; }
pause() { echo; read -r -p "${GRY}Enter dabao...${R} " _; }
ask() {
  local __v="$1" lbl="$2" def="${3:-}" ans
  if [ -n "$def" ]; then
    read -r -p "${YEL}➜ ${WHT}${lbl} ${CYN}[${def}]${R}: " ans
    ans=${ans:-$def}
  else
    read -r -p "${YEL}➜ ${WHT}${lbl}${R}: " ans
  fi
  printf -v "$__v" '%s' "$ans"
}
confirm() {
  local a
  read -r -p "${RED}? ${WHT}$1 ${CYN}(y/n) [n]${R}: " a
  [ "$a" = "y" ] || [ "$a" = "Y" ]
}

# ---------- Zaruri packages ----------
for p in git unzip; do
  if ! command -v "$p" >/dev/null 2>&1; then
    info "$p install ho raha hai..."
    pkg install -y "$p"
  fi
done

# ---------- Login ----------
login() {
  header "LOGIN"
  [ -f "$CFG" ] && . "$CFG"
  ask GH_USER   "GitHub username" "${GH_USER:-}"
  ask GH_REPO   "Repo name" "${GH_REPO:-}"
  ask GH_BRANCH "Branch" "${GH_BRANCH:-main}"
  read -r -s -p "${YEL}➜ ${WHT}Token (dikhega nahi)${R}: " GH_TOKEN
  echo
  if [ -z "$GH_USER" ] || [ -z "$GH_REPO" ] || [ -z "$GH_TOKEN" ]; then
    err "Username, repo aur token teeno zaroori hain."
    pause
    return 1
  fi
  printf 'GH_USER=%q\nGH_REPO=%q\nGH_BRANCH=%q\n' "$GH_USER" "$GH_REPO" "$GH_BRANCH" > "$CFG"
  if [ -z "$(git config --global user.name)" ]; then
    git config --global user.name "$GH_USER"
  fi
  if [ -z "$(git config --global user.email)" ]; then
    ask GH_EMAIL "Git email"
    git config --global user.email "$GH_EMAIL"
  fi
  PUSH_URL="https://${GH_USER}:${GH_TOKEN}@github.com/${GH_USER}/${GH_REPO}.git"
  CLEAN_URL="https://github.com/${GH_USER}/${GH_REPO}"
  return 0
}

# ---------- ZIP chunna (list se number ya path) ----------
pick_zip() {
  local i=1 z
  mapfile -t ZL < <(ls -t /sdcard/Download/*.zip 2>/dev/null | head -15)
  if [ ${#ZL[@]} -gt 0 ]; then
    echo "${CYN}Download folder ki ZIP files (nayi pehle):${R}"
    for z in "${ZL[@]}"; do
      printf "  ${YEL}%2d${R}) ${WHT}%s${R}\n" "$i" "$(basename "$z")"
      i=$((i+1))
    done
    echo
  else
    warn "Download me zip nahi mili (storage permission check karo)."
  fi
  ask ZSEL "Number ya poora path"
  if [[ "$ZSEL" =~ ^[0-9]+$ ]] && [ "$ZSEL" -ge 1 ] && [ "$ZSEL" -le "${#ZL[@]}" ]; then
    ZIP_SEL="${ZL[$((ZSEL-1))]}"
  else
    ZIP_SEL="${ZSEL#[\'\"]}"; ZIP_SEL="${ZIP_SEL%[\'\"]}"
  fi
  [ -f "$ZIP_SEL" ]
}

# ---------- ZIP extract (junk hatao, top folder ka option) ----------
extract_zip() {
  local zip="$1" tmp="$2" inner
  rm -rf "$tmp"; mkdir -p "$tmp"
  info "Extract ho raha hai..."
  unzip -q "$zip" -d "$tmp" || { err "Zip extract nahi hui."; return 1; }
  rm -rf "$tmp/__MACOSX"
  find "$tmp" -name ".DS_Store" -delete 2>/dev/null
  SRCDIR="$tmp"
  if [ "$(find "$tmp" -mindepth 1 -maxdepth 1 | wc -l)" -eq 1 ] && [ -d "$(find "$tmp" -mindepth 1 -maxdepth 1)" ]; then
    inner=$(find "$tmp" -mindepth 1 -maxdepth 1)
    ask TOPANS "Zip me ek top folder hai ($(basename "$inner")). Hata dun? y/n" "y"
    if [ "$TOPANS" = "y" ] || [ "$TOPANS" = "Y" ]; then SRCDIR="$inner"; fi
  fi
  return 0
}

# ---------- Safe path ----------
clean_path() {
  local p="$1"
  p="${p#./}"; p="${p%/}"
  case "$p" in
    ""|/*|..|../*|*/..|*/../*) return 1 ;;
  esac
  echo "$p"
}

# ---------- 1) Nayi ZIP ko full push ----------
zip_push() {
  header "ZIP PUSH (full)"
  status
  warn "Repo zip jaisa ban jayega. Zip me jo nahi hai wo purani files delete ho jayengi."
  echo
  pick_zip || { err "ZIP nahi mili."; pause; return; }
  ask CM "Commit message" "Upload from zip"
  confirm "Repo '${GH_REPO}' me FORCE push karu?" || { warn "Cancel."; pause; return; }
  local T="$HOME/ghtool_zip_tmp"
  extract_zip "$ZIP_SEL" "$T" || { pause; return; }
  cd "$SRCDIR" || { err "Folder me nahi ja paaya."; pause; return; }
  rm -rf .git
  find . -type d -empty -not -path "./.git/*" -exec touch {}/.gitkeep \;
  local BIG
  BIG=$(find . -type f -size +100M 2>/dev/null)
  if [ -n "$BIG" ]; then
    err "Ye files 100MB se badi hain, GitHub reject karega:"
    echo "$BIG"
    confirm "Phir bhi aage badhu?" || { cd "$HOME"; rm -rf "$T"; pause; return; }
  fi
  git init -q
  git checkout -q -B "$GH_BRANCH"
  git add -A
  git commit -q -m "$CM" || warn "Commit ke liye kuch nahi mila."
  info "Push ho raha hai... (thoda intezaar karo)"
  if git push --force "$PUSH_URL" "$GH_BRANCH"; then
    echo
    ok "Push ho gaya!"
    echo "${CYN}Dekho:${R} ${WHT}${CLEAN_URL}${R}"
  else
    err "Push fail. Token ('repo' permission), username, repo naam check karo."
  fi
  cd "$HOME"; rm -rf "$T"
  pause
}

# ---------- Repo phone me lao ----------
ensure_repo() {
  WORK="$HOME/ghtool_work/$GH_REPO"
  if [ -d "$WORK/.git" ]; then
    info "Repo update ho raha hai..."
    cd "$WORK" || return 1
    if git fetch -q "$PUSH_URL" "$GH_BRANCH" 2>/dev/null; then
      git reset -q --hard FETCH_HEAD
      git clean -fdq
    else
      warn "Latest nahi la paaya (repo khali ho sakta hai). Local copy se chal raha hoon."
    fi
  else
    info "Repo clone ho raha hai..."
    mkdir -p "$HOME/ghtool_work"
    if ! git clone -q "$PUSH_URL" "$WORK" 2>/dev/null; then
      err "Clone fail. Username, repo naam ya token check karo."
      return 1
    fi
    cd "$WORK" || return 1
    git remote set-url origin "${CLEAN_URL}.git"
    git checkout -q -B "$GH_BRANCH" "origin/$GH_BRANCH" 2>/dev/null || git checkout -q -B "$GH_BRANCH"
  fi
  return 0
}

show_tree() {
  local p n=0
  echo "${CYN}━━━ Repo ki files ━━━${R}"
  while IFS= read -r p; do
    n=$((n+1))
    if [ -d "$p" ]; then echo "  ${BLU}▶ ${p}/${R}"; else echo "  ${WHT}• ${p}${R}"; fi
  done < <(find . -mindepth 1 -path ./.git -prune -o -print | sed 's|^\./||' | sort)
  [ $n -eq 0 ] && echo "  ${GRY}(repo khali hai)${R}"
  echo
}

show_changes() {
  local l c f n=0
  git add -A
  echo "${CYN}━━━ Pending changes ━━━${R}"
  while IFS= read -r l; do
    n=$((n+1)); c="${l:0:1}"; f="${l:3}"
    case "$c" in
      A) echo "  ${GRN}+ NAYI     ${R}${f}" ;;
      M) echo "  ${YEL}~ BADLI    ${R}${f}" ;;
      D) echo "  ${RED}- DELETE   ${R}${f}" ;;
      R) echo "  ${MAG}→ MOVE     ${R}${f}" ;;
      *) echo "  ${WHT}? ${l}${R}" ;;
    esac
  done < <(git status -s)
  [ $n -eq 0 ] && echo "  ${GRY}(koi change nahi)${R}"
  git reset -q
  echo
}

# ---------- 2) Repo editor ----------
repo_editor() {
  header "REPO EDITOR"
  status
  ensure_repo || { pause; return; }
  while true; do
    header "REPO EDITOR"
    status
    item 1 "Repo ki files dekho"        "poora folder structure"
    item 2 "File add / replace"         "phone ki file repo me kahin bhi"
    item 3 "ZIP ka content daalo"       "kisi folder ya root me"
    item 4 "Delete"                     "file ya folder hatao"
    item 5 "Move / Rename"              "jagah ya naam badlo"
    item 6 "Pending changes"            "push se pehle dekho"
    item 7 "COMMIT + PUSH"              "GitHub par bhejo"
    item 8 "Poora replace (ZIP se)"     "repo ko zip jaisa banao"
    item 0 "Wapas"                      "main menu"
    echo
    read -r -p "${YEL}➜ ${WHT}Option chuno${R}: " OPT
    echo
    case "$OPT" in
      1) show_tree; pause ;;

      2)
        ask SRC "Phone wali file ka path (e.g. /sdcard/Download/new.py)"
        SRC="${SRC#[\'\"]}"; SRC="${SRC%[\'\"]}"
        [ -f "$SRC" ] || { err "File nahi mili: $SRC"; pause; continue; }
        ask DEST_RAW "Repo me kahan rakhni hai (e.g. src/app.py)"
        DEST=$(clean_path "$DEST_RAW") || { err "Path galat hai."; pause; continue; }
        if [ -d "$DEST" ]; then DEST="$DEST/$(basename "$SRC")"; fi
        if [ -e "$DEST" ]; then warn "Purani file replace hogi: $DEST"; else info "Nayi file banegi: $DEST"; fi
        mkdir -p "$(dirname "$DEST")"
        cp -f "$SRC" "$DEST" && ok "Ho gaya: $DEST"
        pause ;;

      3)
        pick_zip || { err "ZIP nahi mili."; pause; continue; }
        ask TARGET_RAW "Repo ka kaun sa folder? (root ke liye Enter)" ""
        if [ -z "$TARGET_RAW" ]; then TARGET="."; else
          TARGET=$(clean_path "$TARGET_RAW") || { err "Path galat hai."; pause; continue; }
        fi
        TMPZ="$HOME/ghtool_zip_tmp"
        extract_zip "$ZIP_SEL" "$TMPZ" || { pause; continue; }
        mkdir -p "$TARGET"
        cp -rf "$SRCDIR"/. "$TARGET"/
        rm -rf "$TMPZ"
        ok "ZIP ka content '$TARGET' me daal diya (same naam ki files replace ho gayi)."
        pause ;;

      4)
        show_tree
        ask DEL_RAW "Kya delete karna hai? (path)"
        DEL=$(clean_path "$DEL_RAW") || { err "Path galat hai."; pause; continue; }
        case "$DEL" in .git|.git/*) err ".git delete nahi ho sakta."; pause; continue ;; esac
        [ -e "$DEL" ] || { err "Ye path repo me nahi hai: $DEL"; pause; continue; }
        if confirm "Pakka '$DEL' delete karu?"; then
          rm -rf "$DEL" && ok "Delete ho gaya: $DEL"
        else warn "Cancel."; fi
        pause ;;

      5)
        show_tree
        ask OLD_RAW "Purana path"
        OLD=$(clean_path "$OLD_RAW") || { err "Path galat hai."; pause; continue; }
        [ -e "$OLD" ] || { err "Ye path nahi hai: $OLD"; pause; continue; }
        ask NEW_RAW "Naya path"
        NEW=$(clean_path "$NEW_RAW") || { err "Path galat hai."; pause; continue; }
        mkdir -p "$(dirname "$NEW")"
        mv -f "$OLD" "$NEW" && ok "$OLD  →  $NEW"
        pause ;;

      6) show_changes; pause ;;

      7)
        git add -A
        if git diff --cached --quiet; then
          warn "Push karne ke liye kuch naya nahi."; pause; continue
        fi
        git reset -q
        show_changes
        ask MSG "Commit message" "Update via Termux"
        git add -A
        git commit -q -m "$MSG"
        info "Push ho raha hai..."
        if git push "$PUSH_URL" "$GH_BRANCH"; then
          ok "Push ho gaya!"
          echo "${CYN}Dekho:${R} ${WHT}${CLEAN_URL}${R}"
        else
          err "Push fail. Token ('repo' permission), branch naam ya internet check karo."
          warn "'rejected' aaye to menu se bahar aakar dobara aao, latest repo aa jayega."
        fi
        pause ;;

      8)
        warn "Repo ka saara purana content hat jayega aur zip ka content aayega."
        pick_zip || { err "ZIP nahi mili."; pause; continue; }
        confirm "Pakka poora replace karu?" || { warn "Cancel."; pause; continue; }
        TMPZ="$HOME/ghtool_zip_tmp"
        extract_zip "$ZIP_SEL" "$TMPZ" || { pause; continue; }
        find . -mindepth 1 -maxdepth 1 -not -name .git -exec rm -rf {} +
        cp -rf "$SRCDIR"/. .
        rm -rf "$TMPZ" ./.git.zipcopy
        find . -type d -empty -not -path "./.git/*" -exec touch {}/.gitkeep \;
        ok "Repo (phone me) ab zip jaisa hai. Option 6 se dekho, option 7 se push karo."
        pause ;;

      0) cd "$HOME"; return ;;
      *) err "Galat option."; sleep 1 ;;
    esac
  done
}

# ---------- Main ----------
until login; do :; done

while true; do
  header "MAIN MENU"
  status
  item 1 "ZIP push (full)"      "zip ko same structure me GitHub par"
  item 2 "Repo editor"          "add, replace, delete, move, push"
  item 3 "Repo / account badlo" "dusra repo ya username"
  item 0 "Exit"                 "band karo"
  echo
  read -r -p "${YEL}➜ ${WHT}Option chuno${R}: " CH
  case "$CH" in
    1) zip_push ;;
    2) repo_editor ;;
    3) until login; do :; done ;;
    0) echo "${GRN}Bye!${R}"; sleep 1; exit 0 ;;
    *) err "Galat option."; sleep 1 ;;
  esac
done
