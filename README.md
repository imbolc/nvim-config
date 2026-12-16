# Nvim config

## Install via SSH

```sh
git clone git@github.com:imbolc/nvim.git ~/proj/nvim-config
ln -s ~/proj/nvim-config ~/.config/nvim
```

## Markdown preview

Press `<leader>x` in a Markdown buffer to save and open `/tmp/vim.md.html`.
The HTML embeds the GitHub stylesheet and Mermaid from `assets/markdown/`,
so preview styling and diagrams work offline.

## Issues

Work with [git-native-issue](https://github.com/remenoscodes/git-native-issue)
issues of the current repository:

- `<leader>i` lists open issues, `:e issue://closed` lists closed ones
- Enter or `gf` on an issue opens it, `<C-^>` returns to the list
- To add an issue, write it at the end of the list and run `:w`. The first line
  is the title, the rest is the description
- To add a comment, write it at the end of an issue and run `:w`. Descriptions
  and comments can't be edited later
- `<leader>c` closes an issue, pressing it again reopens it
- `:!git issue edit %:t -p high` changes the priority of the shown issue, and
  `:e` refreshes it. See `git issue edit -h` for labels and other fields

## Update plugins

```vim
:lua vim.pack.update()
:write
```

## Delete plugins that isn't in the config

```sh
  vim --appimage-extract-and-run --headless \
      -c 'lua vim.pack.del(vim.iter(vim.pack.get()):filter(function(p) return not p.active end):map(function(p) return p.spec.name end):totable())' \
      -c 'qa'
```

## Ignored, but searchable `.var` folder

```sh
mkdir -p ./var
printf '%s\n' '*' >./var/.gitignore
printf '%s\n' '!*' >./var/.ignore
```
