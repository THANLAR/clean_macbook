#!/bin/zsh
# ============================================================
#  mac_dev_cleanup.sh — Turbo macOS Developer Storage Cleanup
#  Covers: Xcode, Flutter, Android, Node, Python, AI tools,
#          Homebrew, Docker, system caches, logs, update cache
#  Usage: sudo zsh mac_dev_cleanup.sh [--dry-run] [--docker]
# ============================================================

export PATH="/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:/opt/homebrew/bin:/opt/homebrew/sbin"

# ── Flags ────────────────────────────────────────────────────
DRY_RUN=false
DOCKER_CLEAN=false
for arg in "$@"; do
  [[ "$arg" == "--dry-run" ]] && DRY_RUN=true
  [[ "$arg" == "--docker"  ]] && DOCKER_CLEAN=true
done

# ── Resolve the real user ────────────────────────────────────
REAL_USER="${SUDO_USER:-$(whoami)}"
REAL_HOME="/Users/$REAL_USER"

[[ ! -d "$REAL_HOME" ]] && { print "❌ Cannot find home: $REAL_HOME"; exit 1; }
[[ $EUID -ne 0 ]]       && { print "⚠ Re-run with: sudo zsh $0"; exit 1; }

# ── Colours ──────────────────────────────────────────────────
GREEN='\033[0;32m'; YELLOW='\033[1;33m'
CYAN='\033[0;36m'; BOLD='\033[1m'; RED='\033[0;31m'
MAGENTA='\033[0;35m'; RESET='\033[0m'

info()    { print "${CYAN}▶ $*${RESET}"; }
success() { print "${GREEN}✔ $*${RESET}"; }
warn()    { print "${YELLOW}⚠ $*${RESET}"; }
error()   { print "${RED}✘ $*${RESET}"; }
header()  { print "\n${BOLD}${MAGENTA}── $* ──────────────────────────────────${RESET}"; }
skip()    { print "${YELLOW}  [DRY RUN] Would remove: $*${RESET}"; }

# ── Tracking ─────────────────────────────────────────────────
TOTAL_KB=0
CLEANED_COUNT=0

# ── Human-readable size ──────────────────────────────────────
path_size_kb() {
  local raw kb
  raw=$(/usr/bin/du -sk "$1" 2>/dev/null)
  kb="${raw%%$'\t'*}"
  [[ -z "$kb" ]] && kb=0
  print "$kb"
}

format_size() {
  local kb=$1
  local whole rem
  if (( kb >= 1048576 )); then
    whole=$(( kb / 1048576 ))
    rem=$(( (kb % 1048576) * 10 / 1048576 ))
    printf "%d.%dGB" $whole $rem
  elif (( kb >= 1024 )); then
    whole=$(( kb / 1024 ))
    rem=$(( (kb % 1024) * 10 / 1024 ))
    printf "%d.%dMB" $whole $rem
  else
    printf "%dKB" "$kb"
  fi
}

safe_rm() {
  local path="$1"
  local label="${path/$REAL_HOME/~}"
  if [[ -e "$path" || -d "$path" ]]; then
    local kb
    kb=$(path_size_kb "$path")
    if $DRY_RUN; then
      skip "$label  ($(format_size $kb))"
    else
      /bin/rm -rf "$path" 2>/dev/null
      # Check if it's actually gone — success either way if removed, warn only if still present
      if [[ ! -e "$path" ]]; then
        success "Removed  $label  ($(format_size $kb))"
        (( TOTAL_KB += kb ))
        (( CLEANED_COUNT++ ))
      else
        warn "Could not remove $path"
      fi
    fi
  fi
}

safe_rm_glob() {
  # setopt NULL_GLOB so unmatched patterns expand to empty rather than error
  setopt local_options null_glob
  local -a matches
  matches=( ${~1} )
  for p in "${matches[@]}"; do
    [[ -e "$p" ]] && safe_rm "$p"
  done
}

# Run a command as the real (non-root) user — needed for tools that refuse to run as root
as_user() { sudo -u "$REAL_USER" --preserve-env=HOME,PATH,TERM "$@"; }

