# AGENTS.md

This file provides guidance to AI agents when working with code in this repository.

## Git workflow

This repository uses **worktrees and pull requests**. `main` is protected on GitHub.

- Do branch work in its own worktree, created from `origin/main`. Never switch the branch of the shared checkout.
- In a new worktree, run `./scripts/shell-exec.sh task init-worktree` before you build, test or commit.
- Changes reach `main` only through a pull request, squash-merged unless it merges the upstream project. Don't push to `main`.

## Project Overview

Flux is a Kanban board application with multi-project support, designed for both web UI and AI assistant integration via MCP (Model Context Protocol). It's a TypeScript monorepo with five packages sharing a common data store.

## Dogfooding

This repo uses Flux to manage itself. Tasks live on `flux-data` branch:

```bash
flux pull               # Get latest tasks
flux ready              # Show unblocked tasks
flux push "message"     # Push task changes
```

## Common Commands

### Development

```bash
# Start API server (port 3000)
bun --filter @flux/server dev

# Start web dev server (port 5173, proxies API to :3000)
bun --filter @flux/web dev
```

### Build & Test

```bash
bun run build           # Build all packages
bun run typecheck       # Type check all packages
bun run test            # Run tests
```

### CLI

```bash
cd packages/cli && bun link   # Link globally
flux init                     # Initialize in a repo
flux ready                    # Show ready tasks
flux task create <project> <title> -P 0  # Create P0 task
```

### Docker

```bash
docker build -t flux-mcp .

# Mount repo's .flux directory (SQLite for better concurrency)
docker run -d -p 3000:3000 -v $(pwd)/.flux:/app/packages/data -e FLUX_DATA=/app/packages/data/flux.sqlite flux-mcp
```

## Architecture

```
CLI (core, standalone)        Server (optional)
├── Per-repo .flux/           ├── Web dashboard for .flux/
├── Git-native sync           ├── SSE for live updates
├── Works offline             ├── Future: multi-repo aggregator
└── Zero dependencies         └── Reads same JSON as CLI
```

```
packages/
├── cli/        # CLI tool - core, standalone
├── shared/     # Core types and storage abstraction
├── web/        # Preact frontend (optional dashboard)
├── server/     # Multi-repo aggregator (optional)
└── mcp/        # MCP server for LLM integration
```

**Key architectural decisions:**
- CLI is the core, works standalone with git-native sync
- Server is optional - aggregates tasks across multiple repos
- Each repo has `.flux/data.json` synced via `flux-data` branch
- Tasks have P0/P1/P2 priority levels for agent task ordering
- Tasks can depend on other tasks/epics; blocked tasks show visual indicators

## Data Model

```typescript
type Task = {
  id: string;
  title: string;
  status: 'planning' | 'todo' | 'in_progress' | 'done';
  depends_on: string[];
  comments?: TaskComment[]; // Add with --note for agent memory
  epic_id?: string;
  project_id: string;
  priority?: 0 | 1 | 2;    // P0=urgent, P1=normal, P2=low
  created_at?: string;
  updated_at?: string;
};

type Epic = {
  id: string;
  title: string;
  status: string;
  depends_on: string[];
  notes: string;
  project_id: string;
};

type Project = {
  id: string;
  name: string;
  description?: string;
};
```

## Tech Stack

- **CLI:** Bun, TypeScript
- **Frontend:** Preact, Vite, Tailwind CSS, DaisyUI, @dnd-kit
- **Backend:** Hono, Bun
- **Data:** JSON file (`.flux/data.json`), git-native sync
- **LLM Integration:** @modelcontextprotocol/sdk
- **Build:** TypeScript 5.6, Bun workspaces

## Requirements

- Bun 1.0+

<!-- FLUX:START -->
## Flux Task Management

You have access to Flux for task management, via MCP tools or the `flux` CLI.

**Project scope:**
- All work belongs to exactly one project. On startup, list projects
  (`flux project list`), then select or create one and confirm its project_id
  before doing any work.
- Include that project_id in every Flux call. Never guess a project_id, and
  never switch projects without explicit instruction.

**Working a task:**
- Track all work as tasks. Pick the next task with `list_ready_tasks` (or
  `flux ready`) — it excludes blocked tasks and sorts by priority (P0 first).
- Set status to in_progress when you start and done as soon as you finish.
  Tasks in planning must move to todo before in_progress.
- Pass your agent_name on status changes so the board shows who is working.
- Don't start a task whose dependencies aren't done.

**Memory and scope:**
- Record decisions, findings, and blockers as task comments — they are your
  memory across sessions. Check a task's comments before starting it.
- When you discover new work, create a task for it (with acceptance criteria)
  rather than expanding the current task's scope.

**If context is lost:** stop, re-list projects and tasks, and ask the user if
ambiguity remains.
<!-- FLUX:END -->

## Running commands through the toolchain wrapper

The agent Bash shell is non-interactive and has **no direnv hook**, so `.envrc` is not auto-loaded even when allowed. Run repo commands through the self-detecting wrapper so they resolve the right toolchain in every execution environment (Claude Code cloud, Codex sandbox, inside a Nix shell, or a plain shell):

```bash
./scripts/shell-exec.sh <command>
# examples:
./scripts/shell-exec.sh task check
./scripts/shell-exec.sh pnpm test
```

`shell-exec.sh` always prepends the repo's `bin/tools` and `node_modules/.bin` to `PATH`, then adapts to the environment: it picks up the `.nvmrc` Node version under Claude Code cloud, reuses the cached direnv profile under Codex, prioritises Nix store paths when already inside a Nix shell, and enters `nix develop` for flake-backed repos (running the command directly when the repo has no flake). Always use the relative path so it matches permission rules.
