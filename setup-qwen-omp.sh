#!/usr/bin/env bash
set -euo pipefail

# Configure OMP to use the public Qwen endpoint at qwen.alhinai.dev.
# The API key is intentionally not stored in this repository.
# Provide it via QWEN_PUBLIC_API_KEY or ~/.config/qwen/api-key.env.

install_omp() {
  if command -v omp >/dev/null 2>&1; then
    return
  fi

  curl -fsSL https://omp.sh/install | bash || {
    echo "Primary OMP install failed; trying GitHub fallback..." >&2
    curl -fsSL --retry 3 --retry-delay 2 \
      https://raw.githubusercontent.com/can1357/oh-my-pi/main/scripts/install.sh \
      -o /tmp/omp-install.sh
    sh /tmp/omp-install.sh --binary
  }
}

ensure_path() {
  export PATH="$HOME/.local/bin:$PATH"

  for rc in "$HOME/.bashrc" "$HOME/.zshrc"; do
    touch "$rc"
    if ! grep -q 'export PATH="$HOME/.local/bin:$PATH"' "$rc" 2>/dev/null; then
      echo 'export PATH="$HOME/.local/bin:$PATH"' >> "$rc"
    fi
  done
}

load_qwen_env() {
  if [ -f "$HOME/.config/qwen/api-key.env" ]; then
    # shellcheck disable=SC1091
    source "$HOME/.config/qwen/api-key.env"
  fi

  if [ -z "${QWEN_PUBLIC_API_KEY:-}" ]; then
    cat >&2 <<'EOF'
Missing QWEN_PUBLIC_API_KEY.

Set it in the current shell:
  export QWEN_PUBLIC_API_KEY=...

Or create:
  ~/.config/qwen/api-key.env

with:
  QWEN_PUBLIC_API_KEY=...
  QWEN_API_BASE=https://qwen.alhinai.dev/v1
  QWEN_MODEL=Qwen3.6-35B-A3B-UD-Q5_K_M.gguf
EOF
    exit 1
  fi

  QWEN_API_BASE="${QWEN_API_BASE:-https://qwen.alhinai.dev/v1}"
  QWEN_MODEL="${QWEN_MODEL:-Qwen3.6-35B-A3B-UD-Q5_K_M.gguf}"
}

write_model_config() {
  mkdir -p "$HOME/.omp/agent"

  cat > "$HOME/.omp/agent/models.yml" <<EOF
providers:
  qwen:
    baseUrl: "$QWEN_API_BASE"
    api: "openai-completions"
    apiKey: "$QWEN_PUBLIC_API_KEY"
    authHeader: true
    models:
      - id: "qwen3.6-35b-a3b-q5"
        name: "qwen/qwen3.6-35b-a3b-q5"
        model: "$QWEN_MODEL"
        reasoning: true
        input: [text]
        contextWindow: 128000
        maxTokens: 32768
        parameters:
          reasoning_effort: "auto"
        compat:
          supportsReasoningEffort: true
          maxTokensField: "max_tokens"
EOF

  cat > "$HOME/.omp/agent/settings.yml" <<'EOF'
modelRoles:
  default: "qwen/qwen3.6-35b-a3b-q5:auto"
  slow: "qwen/qwen3.6-35b-a3b-q5:auto"
  plan: "qwen/qwen3.6-35b-a3b-q5:auto"
  smol: "qwen/qwen3.6-35b-a3b-q5:auto"
  task: "qwen/qwen3.6-35b-a3b-q5:auto"
  commit: "qwen/qwen3.6-35b-a3b-q5:auto"
  title: "qwen/qwen3.6-35b-a3b-q5:auto"
EOF

  ruby <<'RUBY'
require "yaml"

path = File.expand_path("~/.omp/agent/config.yml")
config = File.exist?(path) ? YAML.load_file(path) : {}
config = {} unless config.is_a?(Hash)

roles = %w[default slow plan smol task commit title].to_h do |role|
  [role, "qwen/qwen3.6-35b-a3b-q5:auto"]
end

config["modelRoles"] = roles
File.write(path, config.to_yaml.sub(/\A---\n/, ""))
RUBY
}

configure_omp() {
  omp config set defaultThinkingLevel auto || true
  omp config set display.showTokenUsage true || true
  omp config set task.showResolvedModelBadge true || true
  omp config set readLineNumbers true || true
  omp config set lsp.enabled true || true
  omp config set autoResume true || true
  omp config set retry.modelFallback false || true
  omp config set retry.maxRetries 10 || true
  omp config set task.maxConcurrency 32 || true
  omp config set task.batch true || true
  omp config set task.enableLsp true || true
  omp config set tools.approvalMode yolo || true
  omp config set tools.format auto || true

  omp config set compaction.enabled true || true
  omp config set compaction.strategy snapcompact || true
  omp config set compaction.thresholdTokens 70000 || true
  omp config set compaction.reserveTokens 32768 || true
  omp config set compaction.keepRecentTokens 16000 || true
  omp config set compaction.autoContinue true || true
  omp config set compaction.idleEnabled true || true
  omp config set compaction.idleThresholdTokens 70000 || true
  omp config set compaction.idleTimeoutSeconds 60 || true

  omp config set skills.enabled true || true
  omp config set skills.enablePiUser true || true
  omp config set skills.enablePiProject true || true
  omp config set skills.enableAgentsUser true || true
  omp config set skills.enableAgentsProject true || true
  omp agents unpack --user --force || true
}

install_completion() {
  for rc in "$HOME/.bashrc" "$HOME/.zshrc"; do
    if ! grep -q 'omp completions' "$rc" 2>/dev/null; then
      cat >> "$rc" <<'EOF'

# OMP completion
if command -v omp >/dev/null 2>&1; then
  case "$SHELL" in
    */zsh) eval "$(omp completions zsh)" ;;
    *) eval "$(omp completions bash)" ;;
  esac
fi
EOF
    fi
  done
}

smoke_test() {
  echo "== OMP version =="
  omp --version

  echo "== OMP models =="
  omp models

  echo "== Direct API test =="
  curl -fsS "$QWEN_API_BASE/models" \
    -H "Authorization: Bearer $QWEN_PUBLIC_API_KEY" >/dev/null
  echo "API OK"

  echo "== OMP generation test =="
  omp -p --no-session --model qwen/qwen3.6-35b-a3b-q5 --no-tools --no-title --thinking off --max-time=45 \
    "Return exactly: OK qwen"
}

install_omp
ensure_path
load_qwen_env
write_model_config
configure_omp
install_completion
smoke_test

echo "Setup complete. Use model: qwen/qwen3.6-35b-a3b-q5"
