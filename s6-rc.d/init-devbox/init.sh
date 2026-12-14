#!/command/with-contenv bash
set -euo pipefail

if [[ -n "${GIT_USER_NAME:-}" ]]; then
  git config --global user.name "${GIT_USER_NAME}"
fi
if [[ -n "${GIT_USER_EMAIL:-}" ]]; then
  git config --global user.email "${GIT_USER_EMAIL}"
fi
git config --global --replace-all safe.directory '*'

VSCODE_SETTINGS="${HOME}/.vscode-server/data/Machine/settings.json"
if [[ ! -f "${VSCODE_SETTINGS}" ]]; then
  mkdir -p "$(dirname "${VSCODE_SETTINGS}")"
  cat > "${VSCODE_SETTINGS}" <<'EOF'
{
  "terminal.integrated.profiles.linux": {
    "tmux": {
      "path": "tmux",
      "args": ["new-session", "-A", "-s", "main"],
      "icon": "terminal-tmux"
    }
  },
  "terminal.integrated.defaultProfile.linux": "tmux",
  "terminal.integrated.automationProfile.linux": {
    "path": "/bin/bash"
  }
}
EOF
fi

mkdir -p "${HOME}/.gemini/antigravity-cli"
