//go:build windows

package registry

import (
	"os"
	"path/filepath"
	"strings"
)

// executableFile 判断文件在 Windows 上是否可直接执行/可由解释器执行：
// Windows 没有 Unix 执行位，按扩展名判——原生 .exe/.com/.bat/.cmd/.ps1，
// 脚本 .sh（Git Bash）/ .py（python 或 python3 shim）/ .js/.cjs/.mjs（node）；
// 目录不算可执行。解释器是否真的可用由 probeInterpreter 另查。
func executableFile(info os.FileInfo, path string) bool {
	if info == nil || info.IsDir() {
		return false
	}
	switch strings.ToLower(filepath.Ext(path)) {
	case ".exe", ".com", ".bat", ".cmd", ".ps1",
		".sh", ".py", ".js", ".cjs", ".mjs":
		return true
	}
	return false
}
