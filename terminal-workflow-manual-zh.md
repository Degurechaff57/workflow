# 全键盘研发环境：逐步手动配置手册

Ubuntu 24.04 x86_64 为主；macOS 迁移见末章；Windows 原生轻量使用，不引入 WSL。对应此前 D1–D9 决策。以下代码为手工编辑示例，不是需要整体执行的安装脚本。每章通过验证后再继续。配置尚未在你的实际机器运行；外部版本和硬件差异可能需要调整。无需进行专项性能 Benchmark。

## 0. 先明确配置路径和备份（M0）

终端执行（下列 Shell 命令除特别说明外可在 Bash/Zsh 中执行）：

```bash
uname -sm
cat /etc/os-release
printf 'shell=%s desktop=%s session=%s\n' "$SHELL" "$XDG_CURRENT_DESKTOP" "$XDG_SESSION_TYPE"
command -v alacritty zellij zsh nvim git
nvim --version | head -n 3
nvidia-smi
```

这些命令不会修改环境。查看已有安装，GPU 工具缺失也可继续。不在已有 Zellij 会话内部重新套一层 Zellij。

默认配置位置（如果设置了 XDG_CONFIG_HOME 等环境变量，按实际路径替换）：

- `~/.config/alacritty/alacritty.toml`：终端。
- `~/.config/zellij/config.kdl` 与 `layouts/`：终端复用与状态栏。
- `~/.zshrc`：交互 Shell。
- `~/.config/nvim-dev/`：新 Neovim 配置，先与旧 LazyVim 并存。
- `~/.local/share/nvim-dev/`、`~/.local/state/nvim-dev/`、`~/.cache/nvim-dev/`：由新 Neovim 独立维护的数据、状态、缓存。

备份配置，不删除任何东西。下面明确使用 Bash 以免当前 Shell 的语法差异：

```bash
bash <<'BASH'
set -eu
b="$HOME/dotfiles-backup-$(date +%Y%m%d-%H%M%S)"
mkdir -m 700 "$b"
for p in .zshrc .zprofile .zshenv .config/alacritty .config/zellij .config/nvim; do
  if [ -e "$HOME/$p" ] || [ -L "$HOME/$p" ]; then
    mkdir -p "$b/$(dirname "$p")"
    cp -aL "$HOME/$p" "$b/$p"
  fi
done
printf 'Backup: %s\n' "$b"
BASH
```

`cp -aL` 保存实际配置内容；若原来用 Git 仓库或符号链接管理 dotfiles，还要记录原链接目标（`ls -ld`、`readlink`），不要覆盖仓库中的未提交改动。如果备份目录有敏感环境变量，不上传。记录实际备份路径。旧 LazyVim 及其插件缓存保持原样。打开新的终端窗口测试，保留一个原终端作为救援入口。

## 1. 安装基础工具（M1）

### 1.1 Ubuntu 系统工具

```bash
sudo apt update
sudo apt install git curl ca-certificates unzip tar build-essential \
  zsh alacritty cmake ninja-build gdb fzf ripgrep fd-find \
  python3 python3-venv python3-pip pkg-config xclip wl-clipboard
mkdir -p ~/.local/bin ~/.local/opt
```

`fd-find` 在 Ubuntu 中命令名是 `fdfind`，如果没有已有 `fd`，建立用户级链接：

```bash
command -v fd || ln -s "$(command -v fdfind)" ~/.local/bin/fd
export PATH="$HOME/.local/bin:$PATH"
```

安装前先看 `apt policy alacritty fzf gdb`。Alacritty 至少需支持 TOML（0.13+）；Ubuntu 的 0.13 与最新版配置字段可能不同。若当前 fzf 不满足 fzf-lua 的最低版本，从 https://github.com/junegunn/fzf/releases 下载当前稳定 Linux amd64 压缩包，解压后 `install -m 755 fzf ~/.local/bin/fzf`，不要覆盖系统文件。已经有合适版本的工具就跳过。

Mason 的部分语言服务依赖 Node.js/npm（例如 Pyright、bash-language-server）。检查 `node --version; npm --version`；缺少时从 https://nodejs.org/en/download 安装当前 LTS，按其平台指引安装。Ubuntu 自带 Node 可能偏旧。不要用 sudo npm 安装项目依赖；Mason 自己安装服务。Python 使用自己的虚拟环境。

### 1.2 Neovim（0.12 稳定系列）

Ubuntu 24.04 默认仓库的 Neovim 不适合作为新版插件基线。若已有 ≥0.12 且兼容插件则跳过。否则打开 https://github.com/neovim/neovim/releases ，选稳定版本（不选 nightly），下载 `nvim-linux-x86_64.tar.gz`，核对发布页摘要/校验信息。以下以下载到 `~/Downloads` 为例：

```bash
# 如果目录已存在，先改名备份；不要把不同版本解压到同一目录。
tar -xzf ~/Downloads/nvim-linux-x86_64.tar.gz -C ~/.local/opt
~/.local/opt/nvim-linux-x86_64/bin/nvim --version | head -n 3
# 确认 ~/.local/bin/nvim 不存在，或已保存它的旧目标后执行：
ln -s ~/.local/opt/nvim-linux-x86_64/bin/nvim ~/.local/bin/nvim
hash -r
command -v nvim
```

这会改变 PATH 优先级但不删除原来的 nvim 二进制。新版 Neovim 可能与旧 LazyVim 的个别插件不兼容；旧 nvim 可通过其原绝对路径启动。保留旧版本并记录。

### 1.3 Zellij

选 https://github.com/zellij-org/zellij/releases 上稳定版本 ≥0.45（最后命令输出复制需要该功能）。下载 `zellij-x86_64-unknown-linux-musl.tar.gz` 或对应 GNU Linux 构建，验证官方校验信息（如提供）：

```bash
mkdir -p ~/Downloads/zellij-unpack
tar -xzf ~/Downloads/zellij-x86_64-unknown-linux-musl.tar.gz -C ~/Downloads/zellij-unpack
install -m 755 ~/Downloads/zellij-unpack/zellij ~/.local/bin/zellij
zellij --version
```

如果 `~/.local/bin/zellij` 已存在，先保留旧文件或跳过。不要用 apt 安装一个不支持所需动作的旧版 Zellij。

### 1.4 Alacritty 轻量配置

打开或创建 `~/.config/alacritty/alacritty.toml`（如有旧配置，先备份，逐段合并，避免重复 TOML section）。

```toml
[window]
padding = { x = 4, y = 4 }
dynamic_padding = true

[font]
size = 12.0

[scrolling]
history = 10000

# 只允许终端应用通过 OSC 52 写系统剪贴板，不默认允许读取
[terminal]
osc52 = "OnlyCopy"

[[keyboard.bindings]]
key = "C"
mods = "Control|Shift"
action = "Copy"

[[keyboard.bindings]]
key = "V"
mods = "Control|Shift"
action = "Paste"
```

不要手动设置全局 TERM；Alacritty 自己决定。远程机器若缺少 alacritty terminfo，按其官方安装说明补充。字体先用系统默认等宽字体，避免引入主题包；稍后按需改 `[font.normal] family`。对于不支持 `osc52` 或 `[terminal]` 的旧版本，查 `man alacritty` 或对应版本配置文档；升级或去掉不支持的字段，改用本地 clipboard provider。不要让 Ctrl+C 变成复制，它应保持 SIGINT。

验证：从旧终端执行 `alacritty -v`，检查是否有配置错误；新窗口里 `echo hello`，使用选区及 Ctrl+Shift+C/V 测试。全键盘选区可使用 Alacritty Vi mode（默认 Ctrl+Shift+Space，随后 `v`、移动、`y`，按版本确认 `man alacritty`）。在 Zellij 内优先用其滚动历史功能，因为 Alacritty 看到的是复用器渲染后的屏幕。

### 1.5 Zsh

`command -v zsh; grep zsh /etc/shells`。先 `zsh` 临时试用；确认后 `chsh -s "$(command -v zsh)"`，注销再登录。不要在其他人的账户执行。已有 `.zshrc` 可先移到备份后创建新的精简版本；检查旧文件里是否有 uv/Conda 初始化、CUDA PATH 等必要配置，按需移植，不要整块复制框架。

`~/.zshrc`：

