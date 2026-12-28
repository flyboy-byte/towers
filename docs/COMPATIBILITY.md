# Offline compatibility exercise

A small check a new model adapter or guest client can run **without** a game window, network access, or paid model calls.

## Run it offline

```sh
python3 -m arena.compat                  # general + captain checks
python3 -m arena.compat --mode general   # general seat only
python3 -m arena.compat --mode captain   # captain seat only
python3 -m arena.compat --json           # machine-readable report
```

## What it checks

| Step | Seat | What must happen |
| --- | --- | --- |
| `briefing` | general, captain | Reads role, purse/limits, `captain_rules`, and `timeout_policy`. |
| `reject_illegal` | general | Rejects unknown groups and incomplete `move` orders. |
| `submit_plan` | general | Accepts a legal army and opening rules. |
| `reject_submit_plan` | captain | Blocks captains from submitting plans. |
| `wait_for_news` | general | Wakes on state change and includes `on_timeout` policy. |
| `order_and_cooldown` | general | Accepts a legal order and enforces the 8 s runner cooldown. |
| `scope_and_order` | captain | Filters `own` to the assigned wing, blocks other wings, accepts own wing. |
| `override_and_reconnect` | both | General order covering a wing cancels the captain's queued order; **both** are told; after missed ticks, `observe()` recovers cleanly with standing orders intact. |

## What this does NOT prove

This offline exercise only checks the war room contract against a scripted caller. Before claiming portability or remote play works, still run:

1. **One real local-model match** (record model version, latency, rejected orders, and fallback).
2. **One real guest-machine match** (measure invite-to-first-order time, reconnect, side swap, and seat revocation).

Usage from providers that do not report it stays `unknown`.
