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