```zsh
export PATH="$HOME/.local/bin:$PATH"
export EDITOR=nvim
export VISUAL=nvim

HISTFILE="$HOME/.zsh_history"
HISTSIZE=10000
SAVEHIST=10000
setopt HIST_IGNORE_DUPS HIST_IGNORE_SPACE SHARE_HISTORY

# 最小原生补全：Tab
 autoload -Uz compinit
 compinit

# 主键区的 Emacs 风格 ZLE
bindkey -e
bindkey '^A' beginning-of-line
bindkey '^E' end-of-line
bindkey '^[b' backward-word
bindkey '^[f' forward-word
bindkey '^W' backward-kill-word
bindkey '^[d' kill-word

PROMPT='%F{cyan}%n@%m%f %F{blue}%~%f %# '

# 新旧 Neovim 并存；测试期间明确用 nv
alias nv='NVIM_APPNAME=nvim-dev nvim'

# Ubuntu fd 命令的兼容处理已在 ~/.local/bin 完成。
```

Zsh 的“词”由 `WORDCHARS` 决定。先试默认，若希望路径中的 `/`、`-` 也作为词边界，可以单独调整 `WORDCHARS`，不要一开始就改。`HIST_IGNORE_SPACE` 不是安全隔离措施，仍不要在命令行输入明文密钥。

执行 `zsh -n ~/.zshrc`，然后 `exec zsh` 或打开新窗口。输入但不执行 `echo one two three`，逐项测试 Ctrl+A/E、Alt+B/F、Ctrl+W、Alt+D；Ctrl+C 清除测试命令。用 `bindkey '^W'` 等查看绑定。Linux 桌面可能把 Alt+F/Alt+F 系列组合用作窗口操作，若 Alt 键不传入终端，先查桌面快捷键和终端设置。

### 1.6 Zellij：明确处理默认绑定冲突

这里采用完整自定义小型 keymap（`clear-defaults=true`），而不是只在默认配置上叠加。理由：默认模式可能拦截 Ctrl+A/E/W/R、Alt+F/D 等，我们需要把这些交还给 Zsh/Neovim。保留标签页、滚动、缩放、锁定和 detach 的最小入口。新增辅助键位是本手册的建议，可自行改；之前确认的 Alt+N/W/H/J/K/L/M 不变。

```bash
mkdir -p ~/.config/zellij/layouts
# 如果需要查看默认参考，而不是覆盖你的配置：
zellij setup --dump-config > ~/Downloads/zellij-default-reference.kdl
```

编辑 `~/.config/zellij/config.kdl`：

```kdl
keybinds clear-defaults=true {
    normal {
        bind "Alt n" { NewPane; }
        bind "Alt w" { CloseFocus; }
        bind "Alt h" { MoveFocus "Left"; }
        bind "Alt l" { MoveFocus "Right"; }
        bind "Alt j" { MoveFocus "Down"; }
        bind "Alt k" { MoveFocus "Up"; }
        bind "Alt m" { ToggleFocusFullscreen; }
        bind "Alt c" { CopyLastCommandOutput; }
        bind "Alt t" { SwitchToMode "Tab"; }
        bind "Alt s" { SwitchToMode "Scroll"; }
        bind "Alt r" { SwitchToMode "Resize"; }
        bind "Alt g" { SwitchToMode "Locked"; }
        bind "Alt z" { Detach; }
    }
    locked {
        bind "Alt g" { SwitchToMode "Normal"; }
    }
    tab {
        bind "n" { NewTab; SwitchToMode "Normal"; }
        bind "h" { GoToPreviousTab; }
        bind "l" { GoToNextTab; }
        bind "x" { CloseTab; SwitchToMode "Normal"; }
        bind "Esc" "Enter" "Alt t" { SwitchToMode "Normal"; }
    }
    scroll {
        bind "k" { ScrollUp; }
        bind "j" { ScrollDown; }
        bind "u" { HalfPageScrollUp; }
        bind "d" { HalfPageScrollDown; }
        bind "e" { EditScrollback; SwitchToMode "Normal"; }
        bind "c" { CopyLastCommandOutput; }
        bind "Esc" "Enter" "Alt s" { SwitchToMode "Normal"; }
    }
    resize {
        bind "h" { Resize "Left"; }
        bind "l" { Resize "Right"; }
        bind "j" { Resize "Down"; }
        bind "k" { Resize "Up"; }
        bind "Esc" "Enter" "Alt r" { SwitchToMode "Normal"; }
    }
}

pane_frames true
mouse_mode true
scroll_buffer_size 10000
scrollback_editor "nvim"
copy_on_select false
```

此处只保留常用键；清除默认后不会再有默认 Ctrl+p 等模式入口。Zellij 新旧版本 KDL 动作名称以 `zellij --version` 对应文档为准。若启动报告 `CopyLastCommandOutput` 不支持，升级，或先删掉该行并使用 `Alt+s` → `e` 回退。若 `scrollback_editor` 要求绝对路径，用 `command -v nvim` 的结果替换。使用旧 LazyVim 的期间可先设置为 `nvim-dev` 包装命令的绝对路径（见第2章）；不影响其他 Shell。

另建 `~/.config/zellij/layouts/dev.kdl`：

```kdl
layout {
    default_tab_template {
        children
        pane size=1 borderless=true {
            plugin location="zellij:compact-bar"
        }
    }
    tab name="dev" {
        pane split_direction="vertical" {
            pane size="70%" name="editor" focus=true
            pane name="run"
        }
    }
}
```

两个 pane 都是 Shell，左侧运行 `nv .`，右侧运行构建/测试。后面可通过 Alt+N 加 Agent。需要指定方向的分屏，命令 `zellij action new-pane --direction down` 或 `right`（实际以 `--help` 为准）。默认不把 Zellij 写成登录 Shell 或自动启动，避免 SSH、嵌套、恢复时混乱。

验证：在 Alacritty 里运行 `zellij setup --check`，再 `zellij --layout dev --session dev-test`。试 Alt+N/W/H/J/K/L/M，确认 Alt+B/F/D 与 Ctrl+A/E/W 在 Shell 中仍然生效；`Alt+z` detach；`zellij list-sessions`；`zellij attach dev-test`。退出时在各个 Shell `exit`（会结束该 pane），不随意杀掉正在运行的实验。若 KDL 失败，用旧终端修改或 `zellij options --clean` 启动临时干净环境（不要覆盖旧配置）。

### 1.7 一键复制上一次命令输出（OSC 133）

把以下追加至 `.zshrc`。这是一份最小 prompt/command 标记实现，适合本手册的单行 Zsh prompt；不要与其他 OSC133 插件重复安装：

```zsh
if [[ -o interactive && -n "$ZELLIJ" ]]; then
  autoload -Uz add-zsh-hook
  typeset -gi _dev_cmd_running=0
  _dev_preexec() {
    printf '\e]133;C\e\\'
    _dev_cmd_running=1
  }
  _dev_precmd() {
    local rc=$?
    if (( _dev_cmd_running )); then
      printf '\e]133;D;%s\e\\' "$rc"
      _dev_cmd_running=0
    fi
  }
  add-zsh-hook preexec _dev_preexec
  add-zsh-hook precmd _dev_precmd
  PROMPT=$'%{\e]133;A\e\\%}'"$PROMPT"$'%{\e]133;B\e\\%}'
fi
```

新开 Zellij pane（避免重复 source 给 PROMPT 加重复标记）；运行 `printf 'alpha\nbeta\n'`，然后 Alt+C，去另一个 pane Ctrl+Shift+V 检查。不要直接回车执行未知的剪贴板命令。也可用 `wl-paste`（Wayland）或 `xclip -o -selection clipboard`（X11）验证。默认走 OSC 52；如果本地不通，Zellij config 里按实际桌面选择 `copy_command "wl-copy"` 或 `copy_command "xclip -selection clipboard"`，二选一，远程服务器不要硬编码本地 provider。

任意历史文本：Alt+S → e 打开 scrollback 编辑器，V/v 选中 → `"+y` 或之后设置的 Space+y，`:q!` 返回。不把整段 scrollback 当作最后命令输出。Ctrl+Shift+V 仍由 Alacritty 管理。Zellij 自定义快捷键没有全局系统级作用。

## 2. Neovim 原生基础配置（D1、D2 / M2）

### 2.1 建立与 LazyVim 独立的配置

`NVIM_APPNAME` 会隔离 config、data、state 和 cache，不需要删除 LazyVim。

```bash
mkdir -p ~/.config/nvim-dev/lua/{core,plugins}
```

文件结构最终为：

```text
~/.config/nvim-dev/
├── init.lua
├── lazy-lock.json             # lazy.nvim 自动生成
└── lua/
    ├── core/
    │   ├── options.lua
    │   ├── keymaps.lua
    │   └── lazy.lua
    └── plugins/
        ├── undotree.lua
        ├── lsp.lua
        ├── treesitter.lua
        ├── format.lua
        ├── files.lua
        ├── dap.lua
        └── git.lua
```

创建 `~/.config/nvim-dev/init.lua`：

```lua
vim.g.mapleader = " "
vim.g.maplocalleader = " "
require("core.options")
require("core.keymaps")
require("core.lazy")
```

