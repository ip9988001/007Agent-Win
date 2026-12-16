//go:build windows

package winenv

import (
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"testing"
)

func TestUnixPathAlias(t *testing.T) {
	cases := []struct {
		in   string
		want string
		ok   bool
	}{
		{"/usr/local/bin/rea", "rea", true},
		{"/usr/local/bin/ghidra", "ghidra", true},
		{"/root/.local/bin/agent-reach", "agent-reach", true},
		{"/opt/007-venv/bin/trafilatura", "trafilatura", true},
		{"/root/super-agent-007/tools/scripts/ghidra-headless.sh", "ghidra", true},
		{"/root/super-agent-007/tools/dispatch-guard", "dispatch-guard", true},
		{"/root/super-agent-007/tools/scripts/run-audit.sh", "", false},
		{"/root/super-agent-007/data/forge/staging/gap-x/tool.py", "", false},
		{"/nonexistent/path/tool", "", false},
		{"tools/scripts/totp.js", "", false},
	}
	for _, c := range cases {
		got, ok := UnixPathAlias(c.in)
		if got != c.want || ok != c.ok {
			t.Errorf("UnixPathAlias(%q) = (%q,%v)，期望 (%q,%v)", c.in, got, ok, c.want, c.ok)
		}
	}
}

func TestAdaptArgvIdentity(t *testing.T) {
	in := []string{`C:\Windows\System32\cmd.exe`, "/c", "echo", "hi"}
	got := AdaptArgv(in)
	if len(got) != len(in) || got[0] != in[0] || got[3] != in[3] {
		t.Fatalf("Windows 原生 .exe 不应被改写：%v", got)
	}
}

func TestAdaptArgvShellScript(t *testing.T) {
	bash := GitBash()
	if bash == "" {
		t.Skip("无 Git Bash，跳过 .sh 入口分流断言")
	}
	dir := t.TempDir()
	sh := filepath.Join(dir, "hello.sh")
	if err := os.WriteFile(sh, []byte("#!/bin/sh\necho hi\n"), 0o700); err != nil {
		t.Fatal(err)
	}
	got := AdaptArgv([]string{sh, "arg1", "--flag"})
	if len(got) != 4 || got[0] != bash || got[1] != sh || got[2] != "arg1" || got[3] != "--flag" {
		t.Fatalf(".sh 应分流为 [bash, script, args...]，得 %v", got)
	}
	// 幂等：已改写的 argv 再跑一次原样返回。
	again := AdaptArgv(got)
	if len(again) != len(got) || again[0] != got[0] || again[1] != got[1] {
		t.Fatalf("AdaptArgv 不幂等：%v -> %v", got, again)
	}
}

func TestAdaptArgvLinuxPathAlias(t *testing.T) {
	if _, err := exec.LookPath("git"); err != nil {
		t.Skip("PATH 上无 git")
	}
	got := AdaptArgv([]string{"/usr/local/bin/git", "--version"})
	if len(got) != 2 || got[1] != "--version" {
		t.Fatalf("Linux 路径镜像被改写坏：%v", got)
	}
	if !strings.HasSuffix(strings.ToLower(got[0]), "git.exe") && !strings.HasSuffix(strings.ToLower(got[0]), "git.cmd") {
		t.Fatalf("/usr/local/bin/git 应映射到 PATH 上的 git 可执行文件，得 %q", got[0])
	}
}
