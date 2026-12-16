//go:build !windows

package config

import "os"

// DefaultEnvCandidates 是 Unix 上 .env 的默认查找顺序（调用方先把
// SUPER_AGENT_ENV 放在最前面）。
func DefaultEnvCandidates() []string {
	return []string{"/etc/super-agent/.env", "./.env"}
}

// DefaultDataDir 是 Unix 上默认的数据目录。
func DefaultDataDir() string { return "./data" }

// EnvPermTooOpen：.env 权限比 0600 松（组/其他用户有任何权限位）时告警。
func EnvPermTooOpen(fi os.FileInfo) bool {
	return fi != nil && fi.Mode().Perm()&0077 != 0
}