创建 `lua/core/options.lua`（以下 Neovim 路径均相对 `~/.config/nvim-dev`）：

```lua
local o = vim.opt
o.number = true
o.relativenumber = true
o.signcolumn = "yes"
o.termguicolors = true
o.ignorecase = true
o.smartcase = true
o.splitright = true
o.splitbelow = true
o.expandtab = true
o.shiftwidth = 4
o.tabstop = 4
o.softtabstop = 4
o.updatetime = 300
o.timeoutlen = 400
o.scrolloff = 4
o.undofile = true
o.clipboard = ""  -- 与系统剪贴板保持隔离
local undo = vim.fn.stdpath("state") .. "/undo"
vim.fn.mkdir(undo, "p", 448) -- 0700
-- 用 // 将完整文件路径编码到撤销文件名，避免同名冲突
o.undodir = undo .. "//"
```

缩进只是缺省值，项目的 `.editorconfig` 或 ftplugin 可覆盖。先不加主题或状态栏插件。创建 `lua/core/keymaps.lua`：

```lua
local map = vim.keymap.set
map({ "n", "x" }, "<leader>y", '"+y', { desc = "Yank to OS clipboard" })
map({ "n", "x" }, "<leader>p", '"+p', { desc = "Paste OS clipboard" })
map("n", "<leader>Y", '"+yy', { desc = "Yank line to OS clipboard" })
```

Normal 模式的 Space+y 是一个操作符，需要后接 motion，如 Space+y+w；Visual 模式选中后 Space+y 即可。Space+Y 复制整行。`dd`、`y`、`p` 保持 Vim 默认语义。

创建 `lua/core/lazy.lua`：

```lua
local path = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not (vim.uv or vim.loop).fs_stat(path) then
  local out = vim.fn.system({
    "git", "clone", "--filter=blob:none", "--branch=stable",
    "https://github.com/folke/lazy.nvim.git", path,
  })
  if vim.v.shell_error ~= 0 then error("lazy.nvim clone failed: " .. out) end
end
vim.opt.rtp:prepend(path)
require("lazy").setup({ { import = "plugins" } }, {
  checker = { enabled = false },
  change_detection = { notify = false },
})
```

创建第一个插件 `lua/plugins/undotree.lua`：

```lua
return {
  "mbbill/undotree",
  keys = {
    { "<leader>u", "<cmd>UndotreeToggle<cr>", desc = "Undo tree" },
  },
}
```

安装并验证：

```bash
NVIM_APPNAME=nvim-dev nvim
```

首次会安装 lazy.nvim 与插件。`:Lazy` 查看列表，`:Lazy sync` 手动同步（可能更新已安装插件，之后有锁文件时不应每次都运行）。`:checkhealth` 检查环境。退出后确认 `~/.config/nvim-dev/lazy-lock.json` 存在。以后 `:Lazy restore` 恢复锁定版本；`:Lazy update` 显式更新，更新前提交现有配置和 lockfile。

测试：`nv ~/dev-undo-test.txt`，写入一行 `alpha` 并 `:w`，改成 `beta` 后 `:w`，退出重新打开后 `u` 应能恢复。`Space+u` 可查看历史分支。`:set undofile? undodir? clipboard?` 检查设置。文件未被外部改写时持久化撤销才可用。

### 2.2 剪贴板 provider 与命令入口

在 GUI 本地 Neovim 中 `:checkhealth vim.provider` 检查 clipboard。如果 Wayland 选 wl-copy/wl-paste，X11 选 xclip，macOS 选 pbcopy/pbpaste。一般 Neovim 能自动发现。先用外部应用复制文本，再在 Neovim 普通模式 Space+p；Neovim 中选择文本 Space+y，外部粘贴；`dd` 后外部剪贴板应保持不变。远程环境仅使用 OSC52 写入本机，读取不保证，直接用本地终端的粘贴快捷键。避免设置全局 `unnamedplus`。

为方便在 Zellij scrollback 或其他程序里调用新配置，创建可执行脚本 `~/.local/bin/nvim-dev`（相比 alias，它可被其他程序直接执行）：

```sh
#!/bin/sh
export NVIM_APPNAME=nvim-dev
exec nvim "$@"
```

`chmod +x ~/.local/bin/nvim-dev`，验证 `nvim-dev --version`。Zellij 的 `scrollback_editor` 可填 `command -v nvim-dev` 得到的绝对路径。Zsh 的 alias `nv` 也可改为 `alias nv=nvim-dev`。旧 `nvim` 不变。

## 3. LSP、Mason、补全、Treesitter、格式化（D3 / M3）

### 3.1 Mason + LSP + blink.cmp

`lua/plugins/lsp.lua`：

```lua
return {
  {
    "saghen/blink.cmp",
    version = "1.*", -- 使用 v1 稳定 API
    opts = {
      keymap = { preset = "default" },
      sources = { default = { "lsp", "path", "snippets", "buffer" } },
      signature = { enabled = true },
      completion = { documentation = { auto_show = true } },
      fuzzy = { implementation = "lua" }, -- 避免必须下载 Rust 二进制
    },
  },
  {
    "mason-org/mason-lspconfig.nvim",
    dependencies = {
      { "mason-org/mason.nvim", opts = {} },
      "neovim/nvim-lspconfig",
      "saghen/blink.cmp",
    },
    config = function()
      vim.lsp.config("*", {
        capabilities = require("blink.cmp").get_lsp_capabilities(),
      })
      vim.lsp.config("clangd", {
        cmd = { "clangd", "--background-index" },
      })
      vim.lsp.config("lua_ls", {
        settings = { Lua = { diagnostics = { globals = { "vim" } } } },
      })
      -- 使用 Ruff 做 lint；Pyright 保留类型分析
      vim.api.nvim_create_autocmd("LspAttach", {
        callback = function(ev)
          local client = vim.lsp.get_client_by_id(ev.data.client_id)
          if client and client.name == "ruff" then
            client.server_capabilities.hoverProvider = false
          end
          local map = function(lhs, rhs, desc)
            vim.keymap.set("n", lhs, rhs, { buffer = ev.buf, desc = desc })
          end
          map("gd", vim.lsp.buf.definition, "Definition")
          map("gD", vim.lsp.buf.declaration, "Declaration")
          map("K", vim.lsp.buf.hover, "Hover")
          map("<leader>lr", vim.lsp.buf.rename, "Rename")
          map("<leader>la", vim.lsp.buf.code_action, "Code action")
          map("<leader>lf", vim.diagnostic.open_float, "Diagnostic")
          map("<leader>lR", vim.lsp.buf.references, "References")
        end,
      })
      vim.diagnostic.config({ virtual_text = true, severity_sort = true })
      require("mason-lspconfig").setup({
        ensure_installed = { "clangd", "pyright", "ruff", "lua_ls", "bashls", "cmake" },
        automatic_enable = true,
      })
    end,
  },
}
```

这是 Neovim 0.11+ 的原生 `vim.lsp.config` 接口，不用旧教程里的 `require('lspconfig').clangd.setup()`。Mason 负责安装，mason-lspconfig 负责注册/启用。Mason 会将自身 bin 目录添加到 Neovim 的 PATH，但不会自动把它添加到你所有 Shell 的 PATH。

重开 `nv`，`:Lazy` 检查插件，`:Mason` 查看语言服务安装进度。失败时 `:MasonLog`，检查 npm、网络、unzip 等依赖。`ensure_installed` 使用 LSP 配置名（如 `lua_ls`），`:MasonInstall` 使用包名（如 `lua-language-server`）。如果当前 registry 的 CMake server 命名变化，查看 `:help lspconfig-all` 和 Mason 列表，不擅自安装同类两个 server。

安装 formatter（在 Neovim 命令行中执行）：

```vim
:MasonInstall clang-format stylua shfmt cmakelang
```

Ruff 通常已由 LSP 部分安装。`cmakelang` 对应 cmake-format；如 registry 不提供该包，则用项目虚拟环境或 `uv tool install cmakelang` 提供 `cmake-format`，并确保 Neovim 继承 PATH。不必为此装第二套格式化插件。

验证：在 C++/Python 文件里 `:LspInfo`、`:checkhealth vim.lsp`，正常应有 clangd/Pyright/Ruff attach。键入函数名看补全；默认 Ctrl+Space 唤起补全、Ctrl+N/P 切换候选、Ctrl+Y 接受候选，具体以 `:help blink-cmp-config-keymap` 为准。`gd` 定义跳转，`K` 看类型和签名，`Space+l+r` 重命名。先验证这些，再继续。

### 3.2 C++/CUDA 的真实编译环境

