function cosmic-flatpak-applets-fix --description 'Audita e repara metadados de applets COSMIC exportados pelo Flatpak'
    # Instalações Flatpak do usuário; padrão: somente verificar.
    set -f mode check

    for arg in $argv
        switch $arg
            case '--check'
                set mode check
            case '--fix'
                set mode fix
            case '--help' '-h'
                echo 'Uso: cosmic-flatpak-applets-fix [--check | --fix]'
                echo '  --check  Somente verifica (padrão)'
                echo '  --fix    Faz backup e restaura chaves X-Cosmic*, X-Overflow* e X-HostWaylandDisplay ausentes'
                return 0
            case '*'
                set_color red
                printf 'Argumento desconhecido: %s\n' "$arg"
                set_color normal
                return 2
        end
    end

    if not type -q flatpak
        set_color red
        echo 'ERRO: flatpak não encontrado.'
        set_color normal
        return 2
    end

    set -f export_dir "$HOME/.local/share/flatpak/exports/share/applications"
    set -f detected 0
    set -f ok 0
    set -f pending 0
    set -f corrected 0
    set -f unexported 0
    set -f errors 0

    set_color --bold cyan
    echo 'COSMIC · Applets Flatpak'
    set_color normal
    printf 'Modo: %s | Escopo: usuário | Flatpak: %s\n\n' "$mode" (flatpak --version)

    # set -f mantém as variáveis no escopo da função, mesmo após if/for.
    for app in (flatpak list --user --app --columns=application 2>/dev/null)
        set -f deployment (flatpak info --user --show-location "$app" 2>/dev/null)
        if test -z "$deployment"
            continue
        end

        set -f original_dir "$deployment/files/share/applications"
        if not test -d "$original_dir"
            continue
        end

        for original in (find "$original_dir" -maxdepth 1 -type f -name '*.desktop' -print 2>/dev/null)
            # Somente propriedades da seção [Desktop Entry] do arquivo original.
            set -f properties (awk '
                /^\[Desktop Entry\]\r?$/ { section=1; next }
                section && /^\[/ { exit }
                section && /^(X-Cosmic[^=]*|X-Overflow[^=]*|X-HostWaylandDisplay)=/ {
                    sub(/\r$/, "")
                    print
                }
            ' "$original")

            if not contains -- 'X-CosmicApplet=true' $properties
                continue
            end

            set detected (math $detected + 1)
            set -f desktop_name (basename "$original")
            set -f exported "$export_dir/$desktop_name"
            set -f internal "$deployment/export/share/applications/$desktop_name"
            set -f friendly (awk '
                /^\[Desktop Entry\]\r?$/ { section=1; next }
                section && /^\[/ { exit }
                section && /^Name=/ { sub(/^Name=/, ""); sub(/\r$/, ""); print; exit }
            ' "$original")
            if test -z "$friendly"
                set friendly "$desktop_name"
            end

            set_color --bold cyan
            printf '%s' "$friendly"
            set_color normal
            printf '  '
            set_color brblack
            printf '(%s)\n' "$desktop_name"
            set_color normal

            # A variável exported foi definida FORA deste if: não desaparece.
            if not test -f "$exported"
                set unexported (math $unexported + 1)
                set_color yellow
                echo '  ! NÃO EXPORTADO (ou link inválido)'
                set_color normal
                printf '    Esperado: %s\n' "$exported"
                if test -L "$exported"
                    echo '    Diagnóstico: link simbólico quebrado'
                else if test -f "$internal"
                    echo '    Diagnóstico: existe na exportação interna, não na compartilhada'
                else
                    echo '    Diagnóstico: ausente também na exportação interna'
                end
                continue
            end

            # Busca chaves que já existem na seção [Desktop Entry] exportada.
            set -f existing_keys (awk '
                /^\[Desktop Entry\]\r?$/ { section=1; next }
                section && /^\[/ { exit }
                section && /^(X-Cosmic[^=]*|X-Overflow[^=]*|X-HostWaylandDisplay)=/ {
                    sub(/\r$/, "")
                    sub(/=.*/, "")
                    print
                }
            ' "$exported")

            set -f missing
            for entry in $properties
                set -f parts (string split -m1 '=' -- "$entry")
                set -f key "$parts[1]"
                if not contains -- "$key" $existing_keys
                    set -a missing "$entry"
                end
            end

            if test (count $missing) -eq 0
                set ok (math $ok + 1)
                set_color green
                echo '  ✓ OK'
                set_color normal
                continue
            end

            if test "$mode" = check
                set pending (math $pending + 1)
                set_color yellow
                printf '  ! PENDENTE (%d chave(s))\n' (count $missing)
                set_color normal
                for entry in $missing
                    set_color blue
                    printf '    + %s\n' "$entry"
                    set_color normal
                end
                continue
            end

            # Preserva links simbólicos do Flatpak editando apenas o alvo real.
            # No Fedora Atomic, /home -> /var/home. Comparar strings de caminhos
            # sem resolver ambos os lados cria falsos erros de segurança.
            set -f target "$exported"
            if test -L "$exported"
                set target (readlink -f -- "$exported" 2>/dev/null)
                set -f expected_target (readlink -f -- "$internal" 2>/dev/null)

                # Exige igualdade EXATA dos caminhos canônicos, não apenas um
                # prefixo parecido, para evitar alterar arquivos indevidos.
                if test -z "$target"; or test -z "$expected_target"; or not test -f "$target"; or not test "$target" = "$expected_target"
                    set errors (math $errors + 1)
                    set pending (math $pending + 1)
                    set_color red
                    echo '  ✗ ERRO: o link exportado não aponta para o .desktop desta instalação'
                    set_color normal
                    printf '    Alvo resolvido: %s\n' "$target"
                    printf '    Alvo esperado:  %s\n' "$expected_target"
                    continue
                end
            end

            set -f temporary (mktemp "$target.cosmic-tmp.XXXXXX" 2>/dev/null)
            if test -z "$temporary"
                set errors (math $errors + 1)
                set pending (math $pending + 1)
                set_color red
                echo '  ✗ ERRO: não foi possível criar arquivo temporário'
                set_color normal
                continue
            end

            # cp -p preserva o modo; awk insere chaves apenas em [Desktop Entry].
            if not cp -p -- "$target" "$temporary"
                rm -f -- "$temporary"
                set errors (math $errors + 1)
                set pending (math $pending + 1)
                set_color red
                echo '  ✗ ERRO: não foi possível preparar arquivo temporário'
                set_color normal
                continue
            end

            printf '%s\n' $missing | awk '
                NR == FNR { keys[++n] = $0; next }
                {
                    print
                    if ($0 == "[Desktop Entry]" && !inserted) {
                        for (i=1; i<=n; i++) print keys[i]
                        inserted=1
                    }
                }
                END { if (!inserted) exit 4 }
            ' - "$target" > "$temporary"
            if test $status -ne 0
                rm -f -- "$temporary"
                set errors (math $errors + 1)
                set pending (math $pending + 1)
                set_color red
                echo '  ✗ ERRO: seção [Desktop Entry] não encontrada'
                set_color normal
                continue
            end

            set -f backup "$exported.bak-cosmic"
            if test -e "$backup"
                set backup "$exported.bak-cosmic."(date +%Y%m%d-%H%M%S)
            end

            if not cp -p -- "$target" "$backup"
                rm -f -- "$temporary"
                set errors (math $errors + 1)
                set pending (math $pending + 1)
                set_color red
                echo '  ✗ ERRO: não foi possível criar backup'
                set_color normal
                continue
            end

            if mv -f -- "$temporary" "$target"
                set corrected (math $corrected + 1)
                set_color green
                printf '  ✓ CORRIGIDO (%d chave(s))\n' (count $missing)
                set_color normal
                for entry in $missing
                    set_color blue
                    printf '    + %s\n' "$entry"
                    set_color normal
                end
            else
                rm -f -- "$temporary"
                set errors (math $errors + 1)
                set pending (math $pending + 1)
                set_color red
                echo '  ✗ ERRO: não foi possível salvar a correção'
                set_color normal
            end
        end
    end

    echo
    set_color --bold cyan
    echo 'Resumo'
    set_color normal
    printf '  %d detectados | %d OK | %d pendentes | %d corrigidos | %d não exportados | %d erros\n' \
        $detected $ok $pending $corrected $unexported $errors

    if test "$mode" = check
        if test $pending -gt 0
            echo 'Para corrigir: cosmic-flatpak-applets-fix --fix'
        end
    end
    if test $unexported -gt 0
        echo 'Os itens não exportados precisam de diagnóstico separado; nenhuma exportação foi criada.'
    end

    if test $errors -gt 0
        return 1
    end
    return 0
end
