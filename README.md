# Qwen OMP Setup

One-script setup for configuring OMP to use the public Qwen endpoint:

```text
https://qwen.alhinai.dev/v1
```

## Usage

Put your API key in the environment:

```bash
export QWEN_PUBLIC_API_KEY="YOUR_API_KEY_HERE"
```

Then run:

```bash
curl -fsSL https://raw.githubusercontent.com/yhinai/qwen-omp-setup/main/setup-qwen-omp.sh | bash
```

Alternatively, create `~/.config/qwen/api-key.env`:

```bash
mkdir -p ~/.config/qwen
chmod 700 ~/.config/qwen
cat > ~/.config/qwen/api-key.env <<'EOF'
QWEN_PUBLIC_API_KEY=YOUR_API_KEY_HERE
QWEN_API_BASE=https://qwen.alhinai.dev/v1
QWEN_MODEL=Qwen3.6-35B-A3B-UD-Q5_K_M.gguf
EOF
chmod 600 ~/.config/qwen/api-key.env
```

Then run the installer command above.