clangd 不会因为 Neovim 设置了某个选项就自动知道项目使用 C++20。对 CMake 项目，执行：

```bash
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Debug -DCMAKE_EXPORT_COMPILE_COMMANDS=ON
# 如果源码根目录没有已有 compile_commands.json，才建立链接：
ln -s build/compile_commands.json compile_commands.json
```

已有 `compile_commands.json` 不覆盖。如果使用 `build/debug` 等自定义构建目录，也可以在项目 `.clangd` 中声明：

```yaml
CompileFlags:
  CompilationDatabase: build/debug
```

检查 CMakeLists 中的 `CMAKE_CXX_STANDARD` 或 `target_compile_features(... cxx_std_20)`；单文件练习没有构建数据库时，在练习目录专门放 `.clangd`，使用 `CompileFlags: Add: [-std=c++20]` 的多行 YAML 或 `compile_flags.txt`，不要全局给所有项目加 C++20。

CUDA：实际 nvcc、驱动、CUDA Toolkit 按项目安装；`nvcc --version` 与 `nvidia-smi` 意义不同。clangd 可辅助 .cu 编辑，但 nvcc 专属参数、CUDA include、GPU 架构可能要项目级 `.clangd` 的 Remove/Add 处理。不要全局删编译参数，也不要把 clangd 的报错当作最终编译结果。先使用现有 CUDA 项目生成数据库，再根据 `clangd --check=src/kernel.cu`（必要时使用 Mason 的绝对路径）逐项修复。无 CUDA 环境时仅验证 C++ 部分。

Python：在启动 Neovim 的同一 Shell 中先 `source .venv/bin/activate` 或 `conda activate env`，或者用 `uv run nvim-dev .`；项目可使用 `pyrightconfig.json` 指定 `venvPath`、`venv`（按实际环境），不要把 Mason 的 Python 当作项目解释器。Pyright/Ruff 如仍有重复诊断，按项目 Ruff 规则、Pyright diagnosticSeverityOverrides 精调，不直接禁掉类型检查。

### 3.3 Treesitter（新版 API）

安装 tree-sitter CLI ≥0.26.1（按当前维护分支文档）。Ubuntu 24.04 仓库版本可能过旧，打开 https://github.com/tree-sitter/tree-sitter/releases ，选稳定版 Linux x64 的 CLI 二进制（按实际资产名称下载），解压后 `install -m 755 tree-sitter ~/.local/bin/tree-sitter`，验证 `tree-sitter --version`。这里不安装 npm 包。也可以用现有 Rust 工具链 `cargo install --locked tree-sitter-cli`。

`lua/plugins/treesitter.lua`：

```lua
return {
  "nvim-treesitter/nvim-treesitter",
  branch = "main",
  dependencies = { "neovim-treesitter/treesitter-parser-registry" },
  lazy = false,
  build = ":TSUpdate",
  config = function()
    require("nvim-treesitter").setup({})
    vim.api.nvim_create_autocmd("FileType", {
      pattern = { "c", "cpp", "cuda", "python", "lua", "sh", "cmake", "json", "markdown" },
      callback = function(ev)
        -- 没装对应 parser 时保留原生语法高亮
        pcall(vim.treesitter.start, ev.buf)
      end,
    })
  end,
}
```

进入 `nv`，执行 `:TSInstall c cpp python lua bash cmake json markdown markdown_inline`，等待安装结束；CUDA 通常映射到 cpp，检查 `:lua print(vim.treesitter.language.get_lang('cuda'))`，如未映射可在 config 中加入 `vim.treesitter.language.register('cpp', 'cuda')`。重开 C++ 文件，`:InspectTree` 检查语法树，`:checkhealth nvim-treesitter` 检查 parser。旧版 `require('nvim-treesitter.configs').setup` 不适用于这里的新版 main。若你坚持用旧 Neovim 0.11，应另行固定兼容版本并遵循其 README，不能混用。

### 3.4 Conform 格式化

`lua/plugins/format.lua`：

```lua
return {
  "stevearc/conform.nvim",
  opts = {
    formatters_by_ft = {
      c = { "clang_format" }, cpp = { "clang_format" },
      cuda = { "clang_format" }, python = { "ruff_format" },
      lua = { "stylua" }, sh = { "shfmt" },
      cmake = { "cmake_format" },
    },
  },
  keys = {
    { "<leader>cf", function()
      require("conform").format({ async = true, lsp_format = "never" })
    end, mode = { "n", "x" }, desc = "Format code" },
  },
}
```

先只设置手动 Space+c+f（新增建议键位），不自动保存格式化。`:ConformInfo` 查看可用 formatter 和执行日志。先在测试文件中验证。C++ 项目遵循 `.clang-format`，Python 遵循 `pyproject.toml`；不要在旧仓库直接触发大范围重新格式化。

## 4. 文件树与检索（D4 / M4）

`lua/plugins/files.lua`：

```lua
return {
  {
    "nvim-neo-tree/neo-tree.nvim",
    branch = "v3.x",
    dependencies = {
      "nvim-lua/plenary.nvim", "MunifTanjim/nui.nvim",
    },
    lazy = false,
    opts = {
      window = { position = "left", width = 28 },
      filesystem = {
        follow_current_file = { enabled = true },
        hijack_netrw_behavior = "open_default",
        filtered_items = { hide_dotfiles = false, hide_gitignored = true },
      },
      -- 无 Nerd Font 时用纯文本图标
      default_component_configs = {
        icon = { folder_closed = "+", folder_open = "-", folder_empty = "-", default = " " },
      },
    },
    config = function(_, opts)
      require("neo-tree").setup(opts)
      vim.api.nvim_create_autocmd("VimEnter", {
        once = true,
        callback = function()
          if vim.fn.argc() == 0 or vim.fn.isdirectory(vim.fn.argv(0)) == 1 then
            vim.cmd("Neotree show filesystem left")
          end
        end,
      })
      vim.keymap.set("n", "<leader>e", "<cmd>Neotree toggle filesystem left<cr>", { desc = "Toggle tree" })
      vim.keymap.set("n", "<leader>o", function()
        if vim.bo.filetype == "neo-tree" then
          vim.cmd("wincmd p")
          if vim.bo.filetype == "neo-tree" then vim.cmd("wincmd l") end
        else
          vim.cmd("Neotree focus filesystem left")
        end
      end, { desc = "Tree / editor" })
    end,
  },
  {
    "ibhagwan/fzf-lua",
    opts = {},
    keys = {
      { "<leader>ff", "<cmd>FzfLua files<cr>", desc = "Find files" },
      { "<leader>fg", "<cmd>FzfLua live_grep<cr>", desc = "Grep project" },
      { "<leader>fb", "<cmd>FzfLua buffers<cr>", desc = "Buffers" },
      { "<leader>fs", "<cmd>FzfLua lsp_live_workspace_symbols<cr>", desc = "Workspace symbols" },
    },
  },
}
```

如果无 Nerd Font 而其他 UI 图标仍显示为方框，可以后来统一字体或调整对应插件图标，不需要改变工作流。fzf-lua 依赖外部 fzf、rg、fd，在 Shell 验证 `fzf --version; rg --version; fd --version`。`nv .` 从项目根启动；文件树左侧常驻，主窗口写代码。Neo-tree 内按 `?` 查看文件操作，默认常见键：Enter 打开、a 创建、r 重命名、d 删除（留意确认）。Space+o 切换焦点；Space+e 开闭。Space+ff/fg/fb/fs 分别搜索文件、文本、缓冲区、符号，最后一项需要已 attach 的支持 workspace symbols 的 LSP。

项目根以启动目录为初始约定：`cd ~/project && nv .`。不要把整个 HOME 当作项目搜索根目录。若打开单文件，文件树可按 Space+e 开启；若希望任何文件启动都自动开树，可移除 VimEnter 条件。这里保留小文件快速编辑不自动开树的实现默认。隐藏 `.gitignore` 项可通过 Neo-tree 的 `H` 切换（实际看 `?`），fzf-lua 使用 `:help fzf-lua` 的 hidden/no_ignore 选项临时搜索；不要默认扫描 build 和依赖目录。

## 5. 调试（D5 / M5）

### 5.1 C/C++ GDB 与 LLDB

`gdb --version`（建议 ≥14 且启用 Python DAP），可用 `gdb -q --interpreter=dap` 确认无报错，随后 Ctrl+C/EOF 退出。macOS 用 `lldb-dap`（Xcode/LLVM）；不要假定系统 lldb 二进制本身就是 DAP。Ubuntu 若 GDB 不支持，安装有 lldb-dap 的 LLVM 版本，检查 `command -v lldb-dap lldb-dap-18`。

`lua/plugins/dap.lua`：

