//go:build windows

package registry

import (
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"strings"

	"007-super-agent/internal/winenv"
)

// probePathEntry 是 Windows 上 cli 条目「路径形式入口」的探针：
//  1. 路径存在（相对路径 / Windows 绝对路径）：按扩展名判可执行，并确认
//     对应解释器（.sh→Git Bash、.py→python、.js/.cjs→node）可用；
//  2. 路径不存在但写法是 Linux 绝对路径（/usr/local/bin/rea、/root/...）：
//     按 winenv.UnixPathAlias 映射成 Windows 命令名再 LookPath；映射不到或
//     PATH 上没有该命令 → 明确报错（不把 Linux 路径上的条目当正常）；
//  3. 其余不存在 → 原样报「不存在」。
func probePathEntry(first string) error {
	info, err := os.Stat(first)
	if err != nil {
		if winenv.IsUnixAbsolute(first) {
			if alias, ok := winenv.UnixPathAlias(first); ok {
				if p, lerr := exec.LookPath(alias); lerr == nil && p != "" {
					return nil
				}
				return fmt.Errorf("registry probe: entry_point %q 是 Linux 路径，Windows 命令 %q 不在 PATH", first, alias)
			}
			return fmt.Errorf("registry probe: entry_point %q 是 Linux 路径，Windows 上无对应命令映射", first)
		}
		return fmt.Errorf("registry probe: entry_point %q 不存在: %v", first, err)
	}
	if info.IsDir() || !executableFile(info, first) {
		return fmt.Errorf("registry probe: entry_point %q 不可执行（mode %s）", first, info.Mode())
	}
	return probeInterpreter(first)
}

// probeInterpreter 检查 Windows 上脚本入口所需的解释器是否可用：
// .sh 需要 Git Bash（bash.exe），.py 需要可用的 python/python3，
// .js/.cjs/.mjs 需要 node。非脚本扩展名（.exe/.cmd/...）直接通过。
func probeInterpreter(path string) error {
	switch strings.ToLower(filepath.Ext(path)) {
	case ".sh":
		if winenv.GitBash() == "" {
			return fmt.Errorf("registry probe: %q 需要 Git Bash（bash.exe），未找到", path)
		}
	case ".py":
		if winenv.Python() == "" {
			return fmt.Errorf("registry probe: %q 需要可用的 python/python3 解释器，未找到", path)
		}
	case ".js", ".cjs", ".mjs":
		if winenv.Node() == "" {
			return fmt.Errorf("registry probe: %q 需要 node，未找到", path)
		}
	case ".ps1":
		if winenv.PowerShell() == "" {
			return fmt.Errorf("registry probe: %q 需要 PowerShell，未找到", path)
		}
	}
	return nil
}
