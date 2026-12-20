# PQLane devnet

How the single-validator PtolemyPQ chain behind PQLane is built and run.
The running lane's address is on [@PQLaneHQ](https://x.com/PQLaneHQ); its status is at `/board` there.

## Pieces

| Piece | Where | Notes |
|---|---|---|
| geth | `../bsc-ptolemypq` | PR #3917 @ 24f83b2 plus the override flag |
| Chain bootstrap | bnb-chain/node-deploy + `patches/node-deploy.patch` | 1 validator, PQ fork 60 s after Jenner, RPC and P2P on 127.0.0.1 |
| Bundler | Alto 0.0.21 (`npm install @pimlico/alto@0.0.21`) + `patches/alto-bind-host.sh` | Safe mode off, EIP-7623 pricing on, binds 127.0.0.1 |
| Services | `systemd/*.service` | node, Alto, gateway; all restart on failure |

## Bring-up

1. Build geth (see `../bsc-ptolemypq`) and copy it to `node-deploy/bin/geth`.
2. In node-deploy: `git apply patches/node-deploy.patch`. That sets
   `BSC_CLUSTER_SIZE=1` and `PQ_FORK_DELAY=60`, binds RPC to 127.0.0.1, adds
   `--override.ptolemypq` and `--nodiscover --maxpeers 0`, and makes the stop
   step safe when nothing is running.
3. Genesis tools need poetry, npm and foundry. `forge install` fails inside
   the `genesis` submodule; clone forge-std v1.7.3 and ds-test into
   `genesis/lib/forge-std` by hand.
4. Run the reset steps: `create_validator; prepare_config; initNetwork; native_start; register_stakehub`.
5. In `.local/node0/config.toml` set `WSHost = "127.0.0.1"`,
   `ListenAddr = "127.0.0.1:30311"`, `MaxPeers = 0`, `NoDiscovery = true`.
6. Move the node under `systemd/pqlane-node.service` (copy the exact
   command line node-deploy started it with; the fork times are fixed there),
   then change `--gcmode full` to `--gcmode archive` and add
   `--gpo.maxprice 2000000000`. See "Why archive mode" below.
7. Run `lane/scripts/setup.mjs` with `GENESIS_HOLDER_KEY` set to node-deploy's
   published init-holder key. It sweeps the published genesis and validator
   funds into fresh keys, deploys EntryPoint v0.8 at its canonical address,
   PQAccountFactory and the PQLane paymaster, and funds the paymaster.
8. Install Alto, apply `patches/alto-bind-host.sh`, start `pqlane-alto` and
   `pqlane-gateway`.

## Why archive mode

In full mode the node keeps recent state in memory and writes it to disk
about once an hour. If the process is killed (the kernel's out-of-memory
killer did this once on a shared host), it loses that state. The repair can
rewind at most 2,048 blocks; past that it resets to genesis, which wipes the
contracts and the validator registration, and the chain stalls at the next
breathe block. Archive mode writes every block's state, so a kill loses at
most the last block. The disk cost is small at devnet traffic. If a chain is
lost anyway, rerun the reset steps above and `setup.mjs`; the contracts come
back at the same addresses.

## Why the published keys are swept

node-deploy's genesis-holder private key and validator keystore password are
in its public repo. Anyone who can submit a raw transaction could spend those
balances, so setup moves them to fresh keys, and the public RPC doesn't accept
raw transactions at all.

## Reset

A reset means re-running steps 4–8. Re-publish `lane/data/addresses.json`
afterwards; EntryPoint keeps its canonical address, the factory and paymaster
get new ones.

The unit files in `systemd/` use `${PQLANE_DIR}` for the install directory;
substitute it (for example with `envsubst`) before copying them to
`/etc/systemd/system/`. The node unit's fork times come from your own reset.

## Licences

- `systemd/` and this README: MIT (`LICENSE`).
- `patches/alto-bind-host.sh`: changes Alto, so GPL-3.0-or-later like Alto.
- `patches/node-deploy.patch`: a diff against bnb-chain/node-deploy, which has
  no licence file. Only the diff is shipped here, not a copy of node-deploy.