```lua
return {
  "mfussenegger/nvim-dap",
  config = function()
    local dap = require("dap")
    local gdb = vim.fn.exepath("gdb")
    local lldb = vim.fn.exepath("lldb-dap")
    if lldb == "" then lldb = vim.fn.exepath("lldb-dap-18") end
    local is_mac = vim.uv.os_uname().sysname == "Darwin"
    local function executable()
      return vim.fn.input("Executable: ", vim.fn.getcwd() .. "/build/", "file")
    end
    if not is_mac and gdb ~= "" then
      dap.adapters.gdb = { type = "executable", command = gdb,
        args = { "--interpreter=dap", "--eval-command", "set print pretty on" } }
      dap.configurations.cpp = {
        { name = "GDB launch", type = "gdb", request = "launch", program = executable,
          cwd = "${workspaceFolder}", stopAtBeginningOfMainSubprogram = false },
        { name = "GDB attach", type = "gdb", request = "attach",
          pid = require("dap.utils").pick_process },
      }
    elseif lldb ~= "" then
      dap.adapters.lldb = { type = "executable", command = lldb }
      dap.configurations.cpp = {
        { name = "LLDB launch", type = "lldb", request = "launch", program = executable,
          cwd = "${workspaceFolder}", stopOnEntry = false },
        { name = "LLDB attach", type = "lldb", request = "attach",
          pid = require("dap.utils").pick_process },
      }
    end
    dap.configurations.c = dap.configurations.cpp

    -- Python DAP：优先使用 Mason 安装的独立 adapter，目标解释器仍来自项目
    local debugpy = vim.fn.stdpath("data") .. "/mason/packages/debugpy/venv/bin/python"
    dap.adapters.python = { type = "executable", command = debugpy,
      args = { "-m", "debugpy.adapter" } }
    dap.configurations.python = {
      { name = "Python current file", type = "python", request = "launch",
        program = "${file}", cwd = "${workspaceFolder}",
        pythonPath = function()
          local env = vim.env.VIRTUAL_ENV or vim.env.CONDA_PREFIX
          if env and vim.fn.executable(env .. "/bin/python") == 1 then
            return env .. "/bin/python"
          end
          local p = vim.fn.getcwd() .. "/.venv/bin/python"
          if vim.fn.executable(p) == 1 then return p end
          return vim.fn.exepath("python3")
        end },
    }
    local map = function(key, fn, desc)
      vim.keymap.set("n", "<leader>d" .. key, fn, { desc = desc })
    end
    map("b", dap.toggle_breakpoint, "Breakpoint")
    map("c", dap.continue, "Start / continue")
    map("n", dap.step_over, "Step over")
    map("i", dap.step_into, "Step into")
    map("o", dap.step_out, "Step out")
    map("q", dap.terminate, "Terminate")
    map("r", dap.repl.toggle, "Debug REPL")
    map("v", function() require("dap.ui.widgets").hover() end, "Inspect variable")
    map("s", function()
      local w = require("dap.ui.widgets")
      w.centered_float(w.scopes)
    end, "Scopes")
  end,
}
```

这里不加 dap-ui，使用原生 REPL/Scopes。若你在 Linux 上希望固定 LLDB 而不是 GDB，将 GDB 分支条件改为 false 并确保 `lldb-dap` 可用。进程 attach 受 Linux ptrace/macOS 权限约束，不建议降低整个系统安全设置；首选 launch 调试自己编译的程序。

进入 Neovim 执行 `:MasonInstall debugpy`，等待完成。确认 `~/.local/share/nvim-dev/mason/packages/debugpy/venv/bin/python -m debugpy --version`；如安装路径变动，`:Mason` 检查实际路径，修正 Lua 中 adapter 路径。Python 项目解释器和 adapter 的解释器不是一个概念。需要 Python attach 时可使用 debugpy 官方配置，暂不强制。

### 5.2 用小程序测试 DAP

```bash
mkdir -p ~/tmp/workflow-test
cd ~/tmp/workflow-test
```

创建 `main.cpp`：

```cpp
#include <iostream>
int main() {
    int x = 10;
    x += 32;
    std::cout << x << '\n';
}
```

`mkdir -p build; g++ -std=c++20 -g -O0 main.cpp -o build/demo`，`nv main.cpp`。将光标置于 `x += 32`，Space+d+b 加断点；Space+d+c，输入 `build/demo` 的完整路径，断点停下后 Space+d+s 查看 scopes，Space+d+n 单步，Space+d+q 结束。若调试对象无符号或路径错误，先在独立 Shell `gdb build/demo` 测试 `break main; run; next; print x; quit`（逐行输入）。

Python 另建 `demo.py`，内容 `x = 10\nx += 32\nprint(x)`（实际分三行）。打开该文件，在第二行设断点，Space+d+c 调试，验证变量和单步。若项目使用 venv，先在 Shell 激活再启动 Neovim。

CUDA GPU kernel 调试：先确认 `cuda-gdb --version`，使用适合 GPU 调试的构建（调试配置如 `nvcc -g -G`，不用于正式性能测试），在 Zellij 的 run pane 执行 `cuda-gdb ./build/your_program`。CUDA-GDB 的 GPU 断点和线程调试按 NVIDIA 文档。普通 GDB/LLDB DAP 不会自动获得 GPU kernel 调试支持，本手册不伪造 CUDA DAP 适配。

## 6. 工程构建、测试和环境（D6 / M5）

保留每个项目现有的 CMake、Ninja、uv、venv、Conda 配置；不引入构建插件。用第5章目录新建 `CMakeLists.txt` 进行验证：

```cmake
cmake_minimum_required(VERSION 3.20)
project(workflow_test LANGUAGES CXX)
set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
add_executable(demo main.cpp)
enable_testing()
add_test(NAME demo_runs COMMAND demo)
```

新建 `CMakePresets.json`（CMake 3.23+）：

```json
{
  "version": 4,
  "configurePresets": [
    { "name": "debug", "generator": "Ninja", "binaryDir": "${sourceDir}/build/debug",
      "cacheVariables": { "CMAKE_BUILD_TYPE": "Debug", "CMAKE_EXPORT_COMPILE_COMMANDS": "ON" } },
    { "name": "release", "generator": "Ninja", "binaryDir": "${sourceDir}/build/release",
      "cacheVariables": { "CMAKE_BUILD_TYPE": "Release", "CMAKE_EXPORT_COMPILE_COMMANDS": "ON" } }
  ],
  "buildPresets": [
    { "name": "debug", "configurePreset": "debug" },
    { "name": "release", "configurePreset": "release" }
  ],
  "testPresets": [
    { "name": "debug", "configurePreset": "debug", "output": { "outputOnFailure": true } }
  ]
}
```

Zellij 的 run pane 执行：

```bash
cmake --preset debug
cmake --build --preset debug
ctest --preset debug
./build/debug/demo
```

C++ LSP 配置按第3章，`.clangd` 指向 `build/debug`。使用 `build/release` 做实验，避免将 Debug 的结果当作 Release。需要在 Neovim 直接读编译错误时，可用 `:set makeprg=cmake\ --build\ --preset\ debug`、`:make`、`:copen`（编译器 errorformat 匹配情况按项目调整）。但默认还是独立 Shell。

Python：示例二选一，不强制迁移现有项目。

```bash
# 标准 venv（在自己的项目目录）
python3 -m venv .venv
source .venv/bin/activate
python -m pip install pytest
python -m pytest
```

```bash
# 已有 uv 项目：使用其 pyproject.toml/uv.lock
uv sync
uv run pytest
```

Conda 用户用自己的环境 `conda activate <env>`，再运行 Neovim/构建工具。不同 Zellij pane 是不同 Shell，不会自动共享后续 activate 操作；需各自激活，或从已激活环境启动整个新会话。不要全局自动激活某个项目的环境。

## 7. Git 与 Agent（D7、D8 / M5）

### 7.1 Git CLI、LazyGit

`git --version`，已有 Git 配置不覆盖。LazyGit 从 https://github.com/jesseduffield/lazygit/releases 下载对应 `Linux_x86_64.tar.gz` 稳定资产（文件名含版本），解压到临时目录后 `install -m 755 lazygit ~/.local/bin/lazygit`。验证 `lazygit --version`。在项目 run pane 输入 `lazygit`；可在 `.zshrc` 增加 `alias lg=lazygit`。退出 `q`。不用 Neovim 内的第二套 Git 界面。

`lua/plugins/git.lua`：

