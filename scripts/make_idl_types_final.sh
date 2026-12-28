#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 0 ]; then
    echo "Usage: $0" >&2
    exit 1
fi

repository_root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
shopt -s nullglob
idl_files=(
    "$repository_root"/*/msg/*.idl
    "$repository_root"/*/srv/*.idl
    "$repository_root"/*/action/*.idl
)

if [ "${#idl_files[@]}" -eq 0 ]; then
    echo "No project IDL files found in $repository_root" >&2
    exit 1
fi

for idl in "${idl_files[@]}"; do
    awk '
        /@(final|appendable|mutable|extensibility)([^[:alnum:]_]|$)/ &&
        !/^[[:space:]]*@final[[:space:]]+(struct|union|enum)[[:space:]]/ {
            printf "%s:%d: unsupported extensibility annotation\n", FILENAME, FNR > "/dev/stderr"
            invalid = 1
        }
        /^[[:space:]]*(struct|union|enum)[[:space:]]/ &&
        !/^[[:space:]]*(struct|union|enum)[[:space:]]+[[:alpha:]_][[:alnum:]_]*.*\{/ {
            printf "%s:%d: unsupported type declaration\n", FILENAME, FNR > "/dev/stderr"
            invalid = 1
        }
        END { exit invalid }
    ' "$idl"
done

for idl in "${idl_files[@]}"; do
    if grep -qE '^[[:space:]]*(struct|union|enum)[[:space:]]' "$idl"; then
        sed -i -E \
            's/^([[:space:]]*)((struct|union|enum)[[:space:]]+[[:alpha:]_][[:alnum:]_]*)/\1@final \2/' \
            "$idl"
        echo "Updated $idl"
    else
        status=$?
        if [ "$status" -ne 1 ]; then
            exit "$status"
        fi
    fi
done
