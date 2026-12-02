#!/usr/bin/env bash
# load-vars.sh: parse an Azure DevOps "variables:" file and export it to GitHub Actions.
#
# Usage: load-vars.sh <file>
# Env:
#   LV_IGNORE         comma-separated variable names to skip with a warning (AzDO-only plumbing)
#   LV_EXPORT_ENV     "true" to append to $GITHUB_ENV (default true)
#   LV_PREFIX         optional prefix added to every exported name
#   GITHUB_ENV / GITHUB_OUTPUT  provided by the runner (fall back to /dev/null when testing locally)
#
# Rules (mirror what the AzDO orchestrator did, fail fast on anything GitHub cannot honour):
#   1. variables: may be a map (foo: bar) or a list (- name: foo / value: bar).
#   2. Names are normalised like AzDO: UPPERCASE, '.' and ' ' become '_'.
#   3. '- group:', '- template:', '${{ }}' and '$[ ]' fail. '$(var)' fails unless it is a
#      whitelisted AzDO predefined variable, which is translated to its GitHub equivalent.
#   4. Secrets never live here: names that look like secrets fail.
set -euo pipefail

f="${1:?usage: load-vars.sh <file>}"
ignore="${LV_IGNORE:-appVarGroup}"
export_env="${LV_EXPORT_ENV:-true}"
prefix="${LV_PREFIX:-}"
gh_env="${GITHUB_ENV:-/dev/null}"
gh_out="${GITHUB_OUTPUT:-/dev/null}"
errors=0

err()  { echo "::error file=${f},title=load-vars::$*"; errors=$((errors + 1)); }
warn() { echo "::warning file=${f},title=load-vars::$*"; }

[[ -f "$f" ]] || { echo "::error title=load-vars::vars file not found: ${f}"; exit 1; }

# --- 1. Constructs GitHub cannot honour --------------------------------------------------
if ! yq -e '.variables' "$f" >/dev/null 2>&1; then
  err "no top-level 'variables:' key"
  exit 1
fi

kind="$(yq '.variables | tag' "$f" | tr -d '\r')"
case "$kind" in
  '!!map'|'!!seq') ;;
  *) err "'variables:' must be a map or a list, found ${kind}"; exit 1 ;;
esac

if [[ "$kind" == '!!seq' ]]; then
  while IFS=$'\t' read -r idx what val; do
    [[ -z "$idx" ]] && continue
    err "variables[${idx}] uses '- ${what}: ${val}'. Variable groups and templates are not supported in GitHub: move the values to org/repo/environment variables (see docs/library-migration.md)."
  done < <(yq -r '.variables | to_entries | .[] | select(.value | (has("group") or has("template"))) | [.key, (.value | keys | .[0]), (.value.group // .value.template)] | @tsv' "$f" | tr -d '\r')

  while IFS= read -r idx; do
    [[ -z "$idx" ]] && continue
    err "variables[${idx}] has no 'name:' key"
  done < <(yq -r '.variables | to_entries | .[] | select((.value | has("name") | not) and (.value | has("group") | not) and (.value | has("template") | not)) | .key' "$f" | tr -d '\r')
fi

while IFS= read -r line; do
  [[ -z "$line" ]] && continue
  err "template expression found (line ${line%%:*}): ${line#*:}. Compile-time and runtime expressions are AzDO-only."
done < <(grep -nE '\$\{\{|\$\[' "$f" || true)

