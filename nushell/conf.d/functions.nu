# =============================================================================
# FUNCTIONS
# =============================================================================

def fnv [find?: string] {
    if ($find == null) {
        print "Usage: fnv <search_term>"
        return
    }

    if (which fd | is-empty) or (which fzf | is-empty) or (which nvim | is-empty) {
        print "Error: fnv requires fd, fzf, and nvim to be installed."
        return
    }

    let selected = (fd --hidden --exclude .git $find | fzf --preview 'bat --color=always --style=numbers {}' | str trim)
    if ($selected | is-not-empty) {
        nvim $selected
    }
}

def mkcd [dir: string] {
    mkdir $dir
    cd $dir
}

# gm - go back to the repo's default branch and pull. Reads origin/HEAD rather
# than assuming main, because some repos are still on master. `complete` keeps
# a missing origin/HEAD from aborting the whole command.
def gm [] {
    mut head = (git symbolic-ref --quiet --short refs/remotes/origin/HEAD | complete | get stdout | str trim)
    if ($head | is-empty) {
        # A fresh clone usually has origin/HEAD, but `git remote add` never sets it.
        git remote set-head origin --auto | complete | ignore
        $head = (git symbolic-ref --quiet --short refs/remotes/origin/HEAD | complete | get stdout | str trim)
    }
    if ($head | is-empty) {
        error make --unspanned { msg: "gm: no origin/HEAD - try: git remote set-head origin --auto" }
    }
    git checkout ($head | str replace -r '^origin/' '')
    git pull
}

def peek [pattern: string] {
  let files = (glob $pattern)
  let col = (open ($files.0) | columns | input list "select key")
  if ($col | is-empty) { return }
  $files | each {|f| {file: ($f | path basename), value: (open $f | get $col)}}
}

def drill [pattern: string] {
  let files = (glob $pattern)
  let sample = (open ($files.0))
  mut path_keys = []
  mut data = $sample
  loop {
    let type = ($data | describe)
    if ($type | str starts-with "record") or ($type | str starts-with "table") {
      let col = ($data | columns | input list "select key")
      if ($col | is-empty) { break }
      $path_keys = ($path_keys | append {kind: "key", val: $col})
      $data = ($data | get $col)
    } else if ($type | str starts-with "list") {
      let idx = (0..(($data | length) - 1) | each {|i| $"($i)"} | input list "select index")
      if ($idx | is-empty) { break }
      $path_keys = ($path_keys | append {kind: "index", val: $idx})
      $data = ($data | get ($idx | into int))
    } else {
      break
    }
  }
  let keys = $path_keys
  $files | each {|f|
    let val = ($keys | reduce -f (open $f) {|step, acc|
      if $step.kind == "index" {
        $acc | get ($step.val | into int)
      } else {
        $acc | get $step.val
      }
    })
    {file: ($f | path basename), value: $val}
  }
}