```lua
return {
  "lewis6991/gitsigns.nvim",
  event = { "BufReadPre", "BufNewFile" },
  opts = {
    on_attach = function(bufnr)
      local gs = require("gitsigns")
      local function map(lhs, rhs, desc)
        vim.keymap.set("n", lhs, rhs, { buffer = bufnr, desc = desc })
      end
      map("<leader>gp", gs.preview_hunk, "Preview hunk")
      map("<leader>gs", gs.stage_hunk, "Stage hunk")
      map("<leader>gr", gs.reset_hunk, "Reset hunk (discard change)")
      map("<leader>gb", gs.blame_line, "Blame line")
      map("<leader>gd", gs.diffthis, "Git diff")
      map("]h", function() gs.nav_hunk("next") end, "Next hunk")
      map("[h", function() gs.nav_hunk("prev") end, "Previous hunk")
    end,
  },
}
```

测试：只在 `~/tmp/workflow-test` 临时目录中 `git init`，手工 `git add main.cpp`、`git commit -m 'Initial test'`（若 Git 未配置身份，先在这个测试仓库设置本地 `git config user.name` 和 `user.email`，使用你选定的身份），再编辑 main.cpp。`:Gitsigns` 检查，Space+g+p 查看 hunk，Space+g+s 局部暂存。Space+g+r 会丢掉局部改动，使用前确认 diff，禁止在重要文件上随意测试。

### 7.2 Coding Agent

已确认不安装聊天插件。项目根的 Zellij 新分屏中运行你已安装的 Agent CLI，例如 `codex`；未安装时按该产品官方说明自行安装/登录。本配置不保存 API key，不默认启用无约束权限。

工作流程：先 `git status`，明确任务和允许修改范围；Agent 修改后用 `git diff` / LazyGit 审查；Neovim 中 `:checktime` 可重读未在编辑器中修改的外部文件（有未保存编辑时不要强制重载）；在 run pane 运行真实构建、测试。可通过 Alt+N 新建 Agent pane，Alt+M 临时最大化，Alt+W 关闭已完成的 pane。关闭有运行任务的 pane 前先确认任务是否结束。

## 8. 状态栏、CPU/GPU 监控（D9 / M6）

### 8.1 安装 zjstatus

打开 https://github.com/dj95/zjstatus/releases ，选择兼容当前 Zellij 的稳定版本，下载 `zjstatus.wasm`（而不是任意第三方 WASM）。放在本地，避免每次启动依赖网络：

```bash
mkdir -p ~/.config/zellij/plugins ~/.local/bin
install -m 644 ~/Downloads/zjstatus.wasm ~/.config/zellij/plugins/zjstatus.wasm
sha256sum ~/.config/zellij/plugins/zjstatus.wasm
```

记录 release tag、官方来源、校验值（自己计算的 SHA256 是版本记录，不等于已验证发布者签名）。zjstatus 在运行外部命令时可能请求权限；仅对你检查过的 WASM 和脚本授予必要权限。不要将陌生插件加入状态栏。

### 8.2 先创建时间状态栏，不开启资源采样

复制第1章的 `dev.kdl` 到 `~/.config/zellij/layouts/bench.kdl`，将内部的 `pane size=1 borderless=true` 区块替换为以下内容（把 `/home/YOURNAME` 替换成 `echo $HOME` 的实际结果；KDL 不应假定会自动展开 `~`）：

```kdl
pane size=1 borderless=true {
    plugin location="file:/home/YOURNAME/.config/zellij/plugins/zjstatus.wasm" {
        format_left "#[fg=#9aa5ce] {session} | {tabs} | {mode} | {command_host}"
        format_right "{command_time} "
        format_space " "
        tab_normal "#[fg=#777777] {name} "
        tab_active "#[fg=#7aa2f7,bold] {name} "
        mode_normal "N"
        mode_locked "LOCK"
        mode_tab "TAB"
        mode_scroll "SCROLL"
        mode_resize "RESIZE"
        command_host_command "hostname"
        command_host_format "{stdout}"
        command_host_interval "0"
        command_host_rendermode "static"
        command_time_command "date +%H:%M"
        command_time_format "{stdout}"
        command_time_interval "60"
        command_time_rendermode "static"
    }
}
```

用 `date` 每分钟获取一次会话宿主本地时间，避免 WASM 无法自动识别宿主时区；显示可能比真实分钟晚不到一个刷新周期。如果想完全不用外部时间命令，可改用 zjstatus 的 `{datetime}`，指定 `datetime_format "%H:%M"` 与明确的 `datetime_timezone`（如 `Asia/Shanghai`，以实际时区为准）。

启动新的会话（不要在旧监控会话内嵌套）：`zellij --layout bench --session bench-test`。确认状态栏只有一行、时间正确、模式切换可见。旧布局和会话不会自动升级。该布局只有 hostname 启动时运行一次、时间低频刷新，不采样 CPU/GPU；若测试要求无周期子进程，可直接使用 `compact-bar` 布局。

### 8.3 Linux CPU / 内存采集

用相邻的 `/proc/stat` 读数计算 CPU 时间差，而非把累计计数当百分比。`MemAvailable` 表示系统估计的可用内存，计算 `(MemTotal-MemAvailable)/MemTotal`。用 flock 防止多个 tab/会话同时重复采样，缓存间隔约 5 秒，首次仅显示 MEM，下一次才有 CPU。

编辑 `~/.local/bin/dev-status-cpu`：

```bash
#!/usr/bin/env bash
set -u
umask 077
# Linux 实现；其他平台不输出错误占位
[[ -r /proc/stat && -r /proc/meminfo ]] || exit 0
base="${XDG_RUNTIME_DIR:-$HOME/.cache}/dev-status"
mkdir -p -m 700 "$base" || exit 0
exec 9>"$base/cpu.lock" || exit 0
if ! flock -n 9; then cat "$base/cpu.out" 2>/dev/null; exit 0; fi
now=$(date +%s)
old_time=0; old_total=0; old_idle=0
if [[ -r "$base/cpu.state" ]]; then
  read -r old_time old_total old_idle < "$base/cpu.state"
fi
if (( now >= old_time && now-old_time < 5 )) && [[ -r "$base/cpu.out" ]]; then
  cat "$base/cpu.out"; exit 0
fi
read -r total idle < <(awk '/^cpu / {
  # guest / guest_nice 已计入 user / nice，不能重复求和
  printf "%.0f %.0f\n", $2+$3+$4+$5+$6+$7+$8+$9, $5+$6; exit
}' /proc/stat)
mem=$(awk '/^MemTotal:/ {t=$2} /^MemAvailable:/ {a=$2; ok=1} END {
  if(t>0 && ok) printf "MEM %.0f%%", 100*(t-a)/t
}' /proc/meminfo)
cpu=""
if (( old_total>0 && total>old_total && idle>=old_idle )); then
  dt=$((total-old_total)); di=$((idle-old_idle))
  if (( di<=dt )); then cpu="CPU $((100*(dt-di)/dt))% "; fi
fi
printf '%s %s %s\n' "$now" "$total" "$idle" > "$base/cpu.state"
printf '%s%s' "$cpu" "$mem" > "$base/cpu.out"
cat "$base/cpu.out"
```

### 8.4 NVIDIA GPU / 显存采集

用 `nvidia-smi` 一次查询两个指标，默认 GPU index 0（你的单独 NVIDIA GPU 一般如此；多卡可在脚本或环境变量里选明确的设备）。无 GPU、工具或驱动时不把错误显示为 0%。`timeout` 避免驱动查询长时间卡住；缓存 10 秒、防止重入。

`~/.local/bin/dev-status-gpu`：

```bash
#!/usr/bin/env bash
set -u
umask 077
command -v nvidia-smi >/dev/null 2>&1 || exit 0
[[ -e /dev/nvidiactl ]] || exit 0
base="${XDG_RUNTIME_DIR:-$HOME/.cache}/dev-status"
mkdir -p -m 700 "$base" || exit 0
exec 9>"$base/gpu.lock" || exit 0
if ! flock -n 9; then cat "$base/gpu.out" 2>/dev/null; exit 0; fi
now=$(date +%s)
old=0
[[ -r "$base/gpu.time" ]] && read -r old < "$base/gpu.time"
if (( now >= old && now-old < 10 )) && [[ -r "$base/gpu.out" ]]; then
  cat "$base/gpu.out"; exit 0
fi
# 设备 index 由用户显式选择；多卡不要将百分比求和。
result=$(timeout 3s nvidia-smi -i "${DEV_GPU_INDEX:-0}" \
  --query-gpu=utilization.gpu,memory.used,memory.total \
  --format=csv,noheader,nounits 2>/dev/null) || result=""
printf '%s\n' "$result" | awk -F, 'NR==1 && NF==3 {
  for(i=1;i<=3;i++) gsub(/^[ \t]+|[ \t]+$/, "", $i)
  if($1 ~ /^[0-9]+$/ && $1<=100) printf "GPU %d%% ", $1
  if($2 ~ /^[0-9]+$/ && $3 ~ /^[0-9]+$/ && $3>0)
    printf "VRAM %.0f%%", 100*$2/$3
}' > "$base/gpu.out"
printf '%s\n' "$now" > "$base/gpu.time"
cat "$base/gpu.out"
```

