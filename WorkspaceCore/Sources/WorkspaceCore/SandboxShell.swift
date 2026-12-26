import Foundation

/// The shells of a **Mac Sandbox** differ from the other shells of the app, because their home folder has only caches and settings:
/// `cd` alone goes to the folder where the shell started, and the prompt says `sandbox` with the path from this folder,
/// like `sandbox kigo/src (master)>`. The code runs after `fishCommandReport` or its like, which sets `__grail_root`.
extension TerminalCommand {
    /// The variable that marks the shells of a **Mac Sandbox**.
    static let sandboxMark = "GRAIL_MAC_SANDBOX"

    /// The prompt of fish and most prompts of users call `prompt_login` and `prompt_pwd`, so the rest of the prompt stays.
    static let fishSandbox = "if set -q \(sandboxMark); functions -c cd __grail_cd; function cd; "
        + "if set -q argv[1]; __grail_cd $argv; else; __grail_cd $__grail_root; end; end; "
        + "function prompt_login; echo -n -s (set_color yellow) sandbox (set_color normal); end; "
        + "functions -c prompt_pwd __grail_prompt_pwd; function prompt_pwd; "
        + "if string match -q -- \"$__grail_root/*\" \"$PWD/\"; "
        + "string replace -- (path dirname -- $__grail_root | string trim -r -c /)/ '' $PWD; "
        + "else; __grail_prompt_pwd $argv; end; end; end"

    /// For zsh and bash. The word `function` stops an alias `cd` of the user from changing the name.
    /// Only the default prompt of macOS changes, so a prompt of the user stays.
    /// zsh sets its default prompt after `.zshenv`, so the change waits for the first prompt.
    static let shellSandbox = """
        if [ -n "$\(sandboxMark)" ]; then
        function cd { if [ $# -eq 0 ]; then builtin cd "$__grail_root"; else builtin cd "$@"; fi; }
        function __grail_path {
          case $PWD/ in
            "$__grail_root"/*) printf %s "${__grail_root##*/}${PWD#"$__grail_root"}";;
            "$HOME"/*) printf '~%s' "${PWD#"$HOME"}";;
            *) printf %s "$PWD";;
          esac
        }
        if [ -n "$ZSH_VERSION" ]; then
          function __grail_prompt {
            [[ $PS1 == '%n@%m %1~ %# ' ]] && PS1='%F{yellow}sandbox%f %1v %# '
            [[ $PS1 == '%F{yellow}sandbox%f %1v %# ' ]] && psvar[1]=$(__grail_path)
          }
          add-zsh-hook precmd __grail_prompt
        elif [ "$PS1" = '\\h:\\W \\u\\$ ' ]; then
          PS1='\\[\\e[33m\\]sandbox\\[\\e[0m\\] $(__grail_path) \\$ '
        fi
        fi
        """
}