# --- 2. Extract name/value pairs (yq does the YAML, jq does the rest) ---------------------
pairs_json="$(yq -o=json -I=0 '
  .variables
  | if tag == "!!seq"
    then [ .[] | select(has("name")) | {"name": .name, "value": ((.value // "") | tostring)} ]
    else [ to_entries | .[] | {"name": .key, "value": ((.value // "") | tostring)} ]
    end
' "$f" | tr -d '\r')"

# Whitelisted AzDO predefined variables -> GitHub equivalent (expanded at runtime).
declare -A predefined=(
  ["System.DefaultWorkingDirectory"]="${GITHUB_WORKSPACE:-$PWD}"
  ["Build.SourcesDirectory"]="${GITHUB_WORKSPACE:-$PWD}"
  ["Build.Repository.LocalPath"]="${GITHUB_WORKSPACE:-$PWD}"
  ["Pipeline.Workspace"]="${GITHUB_WORKSPACE:-$PWD}"
  ["Build.ArtifactStagingDirectory"]="${RUNNER_TEMP:-/tmp}/staging"
  ["Build.StagingDirectory"]="${RUNNER_TEMP:-/tmp}/staging"
  ["Agent.TempDirectory"]="${RUNNER_TEMP:-/tmp}"
  ["Build.Repository.Name"]="${GITHUB_REPOSITORY:-local/repo}"
  ["Build.SourceVersion"]="${GITHUB_SHA:-0000000}"
)

IFS=',' read -r -a ignore_list <<< "$ignore"
declare -A seen=()
result='{}'
count=0

while IFS= read -r row; do
  name="$(jq -r '.name' <<<"$row")"
  value="$(jq -r '.value' <<<"$row")"

  skip=false
  for i in "${ignore_list[@]}"; do
    [[ -n "$i" && "${name,,}" == "${i,,}" ]] && skip=true
  done
  if $skip; then
    warn "'${name}' is AzDO plumbing (variable group link) and is ignored: its role is taken by the GitHub Environment."
    continue
  fi

  norm="${prefix}$(tr '[:lower:]' '[:upper:]' <<<"$name" | tr '. ' '__')"

  if [[ ! "$norm" =~ ^[A-Z_][A-Z0-9_]*$ ]]; then
    err "'${name}' normalises to '${norm}', which is not a valid environment variable name"; continue
  fi
  if [[ "$norm" =~ ^(GITHUB_|RUNNER_|ACTIONS_) || "$norm" =~ ^(PATH|HOME|CI|SHELL)$ ]]; then
    err "'${name}' would overwrite the reserved variable ${norm}"; continue
  fi
  if [[ "$norm" =~ (PASSWORD|PASSWD|SECRET|TOKEN|APIKEY|API_KEY|CONNECTIONSTRING|PRIVATE_KEY) ]]; then
    err "'${name}' looks like a secret. Secrets never go in vars files: use an environment secret."; continue
  fi
  if [[ "$name" =~ [Ss]erviceConnection$ ]]; then
    warn "'${name}' names an AzDO service connection. In GitHub it maps to org secrets/vars or OIDC (see docs/library-migration.md)."
  fi
  if [[ -n "${seen[$norm]:-}" ]]; then
    err "'${name}' collides with '${seen[$norm]}' (both normalise to ${norm})"; continue
  fi
  seen[$norm]="$name"

  # $(var) references: translate whitelisted predefined vars, fail on anything else.
  while [[ "$value" =~ \$\(([A-Za-z0-9_.]+)\) ]]; do
    ref="${BASH_REMATCH[1]}"
    if [[ -n "${predefined[$ref]:-}" ]]; then
      value="${value//\$\(${ref}\)/${predefined[$ref]}}"
      echo "::notice file=${f},title=load-vars::${norm}: translated \$(${ref}) -> ${predefined[$ref]}"
    else
      err "'${name}' references \$(${ref}). Only AzDO predefined variables are translated (${!predefined[*]}); inline the value instead."
      break
    fi
  done

  if [[ "$export_env" == "true" ]]; then
    delim="EOF_$(od -An -N8 -tx1 /dev/urandom | tr -d ' \n')"
    printf '%s<<%s\n%s\n%s\n' "$norm" "$delim" "$value" "$delim" >> "$gh_env"
  fi
  result="$(jq -c --arg k "$norm" --arg v "$value" '. + {($k): $v}' <<<"$result")"
  count=$((count + 1))
  printf '  %-34s %s\n' "$norm" "$value"
done < <(jq -c '.[]' <<<"$pairs_json")

if (( errors > 0 )); then
  echo "::error file=${f},title=load-vars::${errors} problem(s) found in ${f}. Fix the file before deploying."
  exit 1
fi

echo "Loaded ${count} variables from ${f}"
{
  echo "count=${count}"
  echo "json=${result}"
} >> "$gh_out"
