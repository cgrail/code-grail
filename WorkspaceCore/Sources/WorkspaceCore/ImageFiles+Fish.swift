import Foundation

/// The functions of fish, the shell of the terminal. They are in `/etc/fish/functions`,
/// so they replace the functions that come with fish.
extension ImageFiles {
    /// The prompt of fish: the name of the current folder, then `>`. For example `project1-main> `.
    static let fishPrompt = #"""
    function fish_prompt
        set_color $fish_color_cwd
        echo -n (path basename $PWD)
        set_color normal
        echo -n "> "
    end
    """#

    /// `ls` with one entry per line, sizes like `4.0K`, and `/` after folders.
    static let fishLs = #"""
    function ls --wraps ls --description "List one entry per line"
        command ls --color=auto -1hF $argv
    end
    """#
}
