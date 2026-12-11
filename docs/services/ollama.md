# Ollama – local AI model

A small language model narrates a text RPG inside app2. It runs on the CPU (no GPU) and never leaves the server.

| Item | Value |
|---|---|
| Service | `ollama.service` (own system user) |
| Listen | `127.0.0.1:11434` only – not in ufw, not in Caddy, not forwarded |
| Model | `gemma3:4b` (Q4, ~3.4 GB) |
| Speed (i3-10100) | ~11.5 tokens/s generating, ~45 tokens/s reading the prompt |

**Resource limits** – `/etc/systemd/system/ollama.service.d/limits.conf`
```ini
[Service]
Environment="OLLAMA_HOST=127.0.0.1:11434"
Environment="OLLAMA_KEEP_ALIVE=10m"        # model leaves RAM after 10 idle minutes
Environment="OLLAMA_MAX_LOADED_MODELS=1"
Environment="OLLAMA_NUM_PARALLEL=1"
Environment="OLLAMA_CONTEXT_LENGTH=4096"
Nice=10
CPUWeight=50                               # web apps and game servers win under load
MemoryMax=6G
```

**Design rules for the app** (the model is treated as untrusted):
- the browser never talks to Ollama; only the app's server does, through a queue (one request at a time)
- the model has no database, file or network access – it gets a prepared context and returns JSON
- output must match a fixed schema of allowed game actions; the game engine validates every action (the model cannot hand out money or items by itself)
- player input with code or prompt-injection phrases is rejected; output is shown as plain text
- short prompts with a constant prefix (prompt reading is the slow part on a CPU)