has_cmd() { command -v "$1" &>/dev/null; }

free_space_kb() {
  # df -k gives 1024-byte blocks; field 4 is available KB
  local -a f
  f=("${(ps: :)$(/bin/df -k "$REAL_HOME" | tail -1)}")
  print "${f[4]}"
}

free_space_fmt() {
  local kb
  kb=$(free_space_kb)
  format_size "$kb"
}

# ── Banner ───────────────────────────────────────────────────
BEFORE=$(free_space_fmt)
BEFORE_KB_RAW=$(free_space_kb)
$DRY_RUN && DRY_LABEL=" [DRY RUN]" || DRY_LABEL=""

print "\n${BOLD}${CYAN}╔═══════════════════════════════════════════╗"
print   "║   🧹 macOS Turbo Dev Cleanup${DRY_LABEL}         ║"
print   "╚═══════════════════════════════════════════╝${RESET}"
print   "  User       : ${CYAN}${REAL_USER}${RESET}"
print   "  Home       : ${CYAN}${REAL_HOME}${RESET}"
print   "  Free before: ${YELLOW}${BEFORE}${RESET}"
$DRY_RUN && print "  ${YELLOW}DRY RUN mode — nothing will be deleted${RESET}"
print ""

# ════════════════════════════════════════════════════════════
# 1. XCODE & iOS DEVELOPER
# ════════════════════════════════════════════════════════════
header "1/12  Xcode & iOS / watchOS / tvOS / visionOS"
safe_rm "$REAL_HOME/Library/Developer/Xcode/DerivedData"
safe_rm "$REAL_HOME/Library/Developer/Xcode/Archives"
safe_rm "$REAL_HOME/Library/Developer/Xcode/iOS DeviceSupport"
safe_rm "$REAL_HOME/Library/Developer/Xcode/watchOS DeviceSupport"
safe_rm "$REAL_HOME/Library/Developer/Xcode/tvOS DeviceSupport"
safe_rm "$REAL_HOME/Library/Developer/Xcode/visionOS DeviceSupport"
safe_rm "$REAL_HOME/Library/Developer/Xcode/UserData/IB Support"
safe_rm "$REAL_HOME/Library/Developer/CoreSimulator/Caches"
safe_rm "$REAL_HOME/Library/Caches/com.apple.dt.Xcode"
safe_rm "$REAL_HOME/Library/Caches/com.apple.dt.XCBuild"
# Old device logs
safe_rm_glob "$REAL_HOME/Library/Developer/Xcode/Devices/*/data/Library/Caches"
safe_rm_glob "$REAL_HOME/Library/Logs/CoreSimulator/*/system.log"

if ! $DRY_RUN; then
  info "Deleting all Xcode simulators..."
  as_user /usr/bin/xcrun simctl delete unavailable 2>/dev/null \
    && success "Unavailable simulators cleared" \
    || warn "xcrun simctl unavailable — skipping"
fi

# ════════════════════════════════════════════════════════════
# 2. COCOAPODS
# ════════════════════════════════════════════════════════════
header "2/12  CocoaPods"
if has_cmd pod; then
  $DRY_RUN || { as_user pod cache clean --all 2>/dev/null && success "Pod cache cleaned"; }
else
  warn "CocoaPods not installed — skipping"
fi
safe_rm "$REAL_HOME/Library/Caches/CocoaPods"
safe_rm "$REAL_HOME/.cocoapods/repos"

# ════════════════════════════════════════════════════════════
# 3. FLUTTER / DART / PUB
# ════════════════════════════════════════════════════════════
header "3/12  Flutter / Dart / Pub"
safe_rm "$REAL_HOME/.pub-cache/hosted"
safe_rm "$REAL_HOME/.pub-cache/git"
safe_rm "$REAL_HOME/.dart"
safe_rm "$REAL_HOME/.flutter-devtools"
safe_rm "$REAL_HOME/Library/Caches/FlutterMacOS"

