function update-completions --description "Regenerate tool completions after updates"
    set -l completion_dir $__fish_config_dir/completions
    set -l tools ai-memory atuin aube bob bun deno gh hex just koji lfk ocr opencode rustup sesh starship tv usage zn
    set -l updated 0

    mkdir -p $completion_dir

    for tool in $tools
        if type -q $tool
            echo -n "Updating $tool completions... "
            switch $tool
                case ai-memory
                    ai-memory completions fish | sed 's/\${/\\\${/g' > ~/.config/fish/completions/ai-memory.fish
                case atuin
                    atuin gen-completions --shell fish > $completion_dir/atuin.fish
                case aube
                    aube completion fish > $completion_dir/aube.fish
                case bob
                    bob complete fish > $completion_dir/bob.fish
                case bun
                    bun completions > $completion_dir/bun.fish
                case deno
                    deno completions fish > $completion_dir/deno.fish
                case gh
                    gh completion --shell fish > $completion_dir/gh.fish
                case hex
                    hex completions fish > $completion_dir/hex.fish
                case just
                    just --completions fish > $completion_dir/just.fish
                case koji
                    koji completions fish > $completion_dir/koji.fish
                case lfk
                    lfk completion fish > $completion_dir/lfk.fish
                case ocr
                    ocr completion fish > $completion_dir/ocr.fish
                case opencode
                    opencode --completions fish > $completion_dir/opencode.fish
                case rustup
                    rustup completions fish rustup > $completion_dir/rustup.fish
                case sesh
                    sesh completion fish > $completion_dir/sesh.fish
                case starship
                    starship completions fish > $completion_dir/starship.fish
                case tv
                    tv completions fish > $completion_dir/tv.fish
                case usage
                    usage --completions fish > $completion_dir/usage.fish
                case zn
                    zn completion fish > $completion_dir/zn.fish
            end
            set updated (math $updated + 1)
            echo "done"
        end
    end

    echo "Updated $updated completion files"
end
