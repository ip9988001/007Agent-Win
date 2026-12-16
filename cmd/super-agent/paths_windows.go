//go:build windows

package main

import (
	"io"
	"log"
	"os"
	"path/filepath"
)

// defaultEnvFile 是 Windows 上可编辑 .env 的默认路径：
// %ProgramData%\super-agent\.env；ProgramData 缺失时退回 <exeDir>\config\.env。
func defaultEnvFile() string {
	if pd := os.Getenv("ProgramData"); pd != "" {
		return filepath.Join(pd, "super-agent", ".env")
	}
	if exe, err := os.Executable(); err == nil && exe != "" {
		return filepath.Join(filepath.Dir(exe), "config", ".env")
	}
	return filepath.Join(".", "config", ".env")
}

// setupLogging：Windows 没有 systemd journal，把日志同时写到 stderr 与
// <dataDir>\logs\super-agent.log（追加写）。失败只告警，不阻断启动。
func setupLogging(dataDir string) {
	if dataDir == "" {
		return
	}
	dir := filepath.Join(dataDir, "logs")
	if err := os.MkdirAll(dir, 0o700); err != nil {
		log.Printf("setup logging: mkdir %s: %v", dir, err)
		return
	}
	p := filepath.Join(dir, "super-agent.log")
	f, err := os.OpenFile(p, os.O_CREATE|os.O_WRONLY|os.O_APPEND, 0o600)
	if err != nil {
		log.Printf("setup logging: open %s: %v", p, err)
		return
	}
	log.SetOutput(io.MultiWriter(os.Stderr, f))
}
