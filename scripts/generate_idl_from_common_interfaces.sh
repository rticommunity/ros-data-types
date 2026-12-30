#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 1 ] || [ ! -d "$1" ]; then
    echo "Usage: $0 <source directory>" >&2
    exit 1
fi

source_root=$(cd -- "$1" && pwd)
repository_root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
ignored_packages=(test_msgs)

while IFS= read -r -d '' interface; do
    package_dir=${interface%/*}
    while [ ! -f "$package_dir/package.xml" ]; do
        if [ "$package_dir" = "$source_root" ]; then
            echo "No package.xml found for $interface" >&2
            exit 1
        fi
        package_dir=${package_dir%/*}
    done
    package=$(xmllint --xpath 'string(/package/name)' "$package_dir/package.xml")
    if [ -z "$package" ]; then
        echo "No package name found in $package_dir/package.xml" >&2
        exit 1
    fi
    for ignored_package in "${ignored_packages[@]}"; do
        if [ "$package" = "$ignored_package" ]; then
            continue 2
        fi
    done
    package_path=${interface#"$package_dir"/}

    rosidl translate --to idl -o "$repository_root/$package" \
        "$package" "$package_dir:$package_path"

    case "$package/$package_path" in
        geometry_msgs/msg/AccelWithCovariance.msg|\
        geometry_msgs/msg/PoseWithCovariance.msg|\
        geometry_msgs/msg/TwistWithCovariance.msg)
            idl="$repository_root/$package/${package_path%.msg}.idl"
            if grep -q '^[[:space:]]*typedef double double__36\[36\];$' "$idl"; then
                sed -i \
                    -e '/^[[:space:]]*typedef double double__36\[36\];$/d' \
                    -e '/^module geometry_msgs {/i #include "helper/msg/Helper.idl"\n' \
                    "$idl"
            fi
            ;;
    esac

    cp "$repository_root/resources/cmake/Package.CMakeLists.txt" \
        "$repository_root/$package/CMakeLists.txt"
done < <(find "$source_root" -type f \( -name '*.msg' -o -name '*.srv' -o -name '*.action' \) -print0)
