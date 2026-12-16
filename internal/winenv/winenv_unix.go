//go:build !windows

package winenv

// AdaptArgv 在 Unix 上是恒等变换（Linux 行为不变）。
func AdaptArgv(argv []string) []string { return argv }

// GitBash 在 Unix 上不适用（空串）。
func GitBash() string { return "" }

// Python 在 Unix 上不适用（空串）。
func Python() string { return "" }

// Node 在 Unix 上不适用（空串）。
func Node() string { return "" }

// PowerShell 在 Unix 上不适用（空串）。
func PowerShell() string { return "" }

// IsUnixAbsolute 在 Unix 上不参与入口改写。
func IsUnixAbsolute(string) bool { return false }

// UnixPathAlias 在 Unix 上不做映射。
func UnixPathAlias(string) (string, bool) { return "", false }
