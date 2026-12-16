//go:build windows

package registry

import (
	"os"
	"path/filepath"
	"strings"
)

// executableFile 判断文件在 Windows 上是否可直接执行：Windows 没有 Unix
// 执行位，按扩展名 .exe/.com/.bat/.cmd/.ps1 判可执行；目录不算可执行。
func executableFile(info os.FileInfo, path string) bool {
	if info == nil || info.IsDir() {
		return false
	}
	switch strings.ToLower(filepath.Ext(path)) {
	case ".exe", ".com", ".bat", ".cmd", ".ps1":
		return true
	}
	return false
}
