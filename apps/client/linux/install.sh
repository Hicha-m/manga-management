#!/usr/bin/env bash
# Installe l'application pour l'utilisateur courant (à lancer depuis le dossier
# décompressé). Relancer le script met à jour ; la bibliothèque n'est pas touchée.
set -euo pipefail
source_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
target="$HOME/.local/opt/manga-management"
[ -x "$source_dir/manga_management" ] || { echo "Application introuvable à côté du script." >&2; exit 1; }
[ "$source_dir" != "$target" ] || { echo "Lancez le script depuis le dossier décompressé." >&2; exit 1; }
# Chargée au démarrage par Flutter : son absence fait planter l'app sans message.
if ! PATH="$PATH:/sbin:/usr/sbin" ldconfig -p | grep -q 'libGLESv2\.so\.2 .*x86-64'; then
  echo "Il manque la bibliothèque graphique libGLESv2.so.2." >&2
  echo "Ubuntu ou Debian : sudo apt install libgles2" >&2
  echo "Fedora : sudo dnf install libglvnd-gles" >&2
  exit 1
fi
mkdir -p "$target" "$HOME/.local/share/applications"
rm -rf "$target/data" "$target/lib"
cp -a "$source_dir/manga_management" "$source_dir/data" "$source_dir/lib" "$target/"
# Le lanceur garde les messages du dernier démarrage, utiles en cas de panne.
cat > "$target/lancer.sh" <<'LAUNCHER'
#!/usr/bin/env bash
log="${XDG_CACHE_HOME:-$HOME/.cache}/manga-management.log"
mkdir -p "$(dirname "$log")"
"$(dirname "${BASH_SOURCE[0]}")/manga_management" "$@" >"$log" 2>&1
code=$?
echo "code de sortie : $code" >>"$log"
exit "$code"
LAUNCHER
chmod +x "$target/lancer.sh"
cat > "$HOME/.local/share/applications/com.example.manga_management.desktop" <<DESKTOP
[Desktop Entry]
Type=Application
Name=Manga Management
Comment=Suivi de lecture manga, manhwa et manhua
Exec="$target/lancer.sh"
Icon=accessories-dictionary
Categories=Utility;
DESKTOP
echo "Installé. Ouvrez « Manga Management » depuis le menu des applications."
