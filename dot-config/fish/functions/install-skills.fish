function __install_skills_message --argument-names color icon message skill
    set -l colored_icon (CLICOLOR_FORCE=1 gum style --foreground="$color" "$icon")
    CLICOLOR_FORCE=1 gum style --no-strip-ansi --margin="0 1 0 2" "$colored_icon $message $skill."
end

function __backup_agent_skill --argument-names destination backup name
    if not test -e "$destination"; and not test -L "$destination"
        return 0
    end

    mv "$destination" "$backup"
    or begin
        __install_skills_message "#e78284" "󰅖" "Failed to back up existing skill" "$name"
        return 1
    end
end

function __restore_agent_skill --argument-names destination backup name
    if test -e "$destination" -o -L "$destination"
        rm -rf "$destination"
        or begin
            __install_skills_message "#e78284" "󰅖" "Failed to clear incomplete install for" "$name"
            return 1
        end
    end

    if test -e "$backup" -o -L "$backup"
        mv "$backup" "$destination"
        or begin
            __install_skills_message "#e78284" "󰅖" "Failed to restore existing skill" "$name"
            return 1
        end
    end
    return 0
end

function __remove_agent_skill_backup --argument-names backup name
    if test -e "$backup" -o -L "$backup"
        rm -rf "$backup"
        or begin
            __install_skills_message "#e78284" "󰅖" "Installed but failed to remove backup for" "$name"
            return 1
        end
    end
    return 0
end

function __prepare_agent_skill_move --argument-names source name
    if not test -d "$source"
        __install_skills_message "#e78284" "󰅖" "Installed skill not found" "$name"
        return 1
    end

    mkdir -p "$HOME/.agents/skills"
    or begin
        __install_skills_message "#e78284" "󰅖" "Failed to create destination for" "$name"
        return 1
    end
end

function __move_agent_skill --argument-names skill name
    set -l source "$HOME/.config/opencode/skills/$skill"
    set -l destination "$HOME/.agents/skills/$skill"
    set -l backup "$destination.backup.$fish_pid"

    __prepare_agent_skill_move "$source" "$name"
    or return 1

    if test -e "$backup" -o -L "$backup"
        __install_skills_message "#e78284" "󰅖" "Backup already exists for" "$name"
        return 1
    end

    __backup_agent_skill "$destination" "$backup" "$name"
    or return 1
    if not mv "$source" "$destination"
        __restore_agent_skill "$destination" "$backup" "$name"
        or return 1
        __install_skills_message "#e78284" "󰅖" "Failed to move" "$name"
        return 1
    end

    __remove_agent_skill_backup "$backup" "$name"
end

function __run_skill_installer --argument-names installer skill name
    set -l install_command
    if test "$installer" = skills
        set install_command skills add "$skill" -g -a opencode -y
    else
        set install_command agent-skills install -s "$skill" -a opencode -g
    end

    gum spin --spinner="minidot" --spinner.margin="0 0 0 2" --spinner.foreground="#ca9ee6" --title "Installing $name" -- $install_command
end

function __install_one_skill --argument-names installer skill
    set -l name (CLICOLOR_FORCE=1 gum style --bold --faint --italic "$skill")
    __run_skill_installer "$installer" "$skill" "$name"
    or begin
        __install_skills_message "#e78284" "󰅖" "Failed to install" "$name"
        return 1
    end

    if test "$installer" = agent-skills
        __move_agent_skill "$skill" "$name"
        or return 1
    end

    __install_skills_message "#a6d189" "󰸞" "Successfully installed" "$name"
end

function __install_skill_group --argument-names installer
    set -l failed_skills
    set -l skills $argv[2..-1]
    if test "$installer" = skills
        gum style --margin="0 1 1 2" --foreground="#babbf1" --bold "Install global skills"
    else
        gum style --margin="1 1 1 2" --foreground="#babbf1" --bold "Install Tech Leads Club's skills"
    end

    for skill in $skills
        __install_one_skill "$installer" "$skill"
        or set -a failed_skills "$skill"
    end

    if set -q failed_skills[1]
        set -l failed_names (string join ", " $failed_skills)
        gum style --margin="1 1 1 2" --foreground="#e78284" --bold "Install finished with failures: $failed_names"
        return 1
    end
    return 0
end

function install-skills --description "Install OpenCode skills globally"
    if not type -q gum
        printf 'Required command not found: gum\n' >&2
        return 1
    end

    if not type -q skills
        gum style --margin="0 1 0 2" --foreground="#e78284" "󰅖 Required command not found: skills"
        return 1
    end

    if not type -q agent-skills
        gum style --margin="0 1 0 2" --foreground="#e78284" "󰅖 Required command not found: agent-skills"
        return 1
    end

    set -l skill_list \
        alibaba/open-code-review \
        blader/humanizer \
        GoogleChrome/modern-web-guidance \
        JuliusBrussee/caveman \
        mattpocock/skills \
        modem-dev/hunk \
        pbakaus/impeccable

    set -l agent_skill_list \
        accessibility \
        best-practices \
        chrome-devtools \
        core-web-vitals \
        excalidraw-studio \
        frontend-blueprint \
        mermaid-studio \
        modular-decomposition \
        modular-design-principles \
        perf-web-optimization \
        react-composition-patterns \
        security-best-practices \
        skill-architect \
        skill-validator \
        subagent-creator \
        the-judge \
        tlc-discover \
        tlc-implement \
        tlc-plan \
        tlc-spec-driven \
        tlc-spec-lean \
        tlc-tickets

    set -l has_failures 0
    gum style --margin="1 1 1 2" --foreground="#8caaee" --bold "󱧘  Manage Skills"

    __install_skill_group skills $skill_list
    or set has_failures 1
    __install_skill_group agent-skills $agent_skill_list
    or set has_failures 1

    test "$has_failures" -eq 0

end
