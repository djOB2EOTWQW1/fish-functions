#!/usr/bin/env fish

function dlvideo -d "Download video using yt-dlp with random filename"
    # Settings
    # Format: "short_flag;long_flag;path;description"
    set -l save_paths \
        "m;meme;$HOME/Videos/Meme;Memes lol so funny ahahah"

    # Default directory if nothing is selected
    set -l default_dir "$HOME/Videos/Girls"

    set -l url ""
    set -l target_dir $default_dir
    set -l show_help false

    # --- Parse arguments ---
    for arg in $argv
        switch $arg
            case -h --help
                set show_help true
            case '*'
                # Check if this is one of our custom flags
                set -l match_found false

                for entry in $save_paths
                    set -l parts (string split ";" $entry)
                    set -l s_flag "-"$parts[1]
                    set -l l_flag "--"$parts[2]
                    set -l path $parts[3]

                    if test "$arg" = "$s_flag" || test "$arg" = "$l_flag"
                        set target_dir $path
                        set match_found true
                        break
                    end
                end

                # If not a flag, check if it's a URL
                if test "$match_found" = "false"
                    if string match -q -- "http*" "$arg"
                        set url $arg
                    else
                        echo "Hey bro! You entered an invalid argument"
                        echo "Type: dlvideo --help to see available commands"
                        return 1
                    end
                end
        end
    end

    # --- Help output ---
    if test "$show_help" = "true"
        echo "Hey bro! Here's how to use dlvideo"
        echo "Usage: dlvideo [flag] <url>"
        echo ""
        echo "Arguments"
        echo "  -h, --help    Show this message"

        # Automatically print all arguments from the list
        for entry in $save_paths
            set -l parts (string split ";" $entry)
            echo "  -$parts[1], --$parts[2]    $parts[4] (Путь: $parts[3])"
        end

        echo ""
        echo "Default save directory: $default_dir"
        return 0
    end

    # --- URL check ---
    if test -z "$url"
        echo "Hey bro! You forgot the URL!"
        echo "Type: dlvideo --help to see available commands"
        return 1
    end

    # --- Download ---
    mkdir -p "$target_dir"

    # Generate a random filename
    set -l base_filename (uuidgen | string replace -a '-' '')
    set -l filename "$base_filename.mp4"

    echo "Hold on a bit... Downloading for you into $target_dir"

    yt-dlp \
        --cookies-from-browser firefox \
        --remote-components ejs:github \
        --js-runtimes deno \
        -f "bv*[ext=mp4]+ba*[ext=m4a]/b[ext=mp4]/b" \
        --merge-output-format mp4 \
        "$url" \
        -o "$target_dir/$filename"

    echo "All done, bro! File saved: $target_dir/$filename"
end

# Add fish autocompletions (executed once when the script is loaded)
complete -c dlvideo -o h -l help -d 'Show help'

for entry in "m;meme;$HOME/Videos/Meme;Memes lol so funny ahahah"
    set -l parts (string split ";" $entry)
    complete -c dlvideo -o $parts[1] -l $parts[2] -d "$parts[4]"
end
