#!/usr/bin/env fish

# This script maintains a list of native games located in specified folders
# and allows launching them by number with proper NVIDIA offloading
# variables set (useful for hybrid graphics laptops).


set -g GAME_DIRS \
    "$HOME/NativeGame" \
    "$HOME/NativeGame2"

# Environment variables for forcing NVIDIA GPU (PRIME offload)
set -g GAME_NV_ENV \
    "__NV_PRIME_RENDER_OFFLOAD=1" \
    "__GLX_VENDOR_LIBRARY_NAME=nvidia" \
    "__VK_LAYER_NV_optimus=NVIDIA_only"

#  Global arrays that will contain discovered games
set -g GAME_PATHS    # full paths to launchers
set -g GAME_NAMES    # short display names (usually folder names)


#  Finds the most appropriate executable/launcher in a directory
function __find_launcher --argument-names dir --description 'Finds first suitable launcher (.sh / .x86_64 / .AppImage)'
    # If passed a file directly - return it
    if test -f "$dir"
        echo "$dir"
        return 0
    end

    # Not a directory -> probably mistake
    if not test -d "$dir"
        echo "$dir"
        return 1
    end

    set -l dir_base (basename -- "$dir" | string lower)

    # Order of preference: .sh -> .x86_64 → .AppImage
    for ext in .sh .x86_64 .AppImage
        set -l files
        for file in "$dir"/*$ext
            if test -f "$file" -a -x "$file"
                set files $files "$file"
            end
        end

        if test (count $files) -eq 0
            continue
        end

        if string match -q -- '*.AppImage' "$files[1]"
            # AppImage - we usually take the first one without extra checks
            echo $files[1]
            return 0
        else
            # .sh and .x86_64 - prefer exact name match (case insensitive)
            if test (count $files) -eq 1
                # Only one file - safe to take it
                echo $files[1]
                return 0
            else
                # Multiple files -> look for name match with folder
                for file in $files
                    set -l file_base (basename -- "$file" | string replace --regex '\Q'$ext'\E$' '' | string lower)
                    if test "$file_base" = "$dir_base"
                        echo "$file"
                        return 0
                    end
                end
                # No good match - try next extension
            end
        end
    end

    # Nothing reasonable found -> return directory itself (will fail later)
    echo "$dir"
    return 1
end


#  Scans GAME_DIRS and builds launch index

function __build_game_index --description 'Scans GAME_DIRS and populates GAME_PATHS / GAME_NAMES'
    set -g GAME_PATHS
    set -g GAME_NAMES

    for entry in $GAME_DIRS
        set -l launcher (__find_launcher "$entry")

        # Launcher not found or invalid -> skip this game
        if test $status -ne 0
            continue
        end

        # Final sanity check
        if not test -e "$launcher" -a -x "$launcher"
            continue
        end

        set -l base (basename -- "$entry")
        set -g GAME_PATHS $GAME_PATHS "$launcher"
        set -g GAME_NAMES $GAME_NAMES "$base"
    end

    # Refresh fish autocompletion for command 'game'
    complete -c game -e 2>/dev/null

    set -l total (count $GAME_NAMES)
    for i in (seq 1 $total)
        complete -c game -a "$i" -d "$GAME_NAMES[$i]" -f
    end
end


# Initial index build on script load
__build_game_index


#  Main command: game [number|refresh]
function game --description 'game <number> — launch game by its number'
    # No arguments → show list
    if test (count $argv) -eq 0
        printf "%3s  %s\n" "№" "NAME"
        printf "%3s  %s\n" "---" "---------------------------"
        for i in (seq 1 (count $GAME_NAMES))
            printf "%3s) %s\n" $i $GAME_NAMES[$i]
        end
        return 0
    end

    # Refresh index
    if test "$argv[1]" = "refresh"
        __build_game_index
        echo "Game index has been refreshed."
        return 0
    end

    set -l idx $argv[1]

    # Validate number format
    if not string match -r '^[0-9]+$' -- $idx >/dev/null
        echo "Error: first argument must be a number. Usage: game <number>"
        return 1
    end

    set -l total (count $GAME_PATHS)
    if test $idx -lt 1 -o $idx -gt $total
        echo "Error: no game with number $idx (total games: $total)."
        return 1
    end

    set -l target $GAME_PATHS[$idx]
    set -l extra_args
    if test (count $argv) -gt 1
        set extra_args $argv[2..-1]
    end

    # If we somehow stored directory instead of file - try to find launcher again
    if test -d "$target"
        set -l launcher (__find_launcher "$target")
        if test "$launcher" = "$target"
            echo "No executable file found in folder: $target"
            return 1
        else
            set target "$launcher"
        end
    end

    if not test -e "$target"
        echo "Target file not found: $target"
        return 1
    end

    echo "Launching: $GAME_NAMES[$idx]"
    echo "File:     $target"

    # Launch in background, detached, with NVIDIA variables
    if test -x "$target"
        setsid env $GAME_NV_ENV "$target" $extra_args >/dev/null 2>&1 &
    else
        # most likely .sh script
        setsid env $GAME_NV_ENV sh "$target" $extra_args >/dev/null 2>&1 &
    end

    return 0
end
