package main

import (
	"context"
	"encoding/json"
	"flag"
	"fmt"
	"os"
	"path/filepath"
	"strings"

	"007-super-agent/internal/toolbox"
)

// runToolboxCmd 是 `super-agent toolbox` 子命令（纯脚本功能，不经过模型）：
//
//	super-agent toolbox check [--json]
//	super-agent toolbox install <id...> [--missing] [--json]
//
// check：检测 Release 备份的 36 个推荐工具是否已部署/可调用；
// install：下载并部署缺失工具（--missing 补齐所有缺失/损坏的便携与库类工具）。
func runToolboxCmd(args []string, dataDirFlag string) {
	if len(args) == 0 {
		fmt.Fprintln(os.Stderr, "用法: super-agent toolbox check [--json] | install <id...> [--missing] [--json]")
		os.Exit(2)
	}
	sub := strings.ToLower(strings.TrimSpace(args[0]))
	rest := args[1:]
	switch sub {
	case "check":
		fs := flag.NewFlagSet("toolbox check", flag.ExitOnError)
		jsonOut := fs.Bool("json", false, "以 JSON 输出检测报告")
		dataDir := fs.String("data-dir", dataDirFlag, "数据目录（覆盖配置）")
		_ = fs.Parse(rest)
		_, dDir := loadCmdConfig(*dataDir)
		mgr := toolbox.NewManager(filepath.Join(dDir, "tools_recommended"))
		mgr.Activate()
		rep := mgr.Check(context.Background())
		if *jsonOut {
			enc := json.NewEncoder(os.Stdout)
			enc.SetIndent("", "  ")
			_ = enc.Encode(rep)
			return
		}
		fmt.Printf("工具配置箱检测：共 %d 项 · 可用 %d · 随套件 %d · 库/源码 %d · 已下载安装包 %d · 缺失 %d · 异常 %d\n",
			rep.Summary.Total, rep.Summary.OK, rep.Summary.Bundled, rep.Summary.Library,
			rep.Summary.Downloaded, rep.Summary.Missing, rep.Summary.Broken)
		for _, st := range rep.Items {
			line := fmt.Sprintf("[%-10s] %s · %s", st.Status, st.Category, st.Title)
			if st.Path != "" {
				line += " — " + st.Path
			}
			if st.Detail != "" {
				line += "（" + st.Detail + "）"
			}
			fmt.Println(line)
		}
	case "install":
		// 手动解析参数：支持工具 id 与 --missing/--json/--data-dir 任意顺序混排
		// （Go flag 包遇到第一个非 flag 参数就停止解析，会把后面的 --data-dir 当成 id）。
		allMissing := false
		jsonOut := false
		dataDir := dataDirFlag
		var ids []string
		for i := 0; i < len(rest); i++ {
			a := rest[i]
			switch {
			case a == "--missing" || a == "-missing":
				allMissing = true
			case a == "--json" || a == "-json":
				jsonOut = true
			case a == "--data-dir" || a == "-data-dir":
				if i+1 < len(rest) {
					dataDir = rest[i+1]
					i++
				}
			case strings.HasPrefix(a, "--data-dir="):
				dataDir = strings.TrimPrefix(a, "--data-dir=")
			case strings.HasPrefix(a, "-data-dir="):
				dataDir = strings.TrimPrefix(a, "-data-dir=")
			case strings.HasPrefix(a, "-"):
				fmt.Fprintf(os.Stderr, "toolbox install: 未知参数 %s\n", a)
				os.Exit(2)
			default:
				ids = append(ids, a)
			}
		}
		if len(ids) == 0 && !allMissing {
			fmt.Fprintln(os.Stderr, "toolbox install: 需要指定工具 id，或使用 --missing")
			os.Exit(2)
		}
		_, dDir := loadCmdConfig(dataDir)
		mgr := toolbox.NewManager(filepath.Join(dDir, "tools_recommended"))
		mgr.Activate()
		res := mgr.Install(context.Background(), toolbox.InstallOptions{
			IDs:        ids,
			AllMissing: allMissing,
			Progress: func(ev toolbox.Event) {
				if !jsonOut && ev.Message != "" {
					fmt.Fprintf(os.Stderr, "[toolbox] %s\n", ev.Message)
				}
			},
		})
		if jsonOut {
			enc := json.NewEncoder(os.Stdout)
			enc.SetIndent("", "  ")
			_ = enc.Encode(res)
		} else {
			fmt.Printf("安装完成：尝试 %d · 成功 %d · 失败 %d · 跳过 %d\n", res.Attempted, res.Installed, res.Failed, res.Skipped)
			for _, e := range res.Errors {
				fmt.Fprintln(os.Stderr, "  失败："+e)
			}
		}
		if res.Failed > 0 {
			os.Exit(2)
		}
	default:
		fmt.Fprintf(os.Stderr, "toolbox: 未知子命令 %q（支持 check / install）\n", sub)
		os.Exit(2)
	}
}
