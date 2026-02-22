#!/usr/bin/env fish

#------------------------------------------------#
# Insert game directories using "\" Example:     #
#   "$HOME/.NSFW/Games/HaremHotel" \             #
#   "$HOME/.NSFW/Native games/MIST"              #
#------------------------------------------------#

set -g GAME_DIRS \
    #Native
    "$HOME/Games/Linux Native/MIST" \
    "$HOME/Games/LinuxNative/MistV2" \
    #PortProton (NOT NATIVE)
    "$HOME/Games/Windows/MISTV3"

#-------------------------------------------------------------------------------------------------------------#
# If you don't have integrated graphics, remove the variables leaving set -g GAME_NV_ENV                      #
# If you have integrated graphics + AMD video card, replace the variables for AMD (not tested)                #
# If the game runs on integrated graphics and you want the game to run on the discrete video card             #
#-------------------------------------------------------------------------------------------------------------#

set -g GAME_NV_ENV \
    "__NV_PRIME_RENDER_OFFLOAD=1" \
    "__GLX_VENDOR_LIBRARY_NAME=nvidia" \
    "__VK_LAYER_NV_optimus=NVIDIA_only"

#---------------------------------------------------------------------------------------------------#
# If you have portproton installed via flatpak, replace portproton with the flatpak launch command  #
#---------------------------------------------------------------------------------------------------#

set -g PORTPROTON_CMD portproton --launch

set -g GAME_PATHS
set -g GAME_NAMES

#-------------------------------------------------------------------------------------------------------------------------------#
# This function searches for a suitable launcher in the specified directory: either native for Linux (.sh, .x86_64, .AppImage)  #
# or Windows .exe for launching via PortProton. If the directory is a file, returns it immediately.                             #
# Priority: native launchers, then .exe. If multiple, selects by matching name with the base directory name                     #
# If nothing is found, returns the directory itself with an error.                                                              #
#-------------------------------------------------------------------------------------------------------------------------------#

function __find_launcher --argument-names dir --description 'Finds launcher: native or .exe for PortProton'
    if test -f "$dir"
        echo "$dir"
        return 0
    end

    if not test -d "$dir"
        echo "$dir"
        return 1
    end

    set -l dir_base (basename -- "$dir" | string lower)

    # 1. Native Linux-launcher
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
            echo $files[1]
            return 0
        else
            if test (count $files) -eq 1
                echo $files[1]
                return 0
            else
                for file in $files
                    set -l file_base (basename -- "$file" | string replace --regex '\Q'$ext'\E$' '' | string lower)
                    if test "$file_base" = "$dir_base"
                        echo "$file"
                        return 0
                    end
                end
            end
        end
    end

    # 2. Windows .exe for PortProton
    set -l exe_files
    for file in "$dir"/*.exe
        if test -f "$file"
            set exe_files $exe_files "$file"
        end
    end

    if test (count $exe_files) -gt 0
        if test (count $exe_files) -eq 1
            echo $exe_files[1]
            return 0
        else
            for file in $exe_files
                set -l name (basename -- "$file" | string replace -r '\.[eE][xX][eE]$' '' | string lower)
                if test "$name" = "$dir_base"
                    echo "$file"
                    return 0
                end
            end
            echo $exe_files[1]
            return 0
        end
    end

    echo "$dir"
    return 1
end

#------------------------------------------------------------------------------------------------------------------#
# This function scans all directories from GAME_DIRS, finds launchers using __find_launcher,                       #
# and fills global variables GAME_PATHS (paths to launchers) and GAME_NAMES (directory names).                     #
# Then sets up autocompletion for the game command: erases the old one and adds numbers with game descriptions.    #
#------------------------------------------------------------------------------------------------------------------#

function __build_game_index --description 'Scans GAME_DIRS and fills GAME_PATHS / GAME_NAMES'
    set -g GAME_PATHS
    set -g GAME_NAMES

    for entry in $GAME_DIRS
        set -l launcher (__find_launcher "$entry")

        if test $status -ne 0
            continue
        end

        if not test -f "$launcher"
            continue
        end

        set -l base (basename -- "$entry")
        set -g GAME_PATHS $GAME_PATHS "$launcher"
        set -g GAME_NAMES $GAME_NAMES "$base"
    end

    complete -c game -e 2>/dev/null

    set -l total (count $GAME_NAMES)
    for i in (seq 1 $total)
        complete -c game -a "$i" -d "$GAME_NAMES[$i]" -f
    end
end

__build_game_index

#------------------------------------------------------------------------------------------------------------------------#
# Main function: game <number> launches the game by number from the list. Without arguments, displays the list of games. #
# With argument "refresh" updates the index. Checks the number, finds the launcher, launches considering the type:       #
# .exe via PortProton, native via env with GAME_NV_ENV. Additional arguments are passed further.                         #
# Launch in background with setsid to detach from the terminal.                                                          #
#------------------------------------------------------------------------------------------------------------------------#

function game --description 'game <number> — launch the game (PortProton AUR for .exe)'
    if test (count $argv) -eq 0
        printf "%3s  %s\n" "№" "NAME"
        printf "%3s  %s\n" "---" "---------------------------"
        for i in (seq 1 (count $GAME_NAMES))
            printf "%3s) %s\n" $i $GAME_NAMES[$i]
        end
        return 0
    end

    if test "$argv[1]" = "refresh"
        __build_game_index
        echo "Game index updated."
        return 0
    end

    set -l idx $argv[1]
    if not string match -r '^[0-9]+$' -- $idx >/dev/null
        echo "Error: first argument must be a number. Usage: game <number>"
        return 1
    end

    set -l total (count $GAME_PATHS)
    if test $idx -lt 1 -o $idx -gt $total
        echo "Error: no game with number $idx (total $total)."
        return 1
    end

    set -l target $GAME_PATHS[$idx]
    set -l extra_args
    if test (count $argv) -gt 1
        set extra_args $argv[2..-1]
    end

    if test -d "$target"
        set -l launcher (__find_launcher "$target")
        if test "$launcher" = "$target"
            echo "Executable file not found in folder: $target"
            return 1
        else
            set target "$launcher"
        end
    end

    if not test -f "$target"
        echo "Target file not found: $target"
        return 1
    end

    echo "Launching: $GAME_NAMES[$idx]"
    echo "File: $target"

    if string match -qi '*.exe' -- "$target"
        echo "-> via PortProton"
        setsid env $PORTPROTON_CMD "$target" $extra_args >/dev/null 2>&1 &
    else if test -x "$target"
        setsid env $GAME_NV_ENV "$target" $extra_args >/dev/null 2>&1 &
    else
        setsid env $GAME_NV_ENV sh "$target" $extra_args >/dev/null 2>&1 &
    end

    return 0
end
