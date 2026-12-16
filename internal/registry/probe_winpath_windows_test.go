//go:build windows

package registry

import (
	"os"
	"path/filepath"
	"strings"
	"testing"

	"007-super-agent/internal/winenv"
)

// TestProbeEntryWindowsLinuxPathAlias：Linux 绝对路径在 Windows 上按命令名
// LookPath；映射不到或命令缺失要明确失败（不把 Linux 路径条目当正常）。
func TestProbeEntryWindowsLinuxPathAlias(t *testing.T) {
	// git 一定在 PATH（本机开发/CI 前提）；/usr/local/bin/git → "git" → LookPath 通过。
	if err := ProbeEntry(Entry{CallType: "cli", EntryPoint: "/usr/local/bin/git"}); err != nil {
		t.Fatalf("Linux 路径镜像 /usr/local/bin/git 应映射到 PATH 上的 git：%v", err)
	}
	// 映射目标不在 PATH：必须失败，且错误里点明 Windows 命令。
	err := ProbeEntry(Entry{CallType: "cli", EntryPoint: "/usr/local/bin/no-such-win-cmd-xyz-123"})
	if err == nil {
		t.Fatal("映射命令不存在时必须探针失败")
	}
	if !strings.Contains(err.Error(), "Windows 命令") {
		t.Fatalf("错误信息应点明 Windows 命令映射：%v", err)
	}
	// 无映射的 Linux 路径（如 /root/... 私有 staging）在 Windows 上必须失败。
	if err := ProbeEntry(Entry{CallType: "cli", EntryPoint: "/root/super-agent-007/data/forge/staging/gap-x/tool.py"}); err == nil {
		t.Fatal("无映射的 Linux 绝对路径在 Windows 上必须探针失败")
	}
}

// TestProbeEntryWindowsScripts：.sh 经 Git Bash、.py 经 python、.js 经 node
// 的脚本入口在 Windows 上能被探针识别（所需解释器缺失时明确失败）。
func TestProbeEntryWindowsScripts(t *testing.T) {
	tmp := t.TempDir()
	sh := filepath.Join(tmp, "hi.sh")
	if err := os.WriteFile(sh, []byte("#!/bin/sh\necho hi\n"), 0o700); err != nil {
		t.Fatal(err)
	}
	if winenv.GitBash() == "" {
		if err := ProbeEntry(Entry{CallType: "cli", EntryPoint: sh}); err == nil {
			t.Fatal("无 Git Bash 时 .sh 探针应失败")
		}
	} else {
		if err := ProbeEntry(Entry{CallType: "cli", EntryPoint: sh}); err != nil {
			t.Fatalf(".sh cli 探针应通过（Git Bash 可用）：%v", err)
		}
		if err := ProbeEntry(Entry{CallType: "service", EntryPoint: sh}); err != nil {
			t.Fatalf(".sh service 探针应通过（Git Bash 可用）：%v", err)
		}
	}

	js := filepath.Join(tmp, "hi.js")
	if err := os.WriteFile(js, []byte("console.log('hi')\n"), 0o600); err != nil {
		t.Fatal(err)
	}
	if winenv.Node() == "" {
		if err := ProbeEntry(Entry{CallType: "cli", EntryPoint: js}); err == nil {
			t.Fatal("无 node 时 .js 探针应失败")
		}
	} else if err := ProbeEntry(Entry{CallType: "cli", EntryPoint: js}); err != nil {
		t.Fatalf(".js cli 探针应通过（node 可用）：%v", err)
	}

	py := filepath.Join(tmp, "hi.py")
	if err := os.WriteFile(py, []byte("print('hi')\n"), 0o600); err != nil {
		t.Fatal(err)
	}
	if winenv.Python() == "" {
		if err := ProbeEntry(Entry{CallType: "cli", EntryPoint: py}); err == nil {
			t.Fatal("无 python 时 .py 探针应失败")
		}
	} else if err := ProbeEntry(Entry{CallType: "cli", EntryPoint: py}); err != nil {
		t.Fatalf(".py cli 探针应通过（python 可用）：%v", err)
	}
}
