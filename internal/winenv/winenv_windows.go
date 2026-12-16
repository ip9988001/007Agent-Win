//go:build windows

package winenv

import (
	"os"
	"os/exec"
	"path/filepath"
	"strings"
)

// IsUnixAbsolute 判断路径是否是 Linux 风格绝对路径（/usr/local/bin/x）。
func IsUnixAbsolute(p string) bool {
	return strings.HasPrefix(p, "/") && !strings.HasPrefix(p, "//")
}

// UnixPathAlias 把 Linux 绝对入口路径映射成 Windows 命令名：
//  1. 精确映射表（unixPathAliases）；
//  2. 常见 bin 目录前缀（/usr/local/bin、/root/.local/bin、/opt/007-venv/bin、
//     /usr/bin、/bin）取 basename（去扩展名）。
//
// 其余 Linux 路径（如 /root/super-agent-007/data/forge/staging/...）不映射，
// 由探针按「Windows 上不存在」报失败——不把 Linux 路径上的坏条目当正常。
func UnixPathAlias(p string) (string, bool) {
	p = strings.ReplaceAll(p, "\\", "/")
	if a, ok := unixPathAliases[p]; ok {
		return a, true
	}
	for _, prefix := range []string{"/usr/local/bin/", "/root/.local/bin/", "/opt/007-venv/bin/", "/usr/bin/", "/bin/"} {
		if strings.HasPrefix(p, prefix) {
			base := strings.TrimPrefix(p, prefix)
			if base == "" || strings.Contains(base, "/") {
				return "", false
			}
			if ext := filepath.Ext(base); ext != "" {
				base = strings.TrimSuffix(base, ext)
			}
			if base == "" {
				return "", false
			}
			return base, true
		}
	}
	return "", false
}

// AdaptArgv 把 argv 改写成 Windows 上实际可执行的命令：
//   - .sh        → Git Bash: <bash.exe> <script> ...
//   - .py        → python/python3 shim: <python> <script> ...
//   - .js/.cjs/.mjs → node: <node> <script> ...
//   - Linux 绝对路径 → 映射成 Windows 命令名（PATH 上找到就用绝对路径）
//
// 幂等：对已改写的 argv（argv[0] 是 bash.exe/python/node）再次调用原样返回。
func AdaptArgv(argv []string) []string {
	if len(argv) == 0 {
		return argv
	}
	first := argv[0]
	lower := strings.ToLower(first)
	switch {
	case strings.HasSuffix(lower, ".sh"):
		if bash := GitBash(); bash != "" {
			out := make([]string, 0, len(argv)+1)
			out = append(out, bash)
			out = append(out, argv...)
			return out
		}
	case strings.HasSuffix(lower, ".py"):
		if py := Python(); py != "" {
			out := make([]string, 0, len(argv)+1)
			out = append(out, py)
			out = append(out, argv...)
			return out
		}
	case strings.HasSuffix(lower, ".js"), strings.HasSuffix(lower, ".cjs"), strings.HasSuffix(lower, ".mjs"):
		if node := Node(); node != "" {
			out := make([]string, 0, len(argv)+1)
			out = append(out, node)
			out = append(out, argv...)
			return out
		}
	case strings.HasSuffix(lower, ".ps1"):
		if ps := PowerShell(); ps != "" {
			out := make([]string, 0, len(argv)+4)
			out = append(out, ps, "-NoProfile", "-ExecutionPolicy", "Bypass", "-File")
			out = append(out, argv...)
			return out
		}
	}
	if IsUnixAbsolute(first) {
		if alias, ok := UnixPathAlias(first); ok {
			if p, err := exec.LookPath(alias); err == nil && p != "" {
				out := append([]string(nil), argv...)
				out[0] = p
				return out
			}
		}
	}
	return argv
}

// GitBash 定位 Git for Windows / PortableGit 的 bash.exe：
//  1. SUPER_AGENT_BASH 显式指定；
//  2. PATH 上的 git.exe 推导（<root>\cmd\git.exe / mingw64\bin\git.exe / usr\bin\git.exe）；
//  3. 常见安装位置（%ProgramFiles%\Git\bin\bash.exe、C:\tools\PortableGit\bin\bash.exe）；
//  4. PATH 上的 bash.exe（排除 System32 下的 WSL stub）。
func GitBash() string {
	if p := strings.TrimSpace(os.Getenv("SUPER_AGENT_BASH")); p != "" && isFile(p) {
		return p
	}
	if gitPath, err := exec.LookPath("git"); err == nil && gitPath != "" {
		if abs, aerr := filepath.Abs(gitPath); aerr == nil {
			gitPath = abs
		}
		gitDir := filepath.Dir(gitPath)
		root := filepath.Dir(gitDir)
		cands := []string{
			filepath.Join(root, "bin", "bash.exe"),
			filepath.Join(gitDir, "..", "..", "bin", "bash.exe"),
			filepath.Join(gitDir, "..", "..", "..", "bin", "bash.exe"),
		}
		if p := firstFile(cands...); p != "" {
			return p
		}
	}
	var common []string
	if pf := os.Getenv("ProgramFiles"); pf != "" {
		common = append(common, filepath.Join(pf, "Git", "bin", "bash.exe"))
	}
	if pf86 := os.Getenv("ProgramFiles(x86)"); pf86 != "" {
		common = append(common, filepath.Join(pf86, "Git", "bin", "bash.exe"))
	}
	common = append(common, `C:\tools\PortableGit\bin\bash.exe`, `C:\tools\Git\bin\bash.exe`, `C:\Program Files\Git\bin\bash.exe`)
	if p := firstFile(common...); p != "" {
		return p
	}
	if p, err := exec.LookPath("bash"); err == nil && p != "" {
		if abs, aerr := filepath.Abs(p); aerr == nil {
			p = abs
		}
		sysRoot := os.Getenv("SystemRoot")
		if sysRoot == "" {
			sysRoot = `C:\Windows`
		}
		sys32 := strings.ToLower(filepath.Clean(filepath.Join(sysRoot, "System32")))
		if strings.ToLower(filepath.Dir(p)) != sys32 {
			return p
		}
	}
	return ""
}

// Python 定位可用的 Python 解释器：依次试 python3 / python / py，跳过
// Microsoft Store 的 WindowsApps 占位 stub（执行会失败）。
func Python() string {
	for _, name := range []string{"python3", "python", "py"} {
		p, err := exec.LookPath(name)
		if err != nil || p == "" {
			continue
		}
		if isStoreStub(p) {
			continue
		}
		return p
	}
	return ""
}

// Node 定位 node.exe/node.cmd。
func Node() string {
	p, err := exec.LookPath("node")
	if err != nil {
		return ""
	}
	return p
}

// PowerShell 定位 PowerShell：优先 pwsh.exe（PowerShell 7+），再 powershell.exe（5.1）。
func PowerShell() string {
	for _, name := range []string{"pwsh.exe", "pwsh", "powershell.exe", "powershell"} {
		if p, err := exec.LookPath(name); err == nil && p != "" {
			return p
		}
	}
	return ""
}

func isStoreStub(p string) bool {
	return strings.Contains(strings.ToLower(filepath.Clean(p)), `\windowsapps\`)
}

func isFile(p string) bool {
	st, err := os.Stat(p)
	return err == nil && !st.IsDir()
}

func firstFile(cands ...string) string {
	for _, c := range cands {
		c = filepath.Clean(c)
		if isFile(c) {
			return c
		}
	}
	return ""
}
