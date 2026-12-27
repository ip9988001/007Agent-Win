package main

import (
	"context"
	"fmt"
	"log"
	"sync"

	"007-super-agent/internal/gateway"
	"007-super-agent/internal/toolbox"
)

// toolboxView 把 toolbox.Manager 适配成网关 ToolboxView：
// GET /toolbox/check 实时检测；POST /toolbox/install 后台下载部署，进度经 SSE 广播。
type toolboxView struct {
	mgr     *toolbox.Manager
	publish func(ev map[string]any)

	mu   sync.Mutex
	busy bool
}

var _ gateway.ToolboxView = (*toolboxView)(nil)

func newToolboxView(mgr *toolbox.Manager, publish func(ev map[string]any)) *toolboxView {
	return &toolboxView{mgr: mgr, publish: publish}
}

func toolboxEventMap(ev toolbox.Event) map[string]any {
	m := map[string]any{
		"id":      ev.ID,
		"name":    ev.Name,
		"stage":   ev.Stage,
		"message": ev.Message,
		"ok":      ev.OK,
	}
	if ev.Percent > 0 {
		m["percent"] = ev.Percent
	}
	return m
}

func (v *toolboxView) Check() any {
	rep := v.mgr.Check(context.Background())
	v.mu.Lock()
	rep.Installing = v.busy
	v.mu.Unlock()
	return rep
}

func (v *toolboxView) Install(ids []string, allMissing bool) error {
	v.mu.Lock()
	if v.busy {
		v.mu.Unlock()
		return fmt.Errorf("已有工具安装任务在运行，请等待完成")
	}
	v.busy = true
	v.mu.Unlock()

	go func() {
		defer func() {
			v.mu.Lock()
			v.busy = false
			v.mu.Unlock()
		}()
		res := v.mgr.Install(context.Background(), toolbox.InstallOptions{
			IDs:        ids,
			AllMissing: allMissing,
			Progress: func(ev toolbox.Event) {
				if v.publish != nil {
					v.publish(toolboxEventMap(ev))
				}
			},
		})
		log.Printf("toolbox install done: attempted=%d installed=%d failed=%d skipped=%d",
			res.Attempted, res.Installed, res.Failed, res.Skipped)
		for _, e := range res.Errors {
			log.Printf("toolbox install error: %s", e)
		}
	}()
	return nil
}
