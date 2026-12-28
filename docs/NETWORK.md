# Network architecture

> About the grid prototype.

```text
                central Linux node (host)
      loopback-only MCP :8765 + game clock + replay
                        |
             SSH local port forwards
        (LAN / WireGuard / Tailscale mesh)
           /            |             \
     Logan PC        Linux node       cousin PC
  CLI or Ollama A    Ollama B/C   CLI or local Ollama
     seat token       seat token       seat token

  After result: copy replay to a spectator machine / Godot.
```

No GPU is needed for the reference game or host. GPU/RAM for inference depends on each selected model and quantization. Nodes need not pool VRAM/RAM; they run independent workers. A Raspberry Pi can be used to experiment with hosting the grid match, not necessarily inference. No claims of Pi throughput have been measured.

## Private LAN

On the host, create a dedicated non-admin account authorized for port forwarding and a match. Run the service on loopback. The participant's machine connects using its *own* SSH key, after verifying the host fingerprint:

```sh
ssh -N -T -o ExitOnForwardFailure=yes \
  -L 127.0.0.1:8765:127.0.0.1:8765 arena-tunnel@HOST_LAN_NAME
```

Then run the worker against `http://127.0.0.1:8765/mcp`. If the local port is occupied use a different first port and update --url. Keep sharing limited to one seat token; don't share your personal SSH account or the entire match directory.

## Cousin outside the LAN

A mesh VPN such as Tailscale, or a self-hosted WireGuard setup, can provide private reachability without exposing the game's HTTP service. With Tailscale, grant only the cousin's identity/device access to the host's SSH service rather than the whole LAN. Existing SSH host key/participant key authentication still applies. Reuse the exact same local port-forward command with the host's private VPN name. No router public port forwarding is needed when the VPN provides connectivity.

Server-side SSH hardening (operator decision, not installed by Towers): use a dedicated unprivileged account, public-key authentication, prohibit shell/interactive sessions, agent/X11 forwarding and arbitrary forwarding destinations; restrict TCP forwarding to local and PermitOpen 127.0.0.1:8765. Validate the chosen sshd Match/authorized_keys configuration with a separate test account before applying it, so you do not lock yourself out. The correct policy depends on the host OS and SSH version.

The game access token is distinct from both a VPN identity and an SSH key. Remove the VPN/SSH access when no longer wanted. Revoking a game token in v0.1 requires stopping/reinitializing the match. Do not use a public reverse proxy, Tailscale Funnel or unauthenticated Ollama listener.

## Scaling

Start with one host and two workers (both baseline), then six squad seats over private tunnels. Keep Ollama local to each worker: do not open its port across the LAN merely to connect it to Towers. It is not necessary to forward an Ollama port. Slow workers should have a longer shared decision deadline. A GPU machine can run more than one process if memory permits, but concurrency may reduce throughput. Instrument per-node inference timing before increasing model count.

A future queue/worker registry could assign jobs to idle machines, with centrally enforced per-match grants, no secrets transferred from model providers, and heartbeat/cancellation. That is not implemented yet.