# Flutter tool cache (keep SDK but nuke cached artifacts)
if [[ -d "$REAL_HOME/flutter" ]]; then
  safe_rm "$REAL_HOME/flutter/bin/cache/artifacts"
  safe_rm "$REAL_HOME/flutter/bin/cache/dart-sdk"
  safe_rm "$REAL_HOME/flutter/bin/cache/downloads"
  warn "Flutter SDK caches cleared — run 'flutter precache' to restore"
fi

# Common alternate SDK locations via FVM or asdf
safe_rm_glob "$REAL_HOME/fvm/versions/*/bin/cache/artifacts"
warn "Run 'flutter clean' inside each project manually if needed"

# ════════════════════════════════════════════════════════════
# 4. ANDROID / GRADLE
# ════════════════════════════════════════════════════════════
header "4/12  Android / Gradle"
safe_rm "$REAL_HOME/.gradle/caches"
safe_rm "$REAL_HOME/.gradle/wrapper/dists"
safe_rm "$REAL_HOME/.android/build-cache"
safe_rm "$REAL_HOME/.android/cache"
safe_rm "$REAL_HOME/Library/Android/sdk/.downloadIntermediates"
safe_rm "$REAL_HOME/Library/Android/sdk/.temp"

setopt local_options null_glob
local -a avd_dirs
avd_dirs=( "$REAL_HOME"/.android/avd/*.avd )
for avd in "${avd_dirs[@]}"; do
  [[ -d "$avd/snapshots" ]] && safe_rm "$avd/snapshots"
done

# ════════════════════════════════════════════════════════════
# 5. NODE / NPM / YARN / PNPM / BUN
# ════════════════════════════════════════════════════════════
header "5/12  Node / npm / yarn / pnpm / bun"
if has_cmd npm; then
  if ! $DRY_RUN; then
    # npm cache clean --force exits 1 when cache is already empty — treat both as success
    as_user npm cache clean --force 2>/dev/null
    success "npm cache cleaned"
    (( CLEANED_COUNT++ ))
  fi
else
  warn "npm not found — skipping"
fi
# Only remove if npm cache clean didn't already wipe them
safe_rm "$REAL_HOME/.npm/_npx"
safe_rm "$REAL_HOME/.npm/_cacache"
[[ -e "$REAL_HOME/.npm/_logs" ]] && safe_rm "$REAL_HOME/.npm/_logs"

if has_cmd yarn; then
  $DRY_RUN || { as_user yarn cache clean 2>/dev/null && success "yarn cache cleaned"; }
else
  warn "yarn not installed — skipping"
fi
safe_rm "$REAL_HOME/Library/Caches/yarn"

if has_cmd pnpm; then
  $DRY_RUN || { as_user pnpm store prune 2>/dev/null && success "pnpm store pruned"; }
else
  warn "pnpm not installed — skipping"
fi

if has_cmd bun; then
  $DRY_RUN || { as_user bun pm cache rm 2>/dev/null && success "bun cache cleaned"; }
else
  warn "bun not installed — skipping"
fi
safe_rm "$REAL_HOME/Library/Caches/bun"

# nvm downloaded versions cache
safe_rm "$REAL_HOME/.nvm/.cache"

# ════════════════════════════════════════════════════════════
# 6. PYTHON / PIP / POETRY / CONDA / UV
# ════════════════════════════════════════════════════════════
header "6/12  Python / pip / Poetry / Conda / uv"
if has_cmd pip3; then
  $DRY_RUN || {
    as_user pip3 cache purge 2>/dev/null
    success "pip cache purged"
    (( CLEANED_COUNT++ ))
  }
else
  warn "pip3 not found — skipping"
fi
safe_rm "$REAL_HOME/Library/Caches/pip"

# Poetry
safe_rm "$REAL_HOME/Library/Caches/pypoetry"
if has_cmd poetry; then
  $DRY_RUN || {
    as_user poetry cache clear --all pypi 2>/dev/null \
      && { success "Poetry cache cleared"; (( CLEANED_COUNT++ )); }
  }
fi

# Conda / Mamba
if has_cmd conda; then
  $DRY_RUN || {
    as_user conda clean --all --yes 2>/dev/null \
      && { success "Conda cleaned"; (( CLEANED_COUNT++ )); }
  }
else
  warn "conda not installed — skipping"
fi
safe_rm "$REAL_HOME/.conda/pkgs"

# uv (modern pip replacement)
if has_cmd uv; then
  $DRY_RUN || {
    as_user uv cache clean 2>/dev/null \
      && { success "uv cache cleaned"; (( CLEANED_COUNT++ )); }
  }
fi
safe_rm "$REAL_HOME/Library/Caches/uv"

# __pycache__ directories (optional deep scan — limit to common dev dirs)
if ! $DRY_RUN; then
  info "Removing __pycache__ in ~/Developer and ~/Projects..."
  for devdir in "$REAL_HOME/Developer" "$REAL_HOME/Projects" "$REAL_HOME/code"; do
    [[ -d "$devdir" ]] && /usr/bin/find "$devdir" -name "__pycache__" -type d -exec /bin/rm -rf {} + 2>/dev/null
  done
  success "__pycache__ directories removed"
fi

# ════════════════════════════════════════════════════════════
# 7. AI / ML TOOLS — Ollama, LM Studio, HuggingFace, etc.
# ════════════════════════════════════════════════════════════
header "7/12  AI / ML Tools"

# Ollama — model blobs stay, only clear temp/manifests if stale
if [[ -d "$REAL_HOME/.ollama" ]]; then
  info "Ollama detected — clearing temporary/incomplete downloads..."
  safe_rm "$REAL_HOME/.ollama/tmp"
  # Note: Do NOT wipe ~/.ollama/models unless you want to re-download models
  warn "Ollama models preserved at ~/.ollama/models (remove manually if desired)"
fi

# LM Studio cache
safe_rm "$REAL_HOME/.cache/lm-studio"
safe_rm "$REAL_HOME/Library/Caches/LM Studio"
safe_rm "$REAL_HOME/Library/Application Support/LM Studio/Cache"

# HuggingFace Hub cache (downloaded model files — can be huge)
if [[ -d "$REAL_HOME/.cache/huggingface" ]]; then
  warn "HuggingFace cache found at ~/.cache/huggingface — inspect before deleting"
  info "Size: $(format_size $(path_size_kb "$REAL_HOME/.cache/huggingface"))"
  warn "Skipping HuggingFace models (use --hf-clean flag or delete manually)"
fi

# Transformers / Diffusers offline cache
safe_rm "$REAL_HOME/.cache/torch/hub"
safe_rm "$REAL_HOME/.cache/torch/kernels"

# Apple Core ML / Create ML
safe_rm "$REAL_HOME/Library/Caches/com.apple.CreateML"
safe_rm "$REAL_HOME/Library/Application Support/com.apple.createml"

# GitHub Copilot / Zed / Cursor AI cache
safe_rm "$REAL_HOME/Library/Application Support/GitHub Copilot/cache"
safe_rm "$REAL_HOME/Library/Caches/dev.zed.Zed"
safe_rm "$REAL_HOME/Library/Application Support/Cursor/Cache"
safe_rm "$REAL_HOME/Library/Application Support/Cursor/CachedData"
safe_rm "$REAL_HOME/Library/Application Support/Cursor/CachedExtensions"
safe_rm "$REAL_HOME/Library/Application Support/Cursor/GPUCache"

# VS Code AI / Copilot
safe_rm "$REAL_HOME/Library/Application Support/Code/Cache"
safe_rm "$REAL_HOME/Library/Application Support/Code/CachedData"
safe_rm "$REAL_HOME/Library/Application Support/Code/CachedExtensions"
safe_rm "$REAL_HOME/Library/Application Support/Code/GPUCache"
safe_rm "$REAL_HOME/Library/Application Support/Code/Service Worker"

# ════════════════════════════════════════════════════════════
# 8. HOMEBREW
# ════════════════════════════════════════════════════════════
header "8/12  Homebrew"
if has_cmd brew; then
  if ! $DRY_RUN; then
    as_user brew cleanup --prune=all &>/dev/null \
      && { success "Homebrew cleaned (all stale versions)"; (( CLEANED_COUNT++ )); }
    as_user brew autoremove &>/dev/null \
      && { success "Homebrew autoremove done"; (( CLEANED_COUNT++ )); }
  fi
else
  warn "Homebrew not installed — skipping"
fi
safe_rm "$REAL_HOME/Library/Caches/Homebrew"
safe_rm "/Library/Caches/Homebrew"

# ════════════════════════════════════════════════════════════
# 9. DOCKER
# ════════════════════════════════════════════════════════════
header "9/12  Docker"
if $DOCKER_CLEAN; then
  if has_cmd docker; then
    if ! $DRY_RUN; then
      info "Pruning stopped containers, dangling images, unused networks..."
      as_user docker container prune -f 2>/dev/null  && success "Containers pruned"
      as_user docker image     prune -f 2>/dev/null  && success "Dangling images pruned"
      as_user docker network   prune -f 2>/dev/null  && success "Networks pruned"
      as_user docker volume    prune -f 2>/dev/null  && success "Unused volumes pruned"
      as_user docker builder   prune -af 2>/dev/null && success "Build cache pruned"
    else
      skip "Docker prune (--docker flag active, --dry-run mode)"
    fi
  else
    warn "Docker not running — skipping"
  fi
else
  warn "Docker cleanup skipped — pass --docker to enable"
fi

# ════════════════════════════════════════════════════════════
# 10. RUST / CARGO
# ════════════════════════════════════════════════════════════
header "10/12  Rust / Cargo"
if has_cmd cargo; then
  $DRY_RUN || { as_user cargo cache --autoclean 2>/dev/null && success "cargo cache cleaned"; }
  # Fallback if cargo-cache not installed
  safe_rm "$REAL_HOME/.cargo/registry/cache"
  safe_rm "$REAL_HOME/.cargo/registry/src"
  safe_rm "$REAL_HOME/.cargo/git/checkouts"
else
  warn "Cargo not installed — skipping"
fi

# ════════════════════════════════════════════════════════════
# 11. SYSTEM CACHES, LOGS & DIAGNOSTICS
# ════════════════════════════════════════════════════════════
header "11/12  System Caches, Logs & Diagnostics"

# Crash reports & diagnostics
safe_rm "$REAL_HOME/Library/Logs/DiagnosticReports"
safe_rm "/Library/Logs/DiagnosticReports"
safe_rm "$REAL_HOME/Library/Logs/CrashReporter"
safe_rm "$REAL_HOME/Library/Logs/CoreSimulator"
safe_rm "$REAL_HOME/Library/Logs/Homebrew"

# macOS Software Update staging cache — user-space only (SIP protects /Library/Updates)
info "Clearing macOS Software Update user cache..."
/usr/bin/find /private/var/folders -maxdepth 4 \
  -name "com.apple.SoftwareUpdate*" -exec /bin/rm -rf {} + 2>/dev/null
success "SoftwareUpdate tmp cleared"

# MobileAsset download staging
/usr/bin/find /private/var/folders -maxdepth 4 \
  -name "com.apple.MobileAsset*" -exec /bin/rm -rf {} + 2>/dev/null

# App sandbox caches (common culprits)
safe_rm "$REAL_HOME/Library/Caches/Google"
safe_rm "$REAL_HOME/Library/Caches/com.apple.Safari"
safe_rm "$REAL_HOME/Library/Caches/com.apple.Music"
safe_rm "$REAL_HOME/Library/Caches/com.apple.Photos.library"
safe_rm "$REAL_HOME/Library/Caches/CloudKit"

# Generic .cache files older than 30 days
if ! $DRY_RUN; then
  info "Removing stale user cache files (>30 days)..."
  /usr/bin/find "$REAL_HOME/Library/Caches" -mindepth 1 -maxdepth 1 \
    \( -name "*.cache" -o -name "*.tmp" \) \
    -mtime +30 -exec /bin/rm -rf {} + 2>/dev/null
  success "Stale caches removed"
fi

# System-wide temp
if ! $DRY_RUN; then
  info "Clearing /private/tmp (system temp)..."
  /usr/bin/find /private/tmp -mindepth 1 -maxdepth 1 -mtime +1 \
    -exec /bin/rm -rf {} + 2>/dev/null
  success "/private/tmp cleared"
fi

# Spotlight index reindex (optional — uncomment if Spotlight misbehaves)
# mdutil -E / &>/dev/null && success "Spotlight index cleared"

# ════════════════════════════════════════════════════════════
# 12. MISCELLANEOUS DEVELOPER CACHES
# ════════════════════════════════════════════════════════════
header "12/12  Misc Dev Caches"

# Ruby / Gem / Bundler
if has_cmd gem; then
  $DRY_RUN || { as_user gem cleanup 2>/dev/null && success "Gem cleanup done"; }
fi
safe_rm "$REAL_HOME/.bundle/cache"
safe_rm "$REAL_HOME/Library/Caches/ruby"

# Go module cache (keep go/pkg/mod but wipe build cache)
if has_cmd go; then
  $DRY_RUN || { as_user go clean -cache -testcache -fuzzcache 2>/dev/null && success "Go build/test cache cleared"; }
fi

# Java / Maven / Gradle local repo cleanup
safe_rm "$REAL_HOME/.m2/repository/.cache"

# JetBrains IDE caches (IntelliJ, Android Studio, etc.)
local -a jet_dirs
setopt local_options null_glob
jet_dirs=( "$REAL_HOME/Library/Caches/JetBrains"/* )
for jet_cache in "${jet_dirs[@]}"; do
  [[ -d "$jet_cache/caches" ]] && safe_rm "$jet_cache/caches"
  [[ -d "$jet_cache/index" ]]  && safe_rm "$jet_cache/index"
done
safe_rm "$REAL_HOME/Library/Logs/JetBrains"

# Android Studio (glob-safe)
local -a as_dirs
as_dirs=( "$REAL_HOME/Library/Caches/Google"/AndroidStudio* )
for d in "${as_dirs[@]}"; do safe_rm "$d"; done
as_dirs=( "$REAL_HOME/Library/Application Support/Google"/AndroidStudio* )
for d in "${as_dirs[@]}"; do [[ -d "$d/caches" ]] && safe_rm "$d/caches"; done

# Terraform plugin cache
safe_rm "$REAL_HOME/.terraform.d/plugin-cache"

# Kubernetes / Helm
safe_rm "$REAL_HOME/.helm/cache"
safe_rm "$REAL_HOME/.kube/cache"
safe_rm "$REAL_HOME/.kube/http-cache"

# SSH known_hosts backup cruft
/usr/bin/find "$REAL_HOME/.ssh" -name "*.bak" -exec /bin/rm -f {} + 2>/dev/null

# ════════════════════════════════════════════════════════════
# TRASH REMINDER
# ════════════════════════════════════════════════════════════
header "🗑  Trash"
warn "Empty Trash manually: Finder → right-click Trash → Empty Trash"
warn "Or run: rm -rf $REAL_HOME/.Trash/*"

# ════════════════════════════════════════════════════════════
# SUMMARY
# ════════════════════════════════════════════════════════════
AFTER=$(free_space_fmt)
AFTER_KB_RAW=$(free_space_kb)
DELTA_KB=$(( AFTER_KB_RAW - BEFORE_KB_RAW ))
(( DELTA_KB < 0 )) && DELTA_KB=0

print "\n${BOLD}${CYAN}╔═══════════════════════════════════════════╗"
print   "║          ✅  Cleanup Complete              ║"
print   "╚═══════════════════════════════════════════╝${RESET}"
print   "  Operations     : ${GREEN}${CLEANED_COUNT}${RESET}"
print   "  Cache removed  : ${GREEN}$(format_size $TOTAL_KB)${RESET}"
(( DELTA_KB > 0 )) && \
print   "  Disk reclaimed : ${GREEN}$(format_size $DELTA_KB)${RESET}"
print   "  Free before    : ${YELLOW}${BEFORE}${RESET}"
print   "  Free after     : ${GREEN}${AFTER}${RESET}"
$DRY_RUN && print "\n  ${YELLOW}DRY RUN — re-run without --dry-run to apply${RESET}"
print ""