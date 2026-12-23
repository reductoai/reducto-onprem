# Shared safety helpers for scripts/migrate/<cloud>.sh. Source it; don't run it.

# Prints the exact commands about to run against real state, then asks the
# operator to type "yes". Anything else stops the script. There's no flag to
# skip this.
confirm_typed() { # message command...
  local message=$1 answer
  shift
  echo
  echo "!!! $message"
  echo "!!! These commands change real state or infrastructure:"
  local cmd
  for cmd in "$@"; do
    echo "!!!   $cmd"
  done
  read -r -p "Type 'yes' to continue: " answer
  if [[ "$answer" != "yes" ]]; then
    echo "Stopped: nothing more was changed." >&2
    exit 1
  fi
}

# Prints the command that puts the state back the way it was when the backup
# was taken. It restores state only: anything already applied stays applied.
print_rollback() { # root backup
  echo
  echo "To restore the state from before this run (state only; it doesn't undo an apply):"
  echo "  terraform -chdir=$1 state push -force $2"
}

# Warns when a file that may hold secrets isn't ignored by git.
check_not_committable() { # file
  if git rev-parse --is-inside-work-tree > /dev/null 2>&1 && ! git check-ignore -q "$1"; then
    echo "WARNING: $1 isn't gitignored. It's generated and may hold secrets; don't commit it." >&2
  else
    echo "$1 is gitignored. Don't commit or share it."
  fi
}

# Prints "yes" if an earlier run already changed the state in $2: it has an
# address that only the root's migrations.tf makes (a moved block's `to`).
migration_started() { # root state
  python3 - "$1/migrations.tf" "$2" <<'PY'
import json, re, sys
targets = set(re.findall(r"^\s*to\s*=\s*(\S+)", open(sys.argv[1]).read(), re.M))
state = json.load(open(sys.argv[2]))
for r in state.get("resources", []):
    if r.get("mode") != "managed":
        continue
    base = (r["module"] + "." if r.get("module") else "") + f'{r["type"]}.{r["name"]}'
    for inst in r.get("instances", []):
        key = inst.get("index_key")
        addr = base if key is None else f"{base}[{json.dumps(key)}]"
        # a moved module covers everything under it
        if any(addr == t or addr.startswith(t + ".") for t in targets):
            print("yes")
            sys.exit()
print("no")
PY
}

# Keeps a backup of the state from before the migration outside the run's work
# directory, so a re-run after a partial --apply can still restore it. A state
# no run has changed ($3 = no) replaces the kept backup: it's always the right
# restore point. Prints the kept backup's path, or nothing if an earlier run
# changed the state and no backup was kept.
kept_backup() { # cloud state started
  local dir="${REDUCTO_MIGRATE_BACKUP_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/reducto-migrate}"
  local lineage
  lineage="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("lineage") or "")' "$2")"
  [[ -n "$lineage" ]] || return 0
  local kept="$dir/$1-$lineage.tfstate"
  if [[ "$3" == no ]]; then
    mkdir -p "$dir" && chmod 700 "$dir"
    cp "$2" "$kept.tmp" && chmod 600 "$kept.tmp" && mv "$kept.tmp" "$kept"
    echo "$kept"
  elif [[ -f "$kept" ]]; then
    echo "$kept"
  fi
}

# Picks the backup the rollback restores, for an --apply run, and says which.
# Prints its path.
restore_point() { # cloud state started backend-history-hint
  local kept
  kept="$(kept_backup "$1" "$2" "$3")"
  if [[ -z "$kept" ]]; then
    echo "WARNING: an earlier run already changed this state, and no backup from before" >&2
    echo "the migration was kept. The restore command below puts back the state as it is" >&2
    echo "now; for the state from before the migration, use $4." >&2
    echo "$2"
  elif [[ "$3" == yes ]]; then
    echo "An earlier run already changed this state; the restore command uses the backup" >&2
    echo "it kept from before the migration: $kept" >&2
    echo "$kept"
  else
    echo "Backup from before the migration (holds secrets; delete it once the migration" >&2
    echo "is verified): $kept" >&2
    echo "$kept"
  fi
}
