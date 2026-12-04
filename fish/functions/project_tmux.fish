function project_tmux --description "Switch tmux sessions or open zoxide/project directories in tmux"
    set -l cmd_tmux "tmux list-sessions -F 'tmux	#{session_name}' 2>/dev/null || true"
    set -l cmd_zoxide "zoxide query -l 2>/dev/null | awk '{print \"dir\t\" \$0}'"
    set -l cmd_projects "fd --type d --min-depth 1 --max-depth 4 --exclude .git --exclude .venv --exclude node_modules . \"\$HOME/projects\" 2>/dev/null | awk '{print \"dir\t\" \$0}'"

    set -l hi (printf '\033[1;7m')
    set -l dim (printf '\033[2m')
    set -l rst (printf '\033[0m')
    set -l hint "$dim(Tab / ^t ^z ^p)$rst"
    set -l hint_tmux "$dim(Tab / ^t ^z ^p | ^x kill)$rst"

    set -l hdr_tmux "$hi tmux $rst  $dim zoxide $rst  $dim projects $rst  $hint_tmux"
    set -l hdr_zoxide "$dim tmux $rst  $hi zoxide $rst  $dim projects $rst  $hint"
    set -l hdr_projects "$dim tmux $rst  $dim zoxide $rst  $hi projects $rst  $hint"

    set -l init_prompt "projects> "
    set -l init_header "$hdr_projects"
    set -l init_cmd "$cmd_projects"
    if tmux list-sessions >/dev/null 2>&1
        set init_prompt "tmux> "
        set init_header "$hdr_tmux"
        set init_cmd "$cmd_tmux"
    end

    set -l fzf_height "40%"
    if test -n "$TMUX"
        set fzf_height "100%"
    end

    set -l bind_tmux "ctrl-t:change-prompt(tmux> )+change-header[$hdr_tmux]+reload($cmd_tmux)"
    set -l bind_zoxide "ctrl-z:change-prompt(zoxide> )+change-header[$hdr_zoxide]+reload($cmd_zoxide)"
    set -l bind_projects "ctrl-p:change-prompt(projects> )+change-header[$hdr_projects]+reload($cmd_projects)"
    set -l bind_next 'tab:transform[case "$FZF_PROMPT" in "tmux> ") echo "trigger(ctrl-z)";; "zoxide> ") echo "trigger(ctrl-p)";; *) echo "trigger(ctrl-t)";; esac]'
    set -l bind_prev 'btab:transform[case "$FZF_PROMPT" in "tmux> ") echo "trigger(ctrl-p)";; "zoxide> ") echo "trigger(ctrl-t)";; *) echo "trigger(ctrl-z)";; esac]'
    set -l bind_kill 'ctrl-x:transform[if test {1} = "tmux"; then tmux kill-session -t "="{2} 2>/dev/null; echo "trigger(ctrl-t)"; fi]'

    set -l selection (env SHELL=/bin/sh sh -c "$init_cmd" | env SHELL=/bin/sh fzf \
        --ansi \
        --delimiter='\t' \
        --with-nth=2.. \
        --height="$fzf_height" \
        --reverse \
        --prompt="$init_prompt" \
        --header="$init_header" \
        --bind="$bind_tmux" \
        --bind="$bind_zoxide" \
        --bind="$bind_projects" \
        --bind="$bind_next" \
        --bind="$bind_prev" \
        --bind="$bind_kill")

    if test -z "$selection"
        return
    end

    set -l parts (string split -m 1 \t -- "$selection")
    set -l kind $parts[1]
    set -l value $parts[2]

    set -l session_name
    if test "$kind" = "tmux"
        set session_name "$value"
    else
        set -l target_dir "$value"
        set session_name (basename "$target_dir" | string replace -a '.' '_' | string replace -a ':' '_')

        if not tmux has-session -t "=$session_name" 2>/dev/null
            set -l venv_cmd "test -f .venv/bin/activate.fish && source .venv/bin/activate.fish"

            tmux new-session -d -s "$session_name" -n "nvim" -c "$target_dir" "fish -i -c '$venv_cmd; nvim; exec fish'"
            tmux set-option -t "=$session_name" @is_project 1

            tmux new-window -t "=$session_name:2" -n "shell" -c "$target_dir" "fish -i -c '$venv_cmd; exec fish'"

            tmux select-window -t "=$session_name:1"
        end
    end

    if test -n "$TMUX"
        tmux switch-client -t "=$session_name"
    else
        tmux attach-session -t "=$session_name"
    end
end