执行：

```bash
chmod +x ~/.local/bin/dev-status-{cpu,gpu}
bash -n ~/.local/bin/dev-status-cpu
bash -n ~/.local/bin/dev-status-gpu
~/.local/bin/dev-status-cpu; echo
sleep 5
~/.local/bin/dev-status-cpu; echo
~/.local/bin/dev-status-gpu; echo
```

如果 GPU 为空，先 `nvidia-smi -L`、`nvidia-smi --query-gpu=utilization.gpu,memory.used,memory.total --format=csv,noheader,nounits` 检查驱动。无需为了状态栏安装 GPU 驱动或改功耗策略。笔记本独显可能因查询唤醒；在电池模式或不需要 GPU 监控时，使用无 GPU 的布局。这里没有实测监控开销，也不保证它对休眠状态毫无影响。

### 8.5 打开监控布局

将 `bench.kdl` 复制为 `dev.kdl`，修改 `format_right` 为：

```kdl
format_right "{command_cpu}  {command_gpu}  {command_time} "
```

并在同一个 `plugin` 区块内新增：

```kdl
command_cpu_command "/home/YOURNAME/.local/bin/dev-status-cpu"
command_cpu_format "{stdout}"
command_cpu_interval "5"
command_cpu_rendermode "static"
command_gpu_command "/home/YOURNAME/.local/bin/dev-status-gpu"
command_gpu_format "{stdout}"
command_gpu_interval "10"
command_gpu_rendermode "static"
```

路径替换为实际绝对路径。启动 `zellij --layout dev --session dev-status-test`。例如会看到 `CPU 12% MEM 41% GPU 8% VRAM 25% 21:35`（只是示例，不代表机器实测）。若路径有空格，按 zjstatus 文档对 command 参数正确引用。资源不可用时留空，而不是刷错误输出。一个 tab 一个状态栏插件可能各自调度命令，脚本锁/缓存只减少实际采样，不能消除全部子进程开销。

进行正式 Benchmark：退出所有带监控的会话/关闭其对应 tab，确保没有后台监控，再从新的外部终端启动 `zellij --layout bench --session benchmark`；仅 detach 旧监控会话不保证停止采样。或直接在 Alacritty + Zsh 里跑。无须做专门的性能测试。不要在训练或测试仍在进行时粗暴 kill session。

## 9. 剪贴板历史、统一键位（D1 补充 / M6）

此前没有确认具体剪贴板历史工具。本手册给出可选方案：**CopyQ**（轻量 GUI 工具、键盘检索、支持 Linux/macOS/Windows），不是必须安装的新依赖。Ubuntu GNOME/Wayland 下 CopyQ 能否捕获后台复制内容受桌面协议、版本限制，先测试现有桌面历史；若不可用，不要为了它切换整个桌面会话，优先用当前 GNOME 版本兼容的桌面剪贴板扩展或明确暂缺。KDE 可先用内置 Klipper。这里不自动开启系统监听。

```bash
sudo apt install copyq
copyq &
copyq toggle
```

使用键盘输入关键词筛选，方向键选择，Enter 恢复条目，Esc 关闭（具体行为按 CopyQ 当前快捷键设置）。必要时 Ctrl+Shift+V 从 Alacritty 粘贴。设置 Preferences/History 的最大条目数（建议 100）、不记录敏感窗口（如可用）、关闭存储与清空历史；不要依赖窗口排除规则保证密钥不会被记录。复制令牌之前停用记录。确认需要后再设置开机启动。

统一入口建议为 Alt+Shift+V，避免 Alt+V 与其他应用常用快捷键冲突。Ubuntu GNOME：Settings → Keyboard → View and Customize Shortcuts → Custom Shortcuts，新增 `Clipboard History`，命令 `copyq toggle`，绑定 Alt+Shift+V。如果想沿用之前任务书的 Alt+V，可以自行换为 Alt+V；这是尚未确认的候选按键。macOS/Windows 可在 CopyQ 自身 global shortcut 或 OS 快捷键机制配置；先测试应用能否获得该键。不要把 GUI 历史管理写成 Neovim 寄存器同步。验证在浏览器、Neovim Space+y、Zellij Alt+c 分别复制，再按快捷键查看并恢复；仅通过测试的来源才能算可用。

## 10. 最终整合、配置迁移与回滚（M7）

### 10.1 切换为默认 Neovim（可选，不必做）

长期保留 `nv` / `nvim-dev` 即可，不会干扰 LazyVim。若要让新配置变成 `nvim` 的默认配置，在关闭所有 Neovim 实例后，将原 `~/.config/nvim`、`~/.local/share/nvim`、`~/.local/state/nvim`、`~/.cache/nvim` 逐一改名备份，再将 nvim-dev 对应目录复制到默认路径（或重新安装插件）。不要直接覆盖。新配置里的 DAP 路径使用 `stdpath` 可随 appname 调整。旧 LazyVim 的插件/配置如果搬回，四个路径需要对应恢复。`nvim-dev` 路径仍保持原有独立性。

建议第一周先保留两个配置，使用 `nv .`，等验证全部通过才切换默认。

### 10.2 配置仓库的维护

不要直接把整个 `~/.config` 或 HOME 初始化成公开 Git 仓库。新建独立目录：

```bash
mkdir -p ~/dotfiles/config ~/dotfiles/scripts/status
cd ~/dotfiles
git init
```

逐个复制和审查（如果已有同名配置，先 diff，不覆盖）：`~/.config/alacritty/alacritty.toml`、`~/.config/zellij/config.kdl`、两份 `layouts/*.kdl`、`~/.zshrc`、`~/.config/nvim-dev/init.lua`、`lua/`、`lazy-lock.json`、`dev-status-cpu`、`dev-status-gpu`、`nvim-dev` 包装脚本。保持如下结构：

```text
~/dotfiles/
├── config/
│   ├── alacritty/alacritty.toml
│   ├── zellij/config.kdl
│   ├── zellij/layouts/{dev,bench}.kdl
│   ├── zsh/.zshrc
│   └── nvim-dev/{init.lua,lazy-lock.json,lua/}
├── scripts/status/{dev-status-cpu,dev-status-gpu}
├── scripts/nvim-dev
└── README.md
```

KDL 中的绝对路径改为明确的占位模板，部署时手工替换；不要提交个人专属路径、敏感信息、Mason 缓存、WASM 下载缓存、撤销文件、剪贴板数据库。WASM 可记录版本和 SHA256 并在新设备重新下载。检查 `git status` 和 `git diff --no-index` 后再 `git add` 指定文件、`git diff --cached`、`git commit -m 'Initial terminal workflow'`。如果希望配置仓库是唯一真源，可在逐个备份原文件后用 `ln -s` 创建链接；Neovim lockfile 随修改提交，不要链接整个包含运行时数据的目录。Zellij 带机器路径的 layout 可保留本地副本，不强行做通用 symlink。

### 10.3 macOS 迁移

使用 Homebrew（已安装时）获取对应工具：

```bash
brew install --cask alacritty
brew install zellij neovim zsh git fzf ripgrep fd cmake ninja llvm tree-sitter
```

如果想沿用系统 Zsh，可不安装 brew zsh。安装 LLVM 后通过 `brew --prefix llvm` 查看路径，按需把其 `bin` 加到 PATH；检查 `lldb-dap` 可执行文件。可用 Homebrew 安装 Node LTS 等 Mason 依赖；不要在 arm64 机器直接复制 Linux x86_64 的二进制、parser、Mason 数据或插件缓存，使用相同 Lua 源码与 lazy-lock.json 重装。

- Alacritty 在 `[window]` 中添加 `option_as_alt = "Both"`（具体按版本文档，macOS 专用），Ctrl+Shift+C/V 自定义绑定保持一致；系统 Command+C/V 的默认绑定可保留。
- 剪贴板使用 `pbcopy`/`pbpaste`；不要复制 Linux 的 `copy_command` 到 macOS。先测试 OSC52。
- Zellij 的 layout、按键、Zsh、Neovim 配置主体可复用；`scrollback_editor`、插件及状态脚本的绝对路径按机器更新。
- Linux `/proc` 采集与 `flock`、`timeout` 不能原封不动迁移。先使用 bench 布局。若需要 CPU，可用 `top -l 2 -s 1 -n 0` 的第二次 CPU usage 中 `100-idle` 做近似，内存需要单独定义口径（如通过 vm_stat）；macOS GPU/统一内存不是 NVIDIA VRAM，同样不显示伪造百分比。Apple GPU 没有本手册已核实的无特权低开销统一指标，默认隐藏。
- 调试用 `lldb-dap`，Python adapter 路径按 Mason 检查。CUDA Toolkit/GPU 调试不要求 macOS 原生可用。

