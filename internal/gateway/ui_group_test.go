package gateway

import (
	"strings"
	"testing"
)

// TestSidebarWorkspaceGroupingMarkup：WebUI 左侧按工作区分组的标记存在：
// 工作区容器、可折叠分组、AGENT-协作区 常驻置底 dock、折叠状态持久化。
func TestSidebarWorkspaceGroupingMarkup(t *testing.T) {
	html := string(uiHTML)
	for _, want := range []string{
		"AGENT-协作区", "ws-agent-dock", "ws-scroll", "data-g-toggle",
		"sessGroupCollapsed", "wsLabel", "📁", "🤖",
	} {
		if !strings.Contains(html, want) {
			t.Fatalf("ui.html missing %q", want)
		}
	}
	// AGENT-协作区 必须在渲染模板里位于工作区滚动区之后（置底）。
	start := strings.Index(html, "box.innerHTML = ")
	if start < 0 {
		t.Fatal("renderSessions template not found")
	}
	renderPart := html[start:]
	iScroll := strings.Index(renderPart, "ws-scroll")
	iDock := strings.Index(renderPart, "ws-agent-dock")
	if iScroll < 0 || iDock < 0 || iScroll > iDock {
		t.Fatalf("AGENT dock must come after workspace scroll (scroll=%d dock=%d)", iScroll, iDock)
	}
}