### 10.4 Windows 原生轻量使用

不安装 WSL。安装 Alacritty、当前原生 Windows 构建的 Zellij（先查官方 releases 对目标架构的支持）、Neovim、Git 等即可；Shell 用 Windows 已有 PowerShell，暂不强求 Zsh/Bash。Windows 下的 `$env:NVIM_APPNAME='nvim-dev'` 可隔离配置，Neovim 通常读取 `%LOCALAPPDATA%\nvim-dev`，通过 `:lua print(vim.fn.stdpath('config'))` 确认。Zellij 使用 `zellij setup --check` 确定配置目录，Alacritty 使用其官方 Windows 路径。`Alt+H/J/K/L/N/W/M` 等上层键位沿用，OS 截获的快捷键单独处理。Linux 采样、Shell OSC133、自定义 Python 路径及 Bash 工程脚本不直接移植，按需要适配或停用；不承诺未经验证的 Windows 完整功能。Windows 系统剪贴板历史可先测试 Win+V（系统组合键），或另选统一 CopyQ 入口。

### 10.5 回滚

- Neovim：直接运行旧 `nvim`，新 `NVIM_APPNAME=nvim-dev` 的配置和数据与旧环境独立。如新二进制不兼容旧 LazyVim，使用之前保留的旧二进制绝对路径。
- Zsh：用旧终端 `zsh -f` 忽略用户 rc，恢复备份 `.zshrc`；如改变登录 Shell 并需要恢复，`chsh -s /bin/bash`（仅当它确为原 Shell），注销登录。
- Zellij：退出新会话（保护在运行的任务），用旧终端将新配置文件改名，再复制备份配置；恢复旧的 `~/.local/bin/zellij`（如果替换过）。
- Alacritty：保留旧终端，移开新 TOML 再复制备份；重新启动检查。
- 不需要删除新环境；移开配置并保持原文件即可。恢复符号链接时按 M0 记录恢复链接目标。

## 11. 最终快捷键表

“新增建议”不代表你此前已确认。可按需替换，但不要重复分配。

| 层 | 键 | 功能 |
|---|---|---|
| Alacritty（建议） | Ctrl+Shift+C/V | 选区复制/粘贴 |
| Zellij | Alt+N/W | 新建/关闭分屏 |
| Zellij | Alt+H/J/K/L | 左/下/上/右聚焦 |
| Zellij | Alt+M | 最大化/恢复 |
| Zellij（建议） | Alt+C | 复制最后一条命令输出 |
| Zellij（建议） | Alt+T，再 n/h/l/x | 新建标签/前/后/关闭标签 |
| Zellij（建议） | Alt+S，再 j/k/u/d/e | 滚动/半页/编辑历史；Esc 返回 |
| Zellij（建议） | Alt+R，再 h/j/k/l | 调整分屏；Esc 返回 |
| Zellij（建议） | Alt+G / Alt+Z | 锁定或解锁 / detach |
| Zsh | Ctrl+A/E | 行首/行尾 |
| Zsh | Alt+B/F | 向左/右按词移动 |
| Zsh | Ctrl+W / Alt+D | 向左/右删除词 |
| Neovim | y/p、u/Ctrl+R | 内部复制粘贴、撤销重做 |
| Neovim | Space+y/p/Y | 系统剪贴板复制/粘贴/整行复制 |
| Neovim | Space+u/e/o | 撤销树/文件树开闭/文件树焦点 |
| Neovim | Space+ff/fg/fb/fs | 文件/全文/缓冲区/符号 |
| Neovim（建议） | gd/gD/K | 定义/声明/Hover |
| Neovim（建议） | Space+lr/la/lf/lR | 重命名/代码动作/诊断/引用 |
| Neovim（建议） | Space+cf | 手动格式化 |
| Neovim（建议） | Space+db/dc/dn/di/do/dq | 断点/继续/单步越过/进入/跳出/结束 |
| Neovim（建议） | Space+dr/dv/ds | REPL/变量/Scopes |
| Neovim（建议） | Space+gp/gs/gr/gb/gd | Git hunk 预览/暂存/回退/Blame/Diff |
| Neovim（建议） | ]h/[h | 下/上一处变更 |
| OS（可选建议） | Alt+Shift+V | 剪贴板历史 |

## 12. 最小验收清单（不做专项性能测试）

- [ ] M0 已备份并可恢复旧 LazyVim。
- [ ] M1 Alacritty 正常启动；Zsh `zsh -n ~/.zshrc` 无错误；Zellij `setup --check` 通过。Alt+F 不被 Zellij 拦截，Ctrl+R 在 Neovim 正常重做。
- [ ] M2 `nv` 无 Lua 错误；原 `nvim` 保持旧配置；保存重开文件后可撤销；Space+y/p/Y 跨应用互通；dd 不覆盖系统剪贴板。
- [ ] M3 C++、Python LSP attach；C++20 编译数据库、补全、跳转、诊断、格式化正常；Treesitter parser 工作；CUDA 工具链不可用时标记未验证。
- [ ] M4 `nv .` 文件树常驻；Space+o 切换；ff/fg/fb/fs 可用。
- [ ] M5 C++ 与 Python 示例能断点、单步、检查变量；CMake Debug/CTest 正常；LazyGit 能看 diff；Gitsigns 正常；Agent 可另开分屏。
- [ ] M6 zjstatus 时间、CPU/MEM/GPU/VRAM 正常或按能力隐藏；无监控布局不启动资源采集；Alt+C 复制最后命令；任意历史文本可键盘复制；剪贴板历史可选并记录实测覆盖范围。
- [ ] M7 Git 只包含可维护配置和锁文件；记下真实版本和任何调整；macOS/Windows 尚未实际运行的部分不标 PASS。

命令级检查：`zsh -n ~/.zshrc`、`zellij setup --check`、`NVIM_APPNAME=nvim-dev nvim --headless '+qa'`；在交互界面执行 `:checkhealth`、`:Lazy`、`:Mason`、`:LspInfo`、`:ConformInfo`。headless 退出成功只说明启动检查，不能代替真实 LSP/DAP/剪贴板交互验证。

## 13. 官方资料（以后遇到版本变化时查这里）

- Alacritty: https://alacritty.org/config-alacritty.html ; https://github.com/alacritty/alacritty/blob/master/INSTALL.md
- Zellij: https://zellij.dev/documentation/keybindings-binding.html ; https://zellij.dev/documentation/keybindings-possible-actions ; https://zellij.dev/documentation/shell-integration.html ; https://zellij.dev/documentation/creating-a-layout.html ; https://zellij.dev/documentation/options.html
- Zsh ZLE: https://zsh.sourceforge.io/Doc/Release/Zsh-Line-Editor.html
- Neovim releases: https://github.com/neovim/neovim/releases ; https://neovim.io/doc/user/
- lazy.nvim: https://lazy.folke.io/ ; Undotree: https://github.com/mbbill/undotree
- Mason: https://github.com/mason-org/mason.nvim ; https://github.com/mason-org/mason-lspconfig.nvim ; https://github.com/neovim/nvim-lspconfig
- blink.cmp: https://cmp.saghen.dev/installation ; Treesitter: https://github.com/nvim-treesitter/nvim-treesitter ; Conform: https://github.com/stevearc/conform.nvim
- Neo-tree: https://github.com/nvim-neo-tree/neo-tree.nvim ; fzf-lua: https://github.com/ibhagwan/fzf-lua
- DAP: https://codeberg.org/mfussenegger/nvim-dap/wiki/Debug-Adapter-installation ; GDB: https://sourceware.org/gdb/current/onlinedocs/gdb.html/Debugger-Adapter-Protocol.html ; debugpy: https://github.com/microsoft/debugpy ; CUDA-GDB: https://docs.nvidia.com/cuda/cuda-gdb/
- LazyGit: https://github.com/jesseduffield/lazygit ; Gitsigns: https://github.com/lewis6991/gitsigns.nvim
- zjstatus: https://github.com/dj95/zjstatus/wiki ; CopyQ: https://copyq.readthedocs.io/en/latest/

手册说明：基于此前确认的决策编写。自定义 Zellij 模式入口、Space 分组补充键位、Neovim 0.12 基线、独立 nvim-dev 配置、CopyQ 候选、采样脚本具体实现属于本文建议。未在你的设备执行安装，不声称已完成端到端验证。
